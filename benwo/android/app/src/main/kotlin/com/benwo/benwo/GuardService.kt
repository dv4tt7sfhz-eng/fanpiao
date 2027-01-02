package com.benwo.benwo

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.graphics.Rect
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.Display
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import android.widget.TextView
import android.widget.Toast
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executor
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/**
 * 无障碍服务「本我守护」：
 * 1. 你伸手点开刷的 App：先让声音停住，换路页马上出来，带你走三条路里的一条（判断在 Roads 里）；
 * 2. 专注、见面、定时锁机时，只放行你允许的 App；
 * 3. 色情内容一直拦。画面检查跟着风险变快变慢：推特、浏览器这类 App 每 2 秒查一次、一滑动就查；短视频每 6 秒；
 *    学习类不查。画面有点可疑就进入「高度警觉」，每秒查一次，并请本地大脑看一眼；
 * 4. 每 30 秒读一次屏幕文字，交给本地大脑（Gemma 4）看你在刷还是在做事；
 * 5. 每小时做一次分析；到点发提醒。
 * 屏幕文字和截图只在内存里用，不保存、不上传。
 */
class GuardService : AccessibilityService() {
    private val h = Handler(Looper.getMainLooper())
    private val shotPool = Executors.newSingleThreadExecutor()
    /** 守护刚关掉、截图才回来：丢掉就好 */
    private val shotExec = Executor { r -> try { shotPool.execute(r) } catch (_: RejectedExecutionException) {} }
    /** 在听亮屏、关屏 */
    private var listening = false
    private var widgetAt = 0L
    private var fg = ""
    private var prevApp = ""
    private var lastDecidedPkg = ""
    private var lastDecideAt = 0L
    private var lastMinute = -1L
    private var lastSampleAt = 0L
    private val nsfwHits = HashMap<String, Int>()
    private val brainCat = HashMap<String, Pair<String, Long>>()
    private val switchLog = ArrayDeque<Long>()

    // 画面检查
    private val scanRun = Runnable { scanNow() }
    private var scanAt = 0L
    private var lastScan = 0L
    private var scanning = false
    private var shortFail = false
    private var alertUntil = 0L
    private var alertPkg = ""
    private var risk = 0
    private var interval = 0L
    private val scanLog = ArrayDeque<Long>()
    private var lastScore = -1f
    private var lastScorePkg = ""
    private var lastScoreAt = 0L
    private var brainLookAt = 0L
    private var lastHome = 0L
    private var batteryLow = false
    private var batteryAt = 0L
    private var hot = 0

    private class Cfg(
        val at: Long, val conf: JSONObject, val adult: Boolean, val nsfw: Boolean,
        val watch: Set<String>, val sens: String, val incognito: Boolean,
    )
    private var cache: Cfg? = null

    private val tick = object : Runnable {
        override fun run() {
            try { sample() } catch (_: Throwable) { }
            h.postDelayed(this, 30_000L)
        }
    }

    private val screenRx = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            when (i.action) {
                Intent.ACTION_SCREEN_ON -> {
                    try { GuardStore(c).addPickup() } catch (_: Throwable) {}
                    planScan(800)
                    // 屏幕关着时不更新小组件，亮了再补
                    if (System.currentTimeMillis() - widgetAt > 5 * 60_000L) h.post { widget() }
                }
                Intent.ACTION_SCREEN_OFF -> {
                    h.removeCallbacks(scanRun)
                    scanAt = 0L
                    prevApp = ""
                }
            }
        }
    }

    companion object {
        private val moneyWords = listOf("银行", "支付宝", "云闪付", "证券", "基金", "金融", "钱包", "数字人民币", "医保")

        /** 跟钱有关的 App 里不读字、不截图 */
        fun closedEyes(ctx: Context, p: String): Boolean {
            if (p == "com.eg.android.AlipayGphone") return true
            val name = UsageReader.appLabel(ctx, p)
            return moneyWords.any { name.contains(it) }
        }

        @Volatile var instance: GuardService? = null
        private const val HOUR = 3_600_000L
        private val ignore = setOf("android", "com.android.systemui")
        private val settingsLike = setOf(
            "com.android.settings", "com.google.android.packageinstaller", "com.android.packageinstaller", "com.miui.packageinstaller",
            "com.miui.securitycenter", "com.huawei.systemmanager", "com.hihonor.systemmanager", "com.coloros.safecenter", "com.oplus.safecenter",
            "com.vivo.permissionmanager", "com.iqoo.secure", "com.samsung.android.lool", "com.samsung.android.sm_cn", "com.oneplus.security",
        )
        /** 设置页面上这些字和「本我」一起出现，多半是要关掉或卸载本我 */
        private val dangerWords = listOf(
            "无障碍", "卸载", "强行停止", "强制停止", "结束运行", "停用", "关闭", "设备管理", "清除数据", "清除存储", "删除",
            "Accessibility", "Uninstall", "Force stop", "Disable", "Deactivate",
        )
        /** 只在「日期和时间」那一页里才有的字 */
        private val clockWords = listOf("自动设置时间", "自动确定时间", "自动确定日期", "使用网络提供的时间", "自动设定时间", "Set time automatically", "Automatic date and time")
        private val safeCats = RuleEngine.SAFE
        private val junkCats = RuleEngine.JUNK
        private val watchCats = setOf("shortvideo", "feed", "video")

        /** 内置的「重点盯防」：最容易刷到色情内容的 App，再加上所有浏览器 */
        val BUILTIN_WATCH = setOf(
            "com.twitter.android", "com.reddit.frontpage", "org.telegram.messenger", "org.telegram.messenger.web",
            "org.thunderdog.challegram", "com.tumblr", "jp.pxv.android", "com.discord", "com.instagram.android",
            "com.instagram.barcelona", "com.facebook.katana", "com.sina.weibo", "com.zhiliaoapp.musically",
            "com.ss.android.ugc.trill", "com.google.android.youtube", "com.pinterest",
        ) + Classifier.BROWSERS

        fun watchOf(conf: JSONObject): Set<String> {
            val s = HashSet<String>()
            if (conf.optBoolean("watchBuiltIn", true)) s.addAll(BUILTIN_WATCH)
            conf.optJSONArray("watch")?.let { a -> for (i in 0 until a.length()) s.add(a.optString(i)) }
            return s
        }

        fun enabled(ctx: Context): Boolean {
            val s = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
            val cn = ComponentName(ctx, GuardService::class.java)
            return s.split(':').any {
                it.equals(cn.flattenToString(), ignoreCase = true) || it.equals(cn.flattenToShortString(), ignoreCase = true)
            }
        }

        fun lockAllows(ctx: Context, l: JSONObject, p: String): Boolean {
            if (p in Essentials.of(ctx) || p in settingsLike) return true
            val a = l.optJSONArray("allow") ?: return false
            for (i in 0 until a.length()) if (a.optString(i) == p) return true
            return false
        }

        /** 灵敏度 → （确定是成人内容的分数，可疑的分数） */
        fun thresholds(sens: String): Pair<Float, Float> = when (sens) {
            "low" -> 0.97f to 0.88f
            "high" -> 0.85f to 0.6f
            else -> 0.93f to 0.75f
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        h.removeCallbacks(tick)
        h.postDelayed(tick, 30_000L)
        // 又打开了：把「守护关掉了」那条通知收走
        Notifier.clear(this, 105)
        if (!listening) try {
            val f = IntentFilter().apply { addAction(Intent.ACTION_SCREEN_ON); addAction(Intent.ACTION_SCREEN_OFF) }
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(screenRx, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(screenRx, f)
            listening = true
        } catch (_: Throwable) {}
    }

    /** 守护被关掉了（有的手机会自己关）：告诉你一声，点一下回来打开 */
    override fun onUnbind(intent: Intent?): Boolean {
        try { Notifier.show(this, 105, "守护关掉了", "换路页不会再出现。想接着用，点这里重新打开。", "now") } catch (_: Throwable) {}
        return super.onUnbind(intent)
    }

    /** App 里改了设置：下次检查马上用新的 */
    fun invalidate() {
        cache = null
        h.post { planScan(500) }
    }

    private fun cfg(): Cfg {
        val now = SystemClock.uptimeMillis()
        cache?.let { if (now - it.at < 10_000L) return it }
        val conf = GuardStore(this).config()
        val adult = conf.optBoolean("adultBlock", true)
        val c = Cfg(
            now, conf, adult,
            adult && conf.optBoolean("nsfwImage", true) && Build.VERSION.SDK_INT >= 30,
            watchOf(conf), conf.optString("sensitivity", "mid"),
            adult && RuleBook.on(conf, "incognito"),
        )
        cache = c
        return c
    }

    private fun imePackage(): String =
        Settings.Secure.getString(contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)?.substringBefore('/') ?: ""

    private fun lit() = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive

    private fun widget() { widgetAt = System.currentTimeMillis(); BenwoWidget.refresh(this) }

    private fun current(): String = try { rootInActiveWindow?.packageName?.toString() ?: fg } catch (_: Throwable) { fg }

    /** 这个 App 现在算什么类别：本地大脑 5 分钟内判断过就用大脑的，否则用规则 */
    private fun catOf(p: String): String {
        brainCat[p]?.let { if (System.currentTimeMillis() - it.second < 5 * 60_000L) return it.first }
        return Classifier.categoryOf(p)
    }

    // 这里崩一次，整个守护就停了，崩多了系统还会把它关掉：看错一次只丢这一次
    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        try { event(e ?: return) } catch (t: Throwable) { Log.w("benwo", "这次没看成", t) }
    }

    private fun event(e: AccessibilityEvent) {
        if (e.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
            onScroll(e.packageName?.toString())
            return
        }
        if (e.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
            onPage(e.packageName?.toString())
            return
        }
        if (e.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val p = e.packageName?.toString() ?: return
        if (p in ignore || p == imePackage()) return
        watchPage(Classifier.isBrowser(p))
        if (p == packageName) { fg = p; return }
        val changed = p != fg
        fg = p
        look(p, changed, e.eventTime)
    }

    // ---------------- 浏览器里的网站 ----------------

    /** 浏览器包名 → 现在停在哪个认识的网站。只在内存里 */
    private val siteOf = HashMap<String, String>()
    /** 地址栏写着什么（测试时换掉） */
    internal var addressOf: (String) -> String? = { p -> rootInActiveWindow?.takeIf { it.packageName?.toString() == p }?.let { Sites.bar(it, p) } }

    /** 算「伸手」时 p 当成什么：浏览器停在短视频这类网站上，就按那个网站算 */
    private fun roadId(p: String) = siteOf[p] ?: p

    /** 看一眼地址栏；换了网站返回 true。看不到地址栏就当没换 */
    private fun readSite(p: String): Boolean {
        if (!Classifier.isBrowser(p)) return false
        val text = addressOf(p) ?: return false
        var site = Sites.match(text)
        if (site != null && site.cat in setOf("shortvideo", "feed", "video")) {
            val title = rootInActiveWindow?.let { Sites.title(it) } ?: ""
            if (Learn.isStudy(title)) site = null
        }
        // 平时不算「刷」的网站（白天的购物、新闻）：还按浏览器算
        val id = site?.id?.takeIf { GuardStore(this).scrolls(it, cfg().conf) }
        if (siteOf[p] == id) return false
        if (id == null) siteOf.remove(p) else siteOf[p] = id
        return true
    }

    /** 打开网页不换窗口，要盯着内容变化；只在浏览器在前面时听，省电 */
    private var watching = false
    private fun watchPage(on: Boolean) {
        if (on == watching) return
        val i = serviceInfo ?: return
        val bit = AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
        i.eventTypes = if (on) i.eventTypes or bit else i.eventTypes and bit.inv()
        serviceInfo = i
        watching = on
    }

    private var pageWaiting = false
    private val pageRun = Runnable {
        pageWaiting = false
        val p = fg
        if (current() != p || !readSite(p)) return@Runnable
        val st = GuardStore(this)
        if (st.activeLock() == null) roadGate(st, roadId(p), true)
    }

    /** 网页一直在变：半秒看一次地址栏就够了 */
    private fun onPage(p: String?) {
        if (p == null || p != fg || pageWaiting || !Classifier.isBrowser(p)) return
        pageWaiting = true
        h.postDelayed(pageRun, 500)
    }

    /** 屏幕上换成了 p：该拦的拦下。at 是系统说的那一刻（不知道就是 0） */
    private fun look(p: String, changed: Boolean, at: Long) {
        val now = System.currentTimeMillis()
        val st = GuardStore(this)
        val l = st.activeLock()
        if (l != null) {
            if (!lockAllows(this, l, p)) {
                InterceptActivity.startLock(this, p, l)
                return
            }
            if (l.optBoolean("strict") && p in settingsLike && protectHit()) {
                InterceptActivity.startProtect(this, p, l)
                return
            }
        }
        if (p in settingsLike && guardHit(st)) return
        val cat = catOf(p)
        if (changed) {
            track(p, now)
            risk = riskOf(p, cat, cfg())
            planScan(350)
        }
        // 上一页正在收：等它收完再看一眼，不然「走开以后马上又点开」会漏过去
        if (RoadActivity.coming || InterceptActivity.cover.near) again(p)
        if (st.blockedUntil(p) > now && !InterceptActivity.cover.near) {
            InterceptActivity.start(this, p, "adult", "刚才在这里识别到了成人内容。", rule = "adult")
            return
        }
        openedAt = at
        val moved = readSite(p)
        val gated = roadGate(st, roadId(p), changed || moved)
        openedAt = 0L
        if (gated) return
        val needText = st.pageRules(p).isNotEmpty() || Classifier.isBrowser(p)
        if (needText) rootInActiveWindow?.let {
            val text = collectText(it, 3000)
            if (pageHit(st, p, text) || incognitoHit(st, p, text)) return
        }
    }

    private var againFor = ""
    private var againLeft = 0
    private val againRun = object : Runnable {
        override fun run() {
            val p = againFor
            // 最前面不是它了（多半是换路页盖着，或者人已经走开）
            if (fg != p || current() != p) return
            if (RoadActivity.coming || InterceptActivity.cover.near) { if (--againLeft > 0) h.postDelayed(this, 400); return }
            // 叫过一直没露面：是手机拦住了，再叫也没用（见 checkPop）
            if (!RoadActivity.stuck) look(p, true, 0L)
        }
    }
    private fun again(p: String) {
        h.removeCallbacks(againRun)
        againFor = p
        againLeft = 6
        h.postDelayed(againRun, 400)
    }

    /** 叫了换路页，4 秒还没露面、人还在那个 App 里：手机不让后台弹出。说一声去哪打开，一天一次 */
    private fun checkPop(p: String) {
        val mark = RoadActivity.called
        h.postDelayed({
            if (RoadActivity.called != mark || !RoadActivity.stuck || !lit() || roadId(current()) != p) return@postDelayed
            Hush.off(this)
            RoadStore.setOpt(this, "stuck", "1")
            val st = GuardStore(this)
            if (st.notifiedToday("stuck")) return@postDelayed
            st.markNotified("stuck")
            Notifier.show(this, 106, "换路页被手机拦住了", SelfTest.popFix(Build.BRAND), "now")
        }, 4000)
    }

    // ======================= 三条路：伸手的那一秒 =======================

    /** 正在放行的：哪条路、哪个 App、到什么时候 */
    private class Pass(val road: String, val pkg: String, val until: Long)
    private var pass: Pass? = null

    /** 「我来做事」：在做事就不出声，开始往下刷了才回来 */
    private class Work(
        val road: String, val pkg: String, val since: Long, var minute: Int,
        /** 一共划了几下；放行时间到了以后又划了几下；本地大脑看到你真的在做事 */
        var swipes: Int = 0, var late: Int = 0, var seen: Boolean = false,
    )
    private var work: Work? = null

    /** 新习惯是「打开学习 App」：用满几分钟才记上 */
    private class Study(val road: String, val pkg: String, val need: Int, val self: Boolean, val since: Long, var secs: Int = 0)
    private var study: Study? = null
    /** 从换路页去的学习 App，自己也算「刷的 App」：放行到点以后，等你往下划再出来 */
    private var easy = ""

    private var seenAt = 0L
    private var ticks = 0
    /** 系统说「你点开了这个 App」的时刻；不是点开触发的就是 0 */
    private var openedAt = 0L

    fun switches5(): Int {
        val now = System.currentTimeMillis()
        while (switchLog.isNotEmpty() && now - switchLog.first() > 5 * 60_000L) switchLog.removeFirst()
        return switchLog.size
    }

    fun passed(road: String, pkg: String) = h.post { pass = Pass(road, pkg, System.currentTimeMillis() + Roads.PASS_MIN * 60_000L); work = null }

    fun stopPass() = h.post { pass = null; work = null }

    fun working(road: String, pkg: String) = h.post {
        val c = Calendar.getInstance()
        work = Work(road, pkg, System.currentTimeMillis(), c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE))
        pass = null
    }

    fun watchApp(road: String, pkg: String, minutes: Int, self: Boolean) = h.post { easy = pkg; study = Study(road, pkg, minutes * 60, self, System.currentTimeMillis()) }

    /** 你伸手了：认出原因，把换路页递过去。出手了返回 true */
    private fun roadGate(st: GuardStore, p: String, changed: Boolean, line: String = ""): Boolean {
        if (RoadActivity.coming || InterceptActivity.cover.near || !lit()) return false
        // 离开了那个 App：大脑看到你在做事，或者没怎么划，才算真的做了事
        work?.let { if (it.pkg != p && changed) endWork(if (it.seen || it.swipes < 15) false else null) }
        if (!st.scrolls(p, cfg().conf) || st.isAllowed(p)) return false
        val now = System.currentTimeMillis()
        // 放行刚到点、做事的时间刚到：等你往下划的那一下，不在看到一半的时候打断
        if (!changed && (pass?.pkg == p || work?.pkg == p || easy == p)) return false
        if (changed && far(if (Sites.of(p) != null) fg else p)) {
            h.postDelayed({ if (roadId(fg) == p && roadId(current()) == p) roadGate(st, p, true, line) }, 250)
            return false
        }
        val sig = RoadStore.sig(st, now, switches5())
        val s = RoadStore.read(this) { it }
        if (Roads.calmNow(s, now) != null) return false
        if (Roads.calmOver(s, now) != null && !changed) return false // 等你划走的那一下再问
        RoadStore.advance(this, now)
        val g = Roads.recognise(s, sig, now)
        val gate = Roads.gate(s, g.road, now, listOf(g.natural))
        // 观察期里点了「试一次」：这一次照样出来，看看在这台手机上行不行
        val trial = gate == null && changed && s.road(g.road).stage == Roads.OBSERVE && RoadStore.opt(this, "try") == "1"
        if (trial) RoadStore.setOpt(this, "try", "")
        if (gate == null && !trial) {
            // 观察期、停着的路：只记录
            if (changed && now - seenAt > 60_000L) {
                seenAt = now
                RoadStore.edit(this) { Roads.record(it, g.road, Roads.SEEN, p, now) }
            }
            return false
        }
        pass = null
        // 说好去学习 App、半路又伸手了：那次没做成，这次重新记
        study = null
        Hush.on(this)
        RoadStore.edit(this) { it.guesses++ }
        st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "road").put("road", g.road).put("reason", g.why))
        RoadActivity.gate(this, g.road, p, g.unsure, line, if (openedAt > 0) openedAt else SystemClock.uptimeMillis(), trial, g.why, g.natural)
        checkPop(p)
        return true
    }

    /** 窗口事件说点开了 p，可屏幕上是别的 App（比如 p 的小窗在动）：等一下再看，免得在微信上面弹出来 */
    private fun far(p: String): Boolean {
        val top = try { rootInActiveWindow?.packageName?.toString() } catch (_: Throwable) { null } ?: return false
        return top != p && top != packageName && top !in Essentials.of(this)
    }

    /** slipped：true 在刷，false 真的在做事，null 说不准（不记） */
    private fun endWork(slipped: Boolean?) {
        val w = work ?: return
        work = null
        if (slipped != null) RoadStore.edit(this) { Roads.workDone(it, w.pkg, w.minute, slipped) }
        if (slipped == true) GuardStore(this).allow(w.pkg, 0)
    }

    /** 你往下划了一下：放行的时间到了，就在这一下出来（不在看到一半的时候打断） */
    private fun roadSwipe(p: String) {
        if (RoadActivity.coming || InterceptActivity.cover.near) return
        val now = System.currentTimeMillis()
        val st = GuardStore(this)
        val calm = Roads.calmNow(RoadStore.read(this) { it }, now) != null
        // 放行到点时正好在安心刷里：不问了
        pass?.let { if (it.pkg == p && now >= it.until) { if (calm) pass = null else { closePass(it); return } } }
        if (easy == p && !st.isAllowed(p)) { easy = ""; roadGate(st, p, true); return }
        if (Roads.calmNow(RoadStore.read(this) { it }, now) == null && Roads.calmOver(RoadStore.read(this) { it }, now) != null && st.scrolls(p, cfg().conf) && !st.isAllowed(p)) {
            Hush.on(this)
            RoadActivity.calm(this, p)
            return
        }
        work?.let {
            if (it.pkg != p) return
            it.swipes++
            // 没有本地大脑时：5 分钟后又划了好几下，再问一次
            if (!st.isAllowed(p) && ++it.late >= 3) { endWork(null); roadGate(st, p, true) }
        }
    }

    private fun closePass(x: Pass) {
        pass = null
        Hush.on(this)
        RoadActivity.worth(this, x.road, x.pkg)
    }

    /** 每 30 秒看一次：放行到点 3 分钟还没划走、学习 App 用满了没有、你平常的样子 */
    private fun roadTick(st: GuardStore, p: String) {
        val now = System.currentTimeMillis()
        val sig = RoadStore.sig(st, now, switches5())
        // 你平常的样子先记在内存里，5 分钟存一次
        RoadStore.read(this) { Roads.learnBase(it, sig.minute, sig.switches5, sig.pickups30) }
        if (++ticks % 10 == 0) RoadStore.edit(this) { Roads.advance(it, now) }
        if (Roads.calmNow(RoadStore.read(this) { it }, now) != null) pass?.let { if (now >= it.until) pass = null }
        pass?.let { if (it.pkg == p && now - it.until > 3 * 60_000L) closePass(it) else if (now - it.until > 10 * 60_000L) pass = null }
        study?.let {
            if (it.pkg == p) it.secs += 30
            if (it.secs >= it.need) {
                study = null
                RoadStore.edit(this) { s -> Roads.record(s, it.road, if (it.self) Roads.SELF else Roads.NEW, it.pkg, now); Roads.advance(s, now) }
            } else if (now - it.since > 15 * 60_000L) {
                study = null
                if (!it.self) RoadStore.edit(this) { s -> Roads.record(s, it.road, Roads.LEFT, it.pkg, now) }
            }
        }
        val over = RoadStore.read(this) { Roads.calmOver(it, now) }
        if (over != null && now - over.end > 3 * 60_000L && st.scrolls(p, cfg().conf) && !st.isAllowed(p) && !RoadActivity.coming) {
            Hush.on(this)
            RoadActivity.calm(this, p)
            return
        }
        // 观察期刚结束、安心刷早就过了、放行过期又没被接住：这里补上
        if (pass == null && work == null) roadGate(st, p, false)
    }

    /** 记下切换 App 的次数 */
    private fun track(p: String, now: Long) {
        if (p in Essentials.of(this)) {
            prevApp = ""
            return
        }
        if (prevApp != p) {
            switchLog.addLast(now)
        }
        prevApp = p
        while (switchLog.isNotEmpty() && now - switchLog.first() > 5 * 60_000L) switchLog.removeFirst()
    }

    /** 设置保护打开时：设置里出现「本我」和「卸载、强行停止、无障碍……」，先拦下来 */
    private fun guardHit(st: GuardStore): Boolean {
        if (!st.protectGuard() || st.guardOpen() || InterceptActivity.showing) return false
        val root = rootInActiveWindow ?: return false
        val text = collectText(root, 4000)
        if (!text.contains("本我") || dangerWords.none { text.contains(it, ignoreCase = true) }) return false
        val p = root.packageName?.toString() ?: return false
        if (st.cooled("guardEv", 60_000L)) {
            st.mark("guardEv")
            RuleBook.advance(this, "protect")
            st.addEvent(JSONObject().put("p", p).put("label", "设置").put("kind", "guard").put("rule", "protect"))
        }
        InterceptActivity.start(this, p, "guard", rule = "protect")
        return true
    }

    /** 严格锁机时，设置里出现「本我」（比如要关掉无障碍、卸载本我），或者打开了改时间的那一页（把钟往前拨锁就没了），就先拦下 */
    private fun protectHit(): Boolean {
        val t = collectText(rootInActiveWindow ?: return false, 3000)
        return t.contains("本我") || clockWords.any { t.contains(it, true) }
    }

    // ======================= 画面检查：多久查一次，跟着风险变 =======================

    private fun catRisk(cat: String): Int = when (cat) {
        "adult" -> 4
        in watchCats -> 2
        in safeCats -> 0
        else -> 1
    }

    /**
     * 风险：4 高度警觉 / 3 重点盯防 / 2 短视频、信息流、视频 / 1 其他 / 0 学习、工具、系统（不查截图）。
     * 本地大脑说「在学习」也不会让抖音、B站这类 App 降到不查：按 App 本身的类别和大脑的判断取更高的那个。
     */
    private fun riskOf(p: String, cat: String, c: Cfg): Int {
        if (p == alertPkg && System.currentTimeMillis() < alertUntil) return 4
        val pc = Classifier.categoryOf(p)
        val r = maxOf(catRisk(cat), if (pc == "other") 0 else catRisk(pc))
        if (p in c.watch) return maxOf(3, r)
        if (p in Essentials.of(this)) return 0
        return r
    }

    private fun intervalOf(r: Int, c: Cfg): Long {
        var ms = when (r) { 4 -> 1000L; 3 -> 2000L; 2 -> 6000L; 1 -> 15000L; else -> return 0L }
        if (r < 4) ms = (ms * when (c.sens) { "low" -> 1.5; "high" -> 0.75; else -> 1.0 }).toLong()
        if (lowBattery()) ms = if (r >= 4) 1500L else ms * 2
        // 手机发热时放慢，免得越查越热
        when {
            hot >= 4 -> ms *= 4
            hot >= 3 -> ms = maxOf(ms * 2, 2000L)
        }
        return ms
    }

    private fun lowBattery(): Boolean {
        val now = SystemClock.uptimeMillis()
        if (now - batteryAt > 60_000L) {
            batteryAt = now
            hot = if (Build.VERSION.SDK_INT >= 29) try {
                (getSystemService(Context.POWER_SERVICE) as PowerManager).currentThermalStatus
            } catch (_: Throwable) { 0 } else 0
            batteryLow = try {
                val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                val lvl = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                lvl in 1..15 && !bm.isCharging
            } catch (_: Throwable) { false }
        }
        return batteryLow
    }

    /** 安排 delay 毫秒后查一次（已经安排了更早的就不动） */
    private fun planScan(delay: Long) {
        val at = SystemClock.uptimeMillis() + delay.coerceAtLeast(0L)
        if (scanAt != 0L && scanAt <= at) return
        h.removeCallbacks(scanRun)
        scanAt = at
        h.postAtTime(scanRun, at)
    }

    /** 一滑动就查（推特、浏览器最快 1.2 秒一次，短视频、信息流最快 3 秒一次） */
    private fun onScroll(p: String?) {
        if (p == null) return
        // 换路页、锁机页开着，还在下面（上面）划：是小窗或者分屏的另一半
        if (RoadActivity.showing || InterceptActivity.showing) leak(p)
        if (p != fg) return
        roadSwipe(roadId(p))
        if (risk < 2) return
        val gap = if (risk >= 3) 1200L else 3000L
        planScan(maxOf(600L, lastScan + gap - SystemClock.uptimeMillis()))
    }

    private fun scanNow() {
        scanAt = 0L
        if (Build.VERSION.SDK_INT < 30) return
        val c = cfg()
        if (!c.nsfw && !c.incognito) return
        if (!lit()) return
        if (scanning || InterceptActivity.showing) { planScan(1500); return }
        val p = current()
        if (p.isEmpty() || p == packageName || p in ignore || p == imePackage() || p in Essentials.of(this)) return
        val cat = catOf(p)
        risk = riskOf(p, cat, c)
        interval = intervalOf(risk, c)
        if (risk <= 0) return
        lastScan = SystemClock.uptimeMillis()
        shortFail = false
        capture(c, false) { score, dark, jpg -> afterScan(p, cat, score, dark, jpg, null) }
    }

    /** 截一张图，在后台线程里打分；截图用完就丢 */
    private fun capture(c: Cfg, wantJpg: Boolean, done: (Float, Float, ByteArray?) -> Unit) {
        if (closedEyes(this, current())) { done(-1f, 0f, null); return }
        if (Build.VERSION.SDK_INT < 30) { done(-1f, 0f, null); return }
        val mid = thresholds(c.sens).second
        val eyes = Brain.ready(this) && Brain.vision(this)
        scanning = true
        try {
            takeScreenshot(Display.DEFAULT_DISPLAY, shotExec, object : TakeScreenshotCallback {
                override fun onSuccess(res: ScreenshotResult) {
                    var score = -1f
                    var dark = 0f
                    var jpg: ByteArray? = null
                    try {
                        // 内存不够时 copy 会抛错：截图那块显存也要还掉
                        val bmp = res.hardwareBuffer.use { hb ->
                            val hw = Bitmap.wrapHardwareBuffer(hb, res.colorSpace)
                            try { hw?.copy(Bitmap.Config.ARGB_8888, false) } finally { hw?.recycle() }
                        }
                        if (bmp != null) {
                            if (c.nsfw) score = Vision.nsfwScore(this@GuardService, bmp)
                            dark = Vision.darkRatio(bmp)
                            if (wantJpg || (score >= mid && eyes)) jpg = Vision.jpeg(bmp)
                            bmp.recycle()
                        }
                    } catch (_: Throwable) {
                    }
                    h.post { scanning = false; done(score, dark, jpg) }
                }

                override fun onFailure(code: Int) {
                    h.post {
                        scanning = false
                        if (code == ERROR_TAKE_SCREENSHOT_INTERVAL_TIME_SHORT) shortFail = true
                        done(-1f, 0f, null)
                    }
                }
            })
        } catch (_: Throwable) {
            scanning = false
            done(-1f, 0f, null)
        }
    }

    private class Tick(val text: String, val r: Classifier.Result)

    private fun afterScan(p: String, cat: String, score: Float, dark: Float, jpg: ByteArray?, tick: Tick?) {
        val now = System.currentTimeMillis()
        if (score >= 0f) {
            scanLog.addLast(now)
            while (scanLog.isNotEmpty() && now - scanLog.first() > HOUR) scanLog.removeFirst()
            lastScore = score
            lastScorePkg = p
            lastScoreAt = now
        }
        val c = cfg()
        val st = GuardStore(this)
        val here = current() == p
        var stop = false
        if (here && !InterceptActivity.showing) {
            // 无痕窗口：浏览器里截到的是一片黑，但屏幕上读得到字
            if (c.incognito && dark >= 0.97f && Classifier.isBrowser(p)) {
                val text = rootInActiveWindow?.let { collectText(it, 2000) } ?: ""
                if (text.trim().length >= 30 || Classifier.INCOGNITO.any { text.contains(it, ignoreCase = true) }) stop = incognitoBlock(st, p)
            }
            if (!stop && score >= 0f && c.adult) stop = judgeImage(st, p, score, jpg, c)
        }
        if (tick != null) {
            if (!stop) think(st, p, tick.text, tick.r, score, jpg)
            return
        }
        when {
            shortFail -> planScan(1000)
            here -> intervalOf(riskOf(p, cat, c), c).let { if (it > 0) planScan(it) }
            else -> planScan(300)
        }
    }

    /** 图片小模型打的分：可疑就进入高度警觉、请大脑看；很高就拦下。拦下了返回 true */
    private fun judgeImage(st: GuardStore, p: String, score: Float, jpg: ByteArray?, c: Cfg): Boolean {
        val (hi, mid) = thresholds(c.sens)
        val n = if (score >= hi) (nsfwHits[p] ?: 0) + 1 else 0
        nsfwHits[p] = n
        val now = System.currentTimeMillis()
        if (score >= mid) {
            alertUntil = now + 120_000L
            alertPkg = p
            risk = 4
        }
        if (score >= hi && (n >= 2 || score >= 0.985f)) {
            adult(st, p, "画面识别（连续两次可能性很高）")
            return true
        }
        if (score >= mid && jpg != null && Brain.ready(this) && Brain.vision(this) && now - brainLookAt > 4000L) {
            // 图片小模型觉得可疑，请本地大脑再看一眼，避免冤枉
            brainLookAt = now
            Brain.checkAdultAsync(this, jpg) { res ->
                h.post {
                    if (res?.optBoolean("adult") == true && current() == p && !InterceptActivity.showing) {
                        adult(GuardStore(this), p, "本地大脑看了画面：${res.optString("why")}")
                    }
                }
            }
        }
        return false
    }

    private fun adult(st: GuardStore, p: String, why: String) {
        val conf = st.config()
        val min = RuleBook.param(this, conf, "adult", "block", 15)
        // 聊天 App 不封（误判了会耽误回消息），只弹出拦截页
        if (catOf(p) != "chat" && p !in Essentials.of(this)) st.block(p, min)
        nsfwHits[p] = 0
        RuleBook.advance(this, "adult")
        st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "adult").put("level", 4).put("reason", why).put("rule", "adult"))
        InterceptActivity.start(this, p, "adult", why, rule = "adult")
    }

    /** 无痕 / 隐身窗口：本我看不到画面，回到桌面 */
    private fun incognitoHit(st: GuardStore, p: String, text: String): Boolean {
        if (!Classifier.isBrowser(p) || !cfg().incognito) return false
        if (Classifier.INCOGNITO.none { text.contains(it, ignoreCase = true) }) return false
        return incognitoBlock(st, p)
    }

    private fun incognitoBlock(st: GuardStore, p: String): Boolean {
        val now = System.currentTimeMillis()
        if (now - lastHome < 1500L) return true
        lastHome = now
        performGlobalAction(GLOBAL_ACTION_HOME)
        val line = RuleBook.tipLine(this, "incognito")
        Toast.makeText(this, "本我：无痕 / 隐身窗口里，本我看不到画面。先关掉无痕再用。" + if (line.isNotEmpty()) "\n$line" else "", Toast.LENGTH_LONG).show()
        if (st.cooled("incog_$p", 60_000L)) {
            st.mark("incog_$p")
            RuleBook.advance(this, "incognito")
            st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "rule").put("rule", "incognito").put("act", "back").put("reason", "无痕窗口"))
        }
        return true
    }

    /** 守护体检用：上次识别、上次大脑判断、最近一小时查了几次画面 */
    fun selfInfo(): JSONObject {
        val m = scanInfo()
        return JSONObject().put("lastSample", lastSampleAt).put("lastDecide", lastDecideAt)
            .put("n1h", m["n1h"] as Int).put("hot", m["hot"] as Boolean).put("low", m["low"] as Boolean)
    }

    /** 给 App 看：现在多久查一次画面、最近一小时查了几次 */
    fun scanInfo(): Map<String, Any> {
        val now = System.currentTimeMillis()
        while (scanLog.isNotEmpty() && now - scanLog.first() > HOUR) scanLog.removeFirst()
        return mapOf(
            "risk" to risk, "ms" to interval, "n1h" to scanLog.size, "alert" to (now < alertUntil),
            "pkg" to fg, "low" to lowBattery(), "hot" to (hot >= 3),
        )
    }

    // ======================= 每 30 秒一次 =======================

    private fun sample() {
        val st = GuardStore(this)
        val now = System.currentTimeMillis()
        lastSampleAt = now
        if (now / 60_000L != lastMinute) {
            lastMinute = now / 60_000L
            try { Notifier.tick(this) } catch (_: Throwable) {}
            if (lastMinute % 5 == 0L && lit()) widget()
        }
        if (!lit()) {
            Brain.unloadIfIdle(5 * 60_000L)
            return
        }
        if (scanAt == 0L && !scanning) planScan(1000)
        if (now - st.lastAnalysis() > HOUR) {
            st.markAnalysis()
            Analyzer.runAsync(applicationContext)
        }
        val l = st.activeLock()
        if (l != null) beside(l)?.let { InterceptActivity.startLock(this, it, l); return }
        val root = rootInActiveWindow ?: return
        val p = root.packageName?.toString() ?: return
        if (p == packageName || p in ignore || p == imePackage()) return
        if (l != null && !lockAllows(this, l, p)) {
            InterceptActivity.startLock(this, p, l)
            return
        }
        if (p in settingsLike && guardHit(st)) return
        // 关掉了「看屏幕」：只按 App 算时间，三条路照样走
        if (!st.sampleOn()) {
            st.addUsage(p, catOf(p), 30)
            readSite(p)
            roadTick(st, roadId(p))
            return
        }
        val text = collectText(root, 1500)
        val r0 = Classifier.classify(p, text)
        val r = brainCat[p]?.takeIf { now - it.second < 5 * 60_000L && !r0.adult }?.let { Classifier.Result(it.first, false) } ?: r0
        st.addUsage(p, r.cat, 30)
        if (r.adult && st.adultBlock() && !InterceptActivity.showing) {
            adult(st, p, "屏幕上的文字")
            return
        }
        if (pageHit(st, p, text) || incognitoHit(st, p, text)) return
        readSite(p)
        roadTick(st, roadId(p))
        if (RoadActivity.showing) return
        val wantImg = Build.VERSION.SDK_INT >= 30 && Brain.ready(this) && Brain.vision(this)
        if (wantImg && !scanning) {
            capture(cfg(), true) { score, dark, jpg -> afterScan(p, r.cat, score, dark, jpg, Tick(text, r)) }
        } else {
            think(st, p, text, r, if (lastScorePkg == p && now - lastScoreAt < 60_000L) lastScore else -1f, null)
        }
    }

    /** 分屏、画中画：你碰的是这一半，另一半在放的也不能漏。返回锁机时不该开着的那个 */
    private fun beside(l: JSONObject): String? {
        if (InterceptActivity.cover.near) return null
        val all = try { windows.filter { it.type == AccessibilityWindowInfo.TYPE_APPLICATION }.mapNotNull { w -> w.root?.packageName?.toString()?.let { it to (Build.VERSION.SDK_INT >= 26 && w.isInPictureInPictureMode) } } } catch (_: Throwable) { return null }
        if (all.map { it.first }.distinct().size < 2) return null
        val bad = all.filter { it.first != packageName && it.first !in ignore && !lockAllows(this, l, it.first) }
        bad.firstOrNull { !it.second }?.let { return it.first }
        // 画中画的小窗回桌面也还在：一直盖就什么都做不了，五分钟提一次
        val pip = bad.firstOrNull()?.first ?: return null
        val st = GuardStore(this)
        if (!st.cooled("pip_$pip", 300_000L)) return null
        st.mark("pip_$pip")
        return pip
    }

    /**
     * 小窗浮在换路页上面：页面出来了，人还在小窗里往下划。拿一块板把小窗盖住，点一下回桌面。
     * 只在真的划了的那一下才盖；页面走了就收。
     */
    private var shield: View? = null
    internal fun shielded() = shield != null
    private fun leak(p: String) {
        val since = maxOf(if (RoadActivity.showing) RoadActivity.cover.since else 0L, if (InterceptActivity.showing) InterceptActivity.cover.since else 0L)
        if (shield != null || since <= 0L || SystemClock.elapsedRealtime() - since < 2000L || p == packageName || current() != p) return
        val st = GuardStore(this)
        val l = st.activeLock()
        if (if (l != null) lockAllows(this, l, p) else !st.scrolls(roadId(p), cfg().conf) || st.isAllowed(roadId(p))) return
        val box = Rect().also { rootInActiveWindow?.getBoundsInScreen(it) }
        if (box.isEmpty) return
        val v = TextView(this).apply {
            text = "先离开这里\n点一下回桌面"
            gravity = Gravity.CENTER
            textSize = 18f
            setTextColor(0xFFE8ECEF.toInt())
            setBackgroundColor(0xFF0B0C0E.toInt())
            setOnClickListener { unshield(); performGlobalAction(GLOBAL_ACTION_HOME) }
        }
        val at = WindowManager.LayoutParams(
            box.width(), box.height(), box.left, box.top, WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN, PixelFormat.OPAQUE,
        ).apply { gravity = Gravity.TOP or Gravity.START }
        try { (getSystemService(Context.WINDOW_SERVICE) as WindowManager).addView(v, at); shield = v } catch (_: Throwable) { return }
        h.postDelayed(object : Runnable {
            // 页面走了，或者盖了半分钟，就收：宁可再盖一次，也不能一直挡着
            private var left = 30
            override fun run() { if (shield !== v) return; if (--left <= 0 || !(RoadActivity.showing || InterceptActivity.showing)) unshield() else h.postDelayed(this, 1000) }
        }, 1000)
    }
    private fun unshield() {
        val v = shield ?: return
        shield = null
        try { (getSystemService(Context.WINDOW_SERVICE) as WindowManager).removeView(v) } catch (_: Throwable) {}
    }

    // ======================= 本地大脑 =======================

    /** 交给本地大脑判断（风险越高问得越勤；大脑在忙就跳过这次） */
    private fun think(st: GuardStore, p: String, text: String, r: Classifier.Result, score: Float, jpg: ByteArray?) {
        if (!Brain.ready(this) || InterceptActivity.showing) return
        val now = System.currentTimeMillis()
        val changed = p != lastDecidedPkg
        val gap = now - lastDecideAt
        val watched = p in cfg().watch
        val should = when (st.brain().optString("freq", "smart")) {
            "max" -> true
            "save" -> changed || gap > 10 * 60_000L || (watched && gap > 2 * 60_000L)
            else -> when {
                watched || r.cat in junkCats -> true
                r.cat in safeCats -> changed || gap > 5 * 60_000L
                r.cat == "chat" -> changed || gap > 2 * 60_000L
                else -> changed || gap > 60_000L
            }
        }
        if (!should) return
        val prompt = prompt(st, p, text, r, score)
        val started = Brain.decideAsync(this, prompt, jpg) { d -> if (d != null) h.post { apply(p, r, d) } }
        if (started) {
            lastDecidedPkg = p
            lastDecideAt = now
        }
    }

    private fun catName(c: String) = Analyzer.names[c] ?: c

    private fun prompt(st: GuardStore, p: String, text: String, r: Classifier.Result, score: Float): String {
        fun name(x: String) = st.label(x).let { if (it == x) UsageReader.appLabel(this, x) else it }
        val recent = st.recentApps(30).filter { it.second > 0 }.take(4).joinToString("、") { "${name(it.first)} ${it.second} 分钟" }
        return """时间：${SimpleDateFormat("HH:mm", Locale.CHINA).format(Date())}
正在用：${name(p)}（${catName(Classifier.categoryOf(p))}）
屏幕文字：${text.replace(Regex("\\s+"), " ").take(600).ifBlank { "（没有读到文字）" }}
画面色情检测：${if (score < 0) "没有截图" else "${(score * 100).toInt()}%（只供参考）"}
最近30分钟：${recent.ifEmpty { "几乎没用手机" }}"""
    }

    /**
     * 大脑看完了：更新类别；是色情就拦；你说「我来做事」却在刷，就把换路页递回来。
     * 别的时候它只看不出手，要不要出手由三条路决定。
     */
    private fun apply(p: String, r: Classifier.Result, d: JSONObject) {
        val st = GuardStore(this)
        val now = System.currentTimeMillis()
        val seen = d.optString("cat", r.cat)
        var cat = seen
        // 抖音、小红书、游戏、淘宝这类 App，大脑不能把它们改成「学习」「聊天」（防止误判后放松检查）
        val pc = Classifier.categoryOf(p)
        if (pc in setOf("shortvideo", "feed", "game", "shopping") && cat != "adult" && cat !in junkCats) cat = pc
        brainCat[p] = cat to now
        if (cat != r.cat) st.recat(p, r.cat, cat, 30)
        val adult = cat == "adult" && st.adultBlock()
        val doing = if (cat == "chat") "在聊天" else d.optString("doing")
        st.addBrainLog(JSONObject().put("p", p).put("doing", doing).put("cat", cat).put("action", if (adult) "lock" else "none").put("ms", d.optLong("ms")))
        if (adult) {
            if (current() == p && !InterceptActivity.showing) adult(st, p, "本地大脑：${d.optString("doing")}")
            return
        }
        val w = work ?: return
        if (w.pkg != roadId(p) || current() != p) return
        if (seen in setOf("shortvideo", "feed", "video", "game") && w.swipes >= 3) {
            endWork(true)
            roadGate(st, roadId(p), true, "事情做完了，收工")
        } else {
            // 真的在做事：接着放行
            w.swipes = 0
            w.late = 0
            w.seen = true
            st.allow(w.pkg, 3)
        }
    }

    private var lastPageBack = 0L

    /** 屏蔽页面：这个 App 的屏幕上出现了你设的词，就按一下返回键退出那个页面 */
    private fun pageHit(st: GuardStore, p: String, text: String): Boolean {
        val words = st.pageRules(p)
        if (words.isEmpty() || st.isAllowed(p)) return false
        val w = words.firstOrNull { text.contains(it) } ?: return false
        val now = System.currentTimeMillis()
        if (now - lastPageBack < 1500L) return true
        lastPageBack = now
        performGlobalAction(GLOBAL_ACTION_BACK)
        Toast.makeText(this, "本我：「$w」这个页面被你屏蔽了", Toast.LENGTH_SHORT).show()
        if (st.cooled("page_$p", 60_000L)) {
            st.mark("page_$p")
            RuleBook.advance(this, "page")
            st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "page").put("rule", "page").put("reason", "屏蔽了「$w」"))
        }
        return true
    }

    /** 收集屏幕上能看到的文字（最多 maxChars 个字，最多看 400 个控件），只在内存里用 */
    private fun collectText(root: AccessibilityNodeInfo, maxChars: Int): String {
        if (closedEyes(this, root.packageName?.toString() ?: "")) return ""
        val sb = StringBuilder()
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var seen = 0
        while (queue.isNotEmpty() && seen < 400 && sb.length < maxChars) {
            val n = queue.removeFirst()
            seen++
            if (n.isPassword) continue
            n.text?.let { sb.append(it).append(' ') }
            n.contentDescription?.let { sb.append(it).append(' ') }
            for (i in 0 until n.childCount) n.getChild(i)?.let { queue.add(it) }
        }
        return if (sb.length > maxChars) sb.substring(0, maxChars) else sb.toString()
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        h.removeCallbacksAndMessages(null)
        unshield()
        try { unregisterReceiver(screenRx) } catch (_: Throwable) {}
        listening = false
        shotPool.shutdown()
        // 有的手机先开新的、再关旧的：别把新的那个抹掉
        if (instance === this) instance = null
        super.onDestroy()
    }
}
