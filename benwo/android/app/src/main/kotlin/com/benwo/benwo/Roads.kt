package com.benwo.benwo

import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * 「一个动作，三条路」的判断程序（不碰安卓接口，方便测试）。
 *
 * 睡前刷、无聊刷、躲事刷是同一个旧习惯：不舒服，就拿手机。只是原因不同，所以走三条不同的新路。
 * 三条规则：
 * 1. 走哪条路，听现在的状态（recognise）；
 * 2. 做多少，听最近的你（record：做到就加一点，做不到就减半）；
 * 3. 门有多紧，听这条路走得多稳（advance：只会变紧，不会变松；一周最多收紧一条）。
 */
object Roads {
    const val TIRED = "tired"
    const val BORED = "bored"
    const val AVOID = "avoid"
    val ALL = listOf(TIRED, BORED, AVOID)
    val NAMES = mapOf(TIRED to "累", BORED to "无聊", AVOID to "躲事")

    const val OBSERVE = 0
    const val BUILD = 1
    const val FIRM = 2
    const val HOLD = 3
    val STAGES = listOf("观察", "建立", "巩固", "守住")

    /** 每次伸手的结果：自己走的 / 拦下后走了新路 / 直接离开 / 走了旧路；seen = 观察期里只记录 */
    const val SELF = "self"
    const val NEW = "new"
    const val LEFT = "left"
    const val OLD = "old"
    const val SEEN = "seen"

    const val MIN = 60_000L
    const val HOUR = 60 * MIN
    const val DAY = 24 * HOUR

    const val OBSERVE_DAYS = 3
    const val STAGE_DAYS = 7
    const val PASS_MIN = 10
    const val WORK_MIN = 5
    const val CALM_AHEAD_MIN = 60
    const val CALM_MAX_MIN = 120
    const val SOFT_PER_WEEK = 2

    /** 一个新习惯。kind 决定换路页上怎么做：sound 雨声 / timer 计时 / read 阅读 / camera 拍照 / app 打开你选的 App / step 写一句话 */
    class Habit(val k: String, val kind: String, val name: String, val unit: String, val ladder: List<Int>, val say: (Int) -> String)

    val HABITS: Map<String, List<Habit>> = mapOf(
        TIRED to listOf(
            Habit("rain", "sound", "听雨声", "分钟", listOf(1, 2, 3, 5, 10)) { "听 $it 分钟雨声" },
            Habit("eyes", "timer", "闭眼休息", "分钟", listOf(1, 2, 3, 5, 10)) { "闭眼 $it 分钟" },
            Habit("stretch", "timer", "拉伸", "分钟", listOf(1, 2, 3, 5, 10)) { "拉伸 $it 分钟" },
        ),
        BORED to listOf(
            Habit("read", "read", "读书", "页", listOf(1, 2, 3, 5, 10)) { "读 $it 页" },
            Habit("photo", "camera", "出去拍照片", "张", listOf(1, 1, 2, 3, 5)) { "去拍 $it 张照片" },
            Habit("app", "app", "打开学习 App", "分钟", listOf(2, 3, 5, 8, 10)) { "学 $it 分钟" },
        ),
        AVOID to listOf(
            Habit("start", "timer", "只写开头", "分钟", listOf(2, 4, 6, 10, 15)) { "只写 $it 分钟" },
            Habit("step", "step", "写下第一步", "句", listOf(1, 1, 1, 1, 1)) { "写下第一步" },
            Habit("desk", "timer", "收拾桌面", "分钟", listOf(2, 3, 4, 5, 10)) { "收拾桌面 $it 分钟" },
        ),
    )

    fun habit(road: String, k: String): Habit = HABITS.getValue(road).firstOrNull { it.k == k } ?: HABITS.getValue(road).first()

    /** worth：-1 没问过，0 不值，1 一般，2 值；feel：-1 没问过，0 更差，1 一样，2 好一点 */
    class Hit(val t: Long, var r: String, val p: String = "", var worth: Int = -1, var feel: Int = -1) {
        val good get() = r == SELF || r == NEW || r == LEFT
        fun json(): JSONObject = JSONObject().put("t", t).put("r", r).put("p", p).put("w", worth).put("f", feel)
        companion object {
            fun of(o: JSONObject) = Hit(o.optLong("t"), o.optString("r"), o.optString("p"), o.optInt("w", -1), o.optInt("f", -1))
        }
    }

    class Road(val id: String) {
        var habit = HABITS.getValue(id).first().k
        var stage = OBSERVE
        var stageAt = 0L
        /** 做多少：在 ladder 里的位置。从最小的开始 */
        var amount = 0
        var okRow = 0
        var oldRow = 0
        var paused = false
        /** 连着 5 次没走新路：该换一个新习惯了 */
        var swap = false
        /** 开始出手的头一周：做到几次、一共几次（-1 = 还没满一周）。单独存，记录再多也不会被挤掉 */
        var firstGood = -1
        var firstAll = -1
        var hits = ArrayList<Hit>()
        /** 上一次是「走开」时，记之前的样子：5 分钟里又进去了，就退回来重算 */
        var undo: IntArray? = null

        fun h() = habit(id, habit)
        fun json(): JSONObject = JSONObject().put("id", id).put("habit", habit).put("stage", stage).put("stageAt", stageAt)
            .put("amount", amount).put("okRow", okRow).put("oldRow", oldRow).put("paused", paused).put("swap", swap)
            .put("fg", firstGood).put("fa", firstAll)
            .put("hits", JSONArray().also { a -> hits.forEach { a.put(it.json()) } })

        companion object {
            fun of(id: String, o: JSONObject?): Road {
                val r = Road(id)
                if (o == null) return r
                r.habit = habit(id, o.optString("habit")).k
                r.stage = o.optInt("stage").coerceIn(OBSERVE, HOLD)
                r.stageAt = o.optLong("stageAt")
                r.amount = o.optInt("amount").coerceIn(0, 4)
                r.okRow = o.optInt("okRow")
                r.oldRow = o.optInt("oldRow")
                r.paused = o.optBoolean("paused")
                r.swap = o.optBoolean("swap")
                r.firstGood = o.optInt("fg", -1)
                r.firstAll = o.optInt("fa", -1)
                o.optJSONArray("hits")?.let { a -> for (i in 0 until a.length()) a.optJSONObject(i)?.let { r.hits.add(Hit.of(it)) } }
                return r
            }
        }
    }

    class Calm(val start: Long, val end: Long, var asked: Boolean = false)

    class State {
        var started = 0L
        var buildAt = 0L
        var tightenAt = 0L
        var checked = false
        var notice = ""
        val roads = LinkedHashMap<String, Road>().also { m -> ALL.forEach { m[it] = Road(it) } }
        val calms = ArrayList<Calm>()
        /** 「今天放轻」用在哪几天 */
        val softDays = ArrayList<Long>()
        /** 你改过的原因：情境 → 原因 */
        val fixes = HashMap<String, String>()
        /** 你自己平常的样子：时段 → 平均切换次数、平均亮屏次数、看了几次 */
        val base = HashMap<Int, DoubleArray>()
        /** 「我来做事」没有溜号的次数：App + 时段 → 次数 */
        val works = HashMap<String, Int>()
        var guesses = 0
        var wrongs = 0

        fun road(id: String): Road = roads.getValue(id)

        fun json(): JSONObject = JSONObject().put("v", 1).put("started", started).put("buildAt", buildAt).put("tightenAt", tightenAt)
            .put("checked", checked).put("notice", notice).put("guesses", guesses).put("wrongs", wrongs)
            .put("roads", JSONArray().also { a -> roads.values.forEach { a.put(it.json()) } })
            .put("calms", JSONArray().also { a -> calms.forEach { a.put(JSONObject().put("s", it.start).put("e", it.end).put("a", it.asked)) } })
            .put("softDays", JSONArray().also { a -> softDays.forEach { a.put(it) } })
            .put("fixes", JSONObject().also { o -> fixes.forEach { (k, v) -> o.put(k, v) } })
            .put("works", JSONObject().also { o -> works.forEach { (k, v) -> o.put(k, v) } })
            .put("base", JSONObject().also { o -> base.forEach { (k, v) -> o.put("$k", JSONArray().put(v[0]).put(v[1]).put(v[2])) } })

        companion object {
            fun of(o: JSONObject): State {
                val s = State()
                s.started = o.optLong("started")
                s.buildAt = o.optLong("buildAt")
                s.tightenAt = o.optLong("tightenAt")
                s.checked = o.optBoolean("checked")
                s.notice = o.optString("notice")
                s.guesses = o.optInt("guesses")
                s.wrongs = o.optInt("wrongs")
                o.optJSONArray("roads")?.let { a ->
                    for (i in 0 until a.length()) a.optJSONObject(i)?.let { r -> if (r.optString("id") in ALL) s.roads[r.optString("id")] = Road.of(r.optString("id"), r) }
                }
                o.optJSONArray("calms")?.let { a -> for (i in 0 until a.length()) a.optJSONObject(i)?.let { s.calms.add(Calm(it.optLong("s"), it.optLong("e"), it.optBoolean("a"))) } }
                o.optJSONArray("softDays")?.let { a -> for (i in 0 until a.length()) s.softDays.add(a.optLong(i)) }
                o.optJSONObject("fixes")?.let { f -> f.keys().forEach { s.fixes[it] = f.optString(it) } }
                o.optJSONObject("works")?.let { f -> f.keys().forEach { s.works[it] = f.optInt(it) } }
                o.optJSONObject("base")?.let { f ->
                    f.keys().forEach { k ->
                        val i = k.toIntOrNull() ?: return@forEach
                        val a = f.optJSONArray(k)?.takeIf { it.length() == 3 } ?: return@forEach
                        val v = doubleArrayOf(a.optDouble(0), a.optDouble(1), a.optDouble(2))
                        if (i in 0..5 && v.all { it.isFinite() }) s.base[i] = v
                    }
                }
                return s
            }
        }
    }

    // ======================= 规则一：走哪条路，听现在的状态 =======================

    class Sig(
        /** 一天里的第几分钟 */
        val minute: Int,
        val sleep: Int = 23 * 60,
        val wake: Int = 6 * 60 + 30,
        /** 连续用手机几分钟、连续学习几分钟 */
        val screen: Int = 0,
        val study: Int = 0,
        /** 有事过了时间没做，或者明天要交 */
        val pending: Boolean = false,
        val switches5: Int = 0,
        val pickups30: Int = 0,
    )

    class Guess(val road: String, /** 拿不准：换路页先给三个词让你点 */ val unsure: Boolean, val why: String,
        /** 不看你改过的原因，本来该走哪条。出手的松紧不能比它松 */
        val natural: String = road)

    fun bucket(minute: Int) = (minute / 240).coerceIn(0, 5)
    fun fixKey(s: Sig) = "${bucket(s.minute)}_${if (asleep(s)) 1 else 0}_${if (s.pending) 1 else 0}"
    fun asleep(s: Sig) = if (s.sleep == s.wake) false else RuleEngine.inWindow(s.minute, s.sleep, s.wake)

    /** 用满 7 天以后，「多」和「少」跟你自己平常比：高出一半才算多。返回（切换几次算多，亮屏几次算多） */
    fun limits(st: State, minute: Int, now: Long): Pair<Int, Int> {
        val b = st.base[bucket(minute)]
        if (st.started == 0L || now - st.started < 7 * DAY || b == null || b[2] < 40) return 12 to 10
        return Math.round(b[0] * 1.5).toInt().coerceIn(6, 24) to Math.round(b[1] * 1.5).toInt().coerceIn(5, 20)
    }

    /** 每 30 秒记一次你平常的样子（越新的越重要） */
    fun learnBase(st: State, minute: Int, switches5: Int, pickups30: Int) {
        val b = st.base.getOrPut(bucket(minute)) { doubleArrayOf(switches5.toDouble(), pickups30.toDouble(), 0.0) }
        val a = maxOf(0.005, 1.0 / (b[2] + 1))
        b[0] += (switches5 - b[0]) * a
        b[1] += (pickups30 - b[1]) * a
        b[2] += 1.0
    }

    /** 从上往下看，先符合哪个就算哪个：累 → 躲事 → 无聊 */
    fun recognise(st: State, s: Sig, now: Long): Guess {
        val g = sense(st, s, now)
        // 学到的只换走哪条路
        st.fixes[fixKey(s)]?.takeIf { it in ALL }?.let { return Guess(it, false, "你上次在差不多的时候改成了「${NAMES[it]}」", g.road) }
        return g
    }

    private fun sense(st: State, s: Sig, now: Long): Guess {
        if (asleep(s)) return Guess(TIRED, false, "已经过了你的睡觉时间")
        if (s.study >= 90) return Guess(TIRED, false, "连续学了 ${s.study} 分钟")
        if (s.screen >= 45) return Guess(TIRED, false, "连续用了 ${s.screen} 分钟手机")
        if (s.pending) {
            val (sw, pk) = limits(st, s.minute, now)
            if (s.switches5 >= sw) return Guess(AVOID, false, "有事没做，5 分钟里切了 ${s.switches5} 次 App")
            if (s.pickups30 >= pk) return Guess(AVOID, false, "有事没做，30 分钟里拿起手机 ${s.pickups30} 次")
            // 有事没做，但人很安静：可能是躲，也可能只是无聊，问一句
            return Guess(AVOID, true, "有事还没做")
        }
        return Guess(BORED, false, "没有别的事，却点开了")
    }

    /** 你点了一下，把原因改掉：记住这种情境 */
    fun correct(st: State, s: Sig, guessed: String, real: String) {
        if (real !in ALL) return
        if (guessed != real) st.wrongs++
        st.fixes[fixKey(s)] = real
    }

    // ======================= 出手 =======================

    /** 现在该不该出手。null = 不出手 */
    class Gate(val road: String, val stage: Int, val habit: Habit, val amount: Int, /** 自动开始：什么都不按就等于走新路 */ val auto: Boolean, /** 能不能选「还是进去」：0 能 / 1 做完最小的才能 / 2 不能 */ val enter: Int)

    fun calmNow(st: State, now: Long): Calm? = st.calms.firstOrNull { now >= it.start && now < it.end }

    /** 安心刷刚结束、还没问过值不值 */
    fun calmOver(st: State, now: Long): Calm? = st.calms.lastOrNull { !it.asked && now >= it.end && now - it.end < 30 * MIN }

    /**
     * floor：这次还牵涉到哪几条路（本来认出来的、改之前的）。做的是 road 的新习惯，门按这几条里最紧的算；
     * road 停着、别的没停，也照样出手。改原因只能换路，换不松门。
     */
    fun gate(st: State, road: String, now: Long, floor: Collection<String> = emptyList()): Gate? {
        if (calmNow(st, now) != null) return null
        val stage = (floor + road).map { st.road(it) }.filter { !it.paused && it.stage != OBSERVE }.maxOfOrNull { it.stage } ?: return null
        val h = st.road(road).h()
        return Gate(road, stage, h, h.ladder[amountIdx(st, st.road(road), now)], auto = road == TIRED && h.kind != "app",
            enter = when (stage) { BUILD -> 0; FIRM -> 1; else -> 2 })
    }

    /** 观察期里「试一次」：按建立阶段的样子出来，只做最小的 */
    fun trial(st: State, road: String): Gate {
        val h = st.road(road).h()
        return Gate(road, BUILD, h, h.ladder.first(), auto = road == TIRED && h.kind != "app", enter = 0)
    }

    fun amountIdx(st: State, r: Road, now: Long): Int = if (softToday(st, now)) 0 else r.amount

    // ======================= 规则二：做多少，听最近的你 =======================

    /**
     * 记一次结果。5 分钟里反复伸手又走开，只算一次，免得次数虚高；
     * 5 分钟里先走开、后来还是进去了，就改成走了旧路。
     */
    fun record(st: State, road: String, result: String, pkg: String, now: Long): Hit {
        val r = st.road(road)
        val last = r.hits.lastOrNull()
        // 系统时间被往回调过：差是负数，当成新的一次
        if (last != null && now - last.t in 0 until 5 * MIN && last.r != SEEN && result != SEEN) {
            // 走开了又回来进去：算走了旧路。做完新的再进去：新路和旧路各算一次
            if (last.r == LEFT && result == OLD) {
                last.r = OLD
                r.undo?.let { r.amount = it[0]; r.okRow = it[1]; r.oldRow = it[2] }
                r.undo = null
                if (counts(st, r, now)) missed(r)
                return last
            }
            if (last.good && (result == LEFT || result == NEW)) {
                if (last.r == LEFT && result == NEW) last.r = NEW
                return last
            }
        }
        // 自己走的，半小时里只算一次
        if (result == SELF) r.hits.lastOrNull { it.r == SELF }?.let { if (now - it.t in 0 until 30 * MIN) return it }
        val h = Hit(now, result, pkg)
        r.hits.add(h)
        while (r.hits.size > 240) r.hits.removeAt(0)
        r.undo = intArrayOf(r.amount, r.okRow, r.oldRow)
        if (result != SEEN && counts(st, r, now)) { if (h.good) done(r) else missed(r) }
        return h
    }

    /** 观察期、停着的路、「今天放轻」的日子：只记录，不改数量 */
    private fun counts(st: State, r: Road, now: Long) = r.stage != OBSERVE && !r.paused && !softToday(st, now)

    private fun done(r: Road) {
        r.okRow++
        r.oldRow = 0
        if (r.okRow >= 3) {
            r.okRow = 0
            if (r.amount < r.h().ladder.lastIndex) r.amount++
        }
    }

    private fun missed(r: Road) {
        r.okRow = 0
        r.oldRow++
        r.amount /= 2
        if (r.oldRow >= 5) r.swap = true
    }

    fun setHabit(st: State, road: String, k: String) {
        val r = st.road(road)
        r.habit = habit(road, k).k
        r.amount = 0
        r.okRow = 0
        r.oldRow = 0
        r.swap = false
        r.undo = null
    }

    // ======================= 规则三：门有多紧，听这条路走得多稳 =======================

    private fun good(l: List<Hit>) = l.count { it.good }
    private fun real(r: Road) = r.hits.filter { it.r != SEEN }

    /** 这条路能不能进下一阶段 */
    fun ready(r: Road, now: Long): Boolean {
        if (r.paused || r.stage == OBSERVE || r.stage == HOLD || now - r.stageAt < STAGE_DAYS * DAY) return false
        val here = real(r).filter { it.t >= r.stageAt }
        return if (r.stage == BUILD) {
            val l = here.takeLast(10)
            l.size >= 10 && good(l) >= 7
        } else {
            val l = here.takeLast(20)
            l.size >= 20 && good(l) >= 16 && l.count { it.r == SELF } >= 8
        }
    }

    private fun score(r: Road): Double {
        val l = real(r).filter { it.t >= r.stageAt }.takeLast(20)
        return if (l.isEmpty()) 0.0 else (good(l) + 0.5 * l.count { it.r == SELF }) / l.size
    }

    /** 每天、每次记录后看一次：观察满 3 天就开始出手；一周最多收紧一条；第三周检查一次 */
    fun advance(st: State, now: Long) {
        if (st.started == 0L) st.started = now
        if (st.buildAt == 0L && now - st.started >= OBSERVE_DAYS * DAY) {
            st.buildAt = now
            for (r in st.roads.values) if (r.stage == OBSERVE) { r.stage = BUILD; r.stageAt = now }
            st.notice = "看了 3 天，从今天开始，你伸手的时候它会出现。"
        }
        if (now - st.tightenAt >= 7 * DAY) {
            st.roads.values.filter { ready(it, now) }.maxByOrNull { score(it) }?.let {
                it.stage++
                it.stageAt = now
                st.tightenAt = now
                st.notice = if (it.stage == FIRM) "「${NAMES[it.id]}」这条路走稳了。以后先做完最小的，才能选「还是进去」。"
                else "「${NAMES[it.id]}」这条路守住了。这个时候，刷的 App 打不开。"
            }
        }
        if (st.buildAt > 0 && now - st.buildAt >= 7 * DAY) for (r in st.roads.values) if (r.firstAll < 0) {
            val a = real(r).filter { it.t >= st.buildAt && it.t < st.buildAt + 7 * DAY }
            r.firstAll = a.size
            r.firstGood = good(a)
        }
        // 记录太少（一共不到 10 次）看不出好坏：先不检查，攒够了再看
        if (!st.checked && st.buildAt > 0 && now - st.buildAt >= 21 * DAY && st.roads.values.sumOf { r -> real(r).count { it.t >= st.buildAt } } >= 10) {
            st.checked = true
            if (st.roads.values.none { it.stage >= FIRM || improved(it, st.buildAt, now) }) {
                val keep = st.roads.values.filter { real(it).isNotEmpty() }.maxByOrNull { score(it) } ?: st.road(BORED)
                for (r in st.roads.values) if (r !== keep) r.paused = true
                st.notice = "三条一起换有点多。先只留「${NAMES[keep.id]}」这一条，另外两条只记录。"
            }
        }
    }

    /**
     * 变好 = 最近一周走新路的比例，比开始出手的头一周高出一成。
     * 最近一周一次都没伸手，而头一周走过旧路：旧习惯自己安静了，也算变好。
     * 头一周没有记录可比：最近一周有一半以上走新路，就算变好。
     */
    fun improved(r: Road, from: Long, now: Long): Boolean {
        val b = real(r).filter { it.t >= now - 7 * DAY }
        val a = real(r).filter { it.t >= from && it.t < from + 7 * DAY }
        val all = if (r.firstAll >= 0) r.firstAll else a.size
        val ok = if (r.firstAll >= 0) r.firstGood else good(a)
        if (b.isEmpty()) return all > ok
        if (all == 0) return good(b) * 2 >= b.size
        return good(b).toDouble() / b.size >= ok.toDouble() / all + 0.1 - 1e-9
    }

    fun resume(st: State, road: String) { st.road(road).paused = false }

    // ======================= 对账 =======================

    class Worth(val n: Int, val bad: Int, val fine: Int)

    /** 最近 5 次答过「值不值」的 */
    fun worth(r: Road): Worth {
        val l = r.hits.filter { it.r == OLD && it.worth >= 0 }.takeLast(5)
        return Worth(l.size, l.count { it.worth == 0 }, l.count { it.worth == 2 })
    }

    /** 换路页上的那句账。记录太少就不说；常说「值」也照实写 */
    fun worthLine(r: Road): String {
        val w = worth(r)
        return when {
            w.n < 2 -> ""
            w.fine * 2 > w.n -> "上 ${w.n} 次进去，${w.fine} 次你说值${if (w.bad > 0) "，${w.bad} 次不值" else ""}。可以改成安心刷。"
            w.bad > 0 -> "上 ${w.n} 次进去，${w.bad} 次你说不值${if (w.fine > 0) "，${w.fine} 次值" else ""}。"
            w.fine > 0 -> "上 ${w.n} 次进去，${w.fine} 次你说值，其余一般。"
            else -> "上 ${w.n} 次进去，你都说一般。"
        }
    }

    // ======================= 安心刷、今天放轻 =======================

    fun dayStart(now: Long): Long = Calendar.getInstance().apply {
        timeInMillis = now
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    /** 定一段安心刷。成功返回空字符串，不行就返回原因 */
    fun planCalm(st: State, start: Long, end: Long, now: Long): String {
        // 界面上选的是整分钟，差几十秒不算
        if (start <= now + (CALM_AHEAD_MIN - 1) * MIN) return "至少提前 1 小时定。"
        if (end <= start) return "结束时间要比开始晚。"
        if (end - start > CALM_MAX_MIN * MIN) return "一段最多 2 小时。"
        if (start > now + 7 * DAY) return "最多提前 7 天定。"
        if (st.calms.any { dayStart(it.start) == dayStart(start) }) return "那天已经定过一段了，一天一段。"
        if (st.calms.any { Math.abs(it.start - start) < 12 * HOUR }) return "离另一段太近了，隔开半天再定。"
        st.calms.add(Calm(start, end))
        st.calms.sortBy { it.start }
        while (st.calms.size > 40) st.calms.removeAt(0)
        return ""
    }

    /** 还没开始的可以取消 */
    fun cancelCalm(st: State, start: Long, now: Long): Boolean = st.calms.removeAll { it.start == start && now < it.start }

    fun softToday(st: State, now: Long) = dayStart(now) in st.softDays
    fun softLeft(st: State, now: Long) = maxOf(0, SOFT_PER_WEEK - st.softDays.count { it > now - 7 * DAY })
    fun soften(st: State, now: Long): Boolean {
        if (softToday(st, now)) return true
        if (softLeft(st, now) == 0) return false
        st.softDays.add(dayStart(now))
        while (st.softDays.size > 20) st.softDays.removeAt(0)
        return true
    }

    /** 换环境（放假回家、回学校）：新习惯从最小的重新练，门不变松 */
    fun moved(st: State) = st.roads.values.forEach { it.amount = 0; it.okRow = 0; it.oldRow = 0; it.undo = null }

    // ======================= 我来做事 =======================

    fun workKey(p: String, minute: Int) = "$p@${bucket(minute)}"
    /** 这个 App 在这个时段，你常常真的来做事：换路页上把「我来做事」放大 */
    fun oftenWorks(st: State, p: String, minute: Int) = (st.works[workKey(p, minute)] ?: 0) >= 3
    fun workDone(st: State, p: String, minute: Int, slipped: Boolean) {
        val k = workKey(p, minute)
        st.works[k] = if (slipped) 0 else (st.works[k] ?: 0) + 1
    }

    // ======================= 给界面看的 =======================

    /** 这条路离下一阶段还差什么 */
    fun nextText(st: State, r: Road, now: Long): String {
        if (r.paused) return "先停一停，只记录。"
        if (r.stage == OBSERVE) {
            val left = OBSERVE_DAYS - ((now - (if (st.started == 0L) now else st.started)) / DAY).toInt()
            return if (left > 0) "再看 $left 天，它才会出现。" else "马上开始。"
        }
        if (r.stage == HOLD) return "一直守着。"
        val here = real(r).filter { it.t >= r.stageAt }
        val days = STAGE_DAYS - ((now - r.stageAt) / DAY).toInt()
        val need = if (r.stage == BUILD) 10 else 20
        val l = here.takeLast(need)
        val parts = ArrayList<String>()
        if (r.stage == BUILD) parts.add("最近 10 次里有 7 次走新路（现在 ${good(l)} 次）")
        else parts.add("最近 20 次里有 16 次走新路、8 次自己走（现在 ${good(l)} 次、${l.count { it.r == SELF }} 次）")
        if (days > 0) parts.add("还要满 $days 天")
        return parts.joinToString("，") + "，门会紧一点。"
    }

    fun week(r: Road, now: Long, back: Int = 0): JSONObject {
        val to = now - back * 7 * DAY
        val l = r.hits.filter { it.t > to - 7 * DAY && it.t <= to }
        return JSONObject().put(SELF, l.count { it.r == SELF }).put(NEW, l.count { it.r == NEW }).put(LEFT, l.count { it.r == LEFT })
            .put(OLD, l.count { it.r == OLD }).put(SEEN, l.count { it.r == SEEN })
    }

    /** 软件出手的次数（目标是一周比一周少） */
    fun steps(st: State, now: Long, back: Int = 0): Int = st.roads.values.sumOf { r ->
        val w = week(r, now, back)
        w.optInt(NEW) + w.optInt(LEFT) + w.optInt(OLD)
    }
}
