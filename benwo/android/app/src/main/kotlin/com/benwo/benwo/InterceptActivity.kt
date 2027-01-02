package com.benwo.benwo

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 拦截页（伸手点开刷的 App 不走这里，走换路页 RoadActivity）。
 * adult：识别到色情内容，直接锁住。
 * lock：专注 / 见面 / 定时锁机中，只能用允许的 App。
 * protect：严格锁机中，不让关掉守护。guard：设置保护。
 */
class InterceptActivity : Activity() {
    companion object {
        internal val cover = Cover()
        var showing: Boolean
            get() = cover.on
            set(v) { cover.on = v }

        fun start(ctx: Context, pkg: String, kind: String, say: String = "", rule: String = "") {
            ctx.startActivity(
                Intent(ctx, InterceptActivity::class.java)
                    .putExtra("pkg", pkg).putExtra("kind", kind).putExtra("say", say)
                    .putExtra("rule", rule)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }

        fun startLock(ctx: Context, pkg: String, lock: JSONObject) {
            ctx.startActivity(
                Intent(ctx, InterceptActivity::class.java)
                    .putExtra("pkg", pkg).putExtra("kind", "lock").putExtra("lock", lock.toString())
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }

        fun startProtect(ctx: Context, pkg: String, lock: JSONObject) {
            ctx.startActivity(
                Intent(ctx, InterceptActivity::class.java)
                    .putExtra("pkg", pkg).putExtra("kind", "protect").putExtra("lock", lock.toString())
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }
    }

    private val h = Handler(Looper.getMainLooper())
    private var pkg = ""
    private var kind = "open"
    private var say = ""
    private var rule = ""
    private var lock: JSONObject? = null
    private var wait = 0
    private var reason: EditText? = null
    private var clock: TextView? = null
    private var tipShift = 0
    /** 现在这一页是为哪个 App、哪一次锁开的 */
    private var about = ""
    private val ink = Color.parseColor("#F1F3F5")
    private val mute = Color.parseColor("#A4AAB2")
    private val pale = Color.parseColor("#D9DDE1")
    private val back = Color.parseColor("#0B0C0E")

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        edge(window)
        load(intent)
    }

    // 「正在显示」跟着看不看得见走。按主页键离开就收掉：留在后台的话，守护会以为它还开着
    override fun onStart() { super.onStart(); cover.show(this) }

    // 一决定要走就算走了，系统收页面的那几秒里重新点开也接得住
    override fun finish() { cover.hide(this); super.finish() }

    override fun onStop() {
        super.onStop()
        cover.hide(this)
        val on = (getSystemService(POWER_SERVICE) as android.os.PowerManager).isInteractive
        if (on && !isFinishing && !isChangingConfigurations) finish()
    }

    override fun onNewIntent(i: Intent) {
        super.onNewIntent(i)
        // 这一页正在关：收不回来了，重新开一页
        if (isFinishing) {
            try { applicationContext.startActivity(Intent(i).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) {}
            return
        }
        // 同一个 App 又报了一次窗口变化（分屏时会一直报）：倒计时、写了一半的字都留着
        if (showing && what(i) == about) return
        setIntent(i)
        load(i)
    }

    override fun onDestroy() {
        h.removeCallbacksAndMessages(null)
        super.onDestroy()
        if (!showing && !RoadActivity.showing) RoadActivity.drop()
    }

    @Deprecated("返回键 = 回到桌面，不回到被拦的 App")
    override fun onBackPressed() = goHome()

    private fun what(i: Intent): String {
        val l = i.getStringExtra("lock")?.let { try { JSONObject(it) } catch (_: Exception) { null } }
        return "${i.getStringExtra("kind")} ${i.getStringExtra("pkg")} ${l?.optString("id")} ${l?.optLong("until")}"
    }

    private fun load(i: Intent) {
        about = what(i)
        pkg = i.getStringExtra("pkg") ?: ""
        kind = i.getStringExtra("kind") ?: "open"
        say = i.getStringExtra("say") ?: ""
        lock = i.getStringExtra("lock")?.let { try { JSONObject(it) } catch (_: Exception) { null } }
        rule = (i.getStringExtra("rule") ?: "").ifEmpty { RuleBook.forKind(kind, lock?.optString("kind") ?: "", lock?.optString("title") ?: "") }
        tipShift = 0
        wait = 0
        h.removeCallbacksAndMessages(null)
        if (kind == "lock" || kind == "protect") {
            buildLock()
        } else if (kind == "guard") {
            buildGuard()
        } else build()
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun text(s: String, size: Float, color: Int = ink, bold: Boolean = false, top: Int = 8) = TextView(this).apply {
        text = s
        textSize = size
        setTextColor(color)
        if (bold) typeface = Typeface.DEFAULT_BOLD
        setLineSpacing(0f, 1.25f)
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(top) }
    }

    /** 主按钮是亮的拉丝，次按钮是暗的喷砂（和换路页同一套照片） */
    private fun button(s: String, primary: Boolean, onClick: () -> Unit) = Button(this).apply {
        text = s
        textSize = 17f
        isAllCaps = false
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(if (primary) Color.parseColor("#0D0F11") else ink)
        stateListAnimator = null
        background = if (primary) RoadActivity.steel(context) else RoadActivity.iron(context)
        minHeight = dp(54)
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12) }
        setOnClickListener { onClick() }
    }

    /**
     * 一屏放哪：竖着是一栏，横着（平板、手机横过来）时左边留给画面，字和按钮都在右边一栏，自己滚。
     * 转了屏不重开，所以每次量的时候再决定。
     */
    private inner class Frame(col: View, private val lake: Boolean) : android.widget.FrameLayout(this) {
        /** 横着时左边的画：锁机是灯塔，别的是夜里的湖。竖着不画，也不用读图 */
        private val art = object : View(this@InterceptActivity) {
            private val m = android.graphics.Matrix()
            private val p = android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG)
            override fun onDraw(c: android.graphics.Canvas) {
                if (!Trip.wide(width, height)) return
                val b = RoadActivity.picture(context, if (lake) "lamp/wide" else "trip/focus_w") ?: return
                // 灯塔、湖上的光球都放在左边四分之一的地方，不跟右边的字挤。图再放大一点，移过去也盖得满
                val fx = if (lake) 0.5f else 0.26f
                val fy = if (lake) 0.32f else 0.5f
                val x = 0.25f
                val w = width.toFloat()
                val h = height.toFloat()
                val k = maxOf(h / b.height, x * w / (fx * b.width), (1 - x) * w / ((1 - fx) * b.width))
                m.setScale(k, k)
                m.postTranslate(x * w - fx * b.width * k, (h * (if (lake) 0.38f else 0.5f) - fy * b.height * k).coerceIn(h - b.height * k, 0f))
                c.drawBitmap(b, m, p)
            }
        }
        val scroll = ScrollView(this@InterceptActivity).apply {
            isFillViewport = true
            isVerticalScrollBarEnabled = false
            addView(col, LayoutParams(-1, -2))
        }
        /** 左右要让开多少（摄像头、三个键） */
        var sideL = 0
        var sideR = 0
        init {
            setBackgroundColor(back)
            for (v in listOf(art, RoadActivity.Shade(context).apply { alpha = 1f })) {
                v.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
                addView(v, LayoutParams(-1, -1))
            }
            addView(scroll, LayoutParams(-1, -1))
        }

        override fun onMeasure(ws: Int, hs: Int) {
            val w = MeasureSpec.getSize(ws)
            val wide = Trip.wide(w, MeasureSpec.getSize(hs))
            val lp = scroll.layoutParams as LayoutParams
            // 横着最多占右边六成：再窄的手机，字也不会挤成一条
            lp.width = if (wide) minOf((w * 0.6f).toInt(), dp(500)) else minOf(w - sideL - sideR, dp(560))
            lp.gravity = if (wide) Gravity.END else Gravity.CENTER_HORIZONTAL
            lp.marginEnd = if (wide) maxOf((w * 0.05f).toInt(), sideR) else 0
            super.onMeasure(ws, hs)
        }
    }

    private fun column() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(22), dp(28), dp(22), dp(36))
    }

    private fun card(top: Int = 16) = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setBackgroundResource(R.drawable.plate)
        setPadding(dp(18), dp(16), dp(18), dp(14))
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(top) }
    }

    private fun field(hintText: String) = EditText(this).apply {
        hint = hintText
        textSize = 16f
        setTextColor(ink)
        setPadding(dp(16), dp(14), dp(16), dp(14))
        background = GradientDrawable().apply { cornerRadius = dp(16).toFloat(); setColor(Color.parseColor("#15171A")); setStroke(dp(1), Color.parseColor("#2B2E33")) }
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) }
    }

    private fun show(col: LinearLayout) {
        val v = Frame(col, kind != "lock" && kind != "protect")
        v.setOnApplyWindowInsetsListener { _, i ->
            val (t, b) = bars(i)
            val (l, r) = sides(i)
            // 画面铺满，只有字让开摄像头和三个键
            v.sideL = l
            v.sideR = r
            col.setPadding(dp(22), dp(28) + t, dp(22), dp(36) + b)
            v.requestLayout()
            i
        }
        setContentView(v)
        v.requestApplyInsets()
    }

    /** 成人内容：这个 App 还在「打不开」的时间里 */
    private fun blocked() = kind == "adult" && GuardStore(this).blockedUntil(pkg) > System.currentTimeMillis()

    /** 一条相关的知识 */
    private fun tipCard(col: LinearLayout, ruleId: String) {
        val box = card(18)
        val head = text("", 13f, pale, true, 0)
        val title = text("", 18f, ink, true, 4)
        val why = text("", 15f, ink, false, 6)
        val how = text("", 15f, ink, true, 6)
        fun fill() {
            val idx = RuleBook.tipIndex(this, ruleId, tipShift)
            val t = idx?.let { Tips.load(this).getOrNull(it) } ?: run { box.visibility = View.GONE; return }
            head.text = (if (t.ev == "弱") "你可能不知道" else "依据") + " · 脑科学 #${idx + 1} · ${t.cat} · 证据${t.ev}"
            title.text = t.title
            why.text = t.why
            how.text = "现在可以这样做：${t.how}"
        }
        fill()
        box.addView(head)
        box.addView(title)
        box.addView(why)
        box.addView(how)
        box.addView(Button(this).apply {
            text = "换一条"
            isAllCaps = false
            textSize = 14f
            setTextColor(pale)
            background = null
            layoutParams = LinearLayout.LayoutParams(-2, -2).apply { gravity = Gravity.END }
            setOnClickListener { tipShift++; fill() }
        })
        col.addView(box)
    }

    private fun appLabel(p: String): String {
        val l = GuardStore(this).label(p)
        return if (l == p) UsageReader.appLabel(this, p) else l
    }

    // ---------------- 色情内容 ----------------
    private fun build() {
        val label = appLabel(pkg)
        val col = column()
        col.addView(text("先离开这里", 32f, ink, true, 40))
        col.addView(text("「$label」里可能有色情内容。起来走一走，喝口水。", 17f, ink, false, 10))
        if (blocked()) col.addView(text("「$label」${SimpleDateFormat("HH:mm", Locale.US).format(Date(GuardStore(this).blockedUntil(pkg)))} 以后才能再打开。", 15f, mute, false, 10))
        col.addView(button("看着冲动退下去", true) { openApp("urge") })
        col.addView(button("听雨声", false) { RoadActivity.self(this, Roads.TIRED); finish() })
        if (!blocked()) {
            // 聊天 App 不封（误判了会耽误回消息）：等 10 秒就能回去
            wait = 10
            val b = button("再等 10 秒", false) { finish() }
            col.addView(b)
            lockCountdown(b, "回到「$label」")
        }
        tipCard(col, "adult")
        if (say.isNotEmpty()) col.addView(text("依据：$say", 13f, mute, false, 16))
        show(col)
    }

    private fun reasonText() = reason?.text?.toString()?.trim() ?: ""

    // ---------------- 设置保护：不让冲动关掉守护 ----------------
    private fun buildGuard() {
        val col = column()
        col.addView(text("先放一放", 30f, ink, true, 40))
        col.addView(text("你打开的设置里有「本我」：可能是要关掉无障碍、强行停止或者卸载本我。冷静的时候再决定。", 16f, ink, false, 8))
        tipCard(col, rule)
        col.addView(text("换一件事", 20f, ink, true, 24))
        col.addView(button("看着冲动退下去", true) { openApp("urge") })
        col.addView(button("回到本我", false) { openApp("today") })
        col.addView(text("还是要改设置", 20f, ink, true, 28))
        col.addView(text("等 60 秒，再输入「我确定要关掉守护」，设置会放行 5 分钟。", 14f, mute))
        reason = field("输入：我确定要关掉守护")
        col.addView(reason)
        wait = 60
        val b = button("再等 60 秒", false) { openGuard() }
        col.addView(b)
        lockCountdown(b, "放行 5 分钟")
        col.addView(text("这个保护可以在本我的「守护」页关掉（关掉也要等冷静期）。返回键 = 回到桌面。", 13f, mute, false, 16).apply { gravity = Gravity.CENTER })
        show(col)
    }

    private fun openGuard() {
        if (reasonText() != "我确定要关掉守护") {
            Toast.makeText(this, "请准确输入：我确定要关掉守护", Toast.LENGTH_SHORT).show()
            return
        }
        val st = GuardStore(this)
        st.openGuard(5)
        st.addEvent(JSONObject().put("p", pkg).put("label", "设置").put("kind", "guardOpen").put("rule", "protect"))
        Toast.makeText(this, "设置放行 5 分钟。", Toast.LENGTH_LONG).show()
        finish()
    }

    // ---------------- 专注 / 见面 / 定时锁机 ----------------
    private fun buildLock() {
        val l = lock ?: run { finish(); return }
        val col = column()
        val strict = l.optBoolean("strict")
        val name = when (l.optString("kind")) { "meet" -> "见面模式"; "save" -> "救大脑"; "schedule" -> l.optString("title", "定时锁机"); else -> "专注中" }
        if (kind == "protect") {
            col.addView(text("先放一放", 30f, ink, true, 40))
            col.addView(text("现在是「$name」的严格锁机时间。锁机结束后再改设置吧。", 16f, mute))
        } else {
            col.addView(text(name, 30f, ink, true, 40))
            val t = l.optString("title")
            if (l.optString("kind") == "focus" && t.isNotEmpty()) col.addView(text("这次专注要做：$t", 17f, ink, true, 8))
            if (l.optInt("rounds") > 1) col.addView(text("番茄钟 第 ${l.optInt("round")}/${l.optInt("rounds")} 轮：这一轮专注完就能休息，休息时不锁手机。", 15f, ink, false, 6))
            if (l.optString("kind") == "save") col.addView(text("先歇 3 分钟，什么都不用做。", 17f, ink, false, 8))
            if (l.optString("kind") == "meet") col.addView(text(if (t.isNotEmpty()) "正在和 $t 见面。把手机放一边，看着对方说话。" else "把手机放一边，看着对方说话。", 17f, ink, false, 8))
            col.addView(text("「${appLabel(pkg)}」现在不能用。", 16f, mute))
        }
        clock = text("", 52f, ink, true, 16).apply { gravity = Gravity.CENTER_HORIZONTAL; typeface = Typeface.create("sans-serif", Typeface.BOLD) }
        col.addView(clock)
        tickClock(l)
        // 主要的那个键一打开就看得到，不用往下滑
        col.addView(button("回到本我", true) { openApp(if (l.optString("kind") == "meet") "meet" else "focus") })
        tipCard(col, rule)

        val a = l.optJSONArray("allow")
        if (a != null && a.length() > 0) {
            col.addView(text("现在可以用的 App", 20f, ink, true, 20))
            for (i in 0 until a.length()) {
                val p = a.optString(i)
                val launch = packageManager.getLaunchIntentForPackage(p) ?: continue
                col.addView(button(appLabel(p), false) {
                    startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    finish()
                })
            }
        }
        col.addView(text("电话、短信、闹钟随时都能用。", 14f, mute, false, 10))

        if (kind == "lock") {
            col.addView(text("提前结束", 20f, ink, true, 28))
            if (!strict) {
                col.addView(text("写下为什么要提前结束，等 10 秒就能结束。", 14f, mute))
                reason = field("为什么要提前结束（至少4个字）")
                col.addView(reason)
                wait = 10
                val b = button("再等 10 秒", false) { endLock(l) }
                col.addView(b)
                lockCountdown(b, "提前结束")
            } else {
                col.addView(text("这是严格模式，原则上不能提前结束。真的遇到紧急情况：等 60 秒，再输入「我确定要提前结束」。", 14f, mute))
                reason = field("输入：我确定要提前结束")
                col.addView(reason)
                wait = 60
                val b = button("再等 60 秒", false) { endLock(l) }
                col.addView(b)
                lockCountdown(b, "紧急结束")
            }
        }
        col.addView(text("返回键 = 回到桌面。", 13f, mute, false, 16).apply { gravity = Gravity.CENTER })
        show(col)
    }

    private fun tickClock(l: JSONObject) {
        val left = (l.optLong("until") - System.currentTimeMillis()) / 1000
        if (left <= 0) { clock?.text = "时间到"; h.postDelayed({ finish() }, 1500); return }
        val hh = left / 3600
        val mm = (left % 3600) / 60
        val ss = left % 60
        clock?.text = if (hh > 0) "还剩 %d:%02d:%02d".format(hh, mm, ss) else "还剩 %02d:%02d".format(mm, ss)
        h.postDelayed({ tickClock(l) }, 1000L)
    }

    private fun lockCountdown(b: Button, label: String) {
        b.isEnabled = false
        b.alpha = 0.45f
        h.postDelayed(object : Runnable {
            override fun run() {
                wait--
                if (wait > 0) {
                    b.text = "再等 $wait 秒"
                    h.postDelayed(this, 1000L)
                } else {
                    b.text = label
                    b.isEnabled = true
                    b.alpha = 1f
                }
            }
        }, 1000L)
    }

    private fun endLock(l: JSONObject) {
        val t = reasonText()
        val ok = if (l.optBoolean("strict")) t == "我确定要提前结束" else t.length >= 4
        if (!ok) {
            Toast.makeText(this, if (l.optBoolean("strict")) "请准确输入：我确定要提前结束" else "先写下理由（至少4个字）", Toast.LENGTH_SHORT).show()
            return
        }
        GuardStore(this).endLock(l, t)
        Noise.stop()
        // 救大脑就 3 分钟，没有「定短一点」
        Toast.makeText(this, if (l.optString("kind") == "save") "已经结束了。" else "已经结束了。下次可以把时间定短一点。", Toast.LENGTH_LONG).show()
        finish()
    }

    private fun openApp(route: String) {
        startActivity(
            Intent(this, MainActivity::class.java).putExtra("route", route)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        )
        finish()
    }

    private fun goHome() {
        startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }
}
