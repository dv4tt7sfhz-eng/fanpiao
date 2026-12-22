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
        ctx.getSharedPreferences("benwo_roads", Context.MODE_PRIVATE).edit().clear().commit()
        RoadStore.forget()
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
        val junk = RuleEngine.JUNK
        assertEquals(2, st.streakOf(junk))
        st.addUsage("com.tencent.mm", "other", 30)
        st.recat("com.tencent.mm", "other", "shortvideo", 30)
        assertEquals("视频号算进短视频以后，连续刷的时间也接上了", 2, st.streakOf(junk))
        st.addUsage("com.youdao.dict", "study", 30)
        assertEquals("学了一会儿，连续就断了", 0, st.streakOf(junk))
    }

    @Test
    fun blockedPagesConfig() {
        st.setConfig(JSONObject().put("pages", JSONArray().put(JSONObject().put("pkg", "com.tencent.mm").put("word", "视频号"))).toString())
        assertEquals(listOf("视频号"), st.pageRules("com.tencent.mm"))
        assertTrue(st.pageRules("com.ss.android.ugc.aweme").isEmpty())
    }

    @Test
    fun brainAnswerParsing() {
        val full = BrainCore.normDecision(BrainCore.parseJson("""{"doing":"在抖音刷视频","cat":"shortvideo"}"""))
        assertEquals("shortvideo", full.optString("cat"))
        assertEquals("大脑只看，不决定拦不拦", "none", full.optString("action"))
        // 小模型偶尔没写完、或者在后面带出多余的符号
        val cut = BrainCore.parseJson("""{ "doing": "在微信聊作业", "cat": "chat" """ + "\n  \n  ")
        assertEquals("chat", cut.optString("cat"))
        assertEquals("好的，请先看完视频", BrainCore.clean("好的，请先看完视频'}<tool_call|># 思考过程"))
        // 色情内容一律先离开；不认识的类别当作其他
        assertEquals("lock", BrainCore.normDecision(JSONObject().put("cat", "adult")).optString("action"))
        assertEquals("other", BrainCore.normDecision(JSONObject().put("cat", "xxx")).optString("cat"))
    }

    @Test
    fun rainSoundsLikeRainAndNeverClips() {
        val rate = 44100
        val rnd = kotlin.random.Random(7)
        val rain = Rain(rate, rnd)
        var peak = 0.0
        var sum = 0.0
        val n = rate * 20
        repeat(n) {
            val v = rain.next(rnd.nextDouble() * 2 - 1)
            peak = maxOf(peak, Math.abs(v))
            sum += v * v
        }
        val rms = Math.sqrt(sum / n)
        assertTrue("最响的一下不能破音：$peak", peak < 1.0)
        assertTrue("不能小到听不见，也不能一直很响：$rms", rms in 0.03..0.35)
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
        st.setConfig(JSONObject().put("labels", JSONObject().put("com.ss.android.ugc.aweme", "抖音")).toString())
        book()
        fun intent(kind: String, say: String = "") = Intent(ctx, InterceptActivity::class.java)
            .putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("kind", kind).putExtra("say", say)
        val adult = open(intent("adult", "画面识别"))
        assertTrue(adult.any { it.contains("先离开这里") })
        assertTrue("聊天 App 误判时，等 10 秒能回去", adult.any { it.contains("再等 10 秒") })
        st.block("com.ss.android.ugc.aweme", 15)
        val blocked = open(intent("adult", "画面识别"))
        assertTrue(blocked.any { it.contains("以后才能再打开") })
        assertFalse("封住的时候没有回去的按钮", blocked.any { it.contains("再等") })
        val guard = open(intent("guard").putExtra("rule", "protect"))
        assertTrue(guard.any { it.contains("我确定要关掉守护") })
        assertFalse(st.guardOpen())
        st.openGuard(5)
        assertTrue(st.guardOpen())
        assertFalse(BenwoAdmin.active(ctx))
        val lock = JSONObject().put("id", "s1").put("kind", "focus").put("title", "背单词").put("until", System.currentTimeMillis() + 600_000)
            .put("allow", JSONArray()).put("strict", true)
        assertTrue(open(Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("kind", "lock")
            .putExtra("lock", lock.toString())).any { it.contains("专注中") })
        assertTrue(open(Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.android.settings").putExtra("kind", "protect")
            .putExtra("lock", lock.toString())).any { it.contains("先放一放") })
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

    @Test
    fun timeWindows() {
        assertTrue(RuleEngine.inWindow(30, 23 * 60 + 30, 7 * 60))
        assertFalse(RuleEngine.inWindow(12 * 60, 23 * 60 + 30, 7 * 60))
        assertEquals(23 * 60 + 30, RuleEngine.parseHm("23:30"))
        assertNull(RuleEngine.parseHm("25:99"))
    }

    @Test
    fun selfTestListsEveryCheck() {
        book()
        val r = SelfTest.run(ctx, null)
        val items = r.getJSONArray("items")
        val ids = (0 until items.length()).map { items.getJSONObject(it).getString("id") }
        listOf("accessibility", "overlay", "battery", "usage", "notify", "screenshot", "nsfw", "roads", "gate", "brain", "config").forEach {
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
    fun widgetShowsThreeRoads() {
        val m = android.appwidget.AppWidgetManager.getInstance(ctx)
        val id = org.robolectric.Shadows.shadowOf(m).createWidget(BenwoWidget::class.java, R.layout.benwo_widget)
        BenwoWidget.refresh(ctx)
        val v = org.robolectric.Shadows.shadowOf(m).getViewFor(id)
        assertEquals("听雨声", v.findViewById<TextView>(R.id.w_tired).text.toString())
        assertEquals("读书", v.findViewById<TextView>(R.id.w_bored).text.toString())
        assertEquals("只写开头", v.findViewById<TextView>(R.id.w_avoid).text.toString())
        assertTrue(v.findViewById<TextView>(R.id.w_line).text.isNotEmpty())
    }

    @Test
    fun pickupsAreCounted() {
        repeat(3) { st.addPickup() }
        assertEquals(3, st.pickups(30))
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
