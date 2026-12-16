package com.benwo.benwo

import android.accessibilityservice.AccessibilityService
import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.Display
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

/**
 * 无障碍服务「本我守护」：
 * 1. 专注、见面、定时锁机时，只放行你允许的 App；
 * 2. 你打开被守护的 App 时，弹出一步步变严的拦截页；
 * 3. 每 30 秒看一眼屏幕（文字 + 截图），先用规则和图片小模型判断，再交给本地大脑（Gemma 4）决定要不要打扰你；
 * 4. 识别到色情内容时直接拦住；
 * 5. 每小时做一次分析，决定接下来松一点还是紧一点；到点发提醒。
 * 屏幕文字和截图只在内存里用，不保存、不上传。
 */
class GuardService : AccessibilityService() {
    private val h = Handler(Looper.getMainLooper())
    private val shotExec = Executors.newSingleThreadExecutor()
    private var fg = ""
    private var lastDecidedPkg = ""
    private var lastDecideAt = 0L
    private var lastMinute = -1L
    private val nsfwHits = HashMap<String, Int>()
    private val tick = object : Runnable {
        override fun run() {
            try { sample() } catch (_: Throwable) { }
            h.postDelayed(this, 30_000L)
        }
    }

    companion object {
        @Volatile var instance: GuardService? = null
        private val ignore = setOf("android", "com.android.systemui")
        private val settingsLike = setOf(
            "com.android.settings", "com.google.android.packageinstaller", "com.android.packageinstaller", "com.miui.packageinstaller",
            "com.miui.securitycenter", "com.huawei.systemmanager", "com.hihonor.systemmanager", "com.coloros.safecenter", "com.oplus.safecenter",
            "com.vivo.permissionmanager", "com.iqoo.secure", "com.samsung.android.lool", "com.samsung.android.sm_cn", "com.oneplus.security",
        )
        private val safeCats = setOf("study", "reading", "tool")
        private val junkCats = setOf("shortvideo", "feed", "video", "game", "shopping")
        private val rank = mapOf("none" to 0, "nudge" to 1, "wait" to 2, "reason" to 3, "lock" to 4)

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
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        h.removeCallbacks(tick)
        h.postDelayed(tick, 30_000L)
    }

    private fun imePackage(): String =
        Settings.Secure.getString(contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)?.substringBefore('/') ?: ""

    private fun current(): String = try { rootInActiveWindow?.packageName?.toString() ?: fg } catch (_: Throwable) { fg }

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        if (e == null || e.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val p = e.packageName?.toString() ?: return
        if (p in ignore || p == imePackage()) return
        if (p == packageName) { fg = p; return }
        val changed = p != fg
        fg = p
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
        if (rules(st, p, Classifier.categoryOf(p))) return
        if (st.pageRules(p).isNotEmpty()) rootInActiveWindow?.let { if (pageHit(st, p, collectText(it, 3000))) return }
        if (!changed) return
        if (st.isGuarded(p) && !st.isAllowed(p) && !InterceptActivity.showing) {
            val n = st.logAttempt(p)
            val level = st.level(n)
            st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "open").put("level", level))
            InterceptActivity.start(this, p, level, "open")
        }
    }

    /** 严格锁机时，设置里出现「本我」（比如要关掉无障碍、卸载本我），就先拦下 */
    private fun protectHit(): Boolean {
        val root = rootInActiveWindow ?: return false
        return collectText(root, 3000).contains("本我")
    }

    /** 每 30 秒一次 */
    private fun sample() {
        val st = GuardStore(this)
        val now = System.currentTimeMillis()
        if (now / 60_000L != lastMinute) {
            lastMinute = now / 60_000L
            try { Notifier.tick(this) } catch (_: Throwable) {}
            lockEndNotice(st, now)
        }
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!pm.isInteractive) {
            Brain.unloadIfIdle(5 * 60_000L)
            return
        }
        if (now - st.lastAnalysis() > 3_600_000L) {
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
        if (!st.sampleOn()) return
        val text = collectText(root, 1500)
        val r = Classifier.classify(p, text)
        st.addUsage(p, r.cat, 30)
        if (r.adult && st.adultBlock() && !InterceptActivity.showing) {
            adult(st, p, "屏幕上的文字")
            return
        }
        if (pageHit(st, p, text)) return
        if (rules(st, p, r.cat)) return
        val wantNsfw = Build.VERSION.SDK_INT >= 30 && st.adultBlock() && st.nsfwImage() && r.cat !in safeCats &&
            p !in Essentials.launchers(this)
        val wantImg = Build.VERSION.SDK_INT >= 30 && Brain.ready(this) && Brain.vision(this)
        if (wantNsfw || wantImg) shoot(p, text, r, wantNsfw, wantImg) else think(st, p, text, r, -1f, null)
    }

    /** 截图（安卓 11 以上），在后台线程里交给图片小模型；截图用完就丢 */
    private fun shoot(p: String, text: String, r: Classifier.Result, wantNsfw: Boolean, wantImg: Boolean) {
        if (Build.VERSION.SDK_INT < 30) return
        try {
            takeScreenshot(Display.DEFAULT_DISPLAY, shotExec, object : TakeScreenshotCallback {
                override fun onSuccess(res: ScreenshotResult) {
                    var score = -1f
                    var jpg: ByteArray? = null
                    try {
                        val hb = res.hardwareBuffer
                        val hw = Bitmap.wrapHardwareBuffer(hb, res.colorSpace)
                        val bmp = hw?.copy(Bitmap.Config.ARGB_8888, false)
                        hw?.recycle()
                        hb.close()
                        if (bmp != null) {
                            if (wantNsfw) score = Vision.nsfwScore(this@GuardService, bmp)
                            if (wantImg) jpg = Vision.jpeg(bmp)
                            bmp.recycle()
                        }
                    } catch (_: Throwable) {
                    }
                    h.post { afterShot(p, text, r, score, jpg) }
                }

                override fun onFailure(code: Int) {
                    h.post { afterShot(p, text, r, -1f, null) }
                }
            })
        } catch (_: Throwable) {
            think(GuardStore(this), p, text, r, -1f, null)
        }
    }

    private fun afterShot(p: String, text: String, r: Classifier.Result, score: Float, jpg: ByteArray?) {
        val st = GuardStore(this)
        if (score >= 0f && st.adultBlock() && !InterceptActivity.showing) {
            val (hi, mid) = when (st.sensitivity()) { "low" -> 0.97f to 0.88f; "high" -> 0.85f to 0.6f; else -> 0.93f to 0.75f }
            val n = if (score >= hi) (nsfwHits[p] ?: 0) + 1 else 0
            nsfwHits[p] = n
            val brainEyes = jpg != null && Brain.ready(this) && Brain.vision(this)
            if (score >= mid && brainEyes) {
                // 图片小模型觉得可疑，请本地大脑再看一眼，避免冤枉
                Brain.checkAdultAsync(this, jpg!!) { res ->
                    h.post {
                        if (res?.optBoolean("adult") == true && current() == p && !InterceptActivity.showing) {
                            adult(GuardStore(this), p, "本地大脑看了画面：${res.optString("why")}")
                        }
                    }
                }
                return
            }
            if (score >= hi && (n >= 2 || score >= 0.985f)) {
                adult(st, p, "画面识别（连续两次可能性很高）")
                return
            }
        }
        think(st, p, text, r, score, jpg)
    }

    private fun adult(st: GuardStore, p: String, why: String) {
        st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "adult").put("level", 4).put("reason", why))
        InterceptActivity.start(this, p, 4, "adult", why)
    }

    /** 交给本地大脑判断（按设置的频率；大脑在忙就跳过这次） */
    private fun think(st: GuardStore, p: String, text: String, r: Classifier.Result, score: Float, jpg: ByteArray?) {
        if (!Brain.ready(this)) return
        val now = System.currentTimeMillis()
        val changed = p != lastDecidedPkg
        val gap = now - lastDecideAt
        val should = when (st.brain().optString("freq", "smart")) {
            "max" -> true
            "save" -> changed || gap > 10 * 60_000L
            else -> when {
                r.cat in safeCats -> changed || gap > 5 * 60_000L
                r.cat == "chat" -> changed || gap > 2 * 60_000L
                else -> true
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
        val sleep = st.profile().optString("sleep", "")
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
        val clean = text.replace(Regex("\\s+"), " ").take(600)
        return """时间：${SimpleDateFormat("M月d日 EEEE HH:mm", Locale.CHINA).format(now)}${if (sleep.isNotEmpty()) "（用户 $sleep 睡觉）" else ""}
模式：$mode
正在用：$label（${catName(r.cat)}）${if (st.isGuarded(p)) "，在用户选的守护名单里" else ""}
已经连续用了：${st.streakMinutes(p)} 分钟
是否刚被放行：${if (why.isNotEmpty()) "是，理由：$why" else if (st.isAllowed(p)) "是" else "否"}
屏幕文字：${clean.ifEmpty { "（没有读到文字）" }}
画面色情检测：${if (score < 0) "没有截图" else "${(score * 100).toInt()}%（只供参考）"}
最近30分钟：${recent.ifEmpty { "几乎没用手机" }}
目标：${g.optString("title", "未设置")}${g.optString("week").let { if (it.isEmpty()) "" else "；本周：$it" }}
今天的进度：$todo"""
    }

    /** 把大脑的判断落实：先按规则定最低档，再按你选的松紧定最高档 */
    private fun apply(p: String, r: Classifier.Result, d: JSONObject) {
        val st = GuardStore(this)
        val cat = d.optString("cat", r.cat)
        if (cat != r.cat) st.recat(p, r.cat, cat, 30)
        if (current() == p && cat != r.cat && rules(st, p, cat)) {
            st.addBrainLog(JSONObject().put("p", p).put("doing", d.optString("doing")).put("cat", cat).put("action", "lock")
                .put("raw", d.optString("action")).put("say", "超过了你定的规则").put("risk", d.optInt("risk")).put("ms", d.optLong("ms")))
            return
        }
        var action = d.optString("action", "none")
        val streak = st.streakMinutes(p)
        if (cat in junkCats) {
            if (streak >= 30 && rank[action]!! < 3) action = "reason"
            else if ((streak >= 15 || st.goal().optBoolean("behind")) && rank[action]!! < 2) action = "wait"
        }
        if (cat in safeCats) action = "none"
        var cap = when (st.strictness()) { "loose" -> "wait"; "strict" -> "lock"; else -> "reason" }
        if (!st.brain().optBoolean("canLock", true) && cap == "lock") cap = "reason"
        if (!st.isGuarded(p)) cap = "nudge"
        if (st.isAllowed(p)) cap = "nudge"
        if (cat == "adult" && st.adultBlock()) { action = "lock"; cap = "lock" }
        if (rank[action]!! > rank[cap]!!) action = cap
        st.addBrainLog(JSONObject().put("p", p).put("doing", d.optString("doing")).put("cat", cat).put("action", action)
            .put("raw", d.optString("action")).put("say", d.optString("say")).put("risk", d.optInt("risk")).put("ms", d.optLong("ms")))
        if (current() != p || InterceptActivity.showing) return
        val say = d.optString("say")
        when (action) {
            "nudge" -> if (say.isNotEmpty() && st.cooled("nudge_$p", 4 * 60_000L)) {
                st.mark("nudge_$p")
                Toast.makeText(this, "本我：$say", Toast.LENGTH_LONG).show()
            }
            "wait", "reason", "lock" -> if (cat == "adult" || st.cooled("brain_$p", 3 * 60_000L)) {
                st.mark("brain_$p")
                val level = when (action) { "wait" -> 2; "reason" -> 3; else -> 4 }
                val kind = if (cat == "adult") "adult" else "brain"
                st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", kind).put("level", level).put("reason", d.optString("doing")))
                InterceptActivity.start(this, p, level, kind, say, d.optString("doing"))
            }
        }
    }

    /** 自控规则：休息时间、每日额度、连续使用。拦下了就返回 true */
    private fun rules(st: GuardStore, p: String, cat: String): Boolean {
        if (cat !in junkCats || st.isAllowed(p) || InterceptActivity.showing) return false
        val now = System.currentTimeMillis()
        val name = catName(cat)
        if (st.restUntil() > now) {
            InterceptActivity.start(this, p, 4, "rest", "休息到 ${SimpleDateFormat("HH:mm", Locale.US).format(Date(st.restUntil()))}。起来走一走、看看远处，让眼睛和大脑歇一歇。")
            return true
        }
        val lim = st.limitFor(cat)
        if (lim > 0) {
            val used = st.todayCatMinutes(cat)
            if (used >= lim) {
                st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "limit").put("reason", "$name 今天用了 $used 分钟"))
                InterceptActivity.start(this, p, 4, "limit", "今天「$name」已经用了 $used 分钟，你定的上限是 $lim 分钟。")
                return true
            }
        }
        val play = st.contPlay()
        if (play > 0) {
            val streak = st.junkStreakMinutes(junkCats)
            if (streak >= play) {
                val until = now + st.contRest() * 60_000L
                st.setRest(until)
                st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "rest").put("reason", "连续刷了 $streak 分钟"))
                InterceptActivity.start(this, p, 4, "rest", "你已经连续刷了 $streak 分钟，休息 ${st.contRest()} 分钟（到 ${SimpleDateFormat("HH:mm", Locale.US).format(Date(until))}）。")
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
            st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "page").put("reason", "屏蔽了「$w」"))
        }
        return true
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
        instance = null
        super.onDestroy()
    }
}
