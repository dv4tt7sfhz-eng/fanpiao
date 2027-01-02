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
    fun label(p: String): String = config().optJSONObject("labels")?.optString(p, "")?.takeIf { it.isNotEmpty() } ?: Sites.of(p)?.label ?: p
    fun adultBlock() = config().optBoolean("adultBlock", true)
    fun sampleOn() = config().optBoolean("sample", true)
    fun nsfwImage() = config().optBoolean("nsfwImage", true)
    fun sensitivity(): String = config().optString("sensitivity", "mid")
    /** 计划里的一件事。at 是 "19:30"，没定时间就是空的 */
    class Task(val id: String, val title: String, val at: String, val min: Int, val cue: String, val done: Boolean, /** 他自己定的时间，不是排出来的 */ val own: Boolean = false)

    /**
     * 某一天的任务，按时间排（没定时间的在后面，跳过的不带）。null = 这份设置里没有任务清单。
     * App 推来的 days 是今天起 3 天，按现在的日期取；5.0 存下的老设置只有推的那一天。
     */
    fun tasks(date: String = today()): List<Task>? {
        val g = config().optJSONObject("goal") ?: return null
        val days = g.optJSONArray("days")
        val old = days == null
        val list: JSONArray = if (days != null) {
            (0 until days.length()).mapNotNull { days.optJSONObject(it) }.firstOrNull { it.optString("date") == date }?.optJSONArray("tasks") ?: JSONArray()
        } else {
            val t = g.optJSONArray("tasks") ?: return null
            if (g.optString("date") == date) t else JSONArray()
        }
        return (0 until list.length()).mapNotNull { list.optJSONObject(it) }.mapNotNull { k ->
            val title = k.optString(if (old) "title" else "t").trim()
            if (title.isEmpty() || k.optBoolean("skip")) return@mapNotNull null
            val m = RuleEngine.parseHm(k.optString(if (old) "time" else "at"))
            val at = if (m == null) "" else "%02d:%02d".format(Locale.US, m / 60, m % 60)
            Task(k.optString("id").ifEmpty { title }, title, at, k.optInt("min"), k.optString("cue").trim(), k.optBoolean("done"), k.optBoolean("own"))
        }.sortedBy { it.at.ifEmpty { "99:99" } }
    }

    /**
     * 目标和今天的进度。App 推过来的是那一刻的样子，这里按现在的时间重新算：
     * 有没有任务过了时间还没做、下一个任务是什么。
     */
    fun goal(now: Long = System.currentTimeMillis()): JSONObject {
        val g = config().optJSONObject("goal") ?: return JSONObject()
        val l = tasks(SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(now))) ?: return g
        val hm = SimpleDateFormat("HH:mm", Locale.US).format(Date(now))
        val next = l.firstOrNull { !it.done }
        return g.put("todayTotal", l.size).put("todayDone", l.count { it.done })
            .put("behind", l.any { !it.done && it.at.isNotEmpty() && it.at < hm })
            .put("nextTask", if (next == null) "" else "${next.at} ${next.title}".trim())
    }

    /** 下一件没做的事，写成「19:30 背 10 个单词」；没有就是空的 */
    fun next(): String = goal().optString("nextTask")

    fun llm(): JSONObject = config().optJSONObject("llm") ?: JSONObject()
    fun brain(): JSONObject = config().optJSONObject("brain") ?: JSONObject()
    fun remind(): JSONObject = config().optJSONObject("remind") ?: JSONObject()
    fun profile(): JSONObject = config().optJSONObject("profile") ?: JSONObject()

    /**
     * 这个 App 算不算「刷的 App」：短视频、信息流、长视频、游戏，加上你自己加的，减去你说不算的。
     * 购物和新闻平时不算，过了睡觉时间才算（深夜最容易停不下来）。守护服务和攒通知都用这一个。
     * conf：守护服务手里有缓存的设置，直接传进来。
     */
    fun scrolls(p: String, conf: JSONObject = config()): Boolean {
        conf.optJSONArray("skipApps")?.let { a -> for (i in 0 until a.length()) if (a.optString(i) == p) return false }
        if (isGuarded(p)) return true
        val c = Classifier.categoryOf(p)
        if (c in setOf("shortvideo", "feed", "video", "game")) return true
        return c in setOf("shopping", "news") && Roads.asleep(RoadStore.sig(this, System.currentTimeMillis()))
    }

    // ---------- 屏蔽页面 ----------
    fun pageRules(p: String): List<String> {
        val a = config().optJSONArray("pages") ?: return emptyList()
        return (0 until a.length()).mapNotNull { a.optJSONObject(it) }.filter { it.optString("pkg") == p }
            .map { it.optString("word").trim() }.filter { it.isNotEmpty() }
    }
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

    // ---------- 成人内容：识别到以后，这个 App 一段时间打不开 ----------
    fun block(p: String, minutes: Int) = sp.edit().putLong("block_$p", System.currentTimeMillis() + minutes * 60_000L).apply()
    fun blockedUntil(p: String): Long = sp.getLong("block_$p", 0L)

    // ---------- 临时放行 ----------
    fun allow(p: String, minutes: Int, reason: String = "") =
        sp.edit().putLong("allow_$p", System.currentTimeMillis() + minutes * 60_000L).putString("why_$p", reason).apply()
    /** 最长只放行过半小时：比一小时还久，是把系统的钟往回拨了，不算数 */
    fun isAllowed(p: String) = sp.getLong("allow_$p", 0L) - System.currentTimeMillis() in 1L..3_600_000L
    fun stopAllow() { val e = sp.edit(); sp.all.keys.filter { it.startsWith("allow_") }.forEach { e.remove(it) }; e.apply() }
    fun allowReason(p: String): String = if (isAllowed(p)) sp.getString("why_$p", "") ?: "" else ""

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
                "road" -> opens++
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
        sp.edit().putString("analyses", tail(a, 72).toString()).apply()
    }

    fun addBrainLog(e: JSONObject) = synchronized(lock) {
        val now = System.currentTimeMillis()
        val old = arr("brainLog")
        val a = JSONArray()
        for (i in 0 until old.length()) {
            val o = old.optJSONObject(i) ?: continue
            if (now - o.optLong("t") < 48 * HOUR) a.put(o)
        }
        a.put(e.put("t", now))
        sp.edit().putString("brainLog", tail(a, 200).toString()).apply()
    }

    fun wipe() = synchronized(lock) {
        val e = sp.edit()
        listOf("analyses", "brainLog", "events", "pickups", "recent", "usage", "apps").forEach { e.remove(it) }
        sp.all.keys.filter { it.startsWith("why_") }.forEach { e.remove(it) }
        e.apply()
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

    // ---------- 计划到点提醒：哪天的哪件响过了 ----------
    fun belled(): JSONObject = obj("bells")
    fun markBell(key: String, now: Long) = synchronized(lock) {
        sp.edit().putString("bells", PlanBell.prune(obj("bells"), now).put(key, now).toString()).apply()
    }

    /** 这次专注提前结束了没有 */
    fun ended(id: String) = obj("endedLocks").has(id)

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
