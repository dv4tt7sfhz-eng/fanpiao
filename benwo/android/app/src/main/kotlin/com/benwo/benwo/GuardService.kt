package com.benwo.benwo

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.view.Display
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

/**
 * 无障碍服务「本我守护」：
 * 1. 专注、见面、定时锁机时，只放行你允许的 App；
 * 2. 你打开被守护的 App 时，弹出一步步变严的拦截页；
 * 3. 画面检查跟着风险变快变慢：推特、浏览器这类 App 每 2 秒查一次、一滑动就查；短视频每 6 秒；
 *    学习类不查。画面有点可疑就进入「高度警觉」，每秒查一次，并请本地大脑看一眼；
 * 4. 锁机规则全部来自「脑科学 1000 条」：深夜、起床、无限滚动、任务落后、频繁拿起手机……
 *    每次拦你都会说出是哪条规则、依据哪条知识；
 * 5. 每 30 秒读一次屏幕文字，交给本地大脑（Gemma 4）判断你在做什么、该用哪条规则；
 * 6. 每小时做一次分析，决定接下来松一点还是紧一点；到点发提醒。
 * 屏幕文字和截图只在内存里用，不保存、不上传。
 */
class GuardService : AccessibilityService() {
    private val h = Handler(Looper.getMainLooper())
    private val shotExec = Executors.newSingleThreadExecutor()
    private var fg = ""
    private var prevApp = ""
    private var lastDecidedPkg = ""
    private var lastDecideAt = 0L
    private var lastMinute = -1L
    private var lastSampleAt = 0L
    private val nsfwHits = HashMap<String, Int>()
    private val brainCat = HashMap<String, Pair<String, Long>>()
    private val switchLog = ArrayDeque<Long>()
    private val quickLog = ArrayDeque<Long>()
    private val leftAt = HashMap<String, Long>()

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
                }
                Intent.ACTION_SCREEN_OFF -> {
                    h.removeCallbacks(scanRun)
                    scanAt = 0L
                    // 放下手机再拿起来，不算「离开不到 2 分钟又回来」
                    leftAt.clear()
                    prevApp = ""
                }
            }
        }
    }

    companion object {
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
        private val safeCats = RuleEngine.SAFE
        private val junkCats = RuleEngine.JUNK
        private val rank = RuleEngine.rank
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
        try {
            val f = IntentFilter().apply { addAction(Intent.ACTION_SCREEN_ON); addAction(Intent.ACTION_SCREEN_OFF) }
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(screenRx, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(screenRx, f)
        } catch (_: Throwable) {}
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

    private fun current(): String = try { rootInActiveWindow?.packageName?.toString() ?: fg } catch (_: Throwable) { fg }

    /** 这个 App 现在算什么类别：本地大脑 5 分钟内判断过就用大脑的，否则用规则 */
    private fun catOf(p: String): String {
        brainCat[p]?.let { if (System.currentTimeMillis() - it.second < 5 * 60_000L) return it.first }
        return Classifier.categoryOf(p)
    }

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        if (e == null) return
        if (e.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
            onScroll(e.packageName?.toString())
            return
        }
        if (e.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val p = e.packageName?.toString() ?: return
        if (p in ignore || p == imePackage()) return
        if (p == packageName) { fg = p; return }
        val changed = p != fg
        fg = p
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
            track(p, cat, now)
            risk = riskOf(p, cat, cfg())
            planScan(350)
        }
        if (st.blockedUntil(p) > now && !InterceptActivity.showing) {
            InterceptActivity.start(this, p, 4, "adult", "刚才在这里识别到了成人内容。", rule = "adult")
            return
        }
        if (rules(st, p, cat)) return
        val needText = st.pageRules(p).isNotEmpty() || Classifier.isBrowser(p)
        if (needText) rootInActiveWindow?.let {
            val text = collectText(it, 3000)
            if (pageHit(st, p, text) || incognitoHit(st, p, text)) return
        }
        if (!changed) return
        if (st.isGuarded(p) && !st.isAllowed(p) && !InterceptActivity.showing) {
            val n = st.logAttempt(p)
            var level = st.level(n)
            var rule = "open"
            var say = ""
            val conf = st.config()
            val back = st.returnedMinutes(p)
            if (RuleBook.on(conf, "relapse") && back in 0 until RuleBook.param(this, conf, "relapse", "gap", 15) && level < 3) {
                level = 3
                rule = "relapse"
                say = "放行的时间刚到 $back 分钟，又回来了。"
            }
            RuleBook.advance(this, rule)
            st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "open").put("level", level).put("rule", rule))
            InterceptActivity.start(this, p, level, "open", say, rule = rule)
            return
        }
        // 不在守护名单里的娱乐 App：按脑科学规则看要不要拦
        if (cat in junkCats || cat == "news") checkRules(st, p, cat, opening = true)
    }

    /** 记下切换 App、离开不到 2 分钟又回来（无聊刷）的次数 */
    private fun track(p: String, cat: String, now: Long) {
        if (p in Essentials.of(this)) {
            // 回到桌面、去打电话：算离开了上一个 App
            if (prevApp.isNotEmpty()) leftAt[prevApp] = now
            prevApp = ""
            return
        }
        if (prevApp.isNotEmpty() && prevApp != p) leftAt[prevApp] = now
        if (prevApp != p) {
            switchLog.addLast(now)
            val left = leftAt[p]
            if (cat in junkCats && left != null && now - left < 120_000L) quickLog.addLast(now)
        }
        prevApp = p
        while (switchLog.isNotEmpty() && now - switchLog.first() > 5 * 60_000L) switchLog.removeFirst()
        while (quickLog.isNotEmpty() && now - quickLog.first() > 20 * 60_000L) quickLog.removeFirst()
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
        InterceptActivity.start(this, p, 4, "guard", rule = "protect")
        return true
    }

    /** 严格锁机时，设置里出现「本我」（比如要关掉无障碍、卸载本我），就先拦下 */
    private fun protectHit(): Boolean {
        val root = rootInActiveWindow ?: return false
        return collectText(root, 3000).contains("本我")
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
        if (p == null || p != fg || risk < 2) return
        val gap = if (risk >= 3) 1200L else 3000L
        planScan(maxOf(600L, lastScan + gap - SystemClock.uptimeMillis()))
    }

    private fun scanNow() {
        scanAt = 0L
        if (Build.VERSION.SDK_INT < 30) return
        val c = cfg()
        if (!c.nsfw && !c.incognito) return
        if (!(getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive) return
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
                        val hb = res.hardwareBuffer
                        val hw = Bitmap.wrapHardwareBuffer(hb, res.colorSpace)
                        val bmp = hw?.copy(Bitmap.Config.ARGB_8888, false)
                        hw?.recycle()
                        hb.close()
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
        InterceptActivity.start(this, p, 4, "adult", why, rule = "adult")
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
            lockEndNotice(st, now)
            if (lastMinute % 5 == 0L) BenwoWidget.refresh(this)
            cycleNotice(st, now)
        }
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!pm.isInteractive) {
            Brain.unloadIfIdle(5 * 60_000L)
            return
        }
        if (scanAt == 0L && !scanning) planScan(1000)
        if (now - st.lastAnalysis() > HOUR) {
            st.markAnalysis()
            Analyzer.runAsync(applicationContext)
        }
        val root = rootInActiveWindow ?: return
        val p = root.packageName?.toString() ?: return
        if (p == packageName || p in ignore || p == imePackage()) return
        val l = st.activeLock()
        if (l != null && !lockAllows(this, l, p)) {
            InterceptActivity.startLock(this, p, l)
            return
        }
        if (p in settingsLike && guardHit(st)) return
        if (!st.sampleOn()) return
        val text = collectText(root, 1500)
        val r0 = Classifier.classify(p, text)
        val r = brainCat[p]?.takeIf { now - it.second < 5 * 60_000L && !r0.adult }?.let { Classifier.Result(it.first, false) } ?: r0
        st.addUsage(p, r.cat, 30)
        if (r.adult && st.adultBlock() && !InterceptActivity.showing) {
            adult(st, p, "屏幕上的文字")
            return
        }
        if (pageHit(st, p, text) || incognitoHit(st, p, text)) return
        if (rules(st, p, r.cat)) return
        if (checkRules(st, p, r.cat, opening = false)) return
        val wantImg = Build.VERSION.SDK_INT >= 30 && Brain.ready(this) && Brain.vision(this)
        if (wantImg && !scanning) {
            capture(cfg(), true) { score, dark, jpg -> afterScan(p, r.cat, score, dark, jpg, Tick(text, r)) }
        } else {
            think(st, p, text, r, if (lastScorePkg == p && now - lastScoreAt < 60_000L) lastScore else -1f, null)
        }
    }

    // ======================= 脑科学锁机规则 =======================

    private fun nextAt(minuteOfDay: Int): Long {
        val c = Calendar.getInstance()
        val nowMin = c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)
        c.set(Calendar.HOUR_OF_DAY, minuteOfDay / 60)
        c.set(Calendar.MINUTE, minuteOfDay % 60)
        c.set(Calendar.SECOND, 0)
        c.set(Calendar.MILLISECOND, 0)
        if (minuteOfDay <= nowMin) c.add(Calendar.DAY_OF_YEAR, 1)
        return c.timeInMillis
    }

    private fun evaluate(st: GuardStore, p: String, cat: String, opening: Boolean): List<RuleEngine.Hit> {
        val conf = st.config()
        val now = System.currentTimeMillis()
        val prof = conf.optJSONObject("profile") ?: JSONObject()
        val cal = Calendar.getInstance()
        val minute = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val sleep = RuleEngine.parseHm(prof.optString("sleep", ""))
        val wake = RuleEngine.parseHm(prof.optString("wake", ""))
        while (switchLog.isNotEmpty() && now - switchLog.first() > 5 * 60_000L) switchLog.removeFirst()
        while (quickLog.isNotEmpty() && now - quickLog.first() > 20 * 60_000L) quickLog.removeFirst()
        val mood = (conf.optJSONObject("remind") ?: JSONObject()).optInt("mood", 0)
        val sig = RuleEngine.Sig(
            pkg = p, cat = cat, opening = opening, minute = minute, sleep = sleep, wake = wake,
            untilWake = if (wake == null) 0L else nextAt(wake),
            prime = RuleEngine.primeRanges(prof.optString("focus", "")),
            streak = { st.streakOf(it) }, screen = st.screenStreakMinutes(),
            pickups30 = st.pickups(30), switches5 = switchLog.size, quick20 = quickLog.size,
            behind = (conf.optJSONObject("goal") ?: JSONObject()).optBoolean("behind"),
            moodLow = mood in 1..2, returnedMin = st.returnedMinutes(p),
        )
        return RuleEngine.evaluate(sig, { RuleBook.on(conf, it) }, { id, k, d -> RuleBook.param(this, conf, id, k, d) })
    }

    /** 看现在触发了哪些规则，按最重的那条处理。拦下了返回 true */
    private fun checkRules(st: GuardStore, p: String, cat: String, opening: Boolean): Boolean {
        if (InterceptActivity.showing || st.isAllowed(p)) return false
        for (hit in evaluate(st, p, cat, opening)) {
            val done = fire(st, p, hit) ?: continue
            return done != "nudge"
        }
        return false
    }

    /** 落实一条规则：提醒一句 / 弹出拦截页 / 休息到某个时间。在冷却中就返回 null */
    private fun fire(st: GuardStore, p: String, hit: RuleEngine.Hit, doing: String = ""): String? {
        val act = RuleEngine.cap(hit.act, hit.rule, st.strictness())
        if (act == "none" || st.exempted(hit.rule, p)) return null
        val coolMin = when {
            act == "rest" -> 0
            act == "nudge" -> if (hit.rule == "move" || hit.rule == "studyBreak") 45 else 30
            hit.rule == "night" -> 15
            hit.rule in RuleEngine.OPENING_RULES -> 5
            else -> 20
        }
        val key = if (act == "nudge") "r_${hit.rule}" else "r_${hit.rule}_${act}_$p"
        if (coolMin > 0 && !st.cooled(key, coolMin * 60_000L)) return null
        st.mark(key)
        RuleBook.advance(this, hit.rule)
        st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "rule").put("rule", hit.rule).put("act", act).put("reason", hit.say))
        when (act) {
            "nudge" -> {
                val line = RuleBook.tipLine(this, hit.rule)
                Toast.makeText(this, "本我：${hit.say}" + if (line.isNotEmpty()) "\n$line" else "", Toast.LENGTH_LONG).show()
            }
            "rest" -> {
                st.setRest(hit.until, hit.rule)
                InterceptActivity.start(this, p, 4, "rest", hit.say, doing, hit.rule)
            }
            else -> InterceptActivity.start(this, p, when (act) { "wait" -> 2; "reason" -> 3; else -> 4 }, "rule", hit.say, doing, hit.rule)
        }
        return act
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
        val now = Date()
        val prof = st.profile()
        val sleep = prof.optString("sleep", "")
        val wake = prof.optString("wake", "")
        val g = st.goal()
        val recent = st.recentApps(30).filter { it.second > 0 }.take(4).joinToString("、") { "${st.label(it.first).let { l -> if (l == it.first) UsageReader.appLabel(this, it.first) else l }} ${it.second} 分钟" }
        val label = st.label(p).let { if (it == p) UsageReader.appLabel(this, p) else it }
        val why = st.allowReason(p)
        val mode = when (st.mode()) {
            "loose" -> "宽松"; "normal" -> "正常"; "strict" -> "严格"
            else -> "自动（最近一次分析建议：" + mapOf("loose" to "放松", "normal" to "保持", "strict" to "收紧")[st.aiTighten()] + "）"
        }
        val todo = if (g.optInt("todayTotal") == 0) "今天没有安排任务" else
            "完成 ${g.optInt("todayDone")}/${g.optInt("todayTotal")}" + (g.optString("nextTask").let { if (it.isEmpty()) "" else "；下一个任务：$it" }) +
                (if (g.optBoolean("behind")) "（有任务已经过了时间还没做）" else "")
        val fired = evaluate(st, p, r.cat, false).take(3).joinToString("；") { h ->
            "${h.rule} ${RuleBook.rule(this, h.rule)?.name ?: h.rule}（${h.say}）"
        }
        val clean = text.replace(Regex("\\s+"), " ").take(600)
        return """时间：${SimpleDateFormat("M月d日 EEEE HH:mm", Locale.CHINA).format(now)}${if (sleep.isNotEmpty()) "（用户 $sleep 睡觉，$wake 起床）" else ""}
模式：$mode
正在用：$label（${catName(r.cat)}）${if (st.isGuarded(p)) "，在用户选的守护名单里" else ""}
已经连续用了：${st.streakMinutes(p)} 分钟
是否刚被放行：${if (why.isNotEmpty()) "是，理由：$why" else if (st.isAllowed(p)) "是" else "否"}
屏幕文字：${clean.ifEmpty { "（没有读到文字）" }}
画面色情检测：${if (score < 0) "没有截图" else "${(score * 100).toInt()}%（只供参考）"}
最近30分钟：${recent.ifEmpty { "几乎没用手机" }}
已经触发的脑科学规则：${fired.ifEmpty { "没有" }}
目标：${g.optString("title", "未设置")}${g.optString("week").let { if (it.isEmpty()) "" else "；本周：$it" }}
今天的进度：$todo"""
    }

    /**
     * 把大脑的判断落实。大脑只能在脑科学规则允许的范围里出手：
     * 说不出依据哪条规则，最多轻轻提醒；规则本身已经触发的，至少按规则来。
     */
    private fun apply(p: String, r: Classifier.Result, d: JSONObject) {
        val st = GuardStore(this)
        val now = System.currentTimeMillis()
        var cat = d.optString("cat", r.cat)
        // 抖音、小红书、游戏、淘宝这类 App，大脑不能把它们改成「学习」「聊天」（防止误判后放松检查）
        val pc = Classifier.categoryOf(p)
        if (pc in setOf("shortvideo", "feed", "game", "shopping") && cat != "adult" && cat !in junkCats) cat = pc
        brainCat[p] = cat to now
        if (cat != r.cat) st.recat(p, r.cat, cat, 30)
        if (current() == p && cat != r.cat && rules(st, p, cat)) {
            st.addBrainLog(JSONObject().put("p", p).put("doing", d.optString("doing")).put("cat", cat).put("action", "lock")
                .put("raw", d.optString("action")).put("say", "超过了你定的规则").put("risk", d.optInt("risk")).put("ms", d.optLong("ms")))
            return
        }
        if (cat == "adult" && st.adultBlock()) {
            st.addBrainLog(JSONObject().put("p", p).put("doing", d.optString("doing")).put("cat", cat).put("action", "lock").put("rule", "adult")
                .put("raw", d.optString("action")).put("say", d.optString("say")).put("risk", d.optInt("risk")).put("ms", d.optLong("ms")))
            if (current() == p && !InterceptActivity.showing) adult(st, p, "本地大脑：${d.optString("doing")}")
            return
        }
        var rule = d.optString("rule", "none")
        var action = d.optString("action", "none")
        val hits = if (st.isAllowed(p)) emptyList() else evaluate(st, p, cat, false)
        val known = RuleBook.rule(this, rule)
        // 看时间、看次数的规则（深夜、起床、拿起手机……）要真的触发了才算数，大脑不能自己认定
        val signalOnly = rule in RuleEngine.SIGNAL_RULES && hits.none { it.rule == rule }
        if (known == null || signalOnly) {
            if ((rank[action] ?: 0) > 1) action = "nudge"
            rule = "none"
        } else if ((rank[action] ?: 0) > (rank[known.act] ?: 0)) {
            action = known.act
        }
        if (cat in safeCats && rule !in setOf("studyBreak", "move", "switch")) action = "none"
        // 大脑自己加重的部分：守护名单外的 App 最多提醒，已放行的也最多提醒
        var cap = when (st.strictness()) { "loose" -> "wait"; "strict" -> "lock"; else -> "reason" }
        if (!st.brain().optBoolean("canLock", true) && cap == "lock") cap = "reason"
        if (!st.isGuarded(p) || st.isAllowed(p)) cap = "nudge"
        if ((rank[action] ?: 0) > (rank[cap] ?: 0)) action = cap
        // 规则本身触发的（按类别和时间算，不看守护名单）
        val top = hits.firstOrNull()
        val byRule = top != null && (rank[RuleEngine.cap(top.act, top.rule, st.strictness())] ?: 0) > (rank[action] ?: 0)
        if (byRule) { action = RuleEngine.cap(top!!.act, top.rule, st.strictness()); rule = top.rule }
        st.addBrainLog(JSONObject().put("p", p).put("doing", d.optString("doing")).put("cat", cat).put("action", action).put("rule", rule)
            .put("raw", d.optString("action")).put("say", d.optString("say")).put("risk", d.optInt("risk")).put("ms", d.optLong("ms")))
        if (current() != p || InterceptActivity.showing || action == "none") return
        if (rule == "none") {
            // 说不出依据哪条规则：只轻轻提醒一句
            val s = d.optString("say")
            if (action == "nudge" && s.isNotEmpty() && st.cooled("bn_$p", 4 * 60_000L)) {
                st.mark("bn_$p")
                Toast.makeText(this, "本我：$s", Toast.LENGTH_LONG).show()
            }
            return
        }
        val say = d.optString("say").ifEmpty { top?.say ?: "" }
        val hit = if (byRule) top!! else RuleEngine.Hit(rule, action, say)
        fire(st, p, hit, d.optString("doing"))
    }

    // ======================= 你自己定的规矩 =======================

    /** 休息时间、每日额度、连续使用。拦下了就返回 true */
    private fun rules(st: GuardStore, p: String, cat: String): Boolean {
        if (cat !in junkCats || st.isAllowed(p) || InterceptActivity.showing) return false
        val now = System.currentTimeMillis()
        val name = catName(cat)
        if (st.restUntil() > now) {
            val rr = st.restRule()
            val until = SimpleDateFormat("HH:mm", Locale.US).format(Date(st.restUntil()))
            InterceptActivity.start(this, p, 4, "rest",
                if (rr == "night") "现在是睡觉时间，休息到 $until。放下手机，明天的你会感谢现在的你。" else "休息到 $until。起来走一走、看看远处，让眼睛和大脑歇一歇。",
                rule = rr)
            return true
        }
        val lim = st.limitFor(cat)
        if (lim > 0) {
            val used = st.todayCatMinutes(cat)
            if (used >= lim) {
                st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "limit").put("rule", "limit").put("reason", "$name 今天用了 $used 分钟"))
                RuleBook.advance(this, "limit")
                InterceptActivity.start(this, p, 4, "limit", "今天「$name」已经用了 $used 分钟，你定的上限是 $lim 分钟。", rule = "limit")
                return true
            }
        }
        val play = st.contPlay()
        if (play > 0) {
            val streak = st.junkStreakMinutes(junkCats)
            if (streak >= play) {
                val until = now + st.contRest() * 60_000L
                st.setRest(until, "rest")
                st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "rest").put("rule", "rest").put("reason", "连续刷了 $streak 分钟"))
                RuleBook.advance(this, "rest")
                InterceptActivity.start(this, p, 4, "rest", "你已经连续刷了 $streak 分钟，休息 ${st.contRest()} 分钟（到 ${SimpleDateFormat("HH:mm", Locale.US).format(Date(until))}）。", rule = "rest")
                return true
            }
        }
        return false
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

    /** 番茄钟：一轮专注完了提醒休息，休息完了提醒回来 */
    private fun cycleNotice(st: GuardStore, now: Long) {
        val s = st.config().optJSONObject("session") ?: return
        val id = s.optString("id")
        if (id.isEmpty() || now >= s.optLong("end")) return
        val ph = st.cyclePhase(s, now) ?: return
        val key = "cyc_${id}_${ph.round}_${if (ph.resting) "rest" else "work"}"
        if (!st.cooled(key, 24 * 3_600_000L)) return
        if (!ph.resting && ph.round == 1) { st.mark(key); return }
        st.mark(key)
        val rounds = s.optInt("rounds")
        if (ph.resting) {
            Notifier.show(this, 104, "第 ${ph.round}/$rounds 轮专注完成了", "休息 ${s.optInt("rest")} 分钟：起来走一走、看看远处。别刷短视频，那不算休息。", "focus")
        } else {
            Notifier.show(this, 104, "回来专注：第 ${ph.round}/$rounds 轮", s.optString("title").ifEmpty { "继续刚才的事" }, "focus")
        }
    }

    /** 专注 / 见面到时间了：发个通知 */
    private fun lockEndNotice(st: GuardStore, now: Long) {
        val s = st.config().optJSONObject("session") ?: return
        val id = s.optString("id")
        val end = s.optLong("end")
        if (id.isEmpty() || now < end || now - end > 15 * 60_000L || !st.cooled("lockend_$id", 24 * 3_600_000L)) return
        st.mark("lockend_$id")
        Noise.stop()
        val meet = s.optString("kind") == "meet"
        Notifier.show(this, 103, if (meet) "见面时间到了" else "专注结束了", if (meet) "回到本我，花 30 秒记下今天聊了什么。" else "辛苦了！回到本我记一下完成情况，然后起来走一走。", "focus")
    }

    /** 收集屏幕上能看到的文字（最多 maxChars 个字，最多看 400 个控件），只在内存里用 */
    private fun collectText(root: AccessibilityNodeInfo, maxChars: Int): String {
        val sb = StringBuilder()
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var seen = 0
        while (queue.isNotEmpty() && seen < 400 && sb.length < maxChars) {
            val n = queue.removeFirst()
            seen++
            n.text?.let { sb.append(it).append(' ') }
            n.contentDescription?.let { sb.append(it).append(' ') }
            for (i in 0 until n.childCount) n.getChild(i)?.let { queue.add(it) }
        }
        return if (sb.length > maxChars) sb.substring(0, maxChars) else sb.toString()
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        h.removeCallbacksAndMessages(null)
        try { unregisterReceiver(screenRx) } catch (_: Throwable) {}
        instance = null
        super.onDestroy()
    }
}
