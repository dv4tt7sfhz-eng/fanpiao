package com.benwo.benwo

import android.animation.ObjectAnimator
import android.animation.PropertyValuesHolder
import android.animation.ValueAnimator
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.BitmapShader
import android.graphics.ColorFilter
import android.graphics.Matrix
import android.graphics.Outline
import android.graphics.PixelFormat
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.MediaStore
import android.view.Gravity
import android.view.Choreographer
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import org.json.JSONArray

/**
 * 声音焦点。换路页出来的那一刻抢走它，正在放的视频多数会自己暂停；听雨声时也拿着它，来电话、别的 App 要放声音时雨声就让开。
 * 每次抢都有一个号，只有拿着最新号的才能还，免得上一页关掉时把新一页的还掉了。
 */
object Hush {
    private var req: AudioFocusRequest? = null
    private var old: AudioManager.OnAudioFocusChangeListener? = null
    @Volatile var turn = 0
        private set

    fun on(ctx: Context, long: Boolean = false, lost: () -> Unit = {}): Int {
        val am = ctx.applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        drop(am)
        turn++
        try {
            val l = AudioManager.OnAudioFocusChangeListener { c ->
                if (c == AudioManager.AUDIOFOCUS_LOSS || c == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) lost()
            }
            val gain = if (long) AudioManager.AUDIOFOCUS_GAIN else AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
            if (Build.VERSION.SDK_INT >= 26) {
                val r = AudioFocusRequest.Builder(gain)
                    .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                    .setOnAudioFocusChangeListener(l, Handler(Looper.getMainLooper())).build()
                am.requestAudioFocus(r)
                req = r
            } else {
                @Suppress("DEPRECATION") am.requestAudioFocus(l, AudioManager.STREAM_MUSIC, gain)
                old = l
            }
        } catch (_: Throwable) {}
        return turn
    }

    fun off(ctx: Context, mine: Int = turn) {
        if (mine == turn) drop(ctx.applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager)
    }

    private fun drop(am: AudioManager) {
        try {
            if (Build.VERSION.SDK_INT >= 26) req?.let { am.abandonAudioFocusRequest(it) } else old?.let { @Suppress("DEPRECATION") am.abandonAudioFocus(it) }
        } catch (_: Throwable) {}
        req = null
        old = null
    }
}

/**
 * 换路页：伸手的那一秒出来，带你走三条路里的一条。
 * 每次都一样的开头：呼一口气。然后一句话、一个大按钮。做完问一句「好点了吗」，进去刷完问一句「值吗」。
 * mode：gate 伸手被接住 / self 自己来走的 / worth 刷完对账 / calm 安心刷结束。
 */
class RoadActivity : Activity() {
    companion object {
        @Volatile var showing = false
        /** 测试用：不等呼吸 */
        @Volatile var fast = false

        /** 刚叫过一次：系统一秒里会报好几次「窗口变了」，只弹一次 */
        @Volatile internal var called = -10_000L
        val coming get() = showing || SystemClock.elapsedRealtime() - called in 0 until 1500L

        private fun go(ctx: Context, mode: String, road: String, pkg: String = "", unsure: Boolean = false, line: String = "", at: Long = SystemClock.uptimeMillis(), trial: Boolean = false) {
            called = SystemClock.elapsedRealtime()
            ctx.startActivity(
                Intent(ctx, RoadActivity::class.java).putExtra("mode", mode).putExtra("road", road).putExtra("pkg", pkg)
                    .putExtra("unsure", unsure).putExtra("line", line).putExtra("at", at).putExtra("trial", trial)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }

        /** at：你点开那个 App 的时刻（系统给的），用来量换路页出来得快不快 */
        fun gate(ctx: Context, road: String, pkg: String, unsure: Boolean, line: String = "", at: Long = SystemClock.uptimeMillis(), trial: Boolean = false) = go(ctx, "gate", road, pkg, unsure, line, at, trial)
        fun self(ctx: Context, road: String) = go(ctx, "self", road)
        fun worth(ctx: Context, road: String, pkg: String) = go(ctx, "worth", road, pkg)
        fun calm(ctx: Context, pkg: String) = go(ctx, "calm", Roads.BORED, pkg)
        fun selfIntent(ctx: Context, road: String): Intent = Intent(ctx, RoadActivity::class.java).putExtra("mode", "self").putExtra("road", road)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)

        private val art = HashMap<String, Bitmap?>()
        /** 不动的图：手机画不了会动的画面时用；材质（tex/）也从这里拿 */
        private fun picture(ctx: Context, file: String): Bitmap? = art.getOrPut(file) {
            try { ctx.assets.open("flutter_assets/assets/$file.webp").use { BitmapFactory.decodeStream(it) } } catch (_: Exception) { null }
        }
    }

    private val h = Handler(Looper.getMainLooper())
    private var mode = "gate"
    private var road = Roads.BORED
    private var pkg = ""
    private var line = ""
    private var trial = false
    /** 这一页已经有结果了（记过了），离开时不用再记「直接离开」 */
    private var settled = false
    /** 新习惯做到最小的了 */
    private var did = false
    private var hit: Roads.Hit? = null
    private var screen = ""
    private var raining = false
    private var guessed = Roads.BORED
    /** 这一页拿着的声音焦点是第几号 */
    private var turn = 0

    private val ink = Color.parseColor("#F1F3F5")
    private val dim = Color.parseColor("#B4BAC1")
    private val dark = Color.parseColor("#0B0C0E")

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        edge(window)
        load(intent)
    }

    // 「正在显示」跟着看不看得见走：按了主页键、来了电话，页面就收掉，下次伸手才能再出来
    override fun onStart() {
        super.onStart()
        showing = true
        // 从相机回来了
        if (screen == "out") screen = "do"
    }

    override fun onStop() {
        super.onStop()
        showing = false
        // 屏幕关了：雨声接着放，这一页留着。去拍照了：等你回来
        if (isFinishing || isChangingConfigurations || screen == "out" || !lit()) return
        settleLeft()
        finish()
    }

    private fun lit() = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive

    override fun onNewIntent(i: Intent) {
        super.onNewIntent(i)
        // 正在走新路的时候，不重新开始
        if (showing && i.getStringExtra("mode") == "gate" && screen in setOf("do", "after", "write")) return
        // 去拍照以后没回来，又伸手了：上一次算直接离开
        if (screen == "out") settleLeft()
        if (raining) { Noise.stop(); raining = false }
        setIntent(i)
        load(i)
    }

    private fun load(i: Intent) {
        h.removeCallbacksAndMessages(null)
        stage = null
        mode = i.getStringExtra("mode") ?: "gate"
        road = i.getStringExtra("road")?.takeIf { it in Roads.ALL } ?: Roads.BORED
        guessed = road
        pkg = i.getStringExtra("pkg") ?: ""
        line = i.getStringExtra("line") ?: ""
        trial = i.getBooleanExtra("trial", false)
        settled = false
        did = false
        hit = null
        turn = Hush.turn
        // 书先在后台切好页，点「开始」时不用等
        if (road == Roads.BORED) Thread { try { Reader.open(applicationContext) } catch (_: Throwable) {} }.start()
        when (mode) {
            "self" -> habit()
            "worth", "calm" -> worth()
            else -> {
                breathe(i.getBooleanExtra("unsure", false))
                measure(i.getLongExtra("at", 0L))
            }
        }
    }

    /** 从你点开 App，到这一页真的画出来，用了多少毫秒。留最近 20 次 */
    private fun measure(at: Long) {
        if (at <= 0) return
        val c = Choreographer.getInstance()
        c.postFrameCallback { c.postFrameCallback {
            val ms = SystemClock.uptimeMillis() - at
            if (ms in 1..20_000) RoadStore.setOpt(this, "gateMs", (RoadStore.opt(this, "gateMs").split(',').filter { it.isNotEmpty() } + "$ms").takeLast(20).joinToString(","))
        } }
    }

    override fun onDestroy() {
        h.removeCallbacksAndMessages(null)
        if (raining) Noise.stop()
        Hush.off(this, turn)
        super.onDestroy()
        if (!showing) SceneGL.forget()
    }

    @Deprecated("返回键 = 回桌面，也算没走旧路")
    override fun onBackPressed() = leave()

    /** 按了主页键 */
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // 去拍照、去学习 App 是新习惯本身，不算离开
        if (screen == "out" || isFinishing) return
        settleLeft()
        if (raining) { Noise.stop(); raining = false }
        finish()
    }

    // ======================= 记录 =======================

    private fun gateNow(): Roads.Gate? = RoadStore.read(this) { Roads.gate(it, road, System.currentTimeMillis()) ?: if (trial) Roads.trial(it, road) else null }

    private fun habitNow(): Pair<Roads.Habit, Int> = RoadStore.read(this) { s ->
        val r = s.road(road)
        r.h() to r.h().ladder[Roads.amountIdx(s, r, System.currentTimeMillis())]
    }

    private fun settle(result: String) {
        if (settled) return
        settled = true
        hit = RoadStore.edit(this) { s ->
            val x = Roads.record(s, road, result, pkg, System.currentTimeMillis())
            Roads.advance(s, System.currentTimeMillis())
            x
        }
        BenwoWidget.refresh(this)
    }

    /** 新习惯做到最小的：记上，轻轻震一下 */
    private fun achieved() {
        if (did) return
        did = true
        settle(if (mode == "self") Roads.SELF else Roads.NEW)
        val on = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        if (on) buzz()
    }

    private fun settleLeft() { if (mode == "gate") settle(Roads.LEFT) }

    private fun buzz() {
        try {
            val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createOneShot(22, 90)) else @Suppress("DEPRECATION") v.vibrate(22)
        } catch (_: Throwable) {}
    }

    private fun leave() {
        settleLeft()
        home()
    }

    private fun home() {
        if (raining) { Noise.stop(); raining = false }
        if (mode != "self") startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        Hush.off(this)
        finish()
    }

    // ======================= 画面零件 =======================

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun text(s: String, size: Float, color: Int = ink, bold: Boolean = false, top: Int = 0) = TextView(this).apply {
        text = s
        textSize = size
        setTextColor(color)
        if (bold) typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
        setLineSpacing(0f, 1.2f)
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(top) }
    }

    /** 真材质的底：图铺满，圆角，边上一圈很细的亮线 */
    private class Tex(private val bmp: Bitmap, private val r: Float, private val edge: Int, private val lw: Float) : Drawable() {
        private val p = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val e = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = lw; color = edge }
        private val box = RectF()
        override fun onBoundsChange(b: Rect) {
            box.set(b)
            val k = maxOf(b.width() / bmp.width.toFloat(), b.height() / bmp.height.toFloat())
            p.shader = BitmapShader(bmp, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply { setScale(k, k); postTranslate(b.left + (b.width() - bmp.width * k) / 2, b.top + (b.height() - bmp.height * k) / 2) })
            }
        }
        override fun draw(c: Canvas) {
            c.drawRoundRect(box, r, r, p)
            c.drawRoundRect(RectF(box).apply { inset(lw / 2, lw / 2) }, r, r, e)
        }
        override fun getOutline(o: Outline) = o.setRoundRect(bounds, r)
        override fun setAlpha(a: Int) { p.alpha = a }
        override fun setColorFilter(f: ColorFilter?) { p.colorFilter = f }
        @Deprecated("") override fun getOpacity() = PixelFormat.TRANSLUCENT
    }

    private fun tex(file: String, radius: Int, edge: String, fallback: IntArray): Drawable =
        picture(this, "tex/$file")?.let { Tex(it, dp(radius).toFloat(), Color.parseColor(edge), resources.displayMetrics.density) } ?: pill(radius, fallback)

    private fun pill(radius: Int, fill: IntArray, stroke: Int = 0) = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, fill).apply {
        cornerRadius = dp(radius).toFloat()
        if (stroke != 0) setStroke(dp(1), stroke)
    }

    /** 钛金属大按钮 */
    private fun cta(s: String, onClick: () -> Unit): FrameLayout {
        val label = TextView(this).apply {
            text = s
            textSize = 18f
            gravity = Gravity.CENTER
            setTextColor(Color.parseColor("#0D0F11"))
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
        }
        return FrameLayout(this).apply {
            background = tex("titanium", 30, "#99FFFFFF", intArrayOf(Color.WHITE, Color.parseColor("#D4D9DE")))
            clipToOutline = true
            outlineProvider = android.view.ViewOutlineProvider.BACKGROUND
            layoutParams = LinearLayout.LayoutParams(-1, dp(60)).apply { topMargin = dp(20) }
            addView(View(this@RoadActivity).apply { tag = "fill"; setBackgroundColor(Color.parseColor("#668FB6CC")); scaleX = 0f; pivotX = 0f }, FrameLayout.LayoutParams(-1, -1))
            addView(label, FrameLayout.LayoutParams(-1, -1))
            contentDescription = s
            isClickable = true
            setOnClickListener { onClick() }
        }
    }

    /** 描边按钮 */
    private fun outline(s: String, onClick: () -> Unit) = TextView(this).apply {
        text = s
        textSize = 16f
        gravity = Gravity.CENTER
        setTextColor(ink)
        background = pill(26, intArrayOf(Color.parseColor("#1AFFFFFF"), Color.parseColor("#14FFFFFF")), Color.parseColor("#40FFFFFF"))
        layoutParams = LinearLayout.LayoutParams(-1, dp(52)).apply { topMargin = dp(12) }
        isClickable = true
        setOnClickListener { onClick() }
    }

    /** 小字按钮 */
    private fun low(s: String, color: Int = dim, size: Float = 15f, onClick: () -> Unit) = TextView(this).apply {
        text = s
        textSize = size
        gravity = Gravity.CENTER
        setTextColor(color)
        layoutParams = LinearLayout.LayoutParams(-1, dp(48)).apply { topMargin = dp(4) }
        isClickable = true
        setOnClickListener { onClick() }
    }

    private fun three(items: List<Pair<String, () -> Unit>>) = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) }
        items.forEachIndexed { i, (t, f) ->
            addView(outline(t, f), LinearLayout.LayoutParams(0, dp(56), 1f).apply { topMargin = dp(12); if (i > 0) leftMargin = dp(10) })
        }
    }

    /** 底下的画面和上面的内容分开：换一屏只换内容，画面一直在动，不会闪 */
    private class Stage(ctx: Context) : FrameLayout(ctx) {
        var gl: SceneGL? = null
        var scene = ""
    }
    private var stage: Stage? = null

    /** 铺好画面。water：先是静水，走新路时推开水面露出这条路 */
    private fun stage(water: Boolean): Stage {
        val st = stage ?: Stage(this).also { s ->
            s.setBackgroundColor(dark)
            val gl = SceneGL(this)
            gl.failed = { still(s) }
            s.gl = gl
            s.addView(gl, FrameLayout.LayoutParams(-1, -1))
            stage = s
            setContentView(s)
        }
        val want = if (water) "water" else road
        if (st.scene != want) {
            // 从静水换过来时两张画已经接上了，不用再从黑里亮起来
            st.gl?.show(want, if (water) road else "", now = st.scene == "water" && !water)
            st.scene = want
            if (st.gl == null) still(st)
        }
        return st
    }

    /** 手机画不了会动的画面：换成一张不动的 */
    private fun still(st: Stage) {
        st.gl?.let { st.removeView(it) }
        st.gl = null
        st.findViewWithTag<View>("still")?.let { st.removeView(it) }
        val box = FrameLayout(this).apply { tag = "still" }
        picture(this, "scene/$road")?.let { bmp ->
            box.addView(ImageView(this).apply { setImageBitmap(bmp); scaleType = ImageView.ScaleType.CENTER_CROP }, FrameLayout.LayoutParams(-1, -1))
            box.addView(View(this).apply {
                background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.TRANSPARENT, Color.TRANSPARENT, Color.parseColor("#CC0B0C0E"), dark))
            }, FrameLayout.LayoutParams(-1, -1))
        }
        box.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        st.addView(box, 0, FrameLayout.LayoutParams(-1, -1))
    }

    /**
     * 一屏：底下是会动的画面，内容靠下。corner 是左上角的小按钮。
     * 内容放在能滚动的框里，字调大了也不会被切掉。
     */
    private fun show(name: String, corner: TextView? = null, center: Boolean = false, water: Boolean = false, build: LinearLayout.() -> Unit) {
        screen = name
        val st = stage(water)
        val root = FrameLayout(this)
        var top: View? = null
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = if (center) Gravity.CENTER else Gravity.BOTTOM
            setPadding(dp(24), dp(96), dp(24), dp(28))
            build()
        }
        root.addView(ScrollView(this).apply {
            isFillViewport = true
            isVerticalScrollBarEnabled = false
            addView(col, ViewGroup.LayoutParams(-1, -1))
        }, FrameLayout.LayoutParams(-1, -1))
        corner?.let {
            it.background = pill(22, intArrayOf(Color.parseColor("#990B0C0E"), Color.parseColor("#990B0C0E")), Color.parseColor("#40FFFFFF"))
            it.setPadding(dp(18), 0, dp(18), 0)
            root.addView(it, FrameLayout.LayoutParams(-2, dp(44), Gravity.TOP or Gravity.START).apply { topMargin = dp(48); leftMargin = dp(20) })
            top = it
        }
        // 让开状态栏、底部的三个键和键盘
        root.setOnApplyWindowInsetsListener { _, i ->
            val (t, b) = bars(i)
            col.setPadding(dp(24), dp(96), dp(24), dp(28) + b)
            top?.let { v -> v.layoutParams = (v.layoutParams as FrameLayout.LayoutParams).apply { topMargin = maxOf(dp(48), t + dp(12)) } }
            i
        }
        st.gl?.words = !center
        val old = st.findViewWithTag<View>("content")
        root.tag = "content"
        st.addView(root, FrameLayout.LayoutParams(-1, -1))
        if (old != null) {
            st.removeView(old)
            if (!fast && !(name == "do" && screenBefore == "do")) {
                root.alpha = 0f
                root.translationY = dp(14).toFloat()
                root.animate().alpha(1f).translationY(0f).setDuration(420).setInterpolator(DecelerateInterpolator(1.6f)).start()
            }
        }
        screenBefore = name
        root.requestApplyInsets()
    }
    private var screenBefore = ""

    /** 呼吸的环：一圈抛光的钛，跟着手机倾斜换高光 */
    private class Ring(ctx: Context) : View(ctx) {
        private val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
        private val glow = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
        private var sweep: SweepGradient? = null
        private val m = Matrix()
        init { importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO }
        override fun onSizeChanged(w: Int, hh: Int, ow: Int, oh: Int) {
            val c = { a: String -> Color.parseColor(a) }
            sweep = SweepGradient(w / 2f, hh / 2f, intArrayOf(c("#F6F8FA"), c("#7C838B"), c("#D5DAdf"), c("#4C5259"), c("#EDF0F3"), c("#8B929A"), c("#F6F8FA")), null)
            p.strokeWidth = w * 0.022f
            glow.strokeWidth = w * 0.07f
            glow.shader = RadialGradient(w / 2f, hh / 2f, w / 2f, intArrayOf(0, 0, c("#30CFE2EE"), 0), floatArrayOf(0f, 0.8f, 0.92f, 1f), Shader.TileMode.CLAMP)
        }
        override fun onDraw(c: Canvas) {
            val r = width / 2f
            m.setRotate(Tilt.x * 80 + Tilt.y * 40 - 50, r, r)
            p.shader = sweep?.also { it.setLocalMatrix(m) }
            c.drawCircle(r, r, r * 0.92f, glow)
            c.drawCircle(r, r, r * 0.92f, p)
        }
    }

    // ======================= 一、呼一口气 =======================

    private fun breathe(unsure: Boolean) {
        val times = if (road == Roads.AVOID) 2 else 1
        val ms = 3000L
        show("breathe", center = true, water = true) {
            val ring = Ring(this@RoadActivity).apply { scaleX = 0.72f; scaleY = 0.72f }
            addView(ring, LinearLayout.LayoutParams(dp(172), dp(172)).apply { gravity = Gravity.CENTER_HORIZONTAL })
            addView(text("呼一口气", 17f, ink, false, 36).apply { gravity = Gravity.CENTER })
            ObjectAnimator.ofPropertyValuesHolder(ring, PropertyValuesHolder.ofFloat("scaleX", 0.72f, 1.12f), PropertyValuesHolder.ofFloat("scaleY", 0.72f, 1.12f)).apply {
                duration = ms / 2
                repeatMode = ValueAnimator.REVERSE
                repeatCount = times * 2 - 1
                addUpdateListener { ring.invalidate() }
                start()
            }
        }
        val gl = stage?.gl
        // 每呼一口，水面起一圈
        for (i in 0 until times) h.postDelayed({ gl?.ripple(0.5f, 0.44f, 1f) }, ms * i + ms / 2 - 400)
        val then = { if (unsure) which() else ask() }
        h.postDelayed({
            if (fast || gl == null || stage?.gl == null) then()
            else {
                // 水面推开，露出这条路
                stage?.findViewWithTag<View>("content")?.animate()?.alpha(0f)?.setDuration(500)?.start()
                gl.ripple(0.5f, 0.44f, 1.6f)
                gl.wipe { if (screen == "breathe" && !isFinishing) then() }
            }
        }, if (fast) 0L else ms * times)
    }

    // ======================= 二、一句话，一个大按钮 =======================

    private fun ask() {
        val g = gateNow()
        if (g == null) {
            // 这条路停着，或者刚好到了安心刷：不拦
            settled = true
            Hush.off(this)
            finish()
            return
        }
        val now = System.currentTimeMillis()
        val minute = RoadStore.sig(GuardStore(this), now).minute
        val works = RoadStore.read(this) { Roads.oftenWorks(it, pkg, minute) }
        val task = GuardStore(this).goal().optString("nextTask")
        val worth = RoadStore.read(this) { Roads.worthLine(it.road(road)) }
        val app = g.habit.kind == "app"
        if (app && RoadStore.opt(this, "app").isEmpty()) { RoadStore.edit(this) { Roads.setHabit(it, road, "read") }; ask(); return }
        val corner = if (works) null else TextView(this).apply {
            text = "我来做事"; textSize = 15f; gravity = Gravity.CENTER; setTextColor(ink); setOnClickListener { work() }
        }
        var fill: View? = null
        show("ask", corner) {
            addView(text(line.ifEmpty { g.habit.say(g.amount) }, 34f, ink, true))
            val sub = when {
                line.isNotEmpty() -> g.habit.say(g.amount)
                road == Roads.AVOID && task.isNotEmpty() -> task
                else -> ""
            }
            if (sub.isNotEmpty()) addView(text(sub, 17f, ink, false, 8))
            if (worth.isNotEmpty()) addView(text(worth, 15f, dim, false, 8))
            if (g.enter == 2) addView(text("这个时候，刷的 App 打不开。", 15f, dim, false, 8))
            val b = cta(if (app) RoadStore.habitName(this@RoadActivity, g.habit).take(10) else "开始") { habit() }
            fill = b.findViewWithTag("fill")
            addView(b)
            if (works) addView(outline("我来做事") { work() })
            when (g.enter) {
                0 -> addView(low("还是进去") { enter() })
                1 -> addView(text("做完才能选「还是进去」", 14f, dim, false, 14).apply { gravity = Gravity.CENTER })
            }
            addView(LinearLayout(this@RoadActivity).apply {
                orientation = LinearLayout.HORIZONTAL
                layoutParams = LinearLayout.LayoutParams(-1, -2)
                addView(low("我猜你${mapOf(Roads.TIRED to "累了", Roads.BORED to "无聊了", Roads.AVOID to "在躲一件事")[road]} · 改", size = 14f) { which() }, LinearLayout.LayoutParams(0, dp(48), 1f))
                addView(low("为什么", size = 14f) { why(g.stage) }, LinearLayout.LayoutParams(0, dp(48), 1f))
            })
        }
        if (g.auto && !fast) {
            // 累的时候人只挑最省力的：什么都不按，就等于走新路
            fill?.animate()?.scaleX(1f)?.setDuration(5000)?.setInterpolator(android.view.animation.LinearInterpolator())?.start()
            h.postDelayed({
                // 屏幕已经关了：手机放下了，不用再出声
                val on = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
                if (screen == "ask") { if (on) habit() else { settleLeft(); Hush.off(this); finish() } }
            }, 5200)
        }
    }

    private fun which() {
        h.removeCallbacksAndMessages(null)
        show("which") {
            addView(text("现在是哪一种？", 32f, ink, true))
            addView(text("点一个，它会记住。", 15f, dim, false, 8))
            addView(three(Roads.ALL.map { id ->
                Roads.NAMES.getValue(id) to {
                    val now = System.currentTimeMillis()
                    val st = GuardStore(this@RoadActivity)
                    RoadStore.edit(this@RoadActivity) { Roads.correct(it, RoadStore.sig(st, now), guessed, id) }
                    road = id
                    ask()
                }
            }))
        }
    }

    private fun why(stage: Int) {
        h.removeCallbacksAndMessages(null)
        val w = RoadStore.why(this, road, stage)
        show("why") {
            addView(text(w?.title ?: "身体在要一样东西", 28f, ink, true))
            addView(text(w?.why ?: "手机答应给你，却没有给。换一条路，去真的有的地方。", 17f, ink, false, 12))
            if (w != null) addView(text("可靠程度：${w.ev}　知识库第 ${w.index + 1} 条", 13f, dim, false, 12))
            addView(cta("知道了") { ask() })
        }
    }

    // ======================= 三、走新路 =======================

    private var t0 = 0L

    private fun habit() {
        h.removeCallbacksAndMessages(null)
        if (mode == "self" && RoadStore.opt(this, "app").isEmpty() && habitNow().first.kind == "app") RoadStore.edit(this) { Roads.setHabit(it, road, "read") }
        val (hb, amount) = habitNow()
        t0 = SystemClock.elapsedRealtime()
        when (hb.kind) {
            "sound" -> rain(amount, hb.ladder.first())
            "read" -> read(amount)
            "camera" -> camera(amount)
            "app" -> app(amount)
            "step" -> step()
            else -> timer(hb, amount)
        }
    }

    private fun mmss(sec: Int) = "%d:%02d".format(sec / 60, sec % 60)

    /** 倒计时：到最小的量就记上；到了定好的量再问继续还是停 */
    private fun count(total: Int, min: Int, v: TextView, onMin: () -> Unit, onEnd: () -> Unit) {
        var ended = false
        val r = object : Runnable {
            override fun run() {
                val s = ((SystemClock.elapsedRealtime() - t0) / 1000).toInt()
                if (s >= min && !did) { achieved(); onMin() }
                if (s < total) v.text = mmss(total - s) else {
                    v.text = mmss(s)
                    if (!ended) { ended = true; if (total > min) buzz(); onEnd() }
                }
                h.postDelayed(this, 500)
            }
        }
        r.run()
    }

    /** 手机开着静音或振动、又没戴耳机（多半在教室、宿舍）：雨声先不放出来 */
    private fun quiet(): Boolean = try {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val ears = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS).any { it.type in setOf(
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES, AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, AudioDeviceInfo.TYPE_USB_HEADSET, 26 /* 蓝牙低功耗耳机 */) }
        // 响铃、通话的时候也先不出声
        am.mode != AudioManager.MODE_NORMAL || (am.ringerMode != AudioManager.RINGER_MODE_NORMAL && !ears)
    } catch (_: Throwable) { false }

    private fun rain(minutes: Int, least: Int) {
        var on = !quiet()
        raining = true
        lateinit var mute: TextView
        fun play(v: Boolean) {
            on = v
            mute.text = if (on) "静音" else "开声音"
            if (on) {
                turn = Hush.on(this, true) { if (raining) play(false) }
                Noise.start("rain", 0.55f)
            } else { Noise.stop(); Hush.off(this, turn) }
        }
        val big = text("", 60f).apply { gravity = Gravity.CENTER; typeface = Typeface.create("sans-serif-light", Typeface.NORMAL) }
        val sub = text(if (on) "把手机放下就好" else "手机是静音的，先不出声。闭眼歇一会儿", 16f, dim, false, 14).apply { gravity = Gravity.CENTER }
        mute = TextView(this).apply {
            textSize = 15f; gravity = Gravity.CENTER; setTextColor(ink)
            setOnClickListener { on = !on; text = if (on) "静音" else "开声音"; if (on) Noise.start("rain", 0.55f) else Noise.stop() }
        }
        play(on)
        show("do", mute, center = true) {
            addView(big)
            addView(sub)
            addView(low("听够了") { Noise.stop(); raining = false; if (did) after() else leave() }.apply { (layoutParams as LinearLayout.LayoutParams).topMargin = dp(60) })
        }
        // 几秒后把这一页的亮度调暗，累的时候眼睛舒服些
        h.postDelayed({ dimScreen(0.04f); stage?.gl?.slow = true }, 6000)
        h.postDelayed({ home() }, 60 * 60_000L)
        count(minutes * 60, least * 60, big, { sub.text = "记上了。想听多久都行" }, {})
    }

    private fun dimScreen(v: Float) { window.attributes = window.attributes.apply { screenBrightness = v } }

    private fun timer(hb: Roads.Habit, minutes: Int) {
        Hush.off(this)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val task = GuardStore(this).goal().optString("nextTask")
        val big = text("", 60f).apply { typeface = Typeface.create("sans-serif-light", Typeface.NORMAL) }
        val sub = text(when (hb.k) {
            "eyes" -> "闭上眼睛，到了会轻轻震一下。"
            "stretch" -> "站起来，伸一伸肩膀和腰。"
            "desk" -> "只收眼前这一块。"
            else -> "写差一点也行，先写第一句。"
        }, 16f, dim, false, 12)
        lateinit var col: LinearLayout
        show("do") {
            col = this
            if (hb.k == "start" && task.isNotEmpty()) addView(text(task, 20f, ink, true))
            addView(big)
            addView(sub)
            addView(low("停在这里") { if (did) after() else leave() }.apply { tag = "stop"; (layoutParams as LinearLayout.LayoutParams).topMargin = dp(20) })
        }
        count(minutes * 60, hb.ladder.first() * 60, big, { sub.text = "记上了。" }, {
            sub.text = "到了。继续，还是停？"
            // 没人理：多半睡着了或者在忙。收掉这一页，屏幕好自己关
            val idle = Runnable { settleLeft(); home() }
            h.postDelayed(idle, 3 * 60_000L)
            val at = col.indexOfChild(col.findViewWithTag("stop"))
            col.addView(cta("继续") { h.removeCallbacks(idle); h.postDelayed(idle, 60 * 60_000L); sub.text = "接着做，时间往上走。"; col.removeView(col.findViewWithTag("more")) }.apply { tag = "more" }, at)
        })
    }

    private fun read(pages: Int) {
        Hush.off(this)
        if (Reader.heavy(this)) {
            show("do") { addView(text("正在翻开你的书…", 17f, dim)) }
            Thread { try { Reader.open(applicationContext) } catch (_: Throwable) {}; h.post { if (!isFinishing) read(pages) } }.start()
            return
        }
        val book = Reader.open(this)
        var turned = 0
        var shown = 0L
        fun draw() {
            val p = Reader.page(this, book)
            shown = SystemClock.elapsedRealtime()
            show("do") {
                addView(text(p.title, 15f, dim))
                addView(text(p.text, 18f, Color.parseColor("#1C1F23"), false, 12).apply {
                    setLineSpacing(0f, 1.55f)
                    background = tex("paper", 22, "#66FFFFFF", intArrayOf(Color.parseColor("#F1F3F5"), Color.parseColor("#E4E8EB")))
                    setPadding(dp(22), dp(20), dp(22), dp(20))
                })
                if (did) addView(text(if (turned < pages) "读了 $turned 页" else "够了。想读就接着读", 14f, dim, false, 10).apply { gravity = Gravity.CENTER })
                addView(cta("下一页") {
                    // 太快翻过去的不算读
                    if (SystemClock.elapsedRealtime() - shown >= (if (fast) 0L else 4000L)) { turned++; achieved() }
                    Reader.next(this@RoadActivity, book)
                    draw()
                })
                addView(low("就读到这里") {
                    if (!did && SystemClock.elapsedRealtime() - shown >= 8000L) { turned++; achieved() }
                    if (did) after() else leave()
                })
            }
        }
        draw()
    }

    private fun camera(n: Int) {
        Hush.off(this)
        show("do") {
            addView(text("去拍 $n 张照片", 32f, ink, true))
            addView(text("看看周围，找一样平时没注意的东西。拍完回来按一下。", 16f, dim, false, 10))
            addView(cta("打开相机") {
                screen = "out"
                try { startActivity(Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)) } catch (_: Exception) { toast("没找到相机") }
            })
            addView(outline("拍好了") { achieved(); after() })
            addView(low("先不拍") { leave() })
        }
    }

    private fun app(minutes: Int) {
        val p = RoadStore.opt(this, "app")
        val i = packageManager.getLaunchIntentForPackage(p)
        if (i == null) {
            RoadStore.setOpt(this, "app", "")
            RoadStore.edit(this) { Roads.setHabit(it, road, if (road == Roads.BORED) "read" else "") }
            toast("那个 App 打不开了，先读一页。")
            habit()
            return
        }
        Hush.off(this)
        screen = "out"
        // 你选的学习 App 自己也可能算「刷的 App」（比如用 B 站看教程）：放行 30 分钟
        GuardStore(this).allow(p, 30)
        // 用满最少的时间，守护服务才记上
        GuardService.instance?.watchApp(road, p, 2, mode == "self") ?: achieved()
        settled = true
        toast("去学 $minutes 分钟。用满 2 分钟就记上。")
        startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }

    private fun step() {
        Hush.off(this)
        val task = GuardStore(this).goal().optString("nextTask")
        val box = EditText(this).apply {
            hint = "第一步是……"
            textSize = 18f
            setTextColor(ink)
            setHintTextColor(Color.parseColor("#6B7178"))
            background = pill(20, intArrayOf(Color.parseColor("#15171A"), Color.parseColor("#15171A")), Color.parseColor("#2B2E33"))
            setPadding(dp(18), dp(16), dp(18), dp(16))
            layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(16) }
        }
        show("write") {
            addView(text("写下第一步", 32f, ink, true))
            addView(text(if (task.isEmpty()) "小到 2 分钟能做完，比如「打开文档」。" else task, 16f, dim, false, 8))
            addView(box)
            addView(cta("写好了") {
                val s = box.text.toString().trim()
                if (s.length < 2) toast("写几个字就行。") else {
                    RoadStore.setOpt(this@RoadActivity, "firstStep", s)
                    achieved()
                    after()
                }
            })
            addView(low("先不写") { leave() })
        }
    }

    // ======================= 四、好点了吗 / 值吗 =======================

    private fun after() {
        h.removeCallbacksAndMessages(null)
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        dimScreen(-1f)
        if (raining) { Noise.stop(); raining = false }
        val g = if (mode == "gate") gateNow() else null
        show("after") {
            addView(text("好点了吗？", 32f, ink, true))
            addView(text("按一下就行。", 15f, dim, false, 8))
            addView(three(listOf("好一点" to { feel(2) }, "一样" to { feel(1) }, "更差" to { feel(0) })))
            if (g?.enter == 1) addView(low("还是进去") { enter() })
        }
    }

    private fun feel(v: Int) {
        val n = RoadStore.edit(this) { s ->
            hit?.let { it.feel = v }
            val w = Roads.week(s.road(road), System.currentTimeMillis())
            w.optInt(Roads.SELF) + w.optInt(Roads.NEW)
        }
        toast(if (v == 0) "记下了。换一个新习惯试试，在「现在」里点这条路。" else "这周走新路第 $n 次。")
        home()
    }

    /** 还是进去：给 10 分钟 */
    private fun enter() {
        h.removeCallbacksAndMessages(null)
        // 先做完最小的再进去：新路和旧路都算走过
        if (did) settled = false
        settle(Roads.OLD)
        val st = GuardStore(this)
        st.allow(pkg, Roads.PASS_MIN)
        GuardService.instance?.passed(road, pkg)
        Hush.off(this)
        finish()
    }

    private fun work() {
        h.removeCallbacksAndMessages(null)
        settled = true
        GuardStore(this).allow(pkg, Roads.WORK_MIN)
        GuardService.instance?.working(road, pkg)
        Hush.off(this)
        finish()
    }

    private fun worth() {
        val calm = mode == "calm"
        settled = true
        // 看到这一页就算问过了：不回答也不再追着问
        if (calm) RoadStore.edit(this) { s -> Roads.calmOver(s, System.currentTimeMillis())?.asked = true }
        show("worth") {
            if (calm) addView(text("时间到了。", 17f, dim))
            addView(text(if (calm) "这段值吗？" else "刚才值吗？", 32f, ink, true, if (calm) 6 else 0))
            addView(text("照实说，它只记账。", 15f, dim, false, 8))
            addView(three(listOf("值" to { price(2) }, "一般" to { price(1) }, "不值" to { price(0) })))
        }
    }

    private fun price(v: Int) {
        RoadStore.edit(this) { s ->
            if (mode != "calm") s.road(road).hits.lastOrNull { it.r == Roads.OLD }?.worth = v
        }
        toast(if (mode == "calm") "记下了。" else "记下了。下次伸手时会看到。")
        home()
    }

    private fun toast(s: String) = Toast.makeText(this, s, Toast.LENGTH_LONG).show()
}

/** 内容铺到屏幕边上（安卓 15 起系统强制这样），自己让开系统栏 */
internal fun edge(w: android.view.Window) {
    @Suppress("DEPRECATION")
    w.statusBarColor = Color.TRANSPARENT
    if (Build.VERSION.SDK_INT >= 30) {
        w.setDecorFitsSystemWindows(false)
        @Suppress("DEPRECATION")
        w.navigationBarColor = Color.TRANSPARENT
    } else {
        @Suppress("DEPRECATION")
        w.navigationBarColor = Color.parseColor("#0B0C0E")
        @Suppress("DEPRECATION")
        w.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_LAYOUT_STABLE or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
    }
}

/** 上面、下面要让开多少：状态栏，底部的键或者键盘 */
internal fun bars(i: android.view.WindowInsets): Pair<Int, Int> =
    if (Build.VERSION.SDK_INT >= 30) {
        val b = i.getInsets(android.view.WindowInsets.Type.systemBars() or android.view.WindowInsets.Type.ime() or android.view.WindowInsets.Type.displayCutout())
        b.top to b.bottom
    } else @Suppress("DEPRECATION") (i.systemWindowInsetTop to i.systemWindowInsetBottom)

/** 「读 1 页」：先读你自己放进来的书（txt），没有就读自带的短文 */
object Reader {
    class Book(val pages: List<Pair<String, String>>, val key: String)
    class Page(val title: String, val text: String)

    @Volatile private var built: Book? = null

    /** 自己的书很大，还没切好页：要放到后台去做 */
    fun heavy(ctx: Context) = built == null && java.io.File(ctx.filesDir, "book.txt").length() > 300_000L

    @Synchronized
    fun open(ctx: Context): Book {
        built?.let { return it }
        val f = java.io.File(ctx.filesDir, "book.txt")
        val b = if (f.exists() && f.length() > 50) Book(split(f.readText()).map { (RoadStore.opt(ctx, "book").ifEmpty { "我的书" }) to it }, "book")
        else Book(shorts(ctx), "short")
        built = b
        return b
    }

    fun forget() { built = null }

    const val MAX = 12 * 1024 * 1024

    /** 认编码：先看开头的标记，再严格按 UTF-8 试，不行就按中文编码 */
    fun decode(b: ByteArray): String {
        if (b.size >= 2 && b[0] == 0xFF.toByte() && b[1] == 0xFE.toByte()) return String(b, 2, b.size - 2, Charsets.UTF_16LE)
        if (b.size >= 2 && b[0] == 0xFE.toByte() && b[1] == 0xFF.toByte()) return String(b, 2, b.size - 2, Charsets.UTF_16BE)
        return try {
            Charsets.UTF_8.newDecoder().onMalformedInput(java.nio.charset.CodingErrorAction.REPORT)
                .onUnmappableCharacter(java.nio.charset.CodingErrorAction.REPORT).decode(java.nio.ByteBuffer.wrap(b)).toString().removePrefix("\uFEFF")
        } catch (_: java.nio.charset.CharacterCodingException) { String(b, java.nio.charset.Charset.forName("GB18030")) }
    }

    /** 把一本书切成每页 160 字左右，尽量停在句号 */
    fun split(raw: String, size: Int = 160): List<String> {
        val t = raw.replace("\r", "").replace(Regex("[ \\t　]+"), " ").replace(Regex("\\n\\s*\\n+"), "\n").trim()
        val out = ArrayList<String>()
        var i = 0
        while (i < t.length) {
            var e = minOf(i + size, t.length)
            if (e < t.length) {
                val cut = (e + 40).coerceAtMost(t.length)
                val k = (i + size / 2 until cut).lastOrNull { t[it] in "。！？\n" }
                if (k != null) e = k + 1
            }
            t.substring(i, e).trim().let { if (it.isNotEmpty()) out.add(it) }
            i = e
        }
        return out
    }

    private fun shorts(ctx: Context): List<Pair<String, String>> = try {
        val a = JSONArray(ctx.assets.open("flutter_assets/assets/reads.json").bufferedReader(Charsets.UTF_8).use { it.readText() })
        val out = ArrayList<Pair<String, String>>()
        // 不同分类轮着来，免得连着几篇都一样
        val l = (0 until a.length()).map { a.getJSONObject(it) }
        val by = l.groupBy { it.optString("c") }.values.toList()
        for (i in 0 until (by.maxOfOrNull { it.size } ?: 0)) for (g in by) g.getOrNull(i)?.let { o ->
            val p = o.getJSONArray("p")
            for (k in 0 until p.length()) out.add("${o.optString("t")}　${k + 1}/${p.length()}" to p.optString(k))
        }
        out.ifEmpty { listOf("本我" to "抬头看看窗外，找一样今天还没注意过的东西。") }
    } catch (_: Exception) {
        listOf("本我" to "抬头看看窗外，找一样今天还没注意过的东西。")
    }

    private fun at(ctx: Context, b: Book) = RoadStore.opt(ctx, "at_${b.key}").toIntOrNull() ?: 0

    fun page(ctx: Context, b: Book): Page {
        if (b.pages.isEmpty()) return Page("本我", "抬头看看窗外，找一样今天还没注意过的东西。")
        val i = Math.floorMod(at(ctx, b), b.pages.size)
        val (t, s) = b.pages[i]
        return Page(if (b.key == "book") "$t　${i + 1}/${b.pages.size}" else t, s)
    }

    fun next(ctx: Context, b: Book) = RoadStore.setOpt(ctx, "at_${b.key}", "${at(ctx, b) + 1}")
}
