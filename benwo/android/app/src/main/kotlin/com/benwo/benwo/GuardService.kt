package com.benwo.benwo

import android.accessibilityservice.AccessibilityService
import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import org.json.JSONObject

/**
 * 无障碍服务「本我守护」：
 * 1. 你打开被守护的 App 时，弹出一步步变严的拦截页；
 * 2. 每 30 秒看一眼屏幕上的文字，在手机上判断你在干什么，记进信息饮食；
 * 3. 识别到成人内容时直接拦住；
 * 4. 每小时把汇总发给 AI 分析一次，决定接下来松一点还是紧一点。
 */
class GuardService : AccessibilityService() {
    private val h = Handler(Looper.getMainLooper())
    private var fg = ""
    private val tick = object : Runnable {
        override fun run() {
            try { sample() } catch (_: Exception) { }
            h.postDelayed(this, 30_000L)
        }
    }

    companion object {
        @Volatile var instance: GuardService? = null
        private val ignore = setOf("android", "com.android.systemui")

        fun enabled(ctx: Context): Boolean {
            val s = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
            val cn = ComponentName(ctx, GuardService::class.java)
            return s.split(':').any {
                it.equals(cn.flattenToString(), ignoreCase = true) || it.equals(cn.flattenToShortString(), ignoreCase = true)
            }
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

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        if (e == null || e.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val p = e.packageName?.toString() ?: return
        if (p in ignore || p == imePackage()) return
        if (p == packageName) { fg = p; return }
        if (p == fg) return
        fg = p
        val st = GuardStore(this)
        if (st.isGuarded(p) && !st.isAllowed(p) && !InterceptActivity.showing) {
            val n = st.logAttempt(p)
            val level = st.level(n)
            st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "open").put("level", level))
            InterceptActivity.start(this, p, level, "open")
        }
    }

    /** 每 30 秒：判断前台在干什么，记用量；必要时拦截；到点做每小时分析 */
    private fun sample() {
        val st = GuardStore(this)
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!pm.isInteractive) return
        if (System.currentTimeMillis() - st.lastAnalysis() > 3_600_000L) {
            st.markAnalysis()
            Analyzer.runAsync(applicationContext)
        }
        if (!st.sampleOn()) return
        val root = rootInActiveWindow ?: return
        val p = root.packageName?.toString() ?: return
        if (p == packageName || p in ignore || p == imePackage()) return
        val text = collectText(root, 2000)
        val r = Classifier.classify(p, text)
        st.addUsage(p, r.cat, 30)
        if (r.adult && st.adultBlock() && !st.isAllowed(p) && !InterceptActivity.showing) {
            st.addEvent(JSONObject().put("p", p).put("label", st.label(p)).put("kind", "adult").put("level", 4))
            InterceptActivity.start(this, p, 4, "adult")
        }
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
