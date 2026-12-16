package com.benwo.benwo

import android.content.Context
import android.content.Intent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.test.core.app.ApplicationProvider
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.annotation.SQLiteMode
import java.util.Calendar

/** 原生逻辑测试：锁机时间、自控规则、用量统计、本地大脑回答的解析、拦截页每种样子都能打开 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
@SQLiteMode(SQLiteMode.Mode.LEGACY)
@GraphicsMode(GraphicsMode.Mode.LEGACY)
class NativeLogicTest {
    private lateinit var ctx: Context
    private lateinit var st: GuardStore

    @Before
    fun setUp() {
        ctx = ApplicationProvider.getApplicationContext()
        ctx.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE).edit().clear().commit()
        st = GuardStore(ctx)
    }

    private fun hm(c: Calendar) = "%02d:%02d".format(c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE))

    @Test
    fun focusSessionLocksAndCanEndEarly() {
        val now = System.currentTimeMillis()
        st.setConfig(JSONObject().put("session", JSONObject().put("id", "s1").put("kind", "focus").put("title", "背单词")
            .put("start", now).put("end", now + 25 * 60_000).put("allow", JSONArray(listOf("com.youdao.dict"))).put("strict", false)).toString())
        val l = st.activeLock()
        assertNotNull(l)
        assertEquals("focus", l!!.optString("kind"))
        assertTrue(GuardService.lockAllows(ctx, l, "com.youdao.dict"))
        assertFalse(GuardService.lockAllows(ctx, l, "com.ss.android.ugc.aweme"))
        assertTrue("本我自己永远能用", GuardService.lockAllows(ctx, l, ctx.packageName))
        st.endLock(l, "有急事")
        assertNull(st.activeLock())
    }

    @Test
    fun scheduleWindowAndSkipOnce() {
        val from = Calendar.getInstance().apply { add(Calendar.MINUTE, -30) }
        val to = Calendar.getInstance().apply { add(Calendar.MINUTE, 30) }
        if (from.get(Calendar.DAY_OF_YEAR) != to.get(Calendar.DAY_OF_YEAR)) return // 刚好跨零点就跳过
        st.setConfig(JSONObject().put("schedules", JSONArray().put(JSONObject().put("id", "sleep").put("name", "睡觉")
            .put("start", hm(from)).put("end", hm(to)).put("days", JSONArray(listOf(1, 2, 3, 4, 5, 6, 7))).put("on", true))).toString())
        val l = st.activeLock()
        assertNotNull(l)
        assertEquals("schedule", l!!.optString("kind"))
        st.endLock(l, "今天例外")
        assertNull("跳过这一次以后不再锁", st.activeLock())
    }

    @Test
    fun scheduleOffOrOtherTimeDoesNotLock() {
        val a = Calendar.getInstance().apply { add(Calendar.HOUR_OF_DAY, 2) }
        val b = Calendar.getInstance().apply { add(Calendar.HOUR_OF_DAY, 3) }
        st.setConfig(JSONObject().put("schedules", JSONArray()
            .put(JSONObject().put("id", "x").put("start", hm(a)).put("end", hm(b)).put("on", true))
            .put(JSONObject().put("id", "y").put("start", "00:00").put("end", "23:59").put("on", false))).toString())
        assertNull(st.activeLock())
    }

    @Test
    fun usageMinutesStreakAndRecat() {
        repeat(4) { st.addUsage("com.ss.android.ugc.aweme", "shortvideo", 30) }
        assertEquals(2, st.todayCatMinutes("shortvideo"))
        val junk = setOf("shortvideo", "feed", "video", "game", "shopping")
        assertEquals(2, st.junkStreakMinutes(junk))
        st.addUsage("com.tencent.mm", "other", 30)
        st.recat("com.tencent.mm", "other", "shortvideo", 30)
        assertEquals("4 次抖音 + 1 次挪过来的视频号 = 150 秒", 2, st.todayCatMinutes("shortvideo"))
        assertEquals(0, st.todayCatMinutes("other"))
        assertEquals("视频号算进短视频以后，连续刷的时间也接上了", 2, st.junkStreakMinutes(junk))
        st.addUsage("com.youdao.dict", "study", 30)
        assertEquals("学了一会儿，连续就断了", 0, st.junkStreakMinutes(junk))
    }

    @Test
    fun levelsGetStricter() {
        st.setConfig(JSONObject().put("mode", "loose").toString())
        assertEquals(1, st.level(1))
        st.setConfig(JSONObject().put("mode", "strict").put("goal", JSONObject().put("behind", true)).toString())
        assertEquals(4, st.level(1))
        st.setConfig(JSONObject().put("mode", "normal").toString())
        assertEquals(3, st.level(3))
        assertEquals(4, st.level(6))
    }

    @Test
    fun rulesConfig() {
        st.setConfig(JSONObject().put("limits", JSONObject().put("shortvideo", 30)).put("contPlay", 15).put("contRest", 10)
            .put("pages", JSONArray().put(JSONObject().put("pkg", "com.tencent.mm").put("word", "视频号"))).toString())
        assertEquals(30, st.limitFor("shortvideo"))
        assertEquals(0, st.limitFor("game"))
        assertEquals(15, st.contPlay())
        assertEquals(listOf("视频号"), st.pageRules("com.tencent.mm"))
        assertTrue(st.pageRules("com.ss.android.ugc.aweme").isEmpty())
    }

    @Test
    fun brainAnswerParsing() {
        val full = BrainCore.parseJson("""{"doing":"在抖音刷视频","cat":"shortvideo","on_goal":false,"risk":70,"action":"wait","say":"先背单词吧"}""")
        assertEquals("wait", BrainCore.normDecision(full).optString("action"))
        // 大脑引用的脑科学规则：不认识的当作 none；成人内容一定是 adult
        assertEquals("none", BrainCore.normDecision(full).optString("rule"))
        assertEquals("scroll", BrainCore.normDecision(JSONObject(full.toString()).put("rule", "scroll")).optString("rule"))
        assertEquals("none", BrainCore.normDecision(JSONObject(full.toString()).put("rule", "瞎编的")).optString("rule"))
        assertEquals("adult", BrainCore.normDecision(JSONObject(full.toString()).put("cat", "adult").put("rule", "scroll")).optString("rule"))
        // 小模型偶尔没写完、或者在后面带出多余的符号
        val cut = BrainCore.parseJson("""{ "minutes": 0, "say": "先完成任务再玩游戏哦。" """ + "\n  \n  ")
        assertEquals(0, cut.optInt("minutes"))
        assertEquals("先完成任务再玩游戏哦。", BrainCore.clean(cut.optString("say")))
        assertEquals("好的，请先看完视频", BrainCore.clean("好的，请先看完视频'}<tool_call|># 思考过程"))
        // 色情内容一律锁住；不认识的类别和动作改成安全的默认值
        assertEquals("lock", BrainCore.normDecision(JSONObject().put("cat", "adult").put("action", "none")).optString("action"))
        val odd = BrainCore.normDecision(JSONObject().put("cat", "xxx").put("action", "explode"))
        assertEquals("other", odd.optString("cat"))
        assertEquals("none", odd.optString("action"))
    }

    private fun texts(v: View, out: MutableList<String> = mutableListOf()): List<String> {
        if (v is TextView) out.add(v.text.toString())
        if (v is ViewGroup) for (i in 0 until v.childCount) texts(v.getChildAt(i), out)
        return out
    }

    private fun open(i: Intent): List<String> {
        val c = Robolectric.buildActivity(InterceptActivity::class.java, i).setup()
        val t = texts(c.get().window.decorView)
        c.pause().stop().destroy()
        return t
    }

    @Test
    fun interceptPageEveryKindOpens() {
        st.setConfig(JSONObject().put("labels", JSONObject().put("com.ss.android.ugc.aweme", "抖音"))
            .put("goal", JSONObject().put("week", "背完 300 个单词").put("nextTask", "21:00 背单词")).toString())
        fun intent(kind: String, level: Int, say: String = "") = Intent(ctx, InterceptActivity::class.java)
            .putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("level", level).putExtra("kind", kind).putExtra("say", say).putExtra("doing", "在抖音刷视频")
        assertTrue(open(intent("open", 1)).any { it.contains("等一下") })
        assertTrue(open(intent("open", 3)).any { it.contains("还是要用") })
        assertTrue(open(intent("open", 4)).any { it.contains("这一阵先锁住了") })
        assertTrue(open(intent("brain", 2, "先把背单词做了吧")).any { it.contains("先把背单词做了吧") })
        assertTrue(open(intent("adult", 4, "画面识别")).any { it.contains("成人内容") })
        assertTrue(open(intent("limit", 4, "今天「短视频」已经用了 60 分钟")).any { it.contains("额度用完") })
        assertTrue(open(intent("rest", 4, "休息到 22:10")).any { it.contains("休息一下") })
        book()
        val ruleScreen = open(intent("rule", 2, "短视频、信息流已经连续刷了 16 分钟。").putExtra("rule", "scroll"))
        assertTrue(ruleScreen.any { it.contains("无限滚动要停一下") })
        assertTrue(ruleScreen.any { it.contains("连续刷了 16 分钟") })
        assertTrue("规则拦截可以说「拦错了」", ruleScreen.any { it.contains("这次拦错了") })
        st.exempt("scroll", "com.ss.android.ugc.aweme", 60)
        assertTrue(st.exempted("scroll", "com.ss.android.ugc.aweme"))
        assertFalse(st.exempted("night", "com.ss.android.ugc.aweme"))
        st.block("com.ss.android.ugc.aweme", 15)
        val blockedScreen = open(intent("adult", 4, "画面识别").putExtra("rule", "adult"))
        assertTrue(blockedScreen.any { it.contains("以后才能再打开") })
        assertTrue("成人内容的第一个去处是冲动冲浪", blockedScreen.any { it.contains("冲动冲浪 3 分钟") })
        assertFalse("成人内容没有「拦错了」", blockedScreen.any { it.contains("这次拦错了") })
        val guardScreen = open(intent("guard", 4).putExtra("rule", "protect"))
        assertTrue(guardScreen.any { it.contains("先别关掉守护") })
        assertTrue(guardScreen.any { it.contains("我确定要关掉守护") })
        assertFalse(st.guardOpen())
        st.openGuard(5)
        assertTrue(st.guardOpen())
        assertFalse(BenwoAdmin.active(ctx))
        assertFalse(blockedScreen.any { it.contains("还是要用") })
        val now = System.currentTimeMillis()
        val lock = JSONObject().put("id", "s1").put("kind", "focus").put("title", "背单词").put("until", now + 600_000)
            .put("allow", JSONArray()).put("strict", true)
        assertTrue(open(Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("kind", "lock")
            .putExtra("lock", lock.toString())).any { it.contains("专注中") })
        assertTrue(open(Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.android.settings").putExtra("kind", "protect")
            .putExtra("lock", lock.toString())).any { it.contains("先别关掉守护") })
    }

    private fun book() = RuleBook.use(java.io.File("../../assets/rulebook.json").readText())

    @Test
    fun ruleBookHoldsAllThousandTips() {
        book()
        val rules = RuleBook.parse(java.io.File("../../assets/rulebook.json").readText())
        val all = rules.values.flatMap { it.tips.toList() }
        assertEquals(1000, all.size)
        assertEquals((0 until 1000).toSet(), all.toSet())
        assertTrue(rules.size >= 25)
        listOf("adult", "scroll", "night", "taskFirst", "pickup", "boredom", "session", "meet").forEach { assertNotNull(it, rules[it]) }
        assertEquals("night", RuleBook.forKind("lock", "schedule", "睡觉"))
        assertEquals("meet", RuleBook.forKind("lock", "meet", ""))
        assertEquals("session", RuleBook.forKind("lock", "focus", "背单词"))
        assertEquals("open", RuleBook.forKind("open"))
        // 每触发一次往后翻一条
        RuleBook.advance(ctx, "night")
        val a = RuleBook.tipIndex(ctx, "night", 0)
        RuleBook.advance(ctx, "night")
        val b = RuleBook.tipIndex(ctx, "night", 0)
        assertNotNull(a)
        assertTrue(a != b)
        // 数字换成你设的
        val conf = JSONObject().put("rules", JSONObject().put("scroll", JSONObject().put("wait", 10)))
        assertTrue(RuleBook.describe(ctx, conf, "scroll").contains("连续刷 10 分钟"))
        assertFalse(RuleBook.on(JSONObject().put("rules", JSONObject().put("move", JSONObject().put("on", false))), "move"))
    }

    private fun sig(
        cat: String, minute: Int, streak: Int = 0, opening: Boolean = false, screen: Int = 0, pickups: Int = 0,
        switches: Int = 0, quick: Int = 0, behind: Boolean = false, mood: Boolean = false, returned: Int = -1,
    ) = RuleEngine.Sig(
        pkg = "x", cat = cat, opening = opening, minute = minute, sleep = 23 * 60 + 30, wake = 7 * 60, untilWake = 123L,
        prime = RuleEngine.primeRanges("晚上"), streak = { streak }, screen = screen, pickups30 = pickups, switches5 = switches,
        quick20 = quick, behind = behind, moodLow = mood, returnedMin = returned,
    )

    private fun top(s: RuleEngine.Sig, off: Set<String> = emptySet(), params: Map<String, Int> = emptyMap()): RuleEngine.Hit? =
        RuleEngine.evaluate(s, { it !in off }, { id, k, d -> params["$id.$k"] ?: d }).firstOrNull()

    @Test
    fun brainScienceRulesFireInTheRightSituations() {
        val t1500 = 15 * 60
        // 深夜：先写理由，刷够 20 分钟就休息到起床
        assertEquals("night" to "reason", top(sig("shortvideo", 30, streak = 5))!!.let { it.rule to it.act })
        top(sig("shortvideo", 30, streak = 25))!!.let { assertEquals("rest", it.act); assertEquals(123L, it.until) }
        assertEquals("reason", top(sig("shortvideo", 30, streak = 25), params = mapOf("night.lock" to 0))!!.act)
        // 无限滚动
        assertNull(top(sig("shortvideo", t1500, streak = 10)))
        assertEquals("scroll" to "wait", top(sig("shortvideo", t1500, streak = 16))!!.let { it.rule to it.act })
        assertEquals("scroll" to "reason", top(sig("feed", t1500, streak = 31))!!.let { it.rule to it.act })
        assertEquals("wait", top(sig("shortvideo", t1500, streak = 11), params = mapOf("scroll.wait" to 10))!!.act)
        assertNull(top(sig("shortvideo", t1500, streak = 16), off = setOf("scroll")))
        // 学久了提醒歇一下（学习不会被拦）
        assertEquals("studyBreak" to "nudge", top(sig("study", t1500, streak = 95))!!.let { it.rule to it.act })
        assertNull(top(sig("study", t1500, streak = 30)))
        // 起床先别刷
        assertEquals("morning", top(sig("shortvideo", 7 * 60 + 20, opening = true))!!.rule)
        // 任务落后
        assertEquals("taskFirst" to "wait", top(sig("game", t1500, streak = 12, behind = true))!!.let { it.rule to it.act })
        // 频繁拿起手机、无聊回头刷、刚放行又回来（打开那一刻）
        assertEquals("pickup", top(sig("shortvideo", t1500, opening = true, pickups = 12))!!.rule)
        assertEquals("boredom", top(sig("shortvideo", t1500, opening = true, quick = 3))!!.rule)
        assertEquals("relapse" to "reason", top(sig("shortvideo", t1500, opening = true, returned = 3))!!.let { it.rule to it.act })
        assertNull(top(sig("shortvideo", t1500, opening = true, returned = 20)))
        // 坐太久、来回切换、心情低落、精力最好的时段
        assertEquals("move", top(sig("chat", t1500, screen = 50))!!.rule)
        assertEquals("switch", top(sig("chat", t1500, switches = 14))!!.rule)
        assertEquals("mood", top(sig("shortvideo", 10 * 60, streak = 15, mood = true), off = setOf("scroll", "compare"))!!.rule)
        assertEquals("prime", top(sig("game", 20 * 60, streak = 12))!!.rule)
        // 睡前一小时
        assertEquals("windDown", top(sig("game", 23 * 60, streak = 12), off = setOf("prime"))!!.rule)
        // 松紧模式限制最重到哪一步
        assertEquals("wait", RuleEngine.cap("rest", "night", "loose"))
        assertEquals("rest", RuleEngine.cap("rest", "night", "normal"))
        assertEquals("reason", RuleEngine.cap("lock", "scroll", "normal"))
        assertEquals("wait", RuleEngine.cap("reason", "scroll", "loose"))
        // 跨过半夜的时间段
        assertTrue(RuleEngine.inWindow(30, 23 * 60 + 30, 7 * 60))
        assertFalse(RuleEngine.inWindow(12 * 60, 23 * 60 + 30, 7 * 60))
        assertEquals(23 * 60 + 30, RuleEngine.parseHm("23:30"))
    }

    @Test
    fun selfTestListsEveryCheck() {
        book()
        val r = SelfTest.run(ctx, null)
        val items = r.getJSONArray("items")
        val ids = (0 until items.length()).map { items.getJSONObject(it).getString("id") }
        listOf("accessibility", "overlay", "battery", "usage", "notify", "screenshot", "nsfw", "rules", "brain", "config").forEach {
            assertTrue("体检里要有 $it", it in ids)
        }
        assertFalse("没打开无障碍，要标出来", items.getJSONObject(ids.indexOf("accessibility")).getBoolean("ok"))
        assertTrue(r.getString("device").isNotEmpty())
        assertTrue(SelfTest.brandTip("Xiaomi").contains("小米"))
        assertTrue(SelfTest.brandTip("HONOR").contains("荣耀"))
        assertTrue(SelfTest.brandTip("vivo").contains("vivo"))
    }

    @Test
    fun pomodoroLocksOnlyDuringFocus() {
        val now = System.currentTimeMillis()
        fun cfg(start: Long) = JSONObject().put("session", JSONObject().put("id", "p1").put("kind", "focus").put("title", "背单词")
            .put("start", start).put("end", start + 115 * 60_000L).put("allow", JSONArray()).put("strict", false)
            .put("work", 25).put("rest", 5).put("rounds", 4)).toString()
        st.setConfig(cfg(now - 10 * 60_000L))
        val l = st.activeLock()
        assertNotNull("第 1 轮专注中，要锁", l)
        assertEquals(1, l!!.optInt("round"))
        assertEquals(now - 10 * 60_000L + 25 * 60_000L, l.optLong("until"))
        st.setConfig(cfg(now - 27 * 60_000L))
        assertNull("第 1 轮的休息时间，不锁", st.activeLock())
        st.setConfig(cfg(now - 31 * 60_000L))
        assertEquals(2, st.activeLock()!!.optInt("round"))
    }

    @Test
    fun goalProgressIsRecomputedFromTheClock() {
        val today = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date())
        val tasks = JSONArray()
            .put(JSONObject().put("time", "00:00").put("title", "背单词").put("done", false).put("skip", false))
            .put(JSONObject().put("time", "23:59").put("title", "复盘").put("done", false).put("skip", false))
            .put(JSONObject().put("time", "08:00").put("title", "早读").put("done", true).put("skip", false))
        st.setConfig(JSONObject().put("goal", JSONObject().put("title", "学英语").put("behind", false).put("date", today).put("tasks", tasks)).toString())
        val g = st.goal()
        assertTrue("00:00 的任务没做，就算落后", g.optBoolean("behind"))
        assertEquals(1, g.optInt("todayDone"))
        assertEquals(3, g.optInt("todayTotal"))
        assertEquals("00:00 背单词", g.optString("nextTask"))
        // 过了半夜，昨天的任务不算
        st.setConfig(JSONObject().put("goal", JSONObject().put("title", "学英语").put("date", "2000-01-01").put("tasks", tasks)).toString())
        assertEquals(0, st.goal().optInt("todayTotal"))
        assertFalse(st.goal().optBoolean("behind"))
    }

    @Test
    fun widgetShowsProgressAndCountdown() {
        val today = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date())
        val conf = JSONObject().put("countdowns", JSONArray()
            .put(JSONObject().put("title", "四级考试").put("date", "2027-06-12"))
            .put(JSONObject().put("title", "期末").put("date", "2027-01-10")))
        assertEquals("离「期末」还有 25 天", BenwoWidget.countdownText(conf, "2026-12-16"))
        assertEquals("今天就是「期末」", BenwoWidget.countdownText(conf, "2027-01-10"))
        assertEquals("离「四级考试」还有 152 天", BenwoWidget.countdownText(conf, "2027-01-11"))
        assertEquals("", BenwoWidget.countdownText(JSONObject(), today))
        val tasks = JSONArray().put(JSONObject().put("time", "23:59").put("title", "背单词").put("done", false))
        st.setConfig(JSONObject().put("goal", JSONObject().put("title", "学英语").put("date", today).put("tasks", tasks)).put("countdowns", JSONArray()).toString())
        val m = android.appwidget.AppWidgetManager.getInstance(ctx)
        val id = org.robolectric.Shadows.shadowOf(m).createWidget(BenwoWidget::class.java, R.layout.benwo_widget)
        BenwoWidget.refresh(ctx)
        val v = org.robolectric.Shadows.shadowOf(m).getViewFor(id)
        assertEquals("今天 0/1", v.findViewById<TextView>(R.id.w_progress).text.toString())
        assertEquals("下一个：23:59 背单词", v.findViewById<TextView>(R.id.w_next).text.toString())
    }

    @Test
    fun pickupsAndReturnsAreCounted() {
        repeat(3) { st.addPickup() }
        assertEquals(3, st.pickups(30))
        assertEquals(-1, st.returnedMinutes("x"))
        st.allow("x", 0)
        assertEquals(0, st.returnedMinutes("x"))
        st.block("y", 15)
        assertTrue(st.blockedUntil("y") > System.currentTimeMillis())
    }

    @Test
    fun remindersDoNotCrash() {
        st.setConfig(JSONObject().put("remind", JSONObject().put("reviewAt", "00:00").put("retestDue", "2000-01-01")
            .put("habits", JSONArray().put(JSONObject().put("id", "h1").put("name", "背单词").put("time", "00:00").put("done", false)))).toString())
        Notifier.tick(ctx)
        assertTrue(st.notifiedToday("review"))
        assertTrue(st.notifiedToday("habit_h1"))
    }
}
