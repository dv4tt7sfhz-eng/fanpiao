package com.benwo.benwo

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 拦截页。
 * open / brain：一步步变严。第1级只提醒；第2级等10秒；第3级写理由（本地大脑会看理由决定放几分钟）；
 *               第4级锁住，只给去处（紧急情况写理由、等30秒，放行2分钟）。
 * adult：识别到色情内容，直接锁住。
 * lock：专注 / 见面 / 定时锁机中，只能用允许的 App。
 * protect：严格锁机中，不让关掉守护。
 * 不管哪种，最显眼的都是「去处」：回到今天的任务、留白、读书、找人聊天。
 */
class InterceptActivity : Activity() {
    companion object {
        @Volatile var showing = false
        private val allowMinutes = intArrayOf(0, 15, 10, 5, 2)

        fun start(ctx: Context, pkg: String, level: Int, kind: String, say: String = "", doing: String = "", rule: String = "") {
            ctx.startActivity(
                Intent(ctx, InterceptActivity::class.java)
                    .putExtra("pkg", pkg).putExtra("level", level).putExtra("kind", kind).putExtra("say", say).putExtra("doing", doing)
                    .putExtra("rule", rule)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }

        fun startLock(ctx: Context, pkg: String, lock: JSONObject) {
            ctx.startActivity(
                Intent(ctx, InterceptActivity::class.java)
                    .putExtra("pkg", pkg).putExtra("level", 4).putExtra("kind", "lock").putExtra("lock", lock.toString())
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }

        fun startProtect(ctx: Context, pkg: String, lock: JSONObject) {
            ctx.startActivity(
                Intent(ctx, InterceptActivity::class.java)
                    .putExtra("pkg", pkg).putExtra("level", 4).putExtra("kind", "protect").putExtra("lock", lock.toString())
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }
    }

    private val h = Handler(Looper.getMainLooper())
    private var pkg = ""
    private var level = 1
    private var kind = "open"
    private var say = ""
    private var doing = ""
    private var rule = ""
    private var lock: JSONObject? = null
    private var wait = 0
    private var goBtn: Button? = null
    private var reason: EditText? = null
    private var note: TextView? = null
    private var clock: TextView? = null
    private var thinking = false
    private var denied = false
    private var tipShift = 0
    private val red = Color.parseColor("#FF4A1C")
    private val redLight = Color.parseColor("#FF7A4D")
    private val ink = Color.parseColor("#1D1714")
    private val mute = Color.parseColor("#7A6D66")

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        showing = true
        load(intent)
    }

    override fun onNewIntent(i: Intent) {
        super.onNewIntent(i)
        setIntent(i)
        load(i)
    }

    override fun onDestroy() {
        showing = false
        h.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    @Deprecated("返回键 = 回到桌面，不回到被拦的 App")
    override fun onBackPressed() = goHome()

    private fun load(i: Intent) {
        pkg = i.getStringExtra("pkg") ?: ""
        level = i.getIntExtra("level", 1).coerceIn(1, 4)
        kind = i.getStringExtra("kind") ?: "open"
        say = i.getStringExtra("say") ?: ""
        doing = i.getStringExtra("doing") ?: ""
        lock = i.getStringExtra("lock")?.let { try { JSONObject(it) } catch (_: Exception) { null } }
        rule = (i.getStringExtra("rule") ?: "").ifEmpty { RuleBook.forKind(kind, lock?.optString("kind") ?: "", lock?.optString("title") ?: "") }
        tipShift = 0
        thinking = false
        denied = false
        wait = when {
            kind == "lock" || kind == "protect" || kind == "guard" -> 0
            blocked() -> 0
            level >= 4 -> 30
            level >= 2 -> 10
            else -> 0
        }
        h.removeCallbacksAndMessages(null)
        if (kind == "lock" || kind == "protect") {
            buildLock()
        } else if (kind == "guard") {
            buildGuard()
        } else {
            build()
            if (wait > 0) countdown()
        }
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

    /** 主按钮：橙色立体胶囊；次按钮：白色玻璃胶囊、橙色字（和 App 里一样） */
    private fun button(s: String, primary: Boolean, onClick: () -> Unit) = Button(this).apply {
        text = s
        textSize = 17f
        isAllCaps = false
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(if (primary) Color.WHITE else red)
        stateListAnimator = null
        background = if (primary) {
            GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(redLight, red)).apply { cornerRadius = dp(28).toFloat() }
        } else {
            GradientDrawable().apply { cornerRadius = dp(28).toFloat(); setColor(Color.parseColor("#C7FFFFFF")); setStroke(dp(1), Color.WHITE) }
        }
        if (primary) elevation = dp(6).toFloat()
        minHeight = dp(54)
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12) }
        setOnClickListener { onClick() }
    }

    private fun column() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(22), dp(28), dp(22), dp(36))
    }

    /** 磨砂玻璃一样的白卡片 */
    private fun card(top: Int = 16) = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(18), dp(16), dp(18), dp(14))
        background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.parseColor("#D9FFFFFF"), Color.parseColor("#A8FFFFFF"))).apply {
            cornerRadius = dp(26).toFloat()
            setStroke(dp(1), Color.parseColor("#F2FFFFFF"))
        }
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(top) }
    }

    private fun field(hintText: String) = EditText(this).apply {
        hint = hintText
        textSize = 16f
        setTextColor(ink)
        setPadding(dp(16), dp(14), dp(16), dp(14))
        background = GradientDrawable().apply { cornerRadius = dp(16).toFloat(); setColor(Color.parseColor("#E6FFFFFF")) }
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) }
    }

    /** GPT 用 Blender 渲染的 3D 图（放在 Flutter 的资源里）；没有就不显示 */
    private fun asset3d(name: String, maxPx: Int) = try {
        assets.open("flutter_assets/assets/3d/$name.webp").use { BitmapFactory.decodeStream(it) }?.let {
            if (it.width > maxPx) android.graphics.Bitmap.createScaledBitmap(it, maxPx, it.height * maxPx / it.width, true) else it
        }
    } catch (_: Exception) { null }

    private fun hero(col: LinearLayout, name: String, size: Int = 190) {
        val bmp = asset3d(name, dp(size)) ?: return
        col.addView(ImageView(this).apply {
            setImageBitmap(bmp)
            adjustViewBounds = true
            layoutParams = LinearLayout.LayoutParams(dp(size), dp(size)).apply { gravity = Gravity.CENTER_HORIZONTAL }
        })
    }

    /** 这一页用哪个 3D 主视觉 */
    private fun heroName(): String = when {
        kind == "adult" || kind == "protect" || kind == "guard" -> "guard_on"
        rule == "night" -> "night_moon"
        kind == "rest" -> "blank_stones"
        kind == "limit" -> "report_hourglass"
        kind == "brain" || kind == "rule" -> "brain"
        kind == "lock" -> when (lock?.optString("kind")) { "meet" -> "meet_bubbles"; "schedule" -> "night_moon"; else -> "focus_ring_glow" }
        else -> "urge_wave"
    }

    private fun show(col: LinearLayout) = setContentView(ScrollView(this).apply {
        background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.parseColor("#FFF8F4"), Color.parseColor("#FFEDE5")))
        isFillViewport = true
        addView(col)
    })

    /** 成人内容：这个 App 还在「打不开」的时间里 */
    private fun blocked() = kind == "adult" && GuardStore(this).blockedUntil(pkg) > System.currentTimeMillis()

    /** 这次是哪条脑科学规则拦的你，依据是哪一条知识（1000 条都挂在规则上，轮流出现） */
    private fun tipCard(col: LinearLayout, ruleId: String) {
        val r = RuleBook.rule(this, ruleId)
        if (r != null) {
            col.addView(text("脑科学规则：${r.name}", 17f, ink, true, 18))
            col.addView(text("这条规则：${RuleBook.describe(this, GuardStore(this).config(), ruleId)}", 14f, mute, false, 4))
        }
        val box = card(18)
        val head = text("", 13f, red, true, 0)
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
            setTextColor(red)
            background = null
            layoutParams = LinearLayout.LayoutParams(-2, -2).apply { gravity = Gravity.END }
            setOnClickListener { tipShift++; fill() }
        })
        col.addView(box)
    }

    private fun places(col: LinearLayout) {
        col.addView(text("换一个去处", 21f, ink, true, 26))
        if (kind == "adult") {
            col.addView(text("冲动像海浪，会升起来，也会自己退下去。跟着做 3 分钟，看着它退。", 14f, mute))
            col.addView(button("冲动冲浪 3 分钟", true) { openApp("urge") })
        }
        col.addView(button("回到今天的任务", kind != "adult") { openApp("today") })
        val box = card(14).apply { setPadding(dp(8), dp(6), dp(8), dp(6)) }
        fun row(icon: String, label: String, sub: String, route: String) {
            val r = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                setPadding(dp(8), dp(10), dp(8), dp(10))
                isClickable = true
                setOnClickListener { openApp(route) }
            }
            asset3d("icons/$icon", dp(44))?.let { b ->
                r.addView(ImageView(this).apply { setImageBitmap(b); layoutParams = LinearLayout.LayoutParams(dp(44), dp(44)).apply { rightMargin = dp(12) } })
            }
            val t = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; layoutParams = LinearLayout.LayoutParams(0, -2, 1f) }
            t.addView(text(label, 17f, ink, true, 0))
            t.addView(text(sub, 13f, mute, false, 2))
            r.addView(t)
            r.addView(TextView(this).apply { text = "›"; textSize = 24f; setTextColor(Color.parseColor("#B0A49D")) })
            box.addView(r)
        }
        row("icon_stones", "去留白1分钟", "什么都不做，让大脑歇一歇", "blank")
        row("icon_book", "读10分钟", "换成慢一点的信息", "read")
        row("icon_bubbles", "找一个人聊聊天", "联系一个真人，比刷手机更解闷", "people")
        if (kind != "adult") row("icon_wave", "冲动冲浪 3 分钟", "不硬压、不跟着做，看着它退下去", "urge")
        col.addView(box)
    }

    private fun appLabel(p: String): String {
        val l = GuardStore(this).label(p)
        return if (l == p) UsageReader.appLabel(this, p) else l
    }

    // ---------------- 一步步变严 / 色情内容 / 大脑判断 ----------------
    private fun build() {
        val st = GuardStore(this)
        val label = appLabel(pkg)
        val goal = st.goal()
        val col = column()
        val title = when {
            kind == "adult" -> "这里可能有成人内容"
            kind == "brain" || kind == "rule" -> "停一下"
            kind == "limit" -> "今天的额度用完了"
            kind == "rest" -> "休息一下"
            level >= 4 -> "这一阵先锁住了"
            else -> "等一下"
        }
        hero(col, heroName())
        col.addView(text(title, 30f, ink, true, 6).apply { gravity = Gravity.CENTER_HORIZONTAL })
        col.addView(text(when (kind) {
            "adult" -> "「$label」里识别到了成人内容。${if (say.isNotEmpty()) "（$say）" else ""}"
            "brain", "rule" -> if (doing.isNotEmpty()) "本地大脑看到：你正在$doing" else "「$label」"
            "limit", "rest" -> say
            else -> "你正要打开「$label」· 第${level}级"
        }, 16f, if (kind == "limit" || kind == "rest") ink else mute).apply { gravity = Gravity.CENTER_HORIZONTAL })
        if ((kind == "brain" || kind == "rule" || (kind == "open" && rule == "relapse")) && say.isNotEmpty()) col.addView(text("「$say」", 19f, ink, true, 14))
        if (kind == "adult") col.addView(text("成人内容会让大脑习惯更强、更快的刺激，平常的事就越来越没意思。先离开这里，起来走一走、洗把脸。", 15f, mute, false, 12))
        val until = GuardStore(this).blockedUntil(pkg)
        if (blocked()) col.addView(text("「$label」${SimpleDateFormat("HH:mm", Locale.US).format(Date(until))} 以后才能再打开。", 17f, red, true, 12))
        tipCard(col, rule)
        val week = goal.optString("week")
        val next = goal.optString("nextTask")
        if (week.isNotEmpty()) col.addView(text("这周的目标：$week", 16f, ink, false, 16))
        if (next.isNotEmpty()) col.addView(text("下一个任务：$next", 16f, ink))
        val advice = st.lastAdvice()
        if (advice.isNotEmpty() && kind != "brain") col.addView(text("AI 的建议：$advice", 15f, mute))

        places(col)

        if (blocked()) {
            reason = null
            goBtn = null
            col.addView(text("返回键 = 回到桌面。", 13f, mute, false, 16).apply { gravity = Gravity.CENTER })
            show(col)
            return
        }
        wrongButton(col)
        col.addView(text("还是要用", 20f, ink, true, 28))
        if (level >= 3) {
            if (Brain.ready(this)) col.addView(text("写下理由后，本地大脑会看一看，决定放行几分钟。", 14f, mute))
            reason = field("写下为什么现在要用（至少4个字）").apply {
                addTextChangedListener(object : TextWatcher {
                    override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                    override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                    override fun afterTextChanged(s: Editable?) = refreshGo()
                })
            }
            col.addView(reason)
        } else reason = null
        note = text("", 15f, red, false, 8).apply { visibility = View.GONE }
        col.addView(note)
        goBtn = button("", false) { go() }
        col.addView(goBtn)
        col.addView(text("返回键 = 回到桌面。", 13f, mute, false, 16).apply { gravity = Gravity.CENTER })
        refreshGo()
        show(col)
    }

    private var wrongBtn: Button? = null

    /** 「这次拦错了」：只给脑科学规则的拦截（深夜锁机也算），成人内容没有；每天最多 3 次，也要先等倒计时 */
    private fun wrongButton(col: LinearLayout) {
        wrongBtn = null
        val ok = kind == "rule" || (kind == "rest" && rule == "night")
        val st = GuardStore(this)
        if (!ok || rule.isEmpty() || st.wrongToday() >= 3) return
        val b = Button(this).apply {
            text = "这次拦错了"
            isAllCaps = false
            textSize = 14f
            setTextColor(mute)
            background = null
            layoutParams = LinearLayout.LayoutParams(-2, -2).apply { gravity = Gravity.END; topMargin = dp(8) }
            setOnClickListener { markWrong() }
        }
        wrongBtn = b
        col.addView(b)
        col.addView(text("点了以后，这条规则对「${appLabel(pkg)}」先停 1 小时，并记下来，以后用来调规则。今天还能点 ${3 - st.wrongToday()} 次。", 12f, mute, false, 0))
    }

    private fun markWrong() {
        if (wait > 0) {
            Toast.makeText(this, "先等倒计时结束", Toast.LENGTH_SHORT).show()
            return
        }
        val st = GuardStore(this)
        st.exempt(rule, pkg, 60)
        if (kind == "rest" && rule == "night") st.setRest(0L, "night")
        st.addEvent(JSONObject().put("p", pkg).put("label", st.label(pkg)).put("kind", "wrong").put("rule", rule).put("reason", say))
        Toast.makeText(this, "记下了。这条规则对「${appLabel(pkg)}」先停 1 小时。", Toast.LENGTH_LONG).show()
        finish()
    }

    private fun countdown() {
        h.postDelayed(object : Runnable {
            override fun run() {
                wait--
                refreshGo()
                if (wait > 0) h.postDelayed(this, 1000L)
            }
        }, 1000L)
    }

    private fun reasonText() = reason?.text?.toString()?.trim() ?: ""
    private fun canGo() = !thinking && wait <= 0 && (level < 3 || reasonText().length >= 4)

    private fun refreshGo() {
        val b = goBtn ?: return
        if (kind == "lock" || kind == "protect" || kind == "guard") return
        val m = if (denied) 2 else allowMinutes[level]
        b.text = when {
            thinking -> "本地大脑正在看你的理由…"
            wait > 0 -> "再等 $wait 秒"
            denied -> "我坚持要用（只给 2 分钟）"
            level >= 4 -> "紧急使用 $m 分钟"
            level >= 3 && Brain.ready(this) -> "交给本地大脑判断"
            else -> "继续使用 $m 分钟"
        }
        b.isEnabled = canGo()
        b.alpha = if (b.isEnabled) 1f else 0.45f
    }

    private fun go() {
        if (!canGo()) return
        val st = GuardStore(this)
        val why = reasonText()
        if (level >= 3 && !denied && Brain.ready(this)) {
            thinking = true
            refreshGo()
            val g = st.goal()
            val prompt = """App：${appLabel(pkg)}（${Analyzer.names[Classifier.categoryOf(pkg)] ?: "其他"}）
理由：$why
今天的进度：完成 ${g.optInt("todayDone")}/${g.optInt("todayTotal")}${g.optString("nextTask").let { if (it.isEmpty()) "" else "；下一个任务：$it" }}${if (g.optBoolean("behind")) "（已经过了时间）" else ""}
拦截级别：第${level}级（级别越高，放行时间应该越短）"""
            Thread {
                val r = Brain.judgeReason(applicationContext, prompt)
                h.post {
                    thinking = false
                    if (isFinishing) return@post
                    if (r == null) {
                        pass(st, allowMinutes[level], why, "本地大脑没来得及回答")
                    } else if (r.optBoolean("ok") && r.optInt("minutes") > 0) {
                        val cap = if (level >= 4) 5 else 10
                        val m = minOf(r.optInt("minutes"), cap)
                        Toast.makeText(this, "本地大脑：${r.optString("say")}（放行 $m 分钟）", Toast.LENGTH_LONG).show()
                        pass(st, m, why, r.optString("say"))
                    } else {
                        denied = true
                        wait = 30
                        note?.text = "本地大脑：${r.optString("say").ifEmpty { "这个理由不太够，先做点别的吧。" }}"
                        note?.visibility = View.VISIBLE
                        st.addEvent(JSONObject().put("p", pkg).put("label", st.label(pkg)).put("kind", "deny").put("level", level).put("reason", why))
                        refreshGo()
                        countdown()
                    }
                }
            }.start()
            return
        }
        pass(st, if (denied) 2 else allowMinutes[level], why, "")
    }

    private fun pass(st: GuardStore, minutes: Int, why: String, brainSay: String) {
        st.allow(pkg, minutes, why)
        st.addEvent(JSONObject().put("p", pkg).put("label", st.label(pkg)).put("kind", "pass").put("level", level)
            .put("reason", why).put("minutes", minutes).put("brain", brainSay).put("rule", rule))
        finish()
    }

    // ---------------- 设置保护：不让冲动关掉守护 ----------------
    private fun buildGuard() {
        val col = column()
        hero(col, heroName())
        col.addView(text("先别关掉守护", 30f, ink, true, 6).apply { gravity = Gravity.CENTER_HORIZONTAL })
        col.addView(text("你打开的设置里有「本我」：可能是要关掉无障碍、强行停止或者卸载本我。冲动的时候做的决定，冷静下来常常会后悔。", 16f, ink, false, 8))
        tipCard(col, rule)
        col.addView(text("先做点别的", 20f, ink, true, 24))
        col.addView(button("冲动冲浪 3 分钟", true) { openApp("urge") })
        col.addView(button("回到今天的任务", false) { openApp("today") })
        col.addView(text("还是要改设置", 20f, ink, true, 28))
        col.addView(text("等 60 秒，再输入「我确定要关掉守护」，设置会放行 5 分钟。", 14f, mute))
        reason = field("输入：我确定要关掉守护")
        col.addView(reason)
        wait = 60
        val b = button("再等 60 秒", false) { openGuard() }
        goBtn = b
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
        val name = when (l.optString("kind")) { "meet" -> "见面模式"; "schedule" -> l.optString("title", "定时锁机"); else -> "专注中" }
        hero(col, heroName())
        if (kind == "protect") {
            col.addView(text("先别关掉守护", 30f, ink, true, 6).apply { gravity = Gravity.CENTER_HORIZONTAL })
            col.addView(text("现在是「$name」的严格锁机时间。锁机结束后再改设置吧。", 16f, mute))
        } else {
            col.addView(text(name, 30f, ink, true, 6).apply { gravity = Gravity.CENTER_HORIZONTAL })
            val t = l.optString("title")
            if (l.optString("kind") == "focus" && t.isNotEmpty()) col.addView(text("这次专注要做：$t", 17f, ink, true, 8))
            if (l.optInt("rounds") > 1) col.addView(text("番茄钟 第 ${l.optInt("round")}/${l.optInt("rounds")} 轮：这一轮专注完就能休息，休息时不锁手机。", 15f, ink, false, 6))
            if (l.optString("kind") == "meet") col.addView(text(if (t.isNotEmpty()) "正在和 $t 见面。把手机放一边，看着对方说话。" else "把手机放一边，看着对方说话。", 17f, ink, false, 8))
            col.addView(text("「${appLabel(pkg)}」现在不能用。", 16f, mute))
        }
        clock = text("", 52f, ink, true, 16).apply { gravity = Gravity.CENTER_HORIZONTAL; typeface = Typeface.create("sans-serif", Typeface.BOLD) }
        col.addView(clock)
        tickClock(l)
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
        col.addView(button("回到本我", true) { openApp(if (l.optString("kind") == "meet") "meet" else "focus") })
        col.addView(button("去留白1分钟", false) { openApp("blank") })

        if (kind == "lock") {
            col.addView(text("提前结束", 20f, ink, true, 28))
            if (!strict) {
                col.addView(text("写下为什么要提前结束，等 10 秒就能结束。", 14f, mute))
                reason = field("为什么要提前结束（至少4个字）")
                col.addView(reason)
                wait = 10
                val b = button("再等 10 秒", false) { endLock(l) }
                goBtn = b
                col.addView(b)
                lockCountdown(b, "提前结束")
            } else {
                col.addView(text("这是严格模式，原则上不能提前结束。真的遇到紧急情况：等 60 秒，再输入「我确定要提前结束」。", 14f, mute))
                reason = field("输入：我确定要提前结束")
                col.addView(reason)
                wait = 60
                val b = button("再等 60 秒", false) { endLock(l) }
                goBtn = b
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
        Toast.makeText(this, "已经结束了。下次可以把时间定短一点。", Toast.LENGTH_LONG).show()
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
