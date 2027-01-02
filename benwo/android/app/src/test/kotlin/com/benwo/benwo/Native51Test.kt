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
        for (n in listOf("benwo_roads", "benwo_roads_ok", "benwo_guard")) ctx.getSharedPreferences(n, Context.MODE_PRIVATE).edit().clear().commit()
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

    // ---------------- 计划到点提醒 ----------------

    private val nm get() = org.robolectric.Shadows.shadowOf(ctx.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager)
    private val alarms get() = org.robolectric.Shadows.shadowOf(ctx.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager)
    private fun night(extra: JSONObject.() -> Unit = {}): JSONObject.() -> Unit = { put("profile", JSONObject().put("sleep", "23:00").put("wake", "07:00")); extra() }

    @Test
    fun planRingsOnceAtItsTimeAndArmsTheNext() {
        org.robolectric.Shadows.shadowOf(ctx).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        config(
            day("2026-03-02", task("a", "跑步", "08:00", cue = "吃完早饭"), task("b", "背 10 个单词", "19:30", min = 10), task("c", "整理", "")),
            day("2026-03-03", task("d", "写作业", "09:00")), extra = night(),
        )
        // 还没到：只定好闹钟
        PlanBell.run(ctx, at("2026-03-02 07:30"))
        assertEquals(0, nm.size())
        assertEquals(at("2026-03-02 08:00"), alarms.scheduledAlarms.single().triggerAtMs)
        // 到点：响一次，叫两遍也只响一次；下一次是晚上那件
        PlanBell.run(ctx, at("2026-03-02 08:00"))
        PlanBell.run(ctx, at("2026-03-02 08:01"))
        assertEquals(1, nm.size())
        val n = nm.getNotification(PlanBell.idOf("2026-03-02|a"))
        assertEquals("该跑步了", n.extras.getString(android.app.Notification.EXTRA_TITLE))
        assertEquals("吃完早饭", n.extras.getCharSequence(android.app.Notification.EXTRA_TEXT).toString())
        assertEquals("focus:a", org.robolectric.Shadows.shadowOf(n.contentIntent).savedIntent.getStringExtra("route"))
        assertEquals(at("2026-03-02 19:30"), alarms.scheduledAlarms.single().triggerAtMs)
        // 晚上那件响完，下一次是明天
        PlanBell.run(ctx, at("2026-03-02 19:31"))
        assertEquals("10 分钟就好。", nm.getNotification(PlanBell.idOf("2026-03-02|b")).extras.getCharSequence(android.app.Notification.EXTRA_TEXT).toString())
        assertEquals("睡着的平板也要叫得醒：晚上复盘搭同一个闹钟", at("2026-03-02 21:30"), alarms.scheduledAlarms.single().triggerAtMs)
        PlanBell.run(ctx, at("2026-03-02 21:31"))
        assertEquals(at("2026-03-03 09:00"), alarms.scheduledAlarms.single().triggerAtMs)
    }

    @Test
    fun planRingsAgainWhenMovedLater() {
        org.robolectric.Shadows.shadowOf(ctx).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        config(day("2026-03-02", task("a", "跑步", "08:00")), extra = night())
        PlanBell.run(ctx, at("2026-03-02 08:00"))
        config(day("2026-03-02", task("a", "跑步", "16:00")), extra = night())
        PlanBell.run(ctx, at("2026-03-02 08:10"))
        assertEquals(at("2026-03-02 16:00"), alarms.scheduledAlarms.single().triggerAtMs)
        assertEquals("挪到下午，下午再叫一次", 1, PlanBell.look(st, at("2026-03-02 16:00")).due.size)
        PlanBell.run(ctx, at("2026-03-02 16:00"))
        assertEquals("新的盖掉旧的，不攒两条", 1, nm.size())
    }

    @Test
    fun planStaysQuietWhenDoneAsleepOrTooLate() {
        config(day("2026-03-02", task("a", "做完的", "08:00", done = true), task("b", "睡觉时间里的", "23:30"), task("c", "早上的", "09:00")), extra = night())
        val l = PlanBell.look(st, at("2026-03-02 07:30"))
        assertTrue(l.due.isEmpty())
        assertEquals(at("2026-03-02 09:00"), l.next)
        assertEquals("晚了 30 分钟以内补上", listOf("c"), PlanBell.look(st, at("2026-03-02 09:29")).due.map { it.taskId })
        assertTrue("晚太久就不补了", PlanBell.look(st, at("2026-03-02 09:31")).due.isEmpty())
        assertEquals("后面没有了", 0L, PlanBell.look(st, at("2026-03-02 09:31")).next)
    }

    @Test
    fun planSkipsTheOneYouJustFocusedOn() {
        config(day("2026-03-02", task("a", "跑步", "10:00"), task("b", "背单词", "10:05")), extra = night {
            put("session", JSONObject().put("id", "f9").put("taskId", "a").put("start", at("2026-03-02 09:50")).put("end", at("2026-03-02 10:10")))
        })
        assertEquals("刚专注完的就是它，不再叫", listOf("b"), PlanBell.look(st, at("2026-03-02 10:10")).due.map { it.taskId })
    }

    @Test
    fun planRingsAtTheHourHePickedHimself() {
        config(day("2026-03-02", task("a", "跑步", "06:00").put("own", true), task("b", "排出来的", "06:05")), extra = night())
        assertEquals("自己定在起床前的照样叫，排出来的不叫", listOf("a"), PlanBell.look(st, at("2026-03-02 06:06")).due.map { it.taskId })
    }

    @Test
    fun planWaitsUntilFocusIsOver() {
        fun with(end: String) = config(day("2026-03-02", task("a", "跑步", "10:00")), extra = night {
            put("session", JSONObject().put("id", "f1").put("start", at("2026-03-02 09:40")).put("end", at("2026-03-02 $end")))
        })
        with("10:20")
        val l = PlanBell.look(st, at("2026-03-02 10:00"))
        assertTrue("专注的时候不响", l.due.isEmpty())
        assertEquals("专注完再看", at("2026-03-02 10:20"), l.next)
        assertEquals(1, PlanBell.look(st, at("2026-03-02 10:20")).due.size)
        with("10:45")
        assertEquals("专注完已经晚太久了", 0L, PlanBell.look(st, at("2026-03-02 10:00")).next)
        st.endLock(JSONObject().put("id", "f1").put("kind", "focus"), "提前结束")
        assertEquals("提前结束了就照常响", 1, PlanBell.look(st, at("2026-03-02 10:01")).due.size)
    }

    @Test
    fun planIsNotMarkedWhenNotificationsAreOff() {
        config(day("2026-03-02", task("a", "跑步", "10:00")), extra = night())
        PlanBell.run(ctx, at("2026-03-02 10:00"))
        assertFalse("没响出来就不算响过", st.belled().has("2026-03-02|a|10:00"))
    }

    // ---------------- 别的提醒 ----------------

    private fun ymd(days: Int) = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(java.util.Date(System.currentTimeMillis() + days * 86_400_000L))
    private fun habit(id: String, doneOn: String, vararg days: Int) = JSONObject().put("id", id).put("name", id).put("cue", "").put("time", "00:00")
        .put("days", JSONArray().also { a -> days.forEach { a.put(it) } }).put("doneOn", doneOn)
    private fun remind(vararg h: JSONObject) = JSONObject().put("reviewAt", "").put("habits", JSONArray().also { a -> h.forEach { a.put(it) } })

    @Test
    fun habitsAreJudgedByTodayEvenIfTheListIsOld() {
        org.robolectric.Shadows.shadowOf(ctx).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        val dow = (java.util.Calendar.getInstance().get(java.util.Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        val all = intArrayOf(1, 2, 3, 4, 5, 6, 7)
        config(extra = { put("remind", remind(habit("昨天做完的", ymd(-1), *all), habit("今天做完的", ymd(0), *all), habit("今天不做的", "", dow % 7 + 1))) })
        Notifier.tick(ctx)
        assertEquals(1, nm.size())
        assertNotNull("昨天做完的，今天还是要叫", nm.getNotification(200))
    }

    @Test
    fun endedFocusStopsItsReminders() {
        org.robolectric.Shadows.shadowOf(ctx).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        val now = System.currentTimeMillis()
        fun focus(id: String) = config(extra = {
            put("remind", remind()); put("session", JSONObject().put("id", id).put("kind", "focus").put("start", now - 1_800_000L).put("end", now - 60_000L))
        })
        focus("f1")
        st.endLock(JSONObject().put("id", "f1").put("kind", "focus"), "提前结束")
        Notifier.tick(ctx)
        assertEquals("提前结束的，到了原来的时间不再说「专注结束了」", 0, nm.size())
        focus("f2")
        Notifier.tick(ctx)
        assertNotNull(nm.getNotification(103))
    }

    @Test
    fun focusEndWakesTheTablet() {
        val now = at("2026-03-02 10:00")
        config(extra = { put("remind", remind()); put("session", JSONObject().put("id", "f1").put("start", now - 60_000L).put("end", now + 45 * 60_000L)) })
        assertEquals(now + 45 * 60_000L, Notifier.next(st, now))
        st.endLock(JSONObject().put("id", "f1").put("kind", "focus"), "提前结束")
        assertEquals(0L, Notifier.next(st, now))
    }

    @Test
    fun turningTheClockBackDoesNotKeepTheDoorOpen() {
        st.allow("x", 30)
        assertTrue(st.isAllowed("x"))
        ctx.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE).edit().putLong("allow_x", System.currentTimeMillis() + 24 * 3_600_000L).commit()
        assertFalse("放行只剩一天：是把钟拨回去了", st.isAllowed("x"))
    }

    // ---------------- 拦截页横过来 ----------------

    private fun x(v: View): Int { var s = 0; var p: View? = v; while (p != null) { s += p.left; p = p.parent as? View }; return s }

    @Test
    @Config(qualifiers = "w1280dp-h800dp-land-mdpi")
    fun lockPageLeavesTheLeftToThePictureInLandscape() {
        val lock = JSONObject().put("id", "a").put("kind", "focus").put("title", "背单词").put("until", System.currentTimeMillis() + 600_000L)
        for (kind in listOf("lock", "adult", "guard")) {
            val c = Robolectric.buildActivity(InterceptActivity::class.java, Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("kind", kind).putExtra("lock", lock.toString())).setup()
            val d = c.get().window.decorView
            fun size(w: Int, h: Int) {
                d.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY))
                d.layout(0, 0, w, h)
            }
            fun words() = views(d).filterIsInstance<TextView>().filter { it.text.isNotEmpty() && it.visibility == View.VISIBLE }
            size(1280, 800)
            for (v in words()) {
                assertTrue("$kind「${v.text}」压着画面：${x(v)}", x(v) >= 1280 * 0.5)
                assertTrue("$kind「${v.text}」出了右边", x(v) + v.width <= 1280)
            }
            // 横着的手机：字还是够宽
            size(800, 360)
            assertTrue(words().maxOf { it.width } >= 400)
            assertTrue(words().all { x(it) + it.width <= 800 })
            // 竖过来：回到中间一栏
            size(800, 1280)
            val t = words().first()
            assertEquals("$kind 竖着要居中", 800 / 2f, x(t) + t.width / 2f, 2f)
            if (kind == "lock") {
                size(1280, 800)
                val b = views(d).filterIsInstance<TextView>().first { it.text == "回到本我" }
                var y = 0
                var p: View? = b
                while (p != null) { y += p.top; p = p.parent as? View }
                assertTrue("主按钮一打开就看得到：$y", y + b.height <= 800)
            }
            c.pause().stop().destroy()
        }
    }

    @Test
    fun statusBarTurnsDarkOnPaper() {
        val a = open(Roads.BORED)
        val c = a.window.insetsController!!
        val bit = android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
        assertEquals("画面上是白字", 0, c.systemBarsAppearance and bit)
        tap(a, "开始")
        assertEquals("纸上是黑字", bit, c.systemBarsAppearance and bit)
    }

    // ---------------- 5.2.1 ----------------

    @Test
    fun moneyAppsAreNeverRead() {
        assertTrue(GuardService.closedEyes(ctx, "com.eg.android.AlipayGphone"))
        assertFalse(GuardService.closedEyes(ctx, "com.ss.android.ugc.aweme"))
        val info = android.content.pm.PackageInfo().apply {
            packageName = "cn.bank.x"
            applicationInfo = android.content.pm.ApplicationInfo().apply { packageName = "cn.bank.x"; name = "x"; nonLocalizedLabel = "某某银行" }
        }
        org.robolectric.Shadows.shadowOf(ctx.packageManager).installPackage(info)
        assertTrue("名字里有「银行」", GuardService.closedEyes(ctx, "cn.bank.x"))
    }

    @Test
    fun whatYouWereDoingIsKeptTwoDays() {
        val h = 3_600_000L
        val now = System.currentTimeMillis()
        val old = JSONArray().put(JSONObject().put("t", now - 49 * h).put("doing", "前天")).put(JSONObject().put("t", now - 30 * h).put("doing", "昨天"))
        ctx.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE).edit().putString("brainLog", old.toString()).commit()
        st.addBrainLog(JSONObject().put("doing", "在聊天"))
        val a = JSONArray(ctx.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE).getString("brainLog", "[]"))
        assertEquals(listOf("昨天", "在聊天"), (0 until a.length()).map { a.getJSONObject(it).getString("doing") })
    }

    @Test
    fun deletingEverythingKeepsLocksButNoRecords() {
        val sp = ctx.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE)
        sp.edit().putString("brainLog", "[]").putString("usage", "{}").putString("why_a", "x").putLong("allow_a", 1L).putLong("block_a", 1L).commit()
        RoadStore.edit(ctx) { it.roads.values.forEach { r -> r.stage = Roads.BUILD }; Roads.record(it, Roads.BORED, Roads.SELF, "", System.currentTimeMillis()) }
        assertEquals("", RoadStore.op(ctx, JSONObject().put("op", "clear")))
        for (k in listOf("brainLog", "usage", "why_a")) assertFalse(k, sp.contains(k))
        for (k in listOf("allow_a", "block_a")) assertTrue(k, sp.contains(k))
        RoadStore.forget()
        assertTrue("备份里也没有旧记录", RoadStore.read(ctx) { x -> x.roads.values.all { it.hits.isEmpty() && it.stage == Roads.BUILD } })
    }

    @Test
    fun brokenRoadsFileComesBackFromTheSpare() {
        RoadStore.edit(ctx) { it.roads.values.forEach { r -> r.stage = Roads.BUILD } }
        RoadStore.forget()
        RoadStore.read(ctx) { it.started } // 打开一次，留下备份
        val sp = ctx.getSharedPreferences("benwo_roads", Context.MODE_PRIVATE)
        val good = sp.getString("state", "")!!
        sp.edit().putString("state", good.take(good.length / 2)).commit()
        RoadStore.forget()
        assertTrue("断了一半，不从头开始", RoadStore.read(ctx) { x -> x.roads.values.all { it.stage == Roads.BUILD } })
    }

    @Test
    fun onlyRealLessonsCountAsLearning() {
        for (t in listOf("高数 第3讲 极限的定义", "TCP协议详解", "Python 零基础入门教程", "英语四级真题精讲")) assertTrue(t, Learn.isStudy(t))
        for (t in listOf("大学生期末周现状", "学霸的一天 vlog", "笔记本电脑哪款好", "猫咪合集")) assertFalse(t, Learn.isStudy(t))
    }

    @Test
    fun roadPageHasAWayToJustLeave() {
        val a = open(Roads.BORED)
        tap(a, "不看了")
        assertTrue(a.isFinishing)
    }

    // ---------------- 5.3 救大脑 ----------------

    @Test
    fun saveBrainTakesBackWhatWasLetThrough() {
        st.allow("com.ss.android.ugc.aweme", 10, "还是进去")
        assertTrue(st.isAllowed("com.ss.android.ugc.aweme"))
        assertEquals("", RoadStore.op(ctx, JSONObject().put("op", "stopPass")))
        assertFalse(st.isAllowed("com.ss.android.ugc.aweme"))
    }

    @Test
    fun saveBrainLocksLikeFocus() {
        val now = System.currentTimeMillis()
        st.setConfig(JSONObject().put("profile", awake()).put("session", JSONObject().put("id", "s1").put("kind", "save").put("title", "救大脑").put("start", now).put("end", now + 180_000L)).toString())
        assertEquals("save", st.activeLock()!!.getString("kind"))
    }

    @Test
    fun saveBrainRingsOnlyWhenYouAreAway() {
        org.robolectric.Shadows.shadowOf(ctx).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        val now = System.currentTimeMillis()
        config(extra = { put("remind", remind()); put("session", JSONObject().put("id", "s2").put("kind", "save").put("start", now - 181_000L).put("end", now - 1_000L)) })
        MainActivity.front = true
        try { Notifier.tick(ctx) } finally { MainActivity.front = false }
        assertEquals("页面就在眼前，不弹", 0, nm.size())
        Notifier.tick(ctx)
        assertNotNull("人走开了，要叫", nm.getNotification(103))
    }

    @Test
    fun saveTileOpensTheRightPage() {
        val t = Robolectric.setupService(SaveTile::class.java)
        assertEquals("save", t.intent().getStringExtra("route"))
    }
}
