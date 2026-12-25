package com.benwo.benwo

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * 每小时分析：把最近一小时的汇总（各类别的分钟数、三条路的次数和阶段、目标和今天任务的进度；没有 App 名字、没有屏幕内容、没有色情内容的记录）发给国内大模型，
 * 得到一句总结和一句建议。它只提建议，不会自己改门的松紧。
 * 没填 API Key 或网络不通时，交给手机上的本地大脑（它还能看到自己判断过的「在做什么」）；都不行就按规则判断。
 */
object Analyzer {
    private const val SYSTEM = "你是一个温和、懂脑科学的数字健康教练，帮用户把「不舒服就刷手机」换成小小的新习惯。你只输出 JSON。"
    val names = mapOf(
        "study" to "学习", "reading" to "阅读", "chat" to "聊天", "tool" to "工具", "news" to "新闻",
        "shortvideo" to "短视频", "feed" to "刷信息流", "video" to "长视频", "game" to "游戏",
        "shopping" to "购物", "adult" to "成人内容", "other" to "其他",
    )
    private val good = setOf("study", "reading")
    private val junk = setOf("shortvideo", "feed", "video", "game", "shopping")

    fun runAsync(ctx: Context, done: ((String) -> Unit)? = null) {
        Thread {
            val r = try { run(ctx) } catch (e: Exception) { JSONObject().put("error", e.message ?: "分析失败") }
            done?.invoke(r.toString())
        }.start()
    }

    fun run(ctx: Context): JSONObject {
        val st = GuardStore(ctx)
        st.markAnalysis()
        val s = st.lastHour()
        val cats = s.optJSONObject("cats") ?: JSONObject()
        var g = 0
        var j = 0
        val parts = ArrayList<String>()
        cats.keys().forEach { k ->
            // 成人内容只记在手机上：分钟数不发给云端，也不并进别的数里
            if (k == "adult") return@forEach
            val m = cats.optInt(k)
            if (k in good) g += m
            if (k in junk) j += m
            if (m > 0) parts.add("${names[k] ?: k}$m 分钟")
        }
        val roads = RoadStore.read(ctx) { rs ->
            rs.roads.values.joinToString("；") { r ->
                val w = Roads.week(r, System.currentTimeMillis())
                "${Roads.NAMES[r.id]}（新习惯：${r.h().name}，${Roads.STAGES[r.stage]}阶段）自己走 ${w.optInt(Roads.SELF)} 次、拦下后走新路 ${w.optInt(Roads.NEW)} 次、直接离开 ${w.optInt(Roads.LEFT)} 次、进去刷了 ${w.optInt(Roads.OLD)} 次"
            } to "原因猜了 ${rs.guesses} 次，用户改了 ${rs.wrongs} 次"
        }
        val goal = st.goal()
        val user = """这是用户过去一小时的手机使用汇总：
- 各类别：${if (parts.isEmpty()) "几乎没用手机" else parts.joinToString("、")}
- 这一小时伸手去刷 ${s.optInt("opens")} 次
- 这一周的三条路：${roads.first}
- ${roads.second}
- 用户的目标：${goal.optString("title", "未设置")}；本周目标：${goal.optString("week", "无")}；今天任务完成 ${goal.optInt("todayDone")}/${goal.optInt("todayTotal")}${if (goal.optBoolean("behind")) "，有任务过了时间还没做" else ""}
「本我」帮用户把「不舒服就刷手机」换成三个小的新习惯：累了休息、无聊了读一页、躲事了先写 2 分钟。请判断这一小时的状态，给一句建议。只说可以做什么，不说「别」「不要」，不批评人。
只输出 JSON：{"summary":"一句话总结这一小时（不超过40字）","risk":0到100的整数,"advice":"一句温和、具体的建议（不超过40字）"}"""
        val llm = st.llm()
        val doings = s.optJSONArray("doings") ?: JSONArray()
        val local = if (doings.length() == 0) user else user.replace("请判断这一小时的状态",
            "- 本地大脑这一小时看到你在做：${(0 until minOf(doings.length(), 12)).joinToString("；") { doings.optString(it) }}\n请判断这一小时的状态")
        fun offline(note: String): JSONObject = if (Brain.ready(ctx)) {
            try { tidy(Brain.chatJson(ctx, SYSTEM, local, 300, 180)).put("note", "这次由手机上的本地大脑分析") }
            catch (e: Exception) { rule(g, j, s.optInt("opens"), s.optInt("adult")).put("note", note) }
        } else rule(g, j, s.optInt("opens"), s.optInt("adult")).put("note", note)
        val res = if (llm.optString("apiKey").isNotBlank() && llm.optString("provider") != "local") {
            try { callLlm(llm, user) } catch (e: Exception) { offline("AI 没连上，这次按规则判断") }
        } else offline("还没设置 AI，这次按规则判断")
        res.put("good", g).put("junk", j)
        st.addAnalysis(res)
        return res
    }

    private fun callLlm(llm: JSONObject, user: String): JSONObject {
        val base = llm.optString("baseUrl").trim().trimEnd('/')
        val c = URL("$base/chat/completions").openConnection() as HttpURLConnection
        c.requestMethod = "POST"
        c.connectTimeout = 15_000
        c.readTimeout = 90_000
        c.doOutput = true
        c.setRequestProperty("Content-Type", "application/json")
        c.setRequestProperty("Authorization", "Bearer ${llm.optString("apiKey").trim()}")
        val body = JSONObject()
            .put("model", llm.optString("model").trim())
            .put("messages", JSONArray()
                .put(JSONObject().put("role", "system").put("content", SYSTEM))
                .put(JSONObject().put("role", "user").put("content", user)))
            .put("temperature", 0.5)
            .put("response_format", JSONObject().put("type", "json_object"))
            .put("stream", false)
        c.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
        val code = c.responseCode
        val txt = (if (code in 200..299) c.inputStream else c.errorStream)?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
        c.disconnect()
        if (code !in 200..299) throw RuntimeException("AI 接口返回 $code")
        val content = JSONObject(txt).getJSONArray("choices").getJSONObject(0).getJSONObject("message").optString("content", "")
        val a = content.indexOf('{')
        val b = content.lastIndexOf('}')
        if (a < 0 || b <= a) throw RuntimeException("AI 返回格式不对")
        return tidy(JSONObject(content.substring(a, b + 1)))
    }

    private fun tidy(j: JSONObject): JSONObject {
        return JSONObject()
            .put("summary", j.optString("summary").take(80))
            .put("risk", j.optInt("risk", 50).coerceIn(0, 100))
            .put("advice", j.optString("advice").take(80))
    }

    private fun rule(good: Int, junk: Int, opens: Int, adult: Int): JSONObject {
        val advice = when {
            junk >= 30 || opens >= 6 -> "起来走一走，喝口水，再决定接下来做什么。"
            junk >= 15 || opens >= 3 -> "想伸手的时候，先呼一口气。"
            else -> "挺平稳，照这样就好。"
        }
        return JSONObject()
            .put("summary", "这一小时：学习和阅读 $good 分钟，刷了 $junk 分钟，伸手 $opens 次。")
            .put("risk", (junk * 2 + opens * 8 + adult * 30).coerceIn(0, 100))
            .put("advice", advice)
    }
}
