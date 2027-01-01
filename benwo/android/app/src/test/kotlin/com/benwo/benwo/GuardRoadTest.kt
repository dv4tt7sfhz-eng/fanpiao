package com.benwo.benwo

import android.app.Application
import android.content.Context
import android.content.Intent
import android.view.accessibility.AccessibilityEvent
import org.json.JSONArray
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLooper
import org.robolectric.shadows.ShadowSystemClock
import java.time.Duration

/** 守护服务：系统说「点开了某个 App」以后，换路页该出来的时候出来，该让开的时候让开 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class GuardRoadTest {
    private lateinit var ctx: Application
    private lateinit var s: GuardService
    private lateinit var st: GuardStore
    private val dy = "com.ss.android.ugc.aweme"
    private val wx = "com.tencent.mm"

    @Before
    fun setUp() {
        ctx = RuntimeEnvironment.getApplication()
        for (n in listOf("benwo_roads", "benwo_roads_ok", "benwo_guard")) ctx.getSharedPreferences(n, Context.MODE_PRIVATE).edit().clear().commit()
        RoadStore.forget()
        RoadActivity.showing = false
        RoadActivity.called = -10_000L
        for (c in listOf(RoadActivity.cover, InterceptActivity.cover)) { c.on = false; c.since = -10_000L; c.left = -10_000L }
        st = GuardStore(ctx)
        // 睡觉时间放在现在以外，免得半夜跑测试时结果不一样
        val h = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
        st.setConfig(JSONObject().put("profile", JSONObject().put("sleep", "%02d:00".format((h + 8) % 24)).put("wake", "%02d:00".format((h + 10) % 24))).toString())
        stage(Roads.BUILD)
        s = Robolectric.setupService(GuardService::class.java)
        ShadowSystemClock.advanceBy(Duration.ofSeconds(5))
    }

    @After
    fun tearDown() { RoadActivity.showing = false; s.onDestroy() }

    private fun stage(n: Int) = RoadStore.edit(ctx) { x ->
        val now = System.currentTimeMillis()
        x.started = if (n == Roads.OBSERVE) now else now - 5 * Roads.DAY
        x.buildAt = if (n == Roads.OBSERVE) 0L else now - 2 * Roads.DAY
        x.roads.values.forEach { it.stage = n; it.stageAt = now - 2 * Roads.DAY }
    }

    @Suppress("DEPRECATION")
    private fun fire(type: Int, p: String) {
        val e = AccessibilityEvent.obtain(type)
        e.packageName = p
        e.eventTime = android.os.SystemClock.uptimeMillis()
        s.onAccessibilityEvent(e)
        ShadowLooper.shadowMainLooper().idle()
    }

    private fun openApp(p: String) = fire(AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED, p)
    private fun swipe(p: String) = fire(AccessibilityEvent.TYPE_VIEW_SCROLLED, p)
    private fun next(): Intent? = Shadows.shadowOf(ctx).nextStartedActivity
    /** 放行的时间到了：测试里的钟不会真的走，直接把「到什么时候」改成刚才 */
    private fun expire() {
        st.allow(dy, 0)
        val f = GuardService::class.java.getDeclaredField("pass").apply { isAccessible = true }
        if (f.get(s) != null) {
            val c = f.type.declaredConstructors.first().apply { isAccessible = true }
            f.set(s, c.newInstance(Roads.BORED, dy, System.currentTimeMillis() - 1000L))
        }
        pass(5)
    }
    private fun pass(sec: Long) = ShadowSystemClock.advanceBy(Duration.ofSeconds(sec))

    @Test
    fun openingAScrollAppBringsTheRoadPageOnce() {
        openApp(dy)
        val i = next()
        assertNotNull("点开抖音，换路页要出来", i)
        assertEquals(RoadActivity::class.java.name, i!!.component!!.className)
        assertEquals("gate", i.getStringExtra("mode"))
        assertEquals("没有别的事，猜是无聊", Roads.BORED, i.getStringExtra("road"))
        openApp(dy)
        openApp(dy)
        assertNull("系统连着报几次，也只弹一次", next())
    }

    @Test
    fun chatAndStudyAppsAreLeftAlone() {
        openApp(wx)
        openApp("com.youdao.dict")
        assertNull(next())
    }

    @Test
    fun appsYouSaidDoNotCountAreSkipped() {
        st.setConfig(JSONObject(st.config().toString()).put("skipApps", JSONArray().put(dy)).toString())
        s.invalidate()
        openApp(dy)
        assertNull(next())
    }

    @Test
    fun firstThreeDaysOnlyWatches() {
        stage(Roads.OBSERVE)
        openApp(dy)
        assertNull("头 3 天只看不出手", next())
        assertEquals(listOf(Roads.SEEN), RoadStore.read(ctx) { x -> x.road(Roads.BORED).hits.map { it.r } })
    }

    @Test
    fun tryOnceShowsThePageDuringTheFirstDays() {
        stage(Roads.OBSERVE)
        assertEquals("", RoadStore.op(ctx, JSONObject().put("op", "try")))
        openApp(dy)
        val i = next()
        assertNotNull("点了「试一次」，观察期里也出来一次", i)
        val c = Robolectric.buildActivity(RoadActivity::class.java, i!!).setup()
        RoadActivity.fast = false
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(4))
        assertFalse("真的有内容，不是一闪就关", c.get().isFinishing)
        c.pause().stop().destroy()
        RoadActivity.called = -10_000L
        openApp(wx)
        openApp(dy)
        assertNull("只出来一次", next())
    }

    @Test
    fun calmTimeIsNotInterrupted() {
        val now = System.currentTimeMillis()
        RoadStore.edit(ctx) { it.calms.add(Roads.Calm(now - 60_000L, now + 600_000L)) }
        openApp(dy)
        swipe(dy)
        assertNull(next())
    }

    @Test
    fun afterTheTenMinutesItWaitsForASwipeThenAsks() {
        st.allow(dy, Roads.PASS_MIN)
        s.passed(Roads.BORED, dy)
        ShadowLooper.shadowMainLooper().idle()
        openApp(dy)
        assertNull("放行的 10 分钟里不出来", next())
        swipe(dy)
        assertNull(next())
        expire()
        swipe(dy)
        val i = next()
        assertNotNull("到点以后，划走的那一下才出来", i)
        assertEquals("worth", i!!.getStringExtra("mode"))
    }

    @Test
    fun workThenScrollingBringsItBack() {
        st.allow(dy, Roads.WORK_MIN)
        s.working(Roads.BORED, dy)
        ShadowLooper.shadowMainLooper().idle()
        openApp(dy)
        repeat(5) { swipe(dy) }
        assertNull("5 分钟里不出声", next())
        expire()
        repeat(3) { swipe(dy) }
        assertEquals("时间到了还在往下划，就回来", "gate", next()?.getStringExtra("mode"))
    }

    @Test
    fun studyAppCountsAfterTwoMinutes() {
        s.watchApp(Roads.BORED, "com.youdao.dict", 2, false)
        ShadowLooper.shadowMainLooper().idle()
        val m = GuardService::class.java.getDeclaredMethod("roadTick", GuardStore::class.java, String::class.java).apply { isAccessible = true }
        repeat(3) { m.invoke(s, st, "com.youdao.dict"); pass(30) }
        assertTrue(RoadStore.read(ctx) { it.road(Roads.BORED).hits.isEmpty() })
        m.invoke(s, st, "com.youdao.dict")
        assertEquals(listOf(Roads.NEW), RoadStore.read(ctx) { x -> x.road(Roads.BORED).hits.map { it.r } })
    }

    private fun works() = RoadStore.read(ctx) { it.works.values.sum() }

    @Test
    fun scrollingUnderTheNameOfWorkIsNotCountedAsWork() {
        st.allow(dy, Roads.WORK_MIN)
        s.working(Roads.BORED, dy)
        ShadowLooper.shadowMainLooper().idle()
        openApp(dy)
        repeat(20) { swipe(dy) }
        openApp(wx)
        assertEquals("划了很多下，没有大脑作证，不算做了事", 0, works())
        st.allow(dy, Roads.WORK_MIN)
        s.working(Roads.BORED, dy)
        ShadowLooper.shadowMainLooper().idle()
        openApp(dy)
        repeat(3) { swipe(dy) }
        openApp(wx)
        assertEquals("只划了几下，算做了事", 1, works())
    }

    @Test
    fun studyingInAScrollAppIsNotInterrupted() {
        val bili = "tv.danmaku.bili"
        st.allow(bili, 30)
        s.watchApp(Roads.BORED, bili, 2, false)
        ShadowLooper.shadowMainLooper().idle()
        openApp(bili)
        openApp(bili)
        assertNull("从换路页去 B 站学习，不能又弹出来", next())
    }

    @Test
    fun leavingTheStudyAppForScrollingIsCountedOnce() {
        s.watchApp(Roads.BORED, "com.youdao.dict", 2, false)
        ShadowLooper.shadowMainLooper().idle()
        openApp("com.youdao.dict")
        openApp(dy)
        assertNotNull(next())
        val f = GuardService::class.java.getDeclaredField("study").apply { isAccessible = true }
        assertNull("半路又伸手，上一次就不再另外记", f.get(s))
    }

    /** 换路页真的出来，人按了主页键 */
    private fun showThenLeave(i: Intent): org.robolectric.android.controller.ActivityController<RoadActivity> {
        val c = Robolectric.buildActivity(RoadActivity::class.java, i).setup()
        openApp(ctx.packageName)
        pass(5)
        c.userLeaving()
        return c
    }

    @Test
    fun reopeningRightAfterLeavingIsStillCaught() {
        openApp(dy)
        // 系统收页面要好几秒（onStop 还没来），人已经又点开了
        val c = showThenLeave(next()!!)
        assertTrue(c.get().isFinishing)
        openApp(dy)
        assertNull("页面正在收，先等一下", next())
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(2))
        assertEquals("收完了再看一眼，人还在抖音里：出来", "gate", next()?.getStringExtra("mode"))
        // 旧的那页这时候才真的停：不能把新的一页当成关了
        val n = Robolectric.buildActivity(RoadActivity::class.java, Intent(ctx, RoadActivity::class.java).putExtra("mode", "gate").putExtra("road", Roads.BORED).putExtra("pkg", dy)).setup()
        c.pause().stop().destroy()
        assertTrue(RoadActivity.showing)
        n.pause().stop().destroy()
        assertFalse(RoadActivity.showing)
    }

    @Test
    fun goingHomeDoesNotBringThePageBack() {
        openApp(dy)
        val c = showThenLeave(next()!!)
        // 收页面时抖音冒了一下头，马上就到桌面了
        openApp(dy)
        openApp("com.miui.home")
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(3))
        assertNull(next())
        c.pause().stop().destroy()
    }

    private fun notes() = Shadows.shadowOf(ctx.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager)

    @Test
    fun phoneThatBlocksThePageIsToldOnceADay() {
        Shadows.shadowOf(ctx).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        openApp(dy)
        assertNotNull(next())
        openApp(dy)
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(5))
        assertNull("叫了没出来，不一遍遍再叫", next())
        assertEquals("换路页被手机拦住了", notes().getNotification(106).extras.getString("android.title"))
        assertEquals("1", RoadStore.opt(ctx, "stuck"))
        Notifier.clear(ctx, 106)
        openApp(wx)
        openApp(dy)
        assertNotNull(next())
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(5))
        assertNull("一天只说一次", notes().getNotification(106))
        // 后来真的出来了：体检里不再说被拦住
        Robolectric.buildActivity(RoadActivity::class.java, Intent(ctx, RoadActivity::class.java).putExtra("mode", "gate").putExtra("road", Roads.BORED).putExtra("pkg", dy)).setup().pause().stop().destroy()
        assertEquals("", RoadStore.opt(ctx, "stuck"))
    }

    @Test
    fun nothingPopsUpWhileTheScreenIsOff() {
        val pm = Shadows.shadowOf(ctx.getSystemService(Context.POWER_SERVICE) as android.os.PowerManager)
        pm.setIsInteractive(false)
        openApp(dy)
        assertNull("屏幕关着，后台的 App 自己动了一下", next())
        pm.setIsInteractive(true)
        openApp(dy)
        assertNotNull(next())
    }

    @Test
    fun oldServiceClosingLateKeepsTheNewOne() {
        val n = Robolectric.setupService(GuardService::class.java)
        val m = GuardService::class.java.getDeclaredMethod("onServiceConnected").apply { isAccessible = true }
        m.invoke(s)
        m.invoke(n)
        s.onDestroy()
        assertSame(n, GuardService.instance)
        n.onDestroy()
        assertNull(GuardService.instance)
    }

    @Test
    fun blockedAdultAppStillGoesToTheOldPage() {
        st.block(dy, 15)
        openApp(dy)
        assertEquals(InterceptActivity::class.java.name, next()?.component?.className)
    }
}
