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
 * 1. decide：隔一阵看清你在做什么（只看，不决定拦不拦）；
 * 2. checkAdult：看一张截图里有没有色情内容；
 * 3. chatJson：离线时帮你排计划、做每小时分析。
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
        val c = fork(decideBase, DECIDE_SYS, 60, 0.1) { decideBase = it }
        return c.use {
            val j = ask(it, user, image, DECIDE_SCHEMA)
            normDecision(j).put("ms", lastMs)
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
        try { engine?.close() } catch (_: Throwable) {}
        decideBase = null
        engine = null
    }

    companion object {
        val CATS = listOf("study", "reading", "chat", "tool", "news", "shortvideo", "feed", "video", "game", "shopping", "adult", "other")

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

        /** 大脑只说「在做什么、算哪一类」；拦不拦由三条路决定。色情内容例外，一律先离开 */
        fun normDecision(j: JSONObject): JSONObject {
            val cat = j.optString("cat").let { if (it in CATS) it else "other" }
            return JSONObject().put("doing", clean(j.optString("doing"))).put("cat", cat).put("action", if (cat == "adult") "lock" else "none")
        }

        val DECIDE_SCHEMA = JSONObject()
            .put("type", "object")
            .put("properties", JSONObject()
                .put("doing", JSONObject().put("type", "string"))
                .put("cat", JSONObject().put("type", "string").put("enum", JSONArray(CATS))))
            .put("required", JSONArray(listOf("doing", "cat")))
            .toString()

        val ADULT_SCHEMA = JSONObject()
            .put("type", "object")
            .put("properties", JSONObject()
                .put("adult", JSONObject().put("type", "boolean"))
                .put("why", JSONObject().put("type", "string")))
            .put("required", JSONArray(listOf("adult", "why")))
            .toString()

        const val DECIDE_SYS = """你是「本我」App 的本地大脑，运行在用户自己的手机上，不联网。你只做一件事：看清用户此刻在手机上做什么。

我会告诉你：时间、正在用的 App 和它平常的类别、屏幕上的部分文字、画面色情检测分数（可能还有一张截图）、最近 30 分钟的使用情况。

你输出 JSON，两个字段：
- doing：用户在做什么，具体一点，不超过 15 个字。例如「在抖音刷搞笑短视频」「在微信和同学聊作业」。
- cat：类别。study 学习，reading 阅读，chat 聊天，tool 工具和生活（地图、付款、外卖、设置），news 新闻，shortvideo 短视频，feed 刷信息流，video 长视频，game 游戏，shopping 购物，adult 色情，other 其他。

怎么分：
1. 看屏幕上的内容，不只看 App。同一个 App 可以用来学习，也可以用来消遣。网课、教程、讲座、讲题的视频都是 study，不管在哪个 App 里。微信里在看视频号，就是 shortvideo。
2. 色情或明显裸露的内容是 adult。只有文字或画面明确是色情时才这样判断；泳装、健身、医学、新闻报道都不算。画面检测分数只供参考，图表、文字截图常常会被误报。
3. 拿不准的时候，用这个 App 平常的类别。

例子：
- 抖音，屏幕上是「笑死了 点赞 下一个」 → {"doing":"在抖音刷搞笑视频","cat":"shortvideo"}
- 哔哩哔哩，屏幕上是「线性代数 第3讲」 → {"doing":"在B站看线性代数网课","cat":"study"}
- 哔哩哔哩，屏幕上是「名场面合集 下一个视频」 → {"doing":"在B站看搞笑合集","cat":"video"}
- 微信，屏幕上是同学说的话 → {"doing":"在微信和同学聊天","cat":"chat"}
- 浏览器里是色情网站 → {"doing":"在看色情网站","cat":"adult"}

只输出一个 JSON 对象，字段顺序：doing、cat。"""

        const val ADULT_SYS = """你帮用户守住注意力，判断手机截图里有没有色情或明显裸露的内容。正常的人物照片、泳装、健身、医学图片、图表和文字都不算。只输出 JSON：{"adult":true或false,"why":"不超过15个字的原因"}。"""
    }
}
