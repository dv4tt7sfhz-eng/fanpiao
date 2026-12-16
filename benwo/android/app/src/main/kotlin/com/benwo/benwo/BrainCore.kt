package com.benwo.benwo

import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.ExperimentalApi
import com.google.ai.edge.litertlm.ExperimentalFlags
import com.google.ai.edge.litertlm.Message
import com.google.ai.edge.litertlm.ResponseFormat
import com.google.ai.edge.litertlm.SamplerConfig
import com.google.ai.edge.litertlm.ThinkingConfig
import org.json.JSONArray
import org.json.JSONObject

/**
 * 本地大脑的核心：在手机上跑 Gemma 4（E4B 或 E2B），不联网。
 * 1. decide：每 30 秒判断你在干什么、要不要打扰你；
 * 2. judgeReason：你写了打开理由后，决定放不放行、放几分钟；
 * 3. checkAdult：看一张截图里有没有色情内容；
 * 4. chatJson：离线时帮你排计划、做每小时分析。
 * 这个文件不依赖安卓，电脑上也能直接测试。所有调用都要在同一个线程里排队做。
 */
class BrainCore(
    private val modelPath: String,
    private val cacheDir: String?,
    private val preferGpu: Boolean,
    private val vision: Boolean,
    private val cpuThreads: Int = 4,
) : AutoCloseable {
    private var engine: Engine? = null
    private var decideBase: Conversation? = null
    private var reasonBase: Conversation? = null
    var backendName = ""
        private set
    var lastMs = 0L
        private set

    val loaded get() = engine != null

    @OptIn(ExperimentalApi::class)
    fun load() {
        if (engine != null) return
        try {
            ExperimentalFlags.enableConversationConstrainedDecoding = true
            ExperimentalFlags.visualTokenBudget = if (preferGpu) 280 else 140
        } catch (_: Throwable) {
        }
        cacheDir?.let { java.io.File(it).mkdirs() }
        var err: Throwable? = null
        val order = if (preferGpu) listOf(true, false) else listOf(false)
        for (gpu in order) {
            try {
                val be = if (gpu) Backend.GPU() else Backend.CPU(cpuThreads, null)
                val vb = if (!vision) null else if (gpu) Backend.GPU() else Backend.CPU(cpuThreads, null)
                val e = Engine(
                    EngineConfig(
                        modelPath = modelPath,
                        backend = be,
                        visionBackend = vb,
                        audioBackend = null,
                        maxNumTokens = 6144, // 离线排计划时输入加输出能有五六千个 token
                        maxNumImages = if (vision) 1 else null,
                        cacheDir = cacheDir,
                    )
                )
                e.initialize()
                engine = e
                backendName = if (gpu) "GPU" else "CPU"
                return
            } catch (t: Throwable) {
                err = t
            }
        }
        throw RuntimeException("本地大脑加载失败：${err?.message ?: "未知原因"}", err)
    }

    private fun newConv(system: String, maxOut: Int, temp: Double, prefill: Boolean): Conversation {
        val e = engine ?: throw IllegalStateException("模型还没加载")
        return e.createConversation(
            ConversationConfig(
                systemInstruction = Contents.of(system),
                samplerConfig = SamplerConfig(40, 0.95, temp, 0),
                prefillPrefaceOnInit = prefill,
                maxOutputToken = maxOut,
                thinkingConfig = ThinkingConfig(false, 0),
                enableResponseFormat = true,
            )
        )
    }

    /** 系统提示提前读一遍存起来，每次判断复制一份，省掉重复计算 */
    private fun fork(base: Conversation?, system: String, maxOut: Int, temp: Double, keep: (Conversation) -> Unit): Conversation {
        if (base != null) {
            try {
                return base.clone()
            } catch (_: Throwable) {
            }
        }
        return try {
            val b = newConv(system, maxOut, temp, true)
            keep(b)
            b.clone()
        } catch (_: Throwable) {
            newConv(system, maxOut, temp, false)
        }
    }

    private fun textOf(m: Message): String =
        m.contents.contents.filterIsInstance<Content.Text>().joinToString("") { it.text }

    private fun ask(conv: Conversation, user: String, image: ByteArray?, schema: String?): JSONObject {
        val parts = ArrayList<Content>()
        if (image != null && vision) parts.add(Content.ImageBytes(image))
        parts.add(Content.Text(user))
        val t0 = System.currentTimeMillis()
        val msg = try {
            if (schema != null) conv.sendMessage(Contents.of(parts), responseFormat = ResponseFormat.json(schema))
            else conv.sendMessage(Contents.of(parts))
        } catch (t: Throwable) {
            if (schema == null) throw t
            conv.sendMessage(Contents.of(parts)) // 有的模型不支持按格式输出，就退回普通输出再解析
        }
        lastMs = System.currentTimeMillis() - t0
        return parseJson(textOf(msg))
    }

    /** 每 30 秒的判断 */
    fun decide(user: String, image: ByteArray?): JSONObject {
        val c = fork(decideBase, DECIDE_SYS, 160, 0.2) { decideBase = it }
        return c.use {
            val j = ask(it, user, image, DECIDE_SCHEMA)
            normDecision(j).put("ms", lastMs)
        }
    }

    /** 看你写的理由，决定放不放行 */
    fun judgeReason(user: String): JSONObject {
        val c = fork(reasonBase, REASON_SYS, 90, 0.2) { reasonBase = it }
        return c.use {
            val j = ask(it, user, null, REASON_SCHEMA)
            if (!j.has("minutes") && j.has("ok")) j.put("minutes", if (j.optBoolean("ok")) 5 else 0)
            val min = j.optInt("minutes", 5).coerceIn(0, 15)
            JSONObject()
                .put("ok", if (j.has("ok")) j.optBoolean("ok", true) && min > 0 else min > 0)
                .put("minutes", min)
                .put("say", clean(j.optString("say")))
                .put("ms", lastMs)
        }
    }

    /** 只看画面：有没有色情或裸露内容 */
    fun checkAdult(image: ByteArray): JSONObject {
        if (!vision) return JSONObject().put("adult", false).put("why", "没有开启看图")
        return newConv(ADULT_SYS, 60, 0.1, false).use {
            val j = ask(it, "这是用户手机屏幕的截图。判断画面里有没有色情或明显裸露的内容。", image, ADULT_SCHEMA)
            JSONObject().put("adult", j.optBoolean("adult", false)).put("why", clean(j.optString("why"))).put("ms", lastMs)
        }
    }

    /** 通用：给系统提示和问题，要一个 JSON（离线排计划、每小时分析用） */
    fun chatJson(system: String, user: String, maxOut: Int): JSONObject =
        newConv("$system\n只输出一个 JSON 对象，不要输出别的文字。", maxOut, 0.6, false).use {
            ask(it, user, null, """{"type":"object"}""")
        }

    override fun close() {
        try { decideBase?.close() } catch (_: Throwable) {}
        try { reasonBase?.close() } catch (_: Throwable) {}
        try { engine?.close() } catch (_: Throwable) {}
        decideBase = null
        reasonBase = null
        engine = null
    }

    companion object {
        val CATS = listOf("study", "reading", "chat", "tool", "news", "shortvideo", "feed", "video", "game", "shopping", "adult", "other")
        val ACTIONS = listOf("none", "nudge", "wait", "reason", "lock")

        /** 大脑可以引用的脑科学规则（和 assets/rulebook.json 里的编号一致） */
        val RULES = listOf(
            "none", "adult", "scroll", "video", "game", "shop", "news", "compare", "night", "windDown", "morning", "prime",
            "taskFirst", "pickup", "switch", "boredom", "relapse", "studyBreak", "move", "mood",
        )

        /** 解析模型的 JSON；如果被截断（比如结尾少了 }），尽量补好 */
        fun parseJson(s: String): JSONObject {
            val a = s.indexOf('{')
            if (a < 0) throw RuntimeException("本地大脑的回答格式不对：${s.take(80)}")
            val b = s.lastIndexOf('}')
            if (b > a) try { return JSONObject(s.substring(a, b + 1)) } catch (_: Exception) {}
            var t = s.substring(a).trimEnd()
            if (t.endsWith(",")) t = t.dropLast(1)
            if (t.count { it == '"' } % 2 == 1) t += "\""
            try { return JSONObject("$t}") } catch (_: Exception) {}
            // 实在不行，逐个字段找
            val o = JSONObject()
            Regex("\"(\\w+)\"\\s*:\\s*(\"([^\"]*)\"|true|false|-?\\d+)").findAll(t).forEach { m ->
                val k = m.groupValues[1]
                val v = m.groupValues[2]
                when {
                    v.startsWith("\"") -> o.put(k, m.groupValues[3])
                    v == "true" || v == "false" -> o.put(k, v == "true")
                    else -> o.put(k, v.toLong())
                }
            }
            if (o.length() == 0) throw RuntimeException("本地大脑的回答格式不对：${s.take(80)}")
            return o
        }

        /** 小模型偶尔会在字符串后面带出多余的符号，截掉 */
        fun clean(s: String): String {
            var t = s
            for (m in listOf("<tool", "<|", "<", "`}", "'}", "\"}", "}", "\n", "#")) {
                val i = t.indexOf(m)
                if (i > 0) t = t.substring(0, i)
            }
            return t.trim().trimEnd('\'', '`', '"', ',', '，', ' ').take(40)
        }

        fun normDecision(j: JSONObject): JSONObject {
            val cat = j.optString("cat").let { if (it in CATS) it else "other" }
            var action = j.optString("action").let { if (it in ACTIONS) it else "none" }
            var rule = j.optString("rule").let { if (it in RULES) it else "none" }
            if (cat == "adult") { action = "lock"; rule = "adult" }
            return JSONObject()
                .put("doing", clean(j.optString("doing")))
                .put("cat", cat)
                .put("on_goal", j.optBoolean("on_goal", true))
                .put("risk", j.optInt("risk", 0).coerceIn(0, 100))
                .put("rule", rule)
                .put("action", action)
                .put("say", clean(j.optString("say")))
        }

        val DECIDE_SCHEMA = JSONObject()
            .put("type", "object")
            .put("properties", JSONObject()
                .put("doing", JSONObject().put("type", "string"))
                .put("cat", JSONObject().put("type", "string").put("enum", JSONArray(CATS)))
                .put("on_goal", JSONObject().put("type", "boolean"))
                .put("risk", JSONObject().put("type", "integer"))
                .put("rule", JSONObject().put("type", "string").put("enum", JSONArray(RULES)))
                .put("action", JSONObject().put("type", "string").put("enum", JSONArray(ACTIONS)))
                .put("say", JSONObject().put("type", "string")))
            .put("required", JSONArray(listOf("doing", "cat", "on_goal", "risk", "rule", "action", "say")))
            .toString()

        val REASON_SCHEMA = JSONObject()
            .put("type", "object")
            .put("properties", JSONObject()
                .put("ok", JSONObject().put("type", "boolean"))
                .put("minutes", JSONObject().put("type", "integer"))
                .put("say", JSONObject().put("type", "string")))
            .put("required", JSONArray(listOf("ok", "minutes", "say")))
            .toString()

        val ADULT_SCHEMA = JSONObject()
            .put("type", "object")
            .put("properties", JSONObject()
                .put("adult", JSONObject().put("type", "boolean"))
                .put("why", JSONObject().put("type", "string")))
            .put("required", JSONArray(listOf("adult", "why")))
            .toString()

        const val DECIDE_SYS = """你是「本我」App 的本地大脑，运行在用户自己的手机上，不联网。用户装「本我」，是想摆脱碎片化、守住注意力、完成自己的目标。你的任务：判断用户此刻在做什么，以及要不要打扰他。

每次我会告诉你：时间、当前模式、正在用的 App 和类别、屏幕上的部分文字、画面色情检测分数（可能还有一张截图）、最近 30 分钟的使用情况、已经触发的脑科学规则、用户的目标和今天的进度。

你要输出 JSON，字段：
- doing：用户在做什么，具体一点，不超过 20 个字。例如「在抖音刷搞笑短视频」「在百词斩背四级单词」「在微信和同学聊作业」。
- cat：类别。study 学习，reading 阅读，chat 聊天，tool 工具和生活（地图、付款、外卖、设置），news 新闻，shortvideo 短视频，feed 刷信息流，video 长视频，game 游戏，shopping 购物，adult 色情，other 其他。
- on_goal：在帮用户完成目标，或者是正常生活需要（学习、工作、联系人、导航、付款、查资料），就是 true；娱乐消遣是 false。
- risk：0 到 100，继续下去浪费时间、伤害注意力的风险。
- rule：这次判断依据哪条脑科学规则，从下面选最符合的一条；不需要打扰就写 none。「已经触发的脑科学规则」里有的，优先从里面选。
  adult 成人内容；scroll 短视频、信息流刷太久；video 视频一集接一集；game 游戏玩太久；shop 冲动购物；news 坏消息一直刷；compare 刷别人的生活容易比较；night 过了睡觉时间还在刷；windDown 快到睡觉时间还在刷；morning 刚起床就刷；prime 精力最好的时段在玩；taskFirst 有任务过了时间还在玩；pickup 频繁拿起手机；switch 来回切换 App；boredom 一无聊就刷；relapse 刚放行又回来刷；studyBreak 学太久该歇一下；move 坐太久该动一动；mood 心情不好时在刷。
- action：none 不打扰；nudge 轻轻提醒一句；wait 弹出拦截页、等 10 秒冷静；reason 弹出拦截页、要写下理由；lock 锁住、先离开这个 App。
- say：对用户说的一句话。温和、具体、不说教，不超过 30 个字，最好提到他的目标或下一个任务。

怎么决定 action：
1. 学习、阅读、工作、正常聊天、导航、付款、查资料：none。看网课、教程、讲座这类学习视频也算学习（cat 是 study），不管是不是目标里的科目。
2. 色情或明显裸露的内容：cat 是 adult，action 是 lock。只有文字或画面明确是色情时才这样判断；泳装、健身、医学、新闻报道都不算。画面检测分数只供参考，图表、文字截图常常会被误报。
3. 短视频、刷信息流、游戏、娱乐视频：
   - 刚开始玩、今天的任务都做完了、或者正在休息：none 或 nudge。
   - 已经连续玩了 15 分钟以上，或者有任务过了时间还没做：wait 或 reason。
   - 连续 30 分钟以上，或者正处在专注、睡觉时间：lock。
4. 用户刚写了理由被放行，只要还在做理由里说的事，就是 none。
5. 拿不准的时候，选更轻的那一个，不要冤枉用户。
6. 要打扰用户（nudge 以上），就一定要选一条 rule；选不出规则，最多 nudge。

例子：
- 抖音，最近 30 分钟刷了 22 分钟，21:00 的背单词已经过了时间 → {"doing":"在抖音刷搞笑视频","cat":"shortvideo","on_goal":false,"risk":70,"rule":"taskFirst","action":"wait","say":"刷了20多分钟了，先把21点的背单词做了吧"}
- 百词斩，屏幕上是单词和例句 → {"doing":"在百词斩背四级单词","cat":"study","on_goal":true,"risk":5,"rule":"none","action":"none","say":"背得不错，继续保持"}
- 哔哩哔哩，屏幕上是「线性代数 第3讲」 → {"doing":"在B站看线性代数网课","cat":"study","on_goal":true,"risk":10,"rule":"none","action":"none","say":"认真听课，记得做笔记"}
- 00:40，微博，用户 23:30 睡觉 → {"doing":"深夜在微博刷热搜","cat":"feed","on_goal":false,"risk":80,"rule":"night","action":"reason","say":"已经过了睡觉时间，放下手机吧，明天还要早起"}
- 浏览器里是色情网站 → {"doing":"在看色情网站","cat":"adult","on_goal":false,"risk":95,"rule":"adult","action":"lock","say":"先离开这里，起来走一走、洗把脸"}

只输出一个 JSON 对象，字段顺序：doing、cat、on_goal、risk、rule、action、say。"""

        const val REASON_SYS = """你是「本我」App 的本地大脑。用户想打开一个被守护的 App，被拦了下来，写下了现在要用的理由。你来决定放不放行、放行几分钟。
- 真实、具体、马上要做的事（回老师或同学的消息、查上课要用的资料、付款、导航、交作业、工作）：ok 是 true，minutes 给 5 到 15。
- 理由模糊（「看一下」「有点事」），或者只是想放松一下：ok 是 true，minutes 给 2 到 5，提醒他到点就停。
- 明显是逃避任务、无聊想刷，而且今天还有任务没做：ok 是 false，minutes 是 0，给他一个更好的去处（先做下一个任务的 5 分钟、留白 1 分钟、读 10 分钟）。
- 理由和这个 App 对不上（比如说要查资料，却要打开游戏）：ok 是 false，minutes 是 0。
say：对用户说的一句话，温和、具体，不超过 30 个字。

只输出一个 JSON 对象，按这个顺序写：{"ok":true,"minutes":5,"say":"……"}"""

        const val ADULT_SYS = """你帮用户守住注意力，判断手机截图里有没有色情或明显裸露的内容。正常的人物照片、泳装、健身、医学图片、图表和文字都不算。只输出 JSON：{"adult":true或false,"why":"不超过15个字的原因"}。"""
    }
}
