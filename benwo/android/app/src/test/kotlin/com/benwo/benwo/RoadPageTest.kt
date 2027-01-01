package com.benwo.benwo

import android.content.Context
import android.content.Intent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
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
import org.robolectric.android.controller.ActivityController
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLooper
import java.time.Duration

/** 换路页：真的把页面打开，点按钮，再看记下来的对不对 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class RoadPageTest {
    private lateinit var ctx: Context
    private val dy = "com.ss.android.ugc.aweme"
    private var c: ActivityController<RoadActivity>? = null

    @Before
    fun setUp() {
        ctx = RuntimeEnvironment.getApplication()
        for (n in listOf("benwo_roads", "benwo_roads_ok", "benwo_guard")) ctx.getSharedPreferences(n, Context.MODE_PRIVATE).edit().clear().commit()
        RoadStore.forget()
        Reader.forget()
        RoadActivity.fast = true
        stage(Roads.BUILD)
    }

    @After
    fun tearDown() {
        c?.let { if (!it.get().isDestroyed) it.pause().stop().destroy() }
        Noise.stop()
        RoadActivity.fast = false
    }

    private fun stage(n: Int) = RoadStore.edit(ctx) { s ->
        val now = System.currentTimeMillis()
        s.started = now - 5 * Roads.DAY
        s.buildAt = now - 2 * Roads.DAY
        s.roads.values.forEach { it.stage = n; it.stageAt = now - 2 * Roads.DAY }
    }

    private fun open(mode: String, road: String, unsure: Boolean = false): RoadActivity {
        c = Robolectric.buildActivity(RoadActivity::class.java, Intent(ctx, RoadActivity::class.java)
            .putExtra("mode", mode).putExtra("road", road).putExtra("pkg", dy).putExtra("unsure", unsure)).setup()
        ShadowLooper.shadowMainLooper().idle()
        return c!!.get()
    }

    private fun views(v: View): List<View> = listOf(v) + if (v is ViewGroup) (0 until v.childCount).flatMap { views(v.getChildAt(it)) } else emptyList()
    private fun texts(a: RoadActivity) = views(a.window.decorView).filterIsInstance<TextView>().map { it.text.toString() }

    private fun tap(a: RoadActivity, s: String) {
        val all = views(a.window.decorView)
        val v = all.firstOrNull { it.isClickable && (it.contentDescription == s || (it as? TextView)?.text?.toString() == s) }
        assertNotNull("页面上要有「$s」：${texts(a)}", v)
        v!!.performClick()
        ShadowLooper.shadowMainLooper().idle()
    }

    private fun hits(road: String) = RoadStore.read(ctx) { s -> s.road(road).hits.map { it.r } }

    @Test
    fun buildStageOffersNewRoadAndStillLetsYouIn() {
        val a = open("gate", Roads.BORED)
        val t = texts(a)
        assertTrue("$t", t.contains("读 1 页"))
        assertTrue(t.contains("还是进去"))
        assertTrue(t.contains("我来做事"))
        assertTrue(t.any { it.startsWith("我猜你无聊了") })
        assertFalse("记录太少，不说账", t.any { it.contains("不值") })
        tap(a, "还是进去")
        assertEquals(listOf(Roads.OLD), hits(Roads.BORED))
        assertTrue("放行 10 分钟", GuardStore(ctx).isAllowed(dy))
        assertTrue(a.isFinishing)
    }

    @Test
    fun firmStageAsksForTheSmallestFirst() {
        stage(Roads.FIRM)
        val t = texts(open("gate", Roads.BORED))
        assertFalse(t.contains("还是进去"))
        assertTrue(t.any { it.contains("做完才能选") })
        val a = c!!.get()
        tap(a, "开始")
        tap(a, "下一页")
        assertEquals(listOf(Roads.NEW), hits(Roads.BORED))
        tap(a, "就读到这里")
        assertTrue(texts(a).contains("好点了吗？"))
        tap(a, "还是进去")
        assertEquals("新路和旧路各算一次", listOf(Roads.NEW, Roads.OLD), hits(Roads.BORED))
    }

    @Test
    fun holdStageDoesNotOpenButWorkIsAlwaysPossible() {
        stage(Roads.HOLD)
        val a = open("gate", Roads.AVOID)
        val t = texts(a)
        assertFalse(t.contains("还是进去"))
        assertTrue(t.any { it.contains("打不开") })
        tap(a, "我来做事")
        assertTrue(GuardStore(ctx).isAllowed(dy))
        assertTrue("去做事不算一次伸手", hits(Roads.AVOID).isEmpty())
    }

    @Test
    fun unsureAsksWhichAndRemembers() {
        val a = open("gate", Roads.AVOID, unsure = true)
        assertTrue(texts(a).contains("现在是哪一种？"))
        tap(a, "累")
        assertTrue("改成累以后走累的路", texts(a).contains("听 1 分钟雨声"))
        assertEquals(1, RoadStore.read(ctx) { it.wrongs })
        assertTrue(RoadStore.read(ctx) { it.fixes.values.contains(Roads.TIRED) })
    }

    @Test
    fun wrongGuessCanBeChangedFromThePage() {
        val a = open("gate", Roads.BORED)
        tap(a, "我猜你无聊了 · 改")
        tap(a, "躲事")
        assertTrue("${texts(a)}", texts(a).contains("只写 2 分钟"))
    }

    @Test
    fun backOrHomeCountsAsWalkingAway() {
        val a = open("gate", Roads.BORED)
        @Suppress("DEPRECATION") a.onBackPressed()
        assertEquals(listOf(Roads.LEFT), hits(Roads.BORED))
        val i = Shadows.shadowOf(a).nextStartedActivity
        assertTrue("回到桌面", i.hasCategory(Intent.CATEGORY_HOME))
    }

    @Test
    fun rainCountsAfterOneMinute() {
        val a = open("gate", Roads.TIRED)
        tap(a, "开始")
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(30))
        assertTrue("30 秒还不算", hits(Roads.TIRED).isEmpty())
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(31))
        assertEquals(listOf(Roads.NEW), hits(Roads.TIRED))
        tap(a, "听够了")
        tap(a, "好一点")
        assertEquals(2, RoadStore.read(ctx) { it.road(Roads.TIRED).hits.last().feel })
        assertTrue(a.isFinishing)
    }

    @Test
    fun selfStartIsCountedAsSelf() {
        val a = open("self", Roads.AVOID)
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(121))
        assertEquals(listOf(Roads.SELF), hits(Roads.AVOID))
        tap(a, "停在这里")
        assertFalse("自己来的，没有「还是进去」", texts(a).contains("还是进去"))
    }

    @Test
    fun worthIsAskedAndShownNextTime() {
        val now = System.currentTimeMillis()
        RoadStore.edit(ctx) { s -> repeat(3) { s.road(Roads.BORED).hits.add(Roads.Hit(now - (5 - it) * Roads.HOUR, Roads.OLD, dy)) } }
        val a = open("worth", Roads.BORED)
        assertTrue(texts(a).contains("刚才值吗？"))
        tap(a, "不值")
        RoadStore.edit(ctx) { s -> s.road(Roads.BORED).hits[1].worth = 0 }
        a.finish()
        c!!.pause().stop().destroy()
        val t = texts(open("gate", Roads.BORED))
        assertTrue("$t", t.any { it.contains("2 次你说不值") })
    }

    @Test
    fun calmTimeLetsYouThrough() {
        val now = System.currentTimeMillis()
        RoadStore.edit(ctx) { it.calms.add(Roads.Calm(now - 60_000L, now + 60_000L)) }
        assertTrue("安心刷时间里，不拦", open("gate", Roads.BORED).isFinishing)
    }

    @Test
    fun ownBookIsReadPageByPage() {
        val text = (1..12).joinToString("") { "第${it}段。" + "这是一本自己放进来的书，写了很多很多字，用来看看分页对不对。".repeat(4) + "\n" }
        assertEquals("", RoadStore.op(ctx, JSONObject().put("op", "book").put("title", "我的小说").put("text", text)))
        val a = open("self", Roads.BORED)
        assertTrue(texts(a).any { it.startsWith("我的小说　1/") })
        tap(a, "下一页")
        assertTrue(texts(a).any { it.startsWith("我的小说　2/") })
        RoadStore.op(ctx, JSONObject().put("op", "book").put("text", ""))
        assertNotEquals("book", Reader.open(ctx).key)
    }

    /** 按主页键离开后，守护不能以为页面还开着（不然以后点开什么都不出来） */
    @Test
    fun leavingAnyPageLetsTheGuardWorkAgain() {
        for (m in listOf("gate", "self", "worth", "calm")) {
            val a = open(m, Roads.BORED)
            assertTrue(m, RoadActivity.showing)
            c!!.pause().stop()
            assertFalse("$m：离开后要清掉「正在显示」", RoadActivity.showing)
            assertTrue("$m：离开后页面要收掉", a.isFinishing)
            c!!.destroy()
        }
        val i = Robolectric.buildActivity(InterceptActivity::class.java, Intent(ctx, InterceptActivity::class.java).putExtra("pkg", dy).putExtra("kind", "adult")).setup()
        assertTrue(InterceptActivity.showing)
        i.pause().stop()
        assertFalse(InterceptActivity.showing)
        assertTrue(i.get().isFinishing)
        i.destroy()
    }

    /** 决定要走的那一刻就不算「正在显示」：系统收页面有时要好几秒 */
    @Test
    fun leavingCountsAtOnce() {
        val a = open("gate", Roads.BORED)
        c!!.userLeaving()
        assertTrue(a.isFinishing)
        assertFalse(RoadActivity.showing)
        assertTrue("刚走的半秒里还算在收", RoadActivity.coming)
        org.robolectric.shadows.ShadowSystemClock.advanceBy(Duration.ofSeconds(1))
        assertFalse(RoadActivity.coming)
    }

    private fun power() = Shadows.shadowOf(ctx.getSystemService(Context.POWER_SERVICE) as android.os.PowerManager)

    /** 换路页开着就把手机放下了：第二天早上解锁，看到的不该还是昨晚那一页 */
    @Test
    fun pageLeftOverNightGoesHome() {
        val a = open("gate", Roads.BORED)
        power().setIsInteractive(false)
        c!!.pause().stop()
        assertFalse("只是关了屏幕，先留着", a.isFinishing)
        org.robolectric.shadows.ShadowSystemClock.advanceBy(Duration.ofSeconds(20))
        power().setIsInteractive(true)
        c!!.restart().resume()
        assertFalse("一会儿就回来了：接着", a.isFinishing)
        power().setIsInteractive(false)
        c!!.pause().stop()
        org.robolectric.shadows.ShadowSystemClock.advanceBy(Duration.ofHours(8))
        power().setIsInteractive(true)
        c!!.restart().resume()
        assertTrue(a.isFinishing)
        assertEquals(listOf(Roads.LEFT), hits(Roads.BORED))
        assertTrue(Shadows.shadowOf(a).nextStartedActivity.hasCategory(Intent.CATEGORY_HOME))
    }

    /** 静音以后再开：也要拿着声音焦点，来电话才会停 */
    @Test
    fun rainTurnedBackOnStillStopsForACall() {
        val a = open("self", Roads.TIRED)
        tap(a, "静音")
        assertFalse(Hush.got)
        tap(a, "开声音")
        assertTrue(Hush.got)
        assertEquals("rain", Noise.type)
        val am = Shadows.shadowOf(ctx.getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager)
        val r = am.lastAudioFocusRequest.audioFocusRequest
        val l = r.javaClass.getDeclaredMethod("getOnAudioFocusChangeListener").apply { isAccessible = true }.invoke(r) as android.media.AudioManager.OnAudioFocusChangeListener
        l.onAudioFocusChange(android.media.AudioManager.AUDIOFOCUS_LOSS_TRANSIENT)
        assertEquals("off", Noise.type)
        assertTrue(texts(a).contains("开声音"))
    }

    /** 安卓 15 起后台服务抢不到声音焦点：页面自己再抢一次 */
    @Test
    fun pageTakesTheSoundWhenTheServiceCouldNot() {
        val am = Shadows.shadowOf(ctx.getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager)
        am.setNextFocusRequestResponse(android.media.AudioManager.AUDIOFOCUS_REQUEST_FAILED)
        Hush.on(ctx)
        assertFalse(Hush.got)
        am.setNextFocusRequestResponse(android.media.AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
        open("gate", Roads.BORED)
        assertTrue(Hush.got)
        c!!.pause().stop().destroy()
        assertFalse("走了要还", Hush.got)
    }

    /** 听雨时调暗的屏幕，不能带到下一页去 */
    @Test
    fun dimmedScreenDoesNotLeakIntoTheNextPage() {
        val a = open("self", Roads.TIRED)
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(7))
        assertEquals(0.04f, a.window.attributes.screenBrightness, 1e-6f)
        c!!.newIntent(Intent(ctx, RoadActivity::class.java).putExtra("mode", "worth").putExtra("road", Roads.BORED))
        assertEquals(-1f, a.window.attributes.screenBrightness, 0f)
        assertEquals("off", Noise.type)
    }

    @Test
    fun noCameraAppDoesNotTrapThePage() {
        RoadStore.edit(ctx) { Roads.setHabit(it, Roads.BORED, "photo") }
        val a = open("gate", Roads.BORED)
        tap(a, "开始")
        Shadows.shadowOf(RuntimeEnvironment.getApplication()).checkActivities(true)
        tap(a, "打开相机")
        c!!.userLeaving()
        assertTrue("没打开相机，按主页键就是走了", a.isFinishing)
    }

    private fun stageOf(a: RoadActivity) = RoadActivity::class.java.getDeclaredField("stage").apply { isAccessible = true }.get(a)

    /** 画面坏了：这口气照样呼完，呼完马上出下一屏，不干等镜头 */
    @Test
    fun brokenPictureStillBreathesThenGoesOn() {
        for (at in listOf(1000L, 3500L)) {
            RoadActivity.fast = false
            org.robolectric.shadows.ShadowChoreographer.setPaused(true)
            val a = open("gate", Roads.BORED)
            ShadowLooper.shadowMainLooper().idleFor(Duration.ofMillis(at))
            val st = stageOf(a)
            val gl = st.javaClass.getDeclaredField("gl").apply { isAccessible = true }.get(st) as TripGL
            gl.failed!!.invoke()
            ShadowLooper.shadowMainLooper().idle()
            if (at < 3000) {
                assertTrue("还没呼完", texts(a).contains("呼一口气"))
                ShadowLooper.shadowMainLooper().idleFor(Duration.ofMillis(2100))
            }
            assertTrue("${texts(a)}", texts(a).contains("开始"))
            c!!.pause().stop().destroy()
            org.robolectric.shadows.ShadowChoreographer.setPaused(false)
        }
    }

    /** 「呼一口气」在光球和倒影下面，平板横竖、转屏以后都在画面里 */
    @Test
    @Config(qualifiers = "w800dp-h1280dp-mdpi")
    fun breathWordStaysLowAfterRotation() {
        RoadActivity.fast = false
        org.robolectric.shadows.ShadowChoreographer.setPaused(true)
        val a = open("gate", Roads.BORED)
        val d = a.window.decorView
        for ((w, hh) in listOf(800 to 1280, 1280 to 800, 800 to 360)) {
            d.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(hh, View.MeasureSpec.EXACTLY))
            d.layout(0, 0, w, hh)
            val v = views(d).filterIsInstance<TextView>().single { it.text == "呼一口气" }
            val at = intArrayOf(0, 0)
            var p: View? = v
            while (p != null && p !== d) { at[0] += p.left; at[1] += p.top; p = p.parent as? View }
            // 光球最大时下边在 0.4 + 0.17 × 1.075 = 0.583 屏高
            assertTrue("$w×$hh：上边 ${at[1]}", at[1] > hh * 0.7)
            assertTrue("$w×$hh：下边 ${at[1] + v.height}", at[1] + v.height <= hh)
            assertEquals("左右居中", w / 2f, at[0] + v.width / 2f, 2f)
        }
        org.robolectric.shadows.ShadowChoreographer.setPaused(false)
    }

    /** 锁机页：同一个 App 又报一次窗口变化，倒计时不重来；换了 App 才重来 */
    @Test
    fun lockPageKeepsCountingWhenTheSameAppReportsAgain() {
        val lock = JSONObject().put("id", "a").put("kind", "focus").put("until", System.currentTimeMillis() + 600_000L)
        fun i(p: String) = Intent(ctx, InterceptActivity::class.java).putExtra("pkg", p).putExtra("kind", "lock").putExtra("lock", lock.toString())
        val x = Robolectric.buildActivity(InterceptActivity::class.java, i(dy)).setup()
        fun wait() = views(x.get().window.decorView).filterIsInstance<TextView>().map { it.text.toString() }.first { it.startsWith("再等") }
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(3))
        assertEquals("再等 7 秒", wait())
        x.newIntent(i(dy))
        assertEquals("再等 7 秒", wait())
        x.newIntent(i("com.tencent.mm"))
        assertEquals("再等 10 秒", wait())
        x.pause().stop().destroy()
    }

    /** 小组件：最适合现在的那条是亮的；拉矮了少一行字；守护被手机关掉时说出来 */
    @Test
    fun widgetSaysWhenTheGuardIsOff() {
        val m = android.appwidget.AppWidgetManager.getInstance(ctx)
        val id = Shadows.shadowOf(m).createWidget(BenwoWidget::class.java, R.layout.benwo_widget)
        fun said() = views(Shadows.shadowOf(m).getViewFor(id)).filterIsInstance<TextView>().filter { it.visibility == View.VISIBLE }.map { it.text.toString() }
        BenwoWidget.refresh(ctx)
        assertEquals("守护关着，点这里打开", said().first())
        android.provider.Settings.Secure.putString(ctx.contentResolver, android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES, "com.benwo.benwo/.GuardService")
        BenwoWidget.refresh(ctx)
        assertNotEquals("守护关着，点这里打开", said().first())
        assertTrue("${said()}", said().containsAll(listOf("点一下就开始", "听雨声", "读书", "只写开头")))
        m.updateAppWidgetOptions(id, android.os.Bundle().apply { putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 100) })
        BenwoWidget.refresh(ctx)
        assertFalse(said().contains("点一下就开始"))
    }

    /** 自己的书是空的：读自带的，不会一直卡在翻书 */
    @Test
    fun unreadableBookFallsBack() {
        java.io.File(ctx.filesDir, "book.txt").writeText(" ".repeat(400_000))
        Reader.forget()
        assertEquals("short", Reader.open(ctx).key)
        java.io.File(ctx.filesDir, "book.txt").delete()
        Reader.forget()
    }

    /** 选的学习 App 被卸载了：以前会一直转圈直到崩溃 */
    @Test
    fun missingStudyAppFallsBackToReading() {
        RoadStore.setOpt(ctx, "app", "com.not.installed")
        RoadStore.edit(ctx) { Roads.setHabit(it, Roads.BORED, "app") }
        val a = open("gate", Roads.BORED)
        tap(a, "打开学习 App")
        assertTrue("${texts(a)}", texts(a).contains("下一页"))
        assertEquals("read", RoadStore.read(ctx) { it.road(Roads.BORED).habit })
    }

    @Test
    fun forgottenTimerClosesItself() {
        RoadStore.edit(ctx) { Roads.setHabit(it, Roads.TIRED, "eyes") }
        val a = open("gate", Roads.TIRED)
        tap(a, "开始")
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofSeconds(62))
        assertFalse(a.isFinishing)
        ShadowLooper.shadowMainLooper().idleFor(Duration.ofMinutes(4))
        assertTrue("没人理就自己收掉，屏幕才能关", a.isFinishing)
        assertEquals(listOf(Roads.NEW), hits(Roads.TIRED))
    }

    @Test
    fun morningAfterAnOldRoadSaysOneKindLine() {
        val day = Roads.dayStart(System.currentTimeMillis())
        val sig = Roads.Sig(minute = 8 * 60)
        fun line() = RoadStore.read(ctx) { s -> RoadStore.line(s, sig, Roads.recognise(s, sig, day + 8 * Roads.HOUR), day + 8 * Roads.HOUR) }
        assertFalse(line().contains("昨晚"))
        RoadStore.edit(ctx) { it.road(Roads.TIRED).hits.add(Roads.Hit(day - Roads.HOUR, Roads.OLD, dy)) }
        assertEquals("昨晚走了旧路。今晚只听 1 分钟雨声。", line())
        RoadStore.edit(ctx) { it.road(Roads.TIRED).hits.add(Roads.Hit(day + Roads.HOUR, Roads.NEW, dy)) }
        assertFalse("后来走了新路，就不提了", line().contains("昨晚"))
    }

    private fun op(name: String, f: JSONObject.() -> Unit = {}, now: Long = System.currentTimeMillis()) =
        RoadStore.op(ctx, JSONObject().put("op", name).apply(f), now)

    @Test
    fun didAndFeelFromTheHomeScreen() {
        val t0 = System.currentTimeMillis()
        fun feel(v: Int, now: Long) = op("feel", { put("road", Roads.BORED).put("v", v) }, now)
        fun feels() = RoadStore.read(ctx) { s -> s.road(Roads.BORED).hits.map { it.feel } }
        assertEquals("没有这条路。", op("did", { put("road", "x") }, t0))
        assertEquals("", feel(2, t0))
        assertEquals("", op("did", { put("road", Roads.BORED) }, t0))
        op("did", { put("road", Roads.BORED) }, t0 + 10 * Roads.MIN)
        assertEquals("半小时里只算一次", listOf(Roads.SELF), hits(Roads.BORED))
        feel(3, t0)
        op("feel", { put("road", Roads.BORED) }, t0)
        assertEquals(listOf(-1), feels())
        feel(2, t0 + 2 * Roads.HOUR)
        feel(0, t0 + 2 * Roads.HOUR + 1)
        assertEquals(listOf(2), feels())
        RoadStore.edit(ctx) { Roads.record(it, Roads.BORED, Roads.OLD, dy, t0 + 3 * Roads.HOUR) }
        feel(1, t0 + 3 * Roads.HOUR)
        assertEquals(listOf(2, -1), feels())
    }

    @Test
    fun pageTurnAndFirstStepFromTheHomeScreen() {
        fun page() = JSONObject(op("page"))
        val first = page()
        assertEquals(Reader.page(ctx, Reader.open(ctx)).text, first.getString("text"))
        assertEquals("", op("turn"))
        assertNotEquals(first.getString("text"), page().getString("text"))
        op("book", { put("title", "书").put("text", "天很蓝。".repeat(100)) })
        op("turn")
        assertTrue(page().getString("title"), page().getString("title").startsWith("书　2/"))
        assertEquals("", op("first", { put("text", "  打开文档  ") }))
        op("first", { put("text", " 写 ") })
        assertEquals("打开文档", RoadStore.opt(ctx, "firstStep"))
    }

    @Test
    fun booksInChineseEncodingsAreReadable() {
        val t = "第一章　他抬头看了看天，风很轻，云也很轻。"
        assertEquals(t, Reader.decode(t.toByteArray(Charsets.UTF_8)))
        assertEquals("很多中文小说是这种编码", t, Reader.decode(t.toByteArray(java.nio.charset.Charset.forName("GBK"))))
        assertEquals(t, Reader.decode(byteArrayOf(0xFF.toByte(), 0xFE.toByte()) + t.toByteArray(Charsets.UTF_16LE)))
    }

    @Test
    fun wordsOnThePageOnlySayWhatToDo() {
        val seen = ArrayList<String>()
        for (st in listOf(Roads.BUILD, Roads.FIRM, Roads.HOLD)) for (r in Roads.ALL) {
            stage(st)
            seen += texts(open("gate", r))
            c!!.pause().stop().destroy()
        }
        for (s in seen) for (w in listOf("别", "不要", "又")) assertFalse("「$s」里有「$w」", s.contains(w))
    }

    /** 不跳过呼吸：呼完、镜头快到了才出下一屏（测试里没有画面，靠保底的时间） */
    @Test
    fun breathComesFirstThenTheQuestion() {
        for ((road, ms) in listOf(Roads.BORED to 3000L, Roads.AVOID to 6000L)) {
            RoadActivity.fast = false
            // 动画不许自己快进时间
            org.robolectric.shadows.ShadowChoreographer.setPaused(true)
            val a = open("gate", road)
            assertTrue(texts(a).contains("呼一口气"))
            ShadowLooper.shadowMainLooper().idleFor(Duration.ofMillis(ms))
            assertTrue("镜头还在走", texts(a).contains("呼一口气"))
            ShadowLooper.shadowMainLooper().idleFor(Duration.ofMillis(6500))
            assertTrue("${texts(a)}", texts(a).contains("开始"))
            c!!.pause().stop().destroy()
            org.robolectric.shadows.ShadowChoreographer.setPaused(false)
        }
    }

    /** 读和写：字印在纸上，做完问「好点了吗」 */
    @Test
    fun writingTheFirstStepOnPaper() {
        RoadStore.edit(ctx) { Roads.setHabit(it, Roads.AVOID, "step") }
        val a = open("gate", Roads.AVOID)
        tap(a, "开始")
        val box = views(a.window.decorView).filterIsInstance<android.widget.EditText>().single()
        box.setText("打开文档")
        tap(a, "写好了")
        assertEquals("打开文档", RoadStore.opt(ctx, "firstStep"))
        assertTrue(texts(a).contains("好点了吗？"))
    }

    /** 平板横着拿：字在右边一栏，最宽 500dp（左右各留 24） */
    @Test
    @Config(qualifiers = "w1280dp-h800dp-land-mdpi")
    fun wordsSitOnTheRightInLandscape() {
        val a = open("gate", Roads.BORED)
        fun column(): View {
            val d = a.window.decorView
            d.measure(View.MeasureSpec.makeMeasureSpec(1280, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY))
            d.layout(0, 0, 1280, 800)
            return views(d).filterIsInstance<android.widget.ScrollView>().single()
        }
        val s = column()
        assertEquals(500, s.width)
        assertTrue("左边三分之一留给画面：${s.left}", s.left > 1280 / 2)
        tap(a, "开始")
        assertEquals("纸上的字放中间", 680, column().width)
    }
}
