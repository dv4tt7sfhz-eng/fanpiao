package com.benwo.benwo

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * 三条路的存储：判断都在 Roads 里，这里负责存在手机里、把状态交给界面、执行界面的操作。
 * 守护服务、换路页、App 界面在同一个进程里，共用内存里的这一份。
 */
object RoadStore {
    private const val SP = "benwo_roads"
    private var mem: Roads.State? = null

    private fun sp(ctx: Context) = ctx.applicationContext.getSharedPreferences(SP, Context.MODE_PRIVATE)

    /** 备份放在另一个文件里：正本整个坏了，它还在 */
    private fun spare(ctx: Context) = ctx.applicationContext.getSharedPreferences("benwo_roads_ok", Context.MODE_PRIVATE)

    private fun parse(s: String?): Roads.State? = try { if (s.isNullOrEmpty()) null else Roads.State.of(JSONObject(s)) } catch (_: Exception) { null }

    private fun load(ctx: Context): Roads.State {
        mem?.let { return it }
        val raw = sp(ctx).getString("state", null)
        val good = parse(raw)
        // 读得出来：顺手留一份。读不出来：拿上一份顶上，不从头开始
        if (good != null) spare(ctx).edit().putString("state", raw).apply()
        val s = good ?: parse(spare(ctx).getString("state", null)) ?: Roads.State()
        mem = s
        return s
    }

    /** 读（并按现在的时间推进一次阶段） */
    @Synchronized
    fun <T> read(ctx: Context, f: (Roads.State) -> T): T = f(load(ctx))

    /** 改完就存 */
    @Synchronized
    fun <T> edit(ctx: Context, f: (Roads.State) -> T): T {
        val s = load(ctx)
        val r = f(s)
        sp(ctx).edit().putString("state", s.json().toString()).apply()
        return r
    }

    /** 推进阶段；真的变了才存（点开 App 的每个窗口事件都会走到这里） */
    @Synchronized
    fun advance(ctx: Context, now: Long) {
        val s = load(ctx)
        fun mark() = "${s.started} ${s.buildAt} ${s.tightenAt} ${s.checked} " + s.roads.values.joinToString { "${it.stage} ${it.paused} ${it.firstAll}" }
        val before = mark()
        Roads.advance(s, now)
        if (mark() != before) sp(ctx).edit().putString("state", s.json().toString()).apply()
    }

    /** 测试用：忘掉内存里的，下次重新读 */
    @Synchronized
    fun forget() { mem = null }

    /** 学习 App、自己起名的新习惯这些小设置 */
    fun opt(ctx: Context, k: String): String = sp(ctx).getString("o_$k", "") ?: ""
    fun setOpt(ctx: Context, k: String, v: String) = sp(ctx).edit().putString("o_$k", v).apply()

    // ---------------- 现在的迹象 ----------------

    /** 睡觉、起床时间：没填就按 23:00 和 6:30 */
    fun sig(st: GuardStore, now: Long, switches5: Int = 0): Roads.Sig {
        val prof = st.profile()
        val c = Calendar.getInstance().apply { timeInMillis = now }
        val g = st.goal(now)
        return Roads.Sig(
            minute = c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE),
            sleep = RuleEngine.parseHm(prof.optString("sleep")) ?: (23 * 60),
            wake = RuleEngine.parseHm(prof.optString("wake")) ?: (6 * 60 + 30),
            screen = st.screenStreakMinutes(),
            study = st.streakOf(RuleEngine.SAFE),
            pending = g.optBoolean("behind"),
            switches5 = switches5,
            pickups30 = st.pickups(30),
        )
    }

    // ---------------- 写下的第一步 ----------------

    /** 留给首页问一句「接着做吗」：只要第一行，24 字内 */
    fun setFirstStep(ctx: Context, text: String, now: Long = System.currentTimeMillis()) {
        val line = text.trim().substringBefore('\n').trim()
        if (line.length < 2) return
        val cut = if (line.codePointCount(0, line.length) > 24) line.substring(0, line.offsetByCodePoints(0, 24)) else line
        setOpt(ctx, "firstStep", cut)
        setOpt(ctx, "firstStepAt", "$now")
    }

    /** 5.0 写下的没有时间：不知道是哪天的，不再拿出来 */
    fun firstStep(ctx: Context): JSONObject? {
        val t = opt(ctx, "firstStepAt").toLongOrNull() ?: 0L
        val s = opt(ctx, "firstStep")
        return if (t > 0 && s.isNotEmpty()) JSONObject().put("text", s).put("t", t) else null
    }

    private fun dropStep(ctx: Context) { setOpt(ctx, "firstStep", ""); setOpt(ctx, "firstStepAt", "") }

    // ---------------- 给界面 ----------------

    private fun hitJson(ctx: Context, st: GuardStore, h: Roads.Hit, names: HashMap<String, String>): JSONObject =
        h.json().put("label", if (h.p.isEmpty()) "" else names.getOrPut(h.p) { st.label(h.p).let { if (it == h.p) UsageReader.appLabel(ctx, h.p) else it } })

    /** 新习惯的名字：打开学习 App 这一种，显示你选的那个 App */
    fun habitName(ctx: Context, h: Roads.Habit): String =
        if (h.kind == "app") opt(ctx, "appLabel").let { if (it.isEmpty()) h.name else "打开$it" } else h.name

    fun view(ctx: Context, now: Long = System.currentTimeMillis()): JSONObject {
        val st = GuardStore(ctx)
        val sig = sig(st, now, GuardService.instance?.switches5() ?: 0)
        advance(ctx, now)
        val names = HashMap<String, String>()
        return read(ctx) { s ->
            val out = JSONObject()
            val guess = Roads.recognise(s, sig, now)
            out.put("day", ((now - s.started) / Roads.DAY).toInt() + 1)
            out.put("line", line(s, sig, guess, now))
            out.put("roads", JSONArray().also { a ->
                for (r in s.roads.values) {
                    val h = r.h()
                    val amt = h.ladder[Roads.amountIdx(s, r, now)]
                    val w = Roads.worth(r)
                    a.put(JSONObject()
                        .put("id", r.id).put("name", Roads.NAMES[r.id]).put("habit", r.habit).put("habitName", habitName(ctx, h))
                        .put("do", h.say(amt)).put("amount", amt).put("unit", h.unit)
                        .put("stage", r.stage).put("stageName", if (r.paused) "先停一停" else Roads.STAGES[r.stage])
                        .put("paused", r.paused).put("swap", r.swap).put("next", Roads.nextText(s, r, now))
                        .put("worthLine", Roads.worthLine(r))
                        .put("worth", JSONObject().put("n", w.n).put("bad", w.bad).put("fine", w.fine))
                        .put("week", Roads.week(r, now)).put("weekBefore", Roads.week(r, now, 1))
                        .put("last", JSONArray().also { l -> r.hits.filter { it.r != Roads.SEEN }.takeLast(10).forEach { l.put(it.r) } })
                        .put("hits", JSONArray().also { l -> r.hits.takeLast(60).reversed().forEach { l.put(hitJson(ctx, st, it, names)) } }))
                }
            })
            out.put("habits", JSONObject().also { o ->
                Roads.HABITS.forEach { (k, l) ->
                    o.put(k, JSONArray().also { a -> l.forEach { a.put(JSONObject().put("k", it.k).put("name", habitName(ctx, it)).put("tiny", it.say(it.ladder.first())).put("kind", it.kind)) } })
                }
            })
            out.put("studyApp", opt(ctx, "app")).put("book", opt(ctx, "book"))
            val calm = s.calms.firstOrNull { it.end > now }
            out.put("calm", calm?.let { JSONObject().put("start", it.start).put("end", it.end).put("on", now >= it.start) } ?: JSONObject.NULL)
            out.put("softToday", Roads.softToday(s, now)).put("softLeft", Roads.softLeft(s, now))
            out.put("notice", s.notice).put("trying", opt(ctx, "try") == "1")
            out.put("selfWeek", s.roads.values.sumOf { Roads.week(it, now).optInt(Roads.SELF) })
            out.put("firstStep", firstStep(ctx) ?: JSONObject.NULL)
            out.put("steps", Roads.steps(s, now)).put("stepsBefore", Roads.steps(s, now, 1))
            out.put("guesses", s.guesses).put("wrongs", s.wrongs)
            // 你的规律：最近 14 天，每两小时伸手几次、最多的原因
            val slots = Array(12) { IntArray(3) }
            s.roads.values.forEachIndexed { i, r ->
                r.hits.filter { it.r != Roads.SELF && now - it.t < 14 * Roads.DAY }.forEach {
                    val c = Calendar.getInstance().apply { timeInMillis = it.t }
                    slots[c.get(Calendar.HOUR_OF_DAY) / 2][i]++
                }
            }
            out.put("rhythm", JSONArray().also { a -> slots.forEach { x -> a.put(JSONArray().put(x[0]).put(x[1]).put(x[2])) } })
            out
        }
    }

    /** 「现在」页最上面那句话 */
    fun line(s: Roads.State, sig: Roads.Sig, g: Roads.Guess, now: Long): String {
        Roads.calmNow(s, now)?.let { return "现在是你定好的安心刷，好好看。" }
        if (s.started > 0 && now - s.started < Roads.OBSERVE_DAYS * Roads.DAY) return "头 3 天只看不拦，先认识你。"
        if (Roads.softToday(s, now)) return "今天放轻，每条路都只做最小的。"
        lastNight(s, sig, now)?.let { return it }
        val r = s.road(g.road)
        val say = r.h().say(r.h().ladder[Roads.amountIdx(s, r, now)])
        return when (g.road) {
            Roads.TIRED -> if (Roads.asleep(sig)) "到睡觉时间了，$say 就好。" else "${g.why}，歇一歇：$say。"
            Roads.AVOID -> "有事还没做，$say 就算开始。"
            else -> "现在挺平稳，想做什么就去做。"
        }
    }

    /** 昨晚走了旧路：早上只说一句，把今晚的变小。没有扣分 */
    private fun lastNight(s: Roads.State, sig: Roads.Sig, now: Long): String? {
        if (sig.minute !in 300 until 720 || Roads.asleep(sig)) return null
        val r = s.road(Roads.TIRED)
        if (r.paused || r.stage == Roads.OBSERVE) return null
        val today = Roads.dayStart(now)
        val last = r.hits.lastOrNull { it.t >= today - 4 * Roads.HOUR && it.t < today + 6 * Roads.HOUR } ?: return null
        return if (last.r == Roads.OLD) "昨晚走了旧路。今晚只${r.h().say(r.h().ladder[r.amount])}。" else null
    }

    /** 界面上的操作。返回空字符串表示成功，否则是给人看的原因 */
    fun op(ctx: Context, a: JSONObject, now: Long = System.currentTimeMillis()): String {
        val road = a.optString("road")
        return when (a.optString("op")) {
            "habit" -> edit(ctx) { if (road in Roads.ALL) Roads.setHabit(it, road, a.optString("k")); "" }
            "app" -> { setOpt(ctx, "app", a.optString("pkg")); setOpt(ctx, "appLabel", a.optString("label")); "" }
            "calm" -> edit(ctx) { Roads.planCalm(it, a.optLong("start"), a.optLong("end"), now) }
            "calmCancel" -> edit(ctx) { if (Roads.cancelCalm(it, a.optLong("start"), now)) "" else "已经开始了，不能取消。" }
            "soft" -> edit(ctx) { if (Roads.soften(it, now)) "" else "这周的 2 次用完了。" }
            "moved" -> edit(ctx) { Roads.moved(it); "" }
            // 救大脑：刚才放行的先收回来
            "stopPass" -> { GuardStore(ctx).stopAllow(); GuardService.instance?.stopPass(); "" }
            "resume" -> edit(ctx) { if (road in Roads.ALL) Roads.resume(it, road); "" }
            "try" -> { setOpt(ctx, "try", "1"); "" }
            "seen" -> edit(ctx) { it.notice = ""; "" }
            // 记错了：只能在「拦下后走了新路」和「走了旧路」之间改，不影响阶段以外的东西
            "fix" -> edit(ctx) { s ->
                val h = if (road in Roads.ALL) s.road(road).hits.firstOrNull { it.t == a.optLong("t") } else null
                val r = a.optString("r")
                if (h == null || r !in setOf(Roads.NEW, Roads.OLD, Roads.LEFT)) "没找到这条记录。" else { h.r = r; "" }
            }
            "clear" -> { edit(ctx) { s -> s.roads.values.forEach { it.hits.clear() }; s.base.clear(); s.fixes.clear(); s.works.clear() }; dropStep(ctx); GuardStore(ctx).wipe(); spare(ctx).edit().clear().apply(); "" }
            // 放一本自己的书（txt 的内容）；空的就是换回自带的短文
            "book" -> {
                val f = java.io.File(ctx.filesDir, "book.txt")
                val t = a.optString("text")
                if (t.isEmpty()) f.delete() else f.writeText(t)
                setOpt(ctx, "book", a.optString("title"))
                setOpt(ctx, "at_book", "0")
                Reader.forget()
                ""
            }
            "start" -> {
                if (road !in Roads.ALL) "没有这条路。" else { RoadActivity.self(ctx, road); "" }
            }
            // 自己把新习惯做到最小的了：和换路页里「自己来走」记的一样
            "did" -> if (road !in Roads.ALL) "没有这条路。" else edit(ctx) { Roads.record(it, road, Roads.SELF, "", now); Roads.advance(it, now); "" }
            // 好点了吗：只记在 2 小时内、这条路最后那次走新路上
            "feel" -> {
                val v = (a.opt("v") as? Number)?.toInt() ?: -1
                if (road in Roads.ALL && v in 0..2) edit(ctx) { s ->
                    s.road(road).hits.lastOrNull()?.let { if ((it.r == Roads.SELF || it.r == Roads.NEW) && now - it.t in 0..2 * Roads.HOUR) it.feel = v }
                }
                ""
            }
            "page" -> try {
                val p = Reader.page(ctx, Reader.open(ctx))
                JSONObject().put("title", p.title).put("text", p.text).toString()
            } catch (_: Throwable) { "" }
            "turn" -> { try { Reader.next(ctx, Reader.open(ctx)) } catch (_: Throwable) {}; "" }
            "first" -> { setFirstStep(ctx, a.opt("text") as? String ?: "", now); "" }
            // 首页把第一步收走了
            "stepTaken" -> { if (a.optLong("t") == firstStep(ctx)?.optLong("t")) dropStep(ctx); "" }
            else -> "不认识这个操作。"
        }
    }

    // ---------------- 为什么：从 1000 条知识里挑一条 ----------------

    class Why(val title: String, val why: String, val ev: String, val index: Int)

    @Volatile private var tips: List<Pair<Int, JSONObject>>? = null

    private fun roadTips(ctx: Context): List<Pair<Int, JSONObject>> = tips ?: try {
        val a = JSONObject(ctx.assets.open("flutter_assets/assets/road_tips.json").bufferedReader(Charsets.UTF_8).use { it.readText() }).getJSONArray("tips")
        (0 until a.length()).map { a.getJSONObject(it) }.map { it.getInt("i") to it }.also { tips = it }
    } catch (_: Exception) { emptyList() }

    private fun has(a: JSONArray?, v: String): Boolean {
        if (a == null) return false
        for (i in 0 until a.length()) if (a.optString(i) == v) return true
        return false
    }

    private val stageKeys = listOf("observe", "build", "firm", "hold")

    /** 这条路、这个阶段该看哪一条：只用证据「强」「中」的，轮流出现 */
    fun why(ctx: Context, road: String, stage: Int, shift: Int = 0): Why? {
        val all = Tips.load(ctx)
        val l = roadTips(ctx).filter { (i, o) ->
            o.optString("k") in setOf("why", "both") && has(o.optJSONArray("r"), road) && has(o.optJSONArray("s"), stageKeys[stage.coerceIn(0, 3)]) &&
                all.getOrNull(i)?.ev in setOf("强", "中")
        }
        if (l.isEmpty()) return null
        val key = "why_${road}_$stage"
        val n = sp(ctx).getInt(key, 0)
        sp(ctx).edit().putInt(key, n + 1).apply()
        val i = l[Math.floorMod(n + shift, l.size)].first
        val t = all[i]
        return Why(t.title, t.why, t.ev, i)
    }
}
