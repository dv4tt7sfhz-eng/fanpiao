package com.benwo.benwo

import android.content.Context
import org.json.JSONObject

/**
 * 脑科学锁机规则：1000 条知识全部挂在这些规则上（assets/rulebook.json，由 tool/make_rulebook.py 生成）。
 * 每次规则拦你、锁住或提醒你，都会说出是哪条规则，并从这条规则的知识里轮流拿一条给你看：
 * 证据「强」的先出现，然后是「中」，最后是「弱」（「弱」的标成「你可能不知道」）。
 * 规则开不开、数字多少，由 App 里的设置决定（config.rules）。
 */
object RuleBook {
    class Param(val k: String, val def: Int)
    class Rule(
        val id: String, val name: String, val group: String, val act: String,
        val whenT: String, val doesT: String, val params: List<Param>, val tips: IntArray,
    )

    @Volatile private var rules: Map<String, Rule>? = null

    /** 测试时可以直接给内容 */
    fun parse(raw: String): Map<String, Rule> {
        val out = LinkedHashMap<String, Rule>()
        val a = JSONObject(raw).optJSONArray("rules") ?: return out
        for (i in 0 until a.length()) {
            val o = a.optJSONObject(i) ?: continue
            val ps = o.optJSONArray("params")
            val params = (0 until (ps?.length() ?: 0)).mapNotNull { ps?.optJSONObject(it) }.map { Param(it.optString("k"), it.optInt("def")) }
            val ts = o.optJSONArray("tips")
            val tips = IntArray(ts?.length() ?: 0) { ts!!.optInt(it) }
            out[o.optString("id")] = Rule(o.optString("id"), o.optString("name"), o.optString("group"), o.optString("act"),
                o.optString("when"), o.optString("does"), params, tips)
        }
        return out
    }

    fun use(raw: String) { rules = parse(raw) }

    fun all(ctx: Context): Map<String, Rule> {
        rules?.let { return it }
        synchronized(this) {
            rules?.let { return it }
            val m = try {
                parse(ctx.assets.open("flutter_assets/assets/rulebook.json").bufferedReader(Charsets.UTF_8).use { it.readText() })
            } catch (_: Exception) {
                emptyMap()
            }
            rules = m
            return m
        }
    }

    fun rule(ctx: Context, id: String): Rule? = all(ctx)[id]

    /** 你对这条规则的设置：{"on":true,"wait":15,...} */
    fun cfg(conf: JSONObject, id: String): JSONObject = conf.optJSONObject("rules")?.optJSONObject(id) ?: JSONObject()

    fun on(conf: JSONObject, id: String): Boolean = cfg(conf, id).optBoolean("on", true)

    fun param(ctx: Context, conf: JSONObject, id: String, k: String, def: Int): Int {
        val c = cfg(conf, id)
        if (c.has(k)) return c.optInt(k, def)
        return rule(ctx, id)?.params?.firstOrNull { it.k == k }?.def ?: def
    }

    /** 把「{wait} 分钟」换成你设的数字 */
    fun fill(ctx: Context, conf: JSONObject, id: String, t: String): String {
        var s = t
        rule(ctx, id)?.params?.forEach { s = s.replace("{${it.k}}", param(ctx, conf, id, it.k, it.def).toString()) }
        return s
    }

    /** 「这条规则：什么时候 → 会怎样」 */
    fun describe(ctx: Context, conf: JSONObject, id: String): String {
        val r = rule(ctx, id) ?: return ""
        return "${fill(ctx, conf, id, r.whenT)}：${fill(ctx, conf, id, r.doesT)}"
    }

    /** 拦截页、锁机页用哪条规则的知识（没有明确规则时按拦截的种类找） */
    fun forKind(kind: String, lockKind: String = "", lockTitle: String = ""): String = when (kind) {
        "adult" -> "adult"
        "limit" -> "limit"
        "rest" -> "rest"
        "protect" -> "protect"
        "lock" -> when {
            lockKind == "meet" -> "meet"
            lockTitle.contains("睡") -> "night"
            else -> "session"
        }
        else -> "open"
    }

    private fun sp(ctx: Context) = ctx.getSharedPreferences("benwo_rules", Context.MODE_PRIVATE)

    /** 规则每触发一次，往后翻一条，这样 1000 条都会轮到 */
    fun advance(ctx: Context, id: String) {
        val s = sp(ctx)
        s.edit().putInt("n_$id", s.getInt("n_$id", -1) + 1).apply()
    }

    /** 这条规则现在该给你看哪一条（返回在 1000 条里的位置） */
    fun tipIndex(ctx: Context, id: String, shift: Int): Int? {
        val r = rule(ctx, id) ?: return null
        if (r.tips.isEmpty()) return null
        val n = sp(ctx).getInt("n_$id", 0).coerceAtLeast(0)
        return r.tips[Math.floorMod(n + shift, r.tips.size)]
    }

    /** 提醒里用的一行：「依据：标题」 */
    fun tipLine(ctx: Context, id: String): String {
        val i = tipIndex(ctx, id, 0) ?: return ""
        val t = Tips.load(ctx).getOrNull(i) ?: return ""
        return "依据（脑科学 #${i + 1}）：${t.title}"
    }
}
