package com.benwo.benwo

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 守护功能的本地存储：Flutter 传来的设置、临时放行、打开次数、用量、拦截记录、每小时分析结果。
 * 全部存在手机里（SharedPreferences）。
 */
class GuardStore(ctx: Context) {
    private val sp = ctx.applicationContext.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE)

    companion object {
        private val lock = Any()
        private const val HOUR = 3_600_000L
    }

    // ---------- Flutter 传来的设置 ----------
    fun config(): JSONObject = obj("config")
    fun setConfig(s: String) = sp.edit().putString("config", s).apply()
    fun guarded(): Set<String> {
        val a = config().optJSONArray("packages") ?: return emptySet()
        return (0 until a.length()).map { a.optString(it) }.toSet()
    }
    fun isGuarded(p: String) = guarded().contains(p)
    fun label(p: String): String = config().optJSONObject("labels")?.optString(p, "")?.takeIf { it.isNotEmpty() } ?: p
    fun mode(): String = config().optString("mode", "auto")
    fun adultBlock() = config().optBoolean("adultBlock", true)
    fun sampleOn() = config().optBoolean("sample", true)
    fun goal(): JSONObject = config().optJSONObject("goal") ?: JSONObject()
    fun llm(): JSONObject = config().optJSONObject("llm") ?: JSONObject()
    fun aiTighten(): String = sp.getString("aiTighten", "normal") ?: "normal"

    // ---------- 临时放行 ----------
    fun allow(p: String, minutes: Int) =
        sp.edit().putLong("allow_$p", System.currentTimeMillis() + minutes * 60_000L).apply()
    fun isAllowed(p: String) = sp.getLong("allow_$p", 0L) > System.currentTimeMillis()

    // ---------- 打开次数和拦截级别 ----------
    /** 记一次打开，返回这个 App 一小时内被打开的次数 */
    fun logAttempt(p: String): Int = synchronized(lock) {
        val now = System.currentTimeMillis()
        val a = arr("attempts")
        val out = JSONArray()
        for (i in 0 until a.length()) {
            val o = a.optJSONObject(i) ?: continue
            if (now - o.optLong("t") < HOUR) out.put(o)
        }
        out.put(JSONObject().put("p", p).put("t", now))
        sp.edit().putString("attempts", out.toString()).apply()
        var n = 0
        for (i in 0 until out.length()) if (out.optJSONObject(i)?.optString("p") == p) n++
        n
    }

    /** 拦截级别 1~4：基础松紧 + 一小时内反复打开 + 今天任务落后 */
    fun level(attempts: Int): Int {
        var l = when (mode()) {
            "loose" -> 1
            "normal" -> 2
            "strict" -> 3
            else -> when (aiTighten()) { "loose" -> 1; "strict" -> 3; else -> 2 }
        }
        if (attempts >= 3) l++
        if (attempts >= 6) l++
        if (goal().optBoolean("behind", false)) l++
        return l.coerceIn(1, 4)
    }

    // ---------- 用量 ----------
    fun addUsage(p: String, cat: String, secs: Int) = synchronized(lock) {
        val now = System.currentTimeMillis()
        val hour = SimpleDateFormat("yyyyMMddHH", Locale.US).format(Date(now))
        val u = obj("usage")
        val h = u.optJSONObject(hour) ?: JSONObject()
        h.put(cat, h.optInt(cat, 0) + secs)
        u.put(hour, h)
        val a = obj("apps")
        val ah = a.optJSONObject(hour) ?: JSONObject()
        ah.put(p, ah.optInt(p, 0) + secs)
        a.put(hour, ah)
        prune(u)
        prune(a)
        val r = arr("recent")
        val keep = JSONArray()
        for (i in 0 until r.length()) {
            val o = r.optJSONObject(i) ?: continue
            if (now - o.optLong("t") < 2 * HOUR) keep.put(o)
        }
        keep.put(JSONObject().put("t", now).put("p", p).put("c", cat).put("s", secs))
        sp.edit().putString("usage", u.toString()).putString("apps", a.toString()).putString("recent", keep.toString()).apply()
    }

    private fun prune(o: JSONObject) {
        val cutoff = SimpleDateFormat("yyyyMMddHH", Locale.US).format(Date(System.currentTimeMillis() - 8L * 24 * HOUR))
        val keys = o.keys().asSequence().toList()
        for (k in keys) if (k < cutoff) o.remove(k)
    }

    /** 最近一小时：各类别分钟、用得最多的 App、拦截次数和理由、成人内容次数 */
    fun lastHour(): JSONObject = synchronized(lock) {
        val now = System.currentTimeMillis()
        val cats = HashMap<String, Int>()
        val apps = HashMap<String, Int>()
        val r = arr("recent")
        for (i in 0 until r.length()) {
            val o = r.optJSONObject(i) ?: continue
            if (now - o.optLong("t") > HOUR) continue
            cats[o.optString("c")] = (cats[o.optString("c")] ?: 0) + o.optInt("s")
            apps[o.optString("p")] = (apps[o.optString("p")] ?: 0) + o.optInt("s")
        }
        var opens = 0
        var adult = 0
        val reasons = JSONArray()
        val ev = arr("events")
        for (i in 0 until ev.length()) {
            val o = ev.optJSONObject(i) ?: continue
            if (now - o.optLong("t") > HOUR) continue
            when (o.optString("kind")) {
                "open" -> opens++
                "adult" -> adult++
                "pass" -> if (o.optString("reason").isNotEmpty()) reasons.put(o.optString("reason"))
            }
        }
        val c = JSONObject()
        cats.forEach { (k, v) -> c.put(k, (v + 30) / 60) }
        val top = JSONArray()
        apps.entries.sortedByDescending { it.value }.take(3).forEach {
            top.put(JSONObject().put("label", label(it.key)).put("min", (it.value + 30) / 60).put("cat", Classifier.categoryOf(it.key)))
        }
        JSONObject().put("cats", c).put("top", top).put("opens", opens).put("adult", adult).put("reasons", reasons)
    }

    // ---------- 记录 ----------
    fun addEvent(e: JSONObject) = synchronized(lock) {
        val a = arr("events")
        a.put(e.put("t", System.currentTimeMillis()))
        sp.edit().putString("events", tail(a, 300).toString()).apply()
    }

    fun addAnalysis(e: JSONObject) = synchronized(lock) {
        val a = arr("analyses")
        a.put(e.put("t", System.currentTimeMillis()))
        sp.edit().putString("analyses", tail(a, 72).toString()).putString("aiTighten", e.optString("tighten", "normal")).apply()
    }

    fun lastAdvice(): String {
        val a = arr("analyses")
        return if (a.length() == 0) "" else a.optJSONObject(a.length() - 1)?.optString("advice", "") ?: ""
    }

    fun lastAnalysis() = sp.getLong("lastAnalysis", 0L)
    fun markAnalysis() = sp.edit().putLong("lastAnalysis", System.currentTimeMillis()).apply()

    /** 给 Flutter 的报告页 */
    fun dump(): String = synchronized(lock) {
        val ev = arr("events")
        for (i in 0 until ev.length()) {
            val o = ev.optJSONObject(i) ?: continue
            if (!o.has("label")) o.put("label", label(o.optString("p")))
        }
        JSONObject()
            .put("usage", obj("usage"))
            .put("apps", obj("apps"))
            .put("events", ev)
            .put("analyses", arr("analyses"))
            .put("aiTighten", aiTighten())
            .toString()
    }

    private fun arr(k: String): JSONArray = try { JSONArray(sp.getString(k, "[]") ?: "[]") } catch (e: Exception) { JSONArray() }
    private fun obj(k: String): JSONObject = try { JSONObject(sp.getString(k, "{}") ?: "{}") } catch (e: Exception) { JSONObject() }
    private fun tail(a: JSONArray, n: Int): JSONArray {
        val out = JSONArray()
        for (i in maxOf(0, a.length() - n) until a.length()) out.put(a.get(i))
        return out
    }
}
