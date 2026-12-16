package com.benwo.benwo

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * 守护功能的本地存储：Flutter 传来的设置、临时放行、打开次数、用量、拦截记录、每小时分析、
 * 本地大脑的判断记录、专注 / 见面 / 定时锁机。全部存在手机里（SharedPreferences）。
 */
class GuardStore(ctx: Context) {
    private val sp = ctx.applicationContext.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE)

    companion object {
        private val lock = Any()
        private const val HOUR = 3_600_000L
        fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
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
    fun nsfwImage() = config().optBoolean("nsfwImage", true)
    fun sensitivity(): String = config().optString("sensitivity", "mid")
    /**
     * 目标和今天的进度。App 推过来的是那一刻的样子，这里按现在的时间重新算：
     * 有没有任务过了时间还没做、下一个任务是什么；过了半夜，昨天的任务就不算了。
     */
    fun goal(): JSONObject {
        val g = config().optJSONObject("goal") ?: return JSONObject()
        val tasks = g.optJSONArray("tasks") ?: return g
        if (g.optString("date") != today()) {
            return g.put("todayTotal", 0).put("todayDone", 0).put("behind", false).put("nextTask", "")
        }
        val now = SimpleDateFormat("HH:mm", Locale.US).format(Date())
        var done = 0
        var behind = false
        var next = ""
        for (i in 0 until tasks.length()) {
            val t = tasks.optJSONObject(i) ?: continue
            if (t.optBoolean("done")) { done++; continue }
            if (t.optBoolean("skip")) continue
            val time = t.optString("time")
            if (time.length == 5 && time < now) behind = true
            if (next.isEmpty()) next = "$time ${t.optString("title")}"
        }
        return g.put("todayTotal", tasks.length()).put("todayDone", done).put("behind", behind).put("nextTask", next)
    }
    fun llm(): JSONObject = config().optJSONObject("llm") ?: JSONObject()
    fun brain(): JSONObject = config().optJSONObject("brain") ?: JSONObject()
    fun remind(): JSONObject = config().optJSONObject("remind") ?: JSONObject()
    fun profile(): JSONObject = config().optJSONObject("profile") ?: JSONObject()
    fun aiTighten(): String = sp.getString("aiTighten", "normal") ?: "normal"

    // ---------- 自控规则：每日额度、连续使用、屏蔽页面 ----------
    fun limitFor(cat: String): Int = config().optJSONObject("limits")?.optInt(cat, 0) ?: 0
    fun contPlay(): Int = config().optInt("contPlay", 0)
    fun contRest(): Int = config().optInt("contRest", 10).coerceAtLeast(1)
    fun pageRules(p: String): List<String> {
        val a = config().optJSONArray("pages") ?: return emptyList()
        return (0 until a.length()).mapNotNull { a.optJSONObject(it) }.filter { it.optString("pkg") == p }
            .map { it.optString("word").trim() }.filter { it.isNotEmpty() }
    }
    fun restUntil(): Long = sp.getLong("restUntil", 0L)
    fun setRest(until: Long, rule: String = "rest") = sp.edit().putLong("restUntil", until).putString("restRule", rule).apply()
    /** 这次休息是哪条规则定的（rest 连续刷 / night 深夜） */
    fun restRule(): String = sp.getString("restRule", "rest") ?: "rest"

    /** 今天这个类别一共用了几分钟（按 30 秒一次的记录算） */
    fun todayCatMinutes(cat: String): Int = synchronized(lock) {
        val day = SimpleDateFormat("yyyyMMdd", Locale.US).format(Date())
        val u = obj("usage")
        var secs = 0
        for (k in u.keys()) if (k.startsWith(day)) secs += u.optJSONObject(k)?.optInt(cat, 0) ?: 0
        secs / 60
    }

    /** 连续刷了几分钟（短视频、信息流、视频、游戏、购物算在一起；中间断开超过 2 分钟就重新算） */
    fun junkStreakMinutes(junk: Set<String>): Int = streakOf(junk)

    /** 这几类连续用了几分钟（换着 App 用也算连续；中间断开超过 2 分钟就重新算） */
    fun streakOf(cats: Set<String>): Int = synchronized(lock) {
        val r = arr("recent")
        var secs = 0
        var last = System.currentTimeMillis()
        for (i in r.length() - 1 downTo 0) {
            val o = r.optJSONObject(i) ?: continue
            if (o.optString("c") !in cats || last - o.optLong("t") > 120_000L) break
            secs += o.optInt("s")
            last = o.optLong("t")
        }
        secs / 60
    }

    /** 连续用手机几分钟（不管用什么；中间放下超过 2 分钟就重新算） */
    fun screenStreakMinutes(): Int = synchronized(lock) {
        val r = arr("recent")
        var secs = 0
        var last = System.currentTimeMillis()
        for (i in r.length() - 1 downTo 0) {
            val o = r.optJSONObject(i) ?: continue
            if (last - o.optLong("t") > 120_000L) break
            secs += o.optInt("s")
            last = o.optLong("t")
        }
        secs / 60
    }

    // ---------- 亮屏次数（拿起手机） ----------
    fun addPickup() = synchronized(lock) {
        val now = System.currentTimeMillis()
        val a = arr("pickups")
        val out = JSONArray()
        for (i in 0 until a.length()) {
            val t = a.optLong(i)
            if (now - t < 2 * HOUR) out.put(t)
        }
        out.put(now)
        sp.edit().putString("pickups", out.toString()).apply()
    }

    fun pickups(minutes: Int): Int = synchronized(lock) {
        val now = System.currentTimeMillis()
        val a = arr("pickups")
        var n = 0
        for (i in 0 until a.length()) if (now - a.optLong(i) < minutes * 60_000L) n++
        n
    }

    // ---------- 设置保护：不让冲动关掉守护 ----------
    fun protectGuard() = config().optBoolean("protectGuard", false)
    /** 等了 60 秒、输入了那句话以后，设置放行几分钟 */
    fun openGuard(minutes: Int) = sp.edit().putLong("guardOpen", System.currentTimeMillis() + minutes * 60_000L).apply()
    fun guardOpen(): Boolean = sp.getLong("guardOpen", 0L) > System.currentTimeMillis()

    // ---------- 「这次拦错了」：这条规则对这个 App 停一会儿 ----------
    fun exempt(rule: String, p: String, minutes: Int) =
        sp.edit().putLong("ex_${rule}_$p", System.currentTimeMillis() + minutes * 60_000L).apply()
    fun exempted(rule: String, p: String): Boolean = sp.getLong("ex_${rule}_$p", 0L) > System.currentTimeMillis()

    /** 今天点了几次「拦错了」 */
    fun wrongToday(): Int = synchronized(lock) {
        val day = today()
        val a = arr("events")
        var n = 0
        for (i in 0 until a.length()) {
            val o = a.optJSONObject(i) ?: continue
            if (o.optString("kind") == "wrong" && SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(o.optLong("t"))) == day) n++
        }
        n
    }

    // ---------- 成人内容：识别到以后，这个 App 一段时间打不开 ----------
    fun block(p: String, minutes: Int) = sp.edit().putLong("block_$p", System.currentTimeMillis() + minutes * 60_000L).apply()
    fun blockedUntil(p: String): Long = sp.getLong("block_$p", 0L)

    /** 当前允许的最严厉程度：loose 最多「等一等」，normal 最多「写理由」，strict 可以锁住 */
    fun strictness(): String = when (mode()) {
        "loose", "normal", "strict" -> mode()
        else -> aiTighten()
    }

    // ---------- 临时放行 ----------
    fun allow(p: String, minutes: Int, reason: String = "") =
        sp.edit().putLong("allow_$p", System.currentTimeMillis() + minutes * 60_000L).putString("why_$p", reason).apply()
    fun isAllowed(p: String) = sp.getLong("allow_$p", 0L) > System.currentTimeMillis()
    /** 放行时间到了以后过了几分钟（没放行过、还在放行中、或者到期超过 2 小时：-1） */
    fun returnedMinutes(p: String): Int {
        val until = sp.getLong("allow_$p", 0L)
        val now = System.currentTimeMillis()
        if (until == 0L || now < until || now - until > 2 * HOUR) return -1
        return ((now - until) / 60_000L).toInt()
    }
    fun allowReason(p: String): String = if (isAllowed(p)) sp.getString("why_$p", "") ?: "" else ""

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
        var l = when (strictness()) { "loose" -> 1; "strict" -> 3; else -> 2 }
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

    /** 本地大脑给出了更准的类别时，把刚记的 30 秒挪过去 */
    fun recat(p: String, from: String, to: String, secs: Int) = synchronized(lock) {
        if (from == to) return@synchronized
        val hour = SimpleDateFormat("yyyyMMddHH", Locale.US).format(Date())
        val u = obj("usage")
        val h = u.optJSONObject(hour) ?: JSONObject()
        h.put(from, maxOf(0, h.optInt(from, 0) - secs))
        h.put(to, h.optInt(to, 0) + secs)
        u.put(hour, h)
        val r = arr("recent")
        if (r.length() > 0) r.optJSONObject(r.length() - 1)?.let { if (it.optString("p") == p) it.put("c", to) }
        sp.edit().putString("usage", u.toString()).putString("recent", r.toString()).apply()
    }

    private fun prune(o: JSONObject) {
        val cutoff = SimpleDateFormat("yyyyMMddHH", Locale.US).format(Date(System.currentTimeMillis() - 8L * 24 * HOUR))
        val keys = o.keys().asSequence().toList()
        for (k in keys) if (k < cutoff) o.remove(k)
    }

    /** 最近 minutes 分钟：每个 App 用了几分钟（给本地大脑看） */
    fun recentApps(minutes: Int): List<Pair<String, Int>> = synchronized(lock) {
        val now = System.currentTimeMillis()
        val m = HashMap<String, Int>()
        val r = arr("recent")
        for (i in 0 until r.length()) {
            val o = r.optJSONObject(i) ?: continue
            if (now - o.optLong("t") > minutes * 60_000L) continue
            m[o.optString("p")] = (m[o.optString("p")] ?: 0) + o.optInt("s")
        }
        m.entries.sortedByDescending { it.value }.map { it.key to (it.value + 30) / 60 }
    }

    /** 这个 App 连续用了几分钟（从最近一条往回数，中间断开超过 2 分钟就停） */
    fun streakMinutes(p: String): Int = synchronized(lock) {
        val r = arr("recent")
        var secs = 0
        var last = System.currentTimeMillis()
        for (i in r.length() - 1 downTo 0) {
            val o = r.optJSONObject(i) ?: continue
            if (o.optString("p") != p || last - o.optLong("t") > 120_000L) break
            secs += o.optInt("s")
            last = o.optLong("t")
        }
        (secs + 30) / 60
    }

    /** 最近一小时：各类别分钟、用得最多的 App、拦截次数和理由、成人内容次数、大脑判断 */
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
        val rules = JSONObject()
        val ev = arr("events")
        for (i in 0 until ev.length()) {
            val o = ev.optJSONObject(i) ?: continue
            if (now - o.optLong("t") > HOUR) continue
            o.optString("rule").takeIf { it.isNotEmpty() && it != "open" }?.let { rules.put(it, rules.optInt(it) + 1) }
            when (o.optString("kind")) {
                "open", "brain" -> opens++
                "adult" -> adult++
                "pass" -> if (o.optString("reason").isNotEmpty()) reasons.put(o.optString("reason"))
            }
        }
        val doings = JSONArray()
        val bl = arr("brainLog")
        for (i in 0 until bl.length()) {
            val o = bl.optJSONObject(i) ?: continue
            if (now - o.optLong("t") <= HOUR && o.optString("doing").isNotEmpty()) doings.put(o.optString("doing"))
        }
        val c = JSONObject()
        cats.forEach { (k, v) -> c.put(k, (v + 30) / 60) }
        val top = JSONArray()
        apps.entries.sortedByDescending { it.value }.take(3).forEach {
            top.put(JSONObject().put("label", label(it.key)).put("min", (it.value + 30) / 60).put("cat", Classifier.categoryOf(it.key)))
        }
        JSONObject().put("cats", c).put("top", top).put("opens", opens).put("adult", adult).put("reasons", reasons).put("doings", doings).put("rules", rules)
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

    fun addBrainLog(e: JSONObject) = synchronized(lock) {
        val a = arr("brainLog")
        a.put(e.put("t", System.currentTimeMillis()))
        sp.edit().putString("brainLog", tail(a, 200).toString()).apply()
    }

    fun lastAdvice(): String {
        val a = arr("analyses")
        return if (a.length() == 0) "" else a.optJSONObject(a.length() - 1)?.optString("advice", "") ?: ""
    }

    fun lastAnalysis() = sp.getLong("lastAnalysis", 0L)
    fun markAnalysis() = sp.edit().putLong("lastAnalysis", System.currentTimeMillis()).apply()

    // ---------- 冷却：别一直打扰同一个 App ----------
    fun cooled(key: String, ms: Long): Boolean = System.currentTimeMillis() - sp.getLong("cool_$key", 0L) > ms
    fun mark(key: String) = sp.edit().putLong("cool_$key", System.currentTimeMillis()).apply()

    // ---------- 通知：每天只提醒一次 ----------
    fun notifiedToday(key: String) = sp.getString("nt_$key", "") == today()
    fun markNotified(key: String) = sp.edit().putString("nt_$key", today()).apply()

    // ---------- 专注 / 见面 / 定时锁机 ----------
    class Phase(val round: Int, val resting: Boolean, val segmentEnd: Long)

    /** 番茄钟循环：现在第几轮、是不是在休息、这一段到什么时候。不是番茄钟就返回 null */
    fun cyclePhase(s: JSONObject, now: Long): Phase? {
        val work = s.optInt("work")
        val rest = s.optInt("rest")
        val rounds = s.optInt("rounds")
        if (work <= 0 || rounds <= 1) return null
        val start = s.optLong("start")
        val w = work * 60_000L
        val period = (work + rest) * 60_000L
        val off = (now - start).coerceIn(0L, s.optLong("end") - start)
        val idx = (off / period).coerceIn(0L, rounds - 1L)
        val inP = off - idx * period
        val resting = inP >= w && idx < rounds - 1
        val segEnd = start + idx * period + if (resting) period else w
        return Phase(idx.toInt() + 1, resting, segEnd)
    }

    /** 现在是不是在锁机中：返回 {id, kind, title, until, allow, strict}，没有就返回 null */
    fun activeLock(): JSONObject? {
        val now = System.currentTimeMillis()
        val ended = obj("endedLocks")
        config().optJSONObject("session")?.let { s ->
            val id = s.optString("id")
            if (id.isNotEmpty() && now < s.optLong("end") && !ended.has(id)) {
                val ph = cyclePhase(s, now)
                // 番茄钟的休息时间不锁；锁机页的倒计时到这一轮专注结束
                if (ph == null || !ph.resting) {
                    return JSONObject().put("id", id).put("kind", s.optString("kind", "focus")).put("title", s.optString("title"))
                        .put("until", ph?.segmentEnd ?: s.optLong("end")).put("allow", s.optJSONArray("allow") ?: JSONArray())
                        .put("strict", s.optBoolean("strict"))
                        .put("round", ph?.round ?: 0).put("rounds", s.optInt("rounds"))
                }
            }
        }
        val sch = config().optJSONArray("schedules") ?: return null
        val skips = obj("skipSched")
        val cal = Calendar.getInstance()
        val dow = ((cal.get(Calendar.DAY_OF_WEEK) + 5) % 7) + 1 // 周一=1 … 周日=7
        val prev = if (dow == 1) 7 else dow - 1
        val minNow = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        for (i in 0 until sch.length()) {
            val s = sch.optJSONObject(i) ?: continue
            if (!s.optBoolean("on", true)) continue
            val st = hm(s.optString("start")) ?: continue
            val en = hm(s.optString("end")) ?: continue
            val days = s.optJSONArray("days")?.let { a -> (0 until a.length()).map { a.optInt(it) }.toSet() } ?: (1..7).toSet()
            var until = -1L
            if (st < en) {
                if (dow in days && minNow >= st && minNow < en) until = at(0, en)
            } else if (st > en) {
                if (dow in days && minNow >= st) until = at(1, en)
                else if (prev in days && minNow < en) until = at(0, en)
            }
            val id = s.optString("id")
            if (until > 0 && skips.optLong(id, 0L) < until) {
                return JSONObject().put("id", id).put("kind", "schedule").put("title", s.optString("name", "定时锁机"))
                    .put("until", until).put("allow", s.optJSONArray("allow") ?: JSONArray()).put("strict", s.optBoolean("strict"))
            }
        }
        return null
    }

    private fun hm(s: String): Int? {
        val p = s.split(":")
        if (p.size != 2) return null
        val h = p[0].toIntOrNull() ?: return null
        val m = p[1].toIntOrNull() ?: return null
        return h * 60 + m
    }

    private fun at(addDays: Int, minutes: Int): Long {
        val c = Calendar.getInstance()
        c.add(Calendar.DAY_OF_YEAR, addDays)
        c.set(Calendar.HOUR_OF_DAY, minutes / 60)
        c.set(Calendar.MINUTE, minutes % 60)
        c.set(Calendar.SECOND, 0)
        c.set(Calendar.MILLISECOND, 0)
        return c.timeInMillis
    }

    /** 提前结束锁机（定时锁机只跳过这一次） */
    fun endLock(l: JSONObject, reason: String) = synchronized(lock) {
        val id = l.optString("id")
        if (l.optString("kind") == "schedule") {
            val s = obj("skipSched")
            s.put(id, l.optLong("until"))
            sp.edit().putString("skipSched", s.toString()).apply()
        } else {
            val e = obj("endedLocks")
            e.put(id, System.currentTimeMillis())
            val keys = e.keys().asSequence().toList()
            if (keys.size > 50) keys.take(keys.size - 50).forEach { e.remove(it) }
            sp.edit().putString("endedLocks", e.toString()).apply()
        }
        addEvent(JSONObject().put("kind", "lockEnd").put("lock", l.optString("kind")).put("title", l.optString("title"))
            .put("id", id).put("reason", reason))
    }

    /** 给 Flutter 的报告页 */
    fun dump(): String = synchronized(lock) {
        val ev = arr("events")
        for (i in 0 until ev.length()) {
            val o = ev.optJSONObject(i) ?: continue
            if (!o.has("label") && o.has("p")) o.put("label", label(o.optString("p")))
        }
        val bl = arr("brainLog")
        for (i in 0 until bl.length()) {
            val o = bl.optJSONObject(i) ?: continue
            if (!o.has("label")) o.put("label", label(o.optString("p")))
        }
        JSONObject()
            .put("usage", obj("usage"))
            .put("apps", obj("apps"))
            .put("events", ev)
            .put("analyses", arr("analyses"))
            .put("brainLog", bl)
            .put("endedLocks", obj("endedLocks"))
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
