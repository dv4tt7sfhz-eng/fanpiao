package com.benwo.benwo

import android.app.Application
import android.app.Notification
import android.content.Context
import android.os.Bundle
import android.os.Process
import android.provider.Settings
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.util.Calendar

/** 通知攒着给：哪些攒、哪些照常响、几点给、今天数了几条 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class BatchTest {
    private lateinit var ctx: Application
    private lateinit var st: GuardStore
    private val dy = "com.ss.android.ugc.aweme"
    private val wx = "com.tencent.mm"
    private val slots = listOf(12 * 60 + 30, 18 * 60, 21 * 60)

    @Before
    fun setUp() {
        ctx = RuntimeEnvironment.getApplication()
        for (n in listOf("benwo_roads", "benwo_roads_ok", "benwo_guard")) ctx.getSharedPreferences(n, Context.MODE_PRIVATE).edit().clear().commit()
        RoadStore.forget()
        Batch.forget()
        st = GuardStore(ctx)
        st.setConfig(conf().toString())
    }

    private fun conf(on: Boolean = true, vararg at: String) = JSONObject().put(
        "batch", JSONObject().put("on", on).put("at", JSONArray(if (at.isEmpty()) listOf("12:30", "18:00", "21:00") else at.toList())),
    )

    private fun time(h: Int, m: Int, s: Int = 0, day: Int = 10): Long = Calendar.getInstance().apply {
        clear()
        set(2026, Calendar.MARCH, day, h, m, s)
    }.timeInMillis

    private fun note(flags: Int = 0, category: String? = null, extra: String? = null) = Notification().also {
        it.flags = flags
        it.category = category
        it.extras = Bundle().apply { if (extra != null) putBundle(extra, Bundle()) }
    }

    private fun hold(
        n: Notification = note(), c: JSONObject = conf(), pkg: String = dy, clearable: Boolean = true,
        now: Long = time(10, 0), scrolls: Boolean = true,
    ) = Batch.hold(c, n, pkg, ctx.packageName, clearable, now) { scrolls }

    @Test
    fun nextTimeTodayOrTomorrow() {
        assertEquals(time(12, 30), Batch.next(slots, time(9, 0)))
        assertEquals("正好到点，给下一个", time(18, 0), Batch.next(slots, time(12, 30)))
        assertEquals("今天的都过了", time(12, 30, day = 11), Batch.next(slots, time(21, 0)))
        assertEquals(time(12, 30, day = 11), Batch.next(slots, time(23, 59)))
    }

    @Test
    fun openForThreeMinutes() {
        assertFalse(Batch.open(slots, time(17, 59, 59)))
        assertTrue(Batch.open(slots, time(18, 0)))
        assertTrue(Batch.open(slots, time(18, 2, 59)))
        assertFalse(Batch.open(slots, time(18, 3)))
        assertTrue("跨过零点也算", Batch.open(listOf(23 * 60 + 59), time(0, 1, day = 11)))
    }

    @Test
    fun badTimesAreIgnored() {
        assertEquals(slots, Batch.slots(JSONObject()))
        assertEquals(slots, Batch.slots(conf(true, "25:00", "abc", "12:70", "")))
        assertEquals(listOf(8 * 60, 20 * 60), Batch.slots(conf(true, "20:00", "x", "8:00", "20:00")))
        assertFalse(Batch.on(JSONObject()))
        assertFalse(Batch.on(JSONObject().put("batch", "坏的")))
    }

    @Test
    fun whatIsHeld() {
        assertTrue(hold())
        assertTrue("一组的总条目也收起来", hold(note(Notification.FLAG_GROUP_SUMMARY)))
        assertFalse("功能关着", hold(c = conf(false)))
        assertFalse("不是刷的 App", hold(scrolls = false))
        assertFalse("自己发的", hold(pkg = ctx.packageName))
        assertFalse("划不掉的", hold(clearable = false))
        assertFalse(hold(note(Notification.FLAG_FOREGROUND_SERVICE)))
        assertFalse(hold(note(Notification.FLAG_ONGOING_EVENT)))
        for (c in listOf(
            Notification.CATEGORY_CALL, Notification.CATEGORY_MESSAGE, Notification.CATEGORY_ALARM, Notification.CATEGORY_TRANSPORT,
            Notification.CATEGORY_PROGRESS, Notification.CATEGORY_SERVICE, Notification.CATEGORY_SYSTEM,
        )) assertFalse(c, hold(note(category = c)))
        assertTrue(hold(note(category = Notification.CATEGORY_SOCIAL)))
        assertFalse("真人私信", hold(note(extra = Notification.EXTRA_MESSAGES)))
        assertFalse("播放控制", hold(note(extra = Notification.EXTRA_MEDIA_SESSION)))
        assertFalse("放行时间里", hold(now = time(12, 31)))
    }

    @Test
    fun scrollAppsAreTheSameAsTheGuard() {
        assertTrue(st.scrolls(dy))
        assertFalse(st.scrolls(wx))
        st.setConfig(conf().put("skipApps", JSONArray().put(dy)).put("packages", JSONArray().put("com.example.mine")).toString())
        assertFalse("说了不算的", st.scrolls(dy))
        assertTrue("自己加的", st.scrolls("com.example.mine"))
    }

    @Test
    fun countsOncePerNotificationAndStartsOverEachDay() {
        Batch.count(ctx, "a", "2026-03-10")
        Batch.count(ctx, "a", "2026-03-10")
        Batch.count(ctx, "b", "2026-03-10")
        assertEquals(2, Batch.today(ctx, "2026-03-10"))
        Batch.count(ctx, "a", "2026-03-11")
        assertEquals(1, Batch.today(ctx, "2026-03-11"))
        val keys = ctx.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE).all.keys.filter { it.startsWith("batch_") }
        assertEquals("只留今天的", listOf("batch_2026-03-11"), keys)
    }

    @Suppress("DEPRECATION")
    private fun posted(pkg: String, id: Int, n: Notification = note()) =
        StatusBarNotification(pkg, pkg, id, null, 1000, 1000, 0, n, Process.myUserHandle(), 0L)

    @Test
    fun serviceSnoozesUntilTheNextTime() {
        val s = Robolectric.setupService(BatchService::class.java)
        val snoozed = ArrayList<Long>()
        val now = time(10, 0)
        fun post(x: StatusBarNotification) = s.handle(x, now) { _, ms -> snoozed.add(ms) }
        post(posted(dy, 1))
        post(posted(dy, 1))
        post(posted(dy, 2, note(Notification.FLAG_GROUP_SUMMARY)))
        post(posted(wx, 3))
        assertEquals(List(3) { time(12, 30) - now }, snoozed)
        assertEquals("重复更新算一次，总条目不算", 1, Batch.today(ctx))
    }

    @Test
    fun lateReturnPassesOnce() {
        val s = Robolectric.setupService(BatchService::class.java)
        val snoozed = ArrayList<Long>()
        fun post(now: Long, id: Int = 1) = s.handle(posted(dy, id), now) { _, ms -> snoozed.add(ms) }
        post(time(10, 0))
        assertEquals(1, snoozed.size)
        // 手机关过机，13:10 才发回来：早过了放行时间，也要给
        Batch.forget()
        post(time(13, 10))
        assertEquals("晚到的照常给", 1, snoozed.size)
        // 同一个编号再来，是新的一条，接着攒
        post(time(13, 20))
        assertEquals(listOf(time(12, 30) - time(10, 0), time(18, 0) - time(13, 20)), snoozed)
        // 还没到点、App 自己更新了它：接着攒
        post(time(14, 0))
        assertEquals(3, snoozed.size)
    }

    @Test
    fun statusForTheApp() {
        assertEquals("18:00", Batch.status(ctx, time(13, 0)).getString("next"))
        assertEquals(0, Batch.status(ctx).getInt("today"))
        st.setConfig(conf(false).toString())
        assertEquals("", Batch.status(ctx).getString("next"))
    }

    @Test
    fun selfTestAsksForThePermission() {
        fun asked() = SelfTest.run(ctx, null).getJSONArray("items").let { a -> (0 until a.length()).any { a.getJSONObject(it).getString("id") == "listener" } }
        assertFalse(Batch.granted(ctx))
        assertTrue(asked())
        Settings.Secure.putString(ctx.contentResolver, "enabled_notification_listeners", "${ctx.packageName}/${BatchService::class.java.name}")
        assertTrue(Batch.granted(ctx))
        assertFalse(asked())
    }
}
