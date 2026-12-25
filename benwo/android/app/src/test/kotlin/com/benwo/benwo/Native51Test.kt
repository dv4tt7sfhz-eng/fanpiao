package com.benwo.benwo

import android.app.Application
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import android.content.Intent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import org.junit.After
import org.robolectric.Robolectric
import org.robolectric.shadows.ShadowLooper
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** 5.1 要接的事：当天的任务、第一步、到点提醒、「值吗」、删除记录 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class Native51Test {
    private lateinit var ctx: Application
    private lateinit var st: GuardStore

    @Before
    fun setUp() {
        ctx = RuntimeEnvironment.getApplication()
        for (n in listOf("benwo_roads", "benwo_guard")) ctx.getSharedPreferences(n, Context.MODE_PRIVATE).edit().clear().commit()
        RoadStore.forget()
        // 别的测试留下的「换路页正盖着」
        for (c in listOf(RoadActivity.cover, InterceptActivity.cover)) { c.on = false; c.since = -10_000L; c.left = -10_000L }
        RoadActivity.called = -10_000L
        st = GuardStore(ctx)
        st.setConfig(JSONObject().put("profile", awake()).toString())
    }

    /** 睡觉时间放在现在以外，免得半夜跑测试时结果不一样 */
    private fun awake(): JSONObject {
        val h = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
        return JSONObject().put("sleep", "%02d:00".format((h + 8) % 24)).put("wake", "%02d:00".format((h + 10) % 24))
    }

    /** 某天某时刻（本地时间） */
    private fun at(s: String) = SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US).parse(s)!!.time

    private fun task(id: String, title: String, time: String, done: Boolean = false, cue: String = "", min: Int = 0) =
        JSONObject().put("id", id).put("t", title).put("at", time).put("done", done).put("cue", cue).put("min", min)

    private fun day(date: String, vararg t: JSONObject) = JSONObject().put("date", date).put("tasks", JSONArray().also { a -> t.forEach { a.put(it) } })

    private fun config(vararg days: JSONObject, extra: JSONObject.() -> Unit = {}) {
        val g = JSONObject().put("title", "英语").put("days", JSONArray().also { a -> days.forEach { a.put(it) } })
        st.setConfig(JSONObject().put("goal", g).apply(extra).toString())
    }

    @Test
    fun todayIsPickedByTodaysDateAndComputedNow() {
        // 早上没打开过本我：推送是前一天的，里面带着今天
        config(
            day("2026-03-01", task("a", "昨天的", "08:00")),
            day("2026-03-02", task("b", "跑步", "07:00", done = true), task("c", "背 10 个单词", "19:30"), task("d", "整理", "")),
        )
        val g = st.goal(at("2026-03-02 09:00"))
        assertEquals("19:30 背 10 个单词", g.getString("nextTask"))
        assertFalse("做完的不算过点", g.getBoolean("behind"))
        assertEquals(1, g.getInt("todayDone"))
        assertEquals(3, g.getInt("todayTotal"))
        assertTrue(st.goal(at("2026-03-02 20:00")).getBoolean("behind"))
        assertEquals("推送里没有的那天，不拿别天的顶", "", st.goal(at("2026-03-05 09:00")).getString("nextTask"))
    }

    @Test
    fun settingsSavedBy50StillWork() {
        val t = JSONArray().put(JSONObject().put("time", "07:00").put("title", "跳过的").put("skip", true))
            .put(JSONObject().put("time", "19:30").put("title", "背单词").put("done", false))
        st.setConfig(JSONObject().put("goal", JSONObject().put("date", "2026-03-02").put("tasks", t)).toString())
        val g = st.goal(at("2026-03-02 20:00"))
        assertEquals("19:30 背单词", g.getString("nextTask"))
        assertTrue(g.getBoolean("behind"))
        assertEquals("", st.goal(at("2026-03-03 20:00")).getString("nextTask"))
    }

    private var page: org.robolectric.android.controller.ActivityController<RoadActivity>? = null

    private fun open(road: String, why: String = ""): RoadActivity {
        RoadActivity.fast = true
        RoadStore.edit(ctx) { s ->
            val now = System.currentTimeMillis()
            s.started = now - 5 * Roads.DAY
            s.buildAt = now - 2 * Roads.DAY
            s.roads.values.forEach { it.stage = Roads.BUILD; it.stageAt = now - 2 * Roads.DAY }
        }
        page = Robolectric.buildActivity(RoadActivity::class.java, Intent(ctx, RoadActivity::class.java)
            .putExtra("mode", "gate").putExtra("road", road).putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("why", why)).setup()
        idle()
        return page!!.get()
    }

    @After
    fun tearDown() {
        page?.let { if (!it.get().isDestroyed) it.pause().stop().destroy() }
        RoadActivity.fast = false
    }

    private fun idle() = ShadowLooper.shadowMainLooper().idle()
    private fun views(v: View): List<View> = listOf(v) + if (v is ViewGroup) (0 until v.childCount).flatMap { views(v.getChildAt(it)) } else emptyList()
    private fun texts(a: RoadActivity) = views(a.window.decorView).filterIsInstance<TextView>().map { it.text.toString() }
    private fun button(a: RoadActivity, s: String) = views(a.window.decorView).first { it.isClickable && (it.contentDescription == s || (it as? TextView)?.text?.toString() == s) }
    private fun tap(a: RoadActivity, s: String) { button(a, s).performClick(); idle() }

    @Test
    fun askPageShowsTheNextThingAndWhyItCameOut() {
        config(day(GuardStore.today(), task("c", "背 10 个单词", "23:59")))
        val t = texts(open(Roads.BORED, "手机拿起放下好几次了"))
        assertTrue("$t", t.contains("下一件：23:59 背 10 个单词"))
        assertTrue("$t", t.contains("现在出来是因为：手机拿起放下好几次了"))
    }

    @Test
    fun guardHandsTheReasonToThePage() {
        RoadStore.edit(ctx) { s -> s.started = System.currentTimeMillis() - 5 * Roads.DAY; s.buildAt = 1; s.roads.values.forEach { it.stage = Roads.BUILD } }
        RoadActivity.called = -10_000L
        val g = Robolectric.setupService(GuardService::class.java)
        val e = android.view.accessibility.AccessibilityEvent.obtain(android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED)
        e.packageName = "com.ss.android.ugc.aweme"
        g.onAccessibilityEvent(e)
        idle()
        val i = org.robolectric.Shadows.shadowOf(ctx).nextStartedActivity
        g.onDestroy()
        assertFalse(i!!.getStringExtra("why").isNullOrEmpty())
    }

    @Test
    fun firstStepIsKeptUntilTheAppTakesIt() {
        RoadStore.op(ctx, JSONObject().put("op", "first").put("text", "  打开文档\n第二行"), 5_000L)
        val v = RoadStore.view(ctx).getJSONObject("firstStep")
        assertEquals("打开文档", v.getString("text"))
        assertEquals(5_000L, v.getLong("t"))
        RoadStore.op(ctx, JSONObject().put("op", "stepTaken").put("t", 4_999L))
        assertNotNull("时间对不上的不收", RoadStore.firstStep(ctx))
        assertEquals("", RoadStore.op(ctx, JSONObject().put("op", "stepTaken").put("t", 5_000L)))
        assertTrue(RoadStore.view(ctx).isNull("firstStep"))
    }

    @Test
    fun adultMinutesNeverLeaveThePhone() {
        val server = java.net.ServerSocket(0, 1, java.net.InetAddress.getByName("127.0.0.1"))
        var sent = ""
        val t = Thread {
            server.accept().use { c ->
                val input = c.getInputStream()
                var head = ""
                while (!head.endsWith("\r\n\r\n")) head += input.read().toChar()
                val n = Regex("(?i)content-length: (\\d+)").find(head)!!.groupValues[1].toInt()
                val body = ByteArray(n)
                var got = 0
                while (got < n) got += input.read(body, got, n - got)
                sent = String(body, Charsets.UTF_8)
                val reply = JSONObject().put("choices", JSONArray().put(JSONObject().put("message", JSONObject().put("content", "{}")))).toString().toByteArray()
                c.getOutputStream().write("HTTP/1.1 200 OK\r\nContent-Length: ${reply.size}\r\nConnection: close\r\n\r\n".toByteArray() + reply)
            }
        }.apply { start() }
        st.setConfig(JSONObject().put("llm", JSONObject().put("baseUrl", "http://127.0.0.1:${server.localPort}").put("apiKey", "k").put("model", "m")).toString())
        st.addUsage("com.android.chrome", "adult", 600)
        st.addUsage("com.youdao.dict", "study", 600)
        Analyzer.run(ctx)
        t.join(5000)
        server.close()
        assertTrue(sent, sent.contains("学习"))
        assertFalse(sent, sent.contains("成人"))
    }

    private fun tighten(road: String, stage: Int, paused: Boolean = false) = RoadStore.edit(ctx) { s ->
        s.road(road).stage = stage
        s.road(road).paused = paused
    }

    @Test
    fun changingTheReasonNeverLoosensTheDoor() {
        for (paused in listOf(false, true)) {
            val a = open(Roads.BORED)
            tighten(Roads.BORED, Roads.HOLD)
            tighten(Roads.TIRED, Roads.BUILD, paused)
            tap(a, texts(a).first { it.startsWith("我猜你") })
            tap(a, "累")
            val t = texts(a)
            assertFalse("改到累的路（停着=$paused）：$t", a.isFinishing)
            assertTrue("$t", t.contains("听 1 分钟雨声"))
            assertFalse("$t", t.contains("还是进去"))
            assertTrue("$t", t.any { it.contains("打不开") })
            tearDown()
            RoadStore.forget()
            ctx.getSharedPreferences("benwo_roads", Context.MODE_PRIVATE).edit().clear().commit()
        }
    }

    @Test
    fun learnedReasonCannotMakeATightDoorLoose() {
        val now = System.currentTimeMillis()
        val s = Roads.State()
        s.roads.values.forEach { it.stage = Roads.BUILD }
        s.road(Roads.BORED).stage = Roads.HOLD
        val sig = Roads.Sig(12 * 60)
        Roads.correct(s, sig, Roads.BORED, Roads.TIRED)
        val g = Roads.recognise(s, sig, now)
        assertEquals(Roads.TIRED, g.road)
        assertEquals(Roads.HOLD, Roads.gate(s, g.road, now, listOf(g.natural))!!.stage)
        s.road(Roads.TIRED).paused = true
        assertEquals(2, Roads.gate(s, g.road, now, listOf(g.natural))!!.enter)
        s.road(Roads.BORED).paused = true
        assertNull("两条都停着才放行", Roads.gate(s, g.road, now, listOf(g.natural)))
    }

    @Test
    fun guardHoldsTheDoorWhenTheLearnedRoadIsPaused() {
        RoadStore.edit(ctx) { s ->
            s.started = System.currentTimeMillis() - 5 * Roads.DAY; s.buildAt = 1
            s.roads.values.forEach { it.stage = Roads.BUILD }
            s.road(Roads.TIRED).paused = true
            // 各种时段都当成改过
            for (b in 0..5) for (z in 0..1) for (p in 0..1) s.fixes["${b}_${z}_$p"] = Roads.TIRED
        }
        RoadActivity.called = -10_000L
        val g = Robolectric.setupService(GuardService::class.java)
        val e = android.view.accessibility.AccessibilityEvent.obtain(android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED)
        e.packageName = "com.ss.android.ugc.aweme"
        g.onAccessibilityEvent(e)
        idle()
        val i = org.robolectric.Shadows.shadowOf(ctx).nextStartedActivity
        g.onDestroy()
        assertNotNull("学到的路停着，本来的路没停：照样出来", i)
    }

    @Test
    fun siteListReadsTheAddressBar() {
        assertEquals("web:douyin", Sites.match("www.douyin.com/video/1")!!.id)
        assertEquals("web:bili", Sites.match("https://m.bilibili.com")!!.id)
        assertEquals("web:tieba", Sites.match("tieba.baidu.com/f?kw=a")!!.id)
        for (s in listOf("怎么卸载 douyin.com", "搜索或输入网址", "notdouyin.com", "www.baidu.com/s?wd=douyin.com", "")) assertNull(s, Sites.match(s))
    }

    @Test
    fun douyinInTheBrowserGetsTheRoadPage() {
        val chrome = "com.android.chrome"
        RoadStore.edit(ctx) { s -> s.started = System.currentTimeMillis() - 5 * Roads.DAY; s.buildAt = System.currentTimeMillis() - Roads.DAY; s.roads.values.forEach { it.stage = Roads.BUILD } }
        val g = Robolectric.setupService(GuardService::class.java)
        var url = "搜索或输入网址"
        g.addressOf = { url }
        fun fire(type: Int) {
            val e = android.view.accessibility.AccessibilityEvent.obtain(type)
            e.packageName = chrome
            g.onAccessibilityEvent(e)
            ShadowLooper.shadowMainLooper().idleFor(java.time.Duration.ofSeconds(1))
        }
        val next = { org.robolectric.Shadows.shadowOf(ctx).nextStartedActivity }
        fire(android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED)
        assertNull("浏览器本身不拦", next())
        url = "douyin.com"
        fire(android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED)
        val i = next()
        assertNotNull("打开抖音网页版要出来", i)
        assertEquals("web:douyin", i!!.getStringExtra("pkg"))
        // 放行 10 分钟只给这个网站
        st.allow("web:douyin", 10)
        RoadActivity.called = -10_000L
        fire(android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED)
        assertNull(next())
        url = "xiaohongshu.com"
        fire(android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED)
        assertEquals("web:xhs", next()?.getStringExtra("pkg"))
        g.onDestroy()
    }
}
