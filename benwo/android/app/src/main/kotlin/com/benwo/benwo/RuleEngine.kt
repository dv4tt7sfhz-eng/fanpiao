package com.benwo.benwo

/**
 * 脑科学锁机规则的判断（不碰安卓接口，方便测试）。
 * 输入：你此刻在用什么、连续用了多久、几点了、离睡觉和起床多久、最近拿起手机几次、来回切换几次……
 * 输出：哪些规则被触发、每条要怎样（提醒 / 等 10 秒 / 写理由 / 休息到某个时间），最重的排在前面。
 *
 * 这里只管「跟当下情况有关」的规则。成人内容、无痕窗口、屏蔽页面、每日额度、连续休息、专注和见面锁机，
 * 在守护服务里直接处理，但用的是同一套规则编号和知识。
 */
object RuleEngine {
    val JUNK = setOf("shortvideo", "feed", "video", "game", "shopping")
    val SAFE = setOf("study", "reading", "tool")
    private val FEEDS = setOf("shortvideo", "feed")
    private val MORNING_CATS = setOf("shortvideo", "feed", "news")
    val rank = mapOf("none" to 0, "nudge" to 1, "back" to 1, "wait" to 2, "reason" to 3, "lock" to 4, "rest" to 5)

    /** 看时间、看次数、看计划的规则：只有真的触发了，大脑才能拿它当依据 */
    val SIGNAL_RULES = setOf(
        "night", "windDown", "morning", "prime", "taskFirst", "pickup", "switch", "boredom", "relapse", "studyBreak", "move", "mood",
    )

    /** 打开 App 那一刻才看的规则：冷却时间短一些 */
    val OPENING_RULES = setOf("pickup", "boredom", "relapse", "morning")

    class Sig(
        val pkg: String,
        val cat: String,
        /** 是不是刚打开这个 App */
        val opening: Boolean,
        /** 现在是一天里的第几分钟（0~1439） */
        val minute: Int,
        /** 睡觉、起床时间（一天里的第几分钟），没设就是 null */
        val sleep: Int?,
        val wake: Int?,
        /** 下一次起床的时间点（毫秒） */
        val untilWake: Long,
        /** 精力最好的时段 */
        val prime: List<IntRange>,
        /** 这几类连续用了几分钟 */
        val streak: (Set<String>) -> Int,
        /** 连续用手机几分钟（不管用什么） */
        val screen: Int,
        /** 30 分钟里亮屏几次 */
        val pickups30: Int,
        /** 5 分钟里切换 App 几次 */
        val switches5: Int,
        /** 20 分钟里「离开不到 2 分钟又回来」几次（包括这一次） */
        val quick20: Int,
        /** 有任务过了时间还没做 */
        val behind: Boolean,
        /** 最近的复盘里心情低落 */
        val moodLow: Boolean,
        /** 写理由放行的时间刚到，又回来了；值是到期后过了几分钟（没有就是 -1） */
        val returnedMin: Int,
    )

    class Hit(val rule: String, val act: String, val say: String, val until: Long = 0L)

    /** 一天里的第几分钟是不是在 [from, to) 里（可以跨过半夜） */
    fun inWindow(m: Int, from: Int, to: Int): Boolean =
        if (from == to) false else if (from < to) m in from until to else m >= from || m < to

    fun hm(m: Int): String = "%02d:%02d".format((m / 60) % 24, m % 60)

    fun parseHm(s: String?): Int? {
        val p = s?.trim()?.split(':', '：') ?: return null
        if (p.size != 2) return null
        val h = p[0].toIntOrNull() ?: return null
        val mi = p[1].toIntOrNull() ?: return null
        if (h !in 0..24 || mi !in 0..59) return null
        return (h * 60 + mi) % 1440
    }

    /** 「精力最好的时段」：早上 / 上午 / 下午 / 晚上 */
    fun primeRanges(focus: String): List<IntRange> {
        val out = ArrayList<IntRange>()
        if (focus.contains("早")) out.add(6 * 60 until 9 * 60)
        if (focus.contains("上午")) out.add(8 * 60 until 12 * 60)
        if (focus.contains("中午")) out.add(11 * 60 + 30 until 13 * 60 + 30)
        if (focus.contains("下午")) out.add(14 * 60 until 18 * 60)
        if (focus.contains("晚")) out.add(19 * 60 until 22 * 60 + 30)
        return out
    }

    /**
     * on(规则)：这条规则开着没有；p(规则, 数字名, 默认值)：你设的数字。
     */
    fun evaluate(s: Sig, on: (String) -> Boolean, p: (String, String, Int) -> Int): List<Hit> {
        val hits = ArrayList<Hit>()
        fun add(rule: String, act: String, say: String, until: Long = 0L) {
            if (on(rule)) hits.add(Hit(rule, act, say, until))
        }
        val junk = s.cat in JUNK
        val fun_ = junk || s.cat == "news"

        // 深夜：过了睡觉时间还在娱乐
        if (s.sleep != null && s.wake != null && fun_ && inWindow(s.minute, s.sleep, s.wake)) {
            val st = s.streak(JUNK + "news")
            val lockAfter = p("night", "lock", 20)
            if (lockAfter > 0 && st >= lockAfter) {
                add("night", "rest", "已经过了睡觉时间 ${hm(s.sleep)}，又刷了 $st 分钟。休息到 ${hm(s.wake)}，明天的你会感谢现在的你。", s.untilWake)
            } else {
                add("night", "reason", "已经过了你定的睡觉时间 ${hm(s.sleep)}。" + if (lockAfter > 0) "再刷 ${lockAfter - st} 分钟就锁到 ${hm(s.wake)}。" else "")
            }
        }
        // 睡前一小时
        if (s.sleep != null && junk) {
            val before = p("windDown", "before", 60)
            val from = Math.floorMod(s.sleep - before, 1440)
            if (inWindow(s.minute, from, s.sleep) && s.streak(JUNK) >= 10) {
                val left = Math.floorMod(s.sleep - s.minute, 1440)
                add("windDown", "nudge", "离睡觉还有 $left 分钟，开始收尾吧。")
            }
        }
        // 起床先别刷
        if (s.wake != null && s.cat in MORNING_CATS) {
            val after = p("morning", "after", 60)
            if (inWindow(s.minute, s.wake, (s.wake + after) % 1440) && (s.opening || s.streak(MORNING_CATS) < 5)) {
                add("morning", "wait", "刚起床，先别刷。先喝水、洗漱、见见光。")
            }
        }
        // 无限滚动
        if (s.cat in FEEDS) {
            val st = s.streak(FEEDS)
            val w = p("scroll", "wait", 15)
            val r = p("scroll", "reason", 30)
            if (st >= r) add("scroll", "reason", "短视频、信息流已经连续刷了 $st 分钟。")
            else if (st >= w) add("scroll", "wait", "短视频、信息流已经连续刷了 $st 分钟。")
        }
        // 视频
        if (s.cat == "video") {
            val st = s.streak(setOf("video"))
            val w = p("video", "wait", 45)
            val r = p("video", "reason", 90)
            if (st >= r) add("video", "reason", "视频已经连续看了 $st 分钟。")
            else if (st >= w) add("video", "wait", "视频已经连续看了 $st 分钟。")
        }
        // 游戏
        if (s.cat == "game") {
            val st = s.streak(setOf("game"))
            val w = p("game", "wait", 40)
            val r = p("game", "reason", 60)
            if (st >= r) add("game", "reason", "游戏已经连续玩了 $st 分钟。")
            else if (st >= w) add("game", "wait", "游戏已经连续玩了 $st 分钟。")
        }
        // 购物
        if (s.cat == "shopping") {
            val st = s.streak(setOf("shopping"))
            val late = s.sleep != null && s.wake != null && inWindow(s.minute, s.sleep, s.wake)
            if (st >= p("shop", "wait", 20)) add("shop", "wait", "已经逛了 $st 分钟。想买的先放进购物车，明天再决定。")
            else if (late && s.opening) add("shop", "wait", "深夜最容易冲动下单。先放进购物车，明天再决定。")
        }
        // 新闻
        if (s.cat == "news") {
            val st = s.streak(setOf("news"))
            if (st >= p("news", "wait", 40)) add("news", "wait", "新闻已经连续看了 $st 分钟。")
            else if (st >= p("news", "nudge", 20)) add("news", "nudge", "新闻看了 $st 分钟了，重要的事不会因为晚看一会儿就错过。")
        }
        // 比较
        if (s.cat == "feed") {
            val st = s.streak(setOf("feed"))
            if (st >= p("compare", "min", 10)) add("compare", "nudge", "刷了 $st 分钟别人的生活。别人只晒最好的一面。")
        }
        // 精力最好的时段
        if (junk && s.prime.any { s.minute in it }) {
            val st = s.streak(JUNK)
            if (st >= p("prime", "min", 10)) add("prime", "nudge", "现在是你精力最好的时段，留给最重要的事吧。")
        }
        // 任务落后
        if (s.behind && junk) {
            val st = s.streak(JUNK)
            val w = p("taskFirst", "wait", 10)
            val r = p("taskFirst", "reason", 20)
            if (st >= r) add("taskFirst", "reason", "有任务已经过了时间还没做，又刷了 $st 分钟。")
            else if (st >= w) add("taskFirst", "wait", "有任务已经过了时间还没做，又刷了 $st 分钟。")
        }
        // 频繁拿起手机
        if (junk && s.opening && s.pickups30 >= p("pickup", "n", 10)) {
            add("pickup", "wait", "30 分钟里拿起手机 ${s.pickups30} 次了。先说出这次拿手机是要干什么。")
        }
        // 来回切换
        if (s.cat !in SAFE && s.switches5 >= p("switch", "n", 12)) {
            add("switch", "nudge", "5 分钟里切换了 ${s.switches5} 次 App。一次只做一件事。")
        }
        // 一无聊就刷
        if (junk && s.opening && s.quick20 >= p("boredom", "n", 3)) {
            add("boredom", "wait", "刚离开不到 2 分钟又回来了（20 分钟里第 ${s.quick20} 次）。先无聊一会儿，没关系。")
        }
        // 刚放行又回来
        if (junk && s.opening && s.returnedMin in 0 until p("relapse", "gap", 15)) {
            add("relapse", "reason", "放行的时间刚到 ${s.returnedMin} 分钟，又回来了。")
        }
        // 学久了
        if (s.cat in SAFE) {
            val st = s.streak(SAFE)
            if (st >= p("studyBreak", "min", 90)) add("studyBreak", "nudge", "已经连续学了 $st 分钟，起来歇 5 分钟，记得更牢。")
        }
        // 坐太久
        if (s.screen >= p("move", "min", 45)) {
            add("move", "nudge", "已经连续用了 ${s.screen} 分钟手机，站起来动 2 分钟、看看远处。")
        }
        // 心情不好
        if (s.moodLow && junk) {
            val st = s.streak(JUNK)
            if (st >= p("mood", "min", 15)) add("mood", "nudge", "最近心情不太好，刷了 $st 分钟。换个方式让自己好一点？")
        }
        return hits.sortedByDescending { rank[it.act] ?: 0 }
    }

    /** 按松紧模式限制最重能到哪一步：宽松最多等 10 秒，正常最多写理由（深夜锁机除外），严格可以锁 */
    fun cap(act: String, rule: String, strictness: String): String {
        val cap = when (strictness) {
            "loose" -> "wait"
            "strict" -> "rest"
            else -> if (rule == "night") "rest" else "reason"
        }
        return if ((rank[act] ?: 0) > (rank[cap] ?: 0)) cap else act
    }
}
