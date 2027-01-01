package com.benwo.benwo

import android.animation.ValueAnimator
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.Matrix
import android.graphics.Outline
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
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
    /** 真的抢到了没有 */
    @Volatile var got = false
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
                got = am.requestAudioFocus(r) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
                req = r
            } else {
                @Suppress("DEPRECATION") run { got = am.requestAudioFocus(l, AudioManager.STREAM_MUSIC, gain) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED }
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
        got = false
    }
}

/** 一页是不是正盖在上面。新的一页常常比旧的先开、旧的后收，所以只听最后露面的那一页的 */
internal class Cover {
    @Volatile var on = false
    /** 最近一次露面、最近一次走开的时刻 */
    @Volatile var since = -10_000L
    @Volatile var left = -10_000L
    private var who = 0

    fun show(a: Any) { who = System.identityHashCode(a); on = true; since = SystemClock.elapsedRealtime() }
    fun hide(a: Any) { if (on && who == System.identityHashCode(a)) { on = false; left = SystemClock.elapsedRealtime() } }

    /** 盖着，或者刚收：收页面的半秒里底下的 App 会冒一下头，不算又伸手 */
    val near get() = on || SystemClock.elapsedRealtime() - left in 0 until 600L
}

/**
 * 换路页：伸手的那一秒出来，带你走三条路里的一条。
 * 每次都一样的开头：呼一口气。然后一句话、一个大按钮。做完问一句「好点了吗」，进去刷完问一句「值吗」。
 * mode：gate 伸手被接住 / self 自己来走的 / worth 刷完对账 / calm 安心刷结束。
 */
class RoadActivity : Activity() {
    companion object {
        internal val cover = Cover()
        var showing: Boolean
            get() = cover.on
            set(v) { cover.on = v }
        /** 测试用：不等呼吸 */
        @Volatile var fast = false

        /** 刚叫过一次：系统一秒里会报好几次「窗口变了」，只弹一次 */
        @Volatile internal var called = -10_000L
        val coming get() = cover.near || SystemClock.elapsedRealtime() - called in 0 until 1500L
        /** 叫过，可一直没露面（有的手机不让后台弹出页面） */
        internal val stuck get() = cover.since < called

        private fun go(ctx: Context, mode: String, road: String, pkg: String = "", unsure: Boolean = false, line: String = "", at: Long = SystemClock.uptimeMillis(), trial: Boolean = false, why: String = "", floor: String = "") {
            called = SystemClock.elapsedRealtime()
            ctx.startActivity(
                Intent(ctx, RoadActivity::class.java).putExtra("mode", mode).putExtra("road", road).putExtra("pkg", pkg)
                    .putExtra("unsure", unsure).putExtra("line", line).putExtra("at", at).putExtra("trial", trial).putExtra("why", why).putExtra("floor", floor)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }

        /** at：你点开那个 App 的时刻（系统给的），用来量换路页出来得快不快 */
        fun gate(ctx: Context, road: String, pkg: String, unsure: Boolean, line: String = "", at: Long = SystemClock.uptimeMillis(), trial: Boolean = false, why: String = "", floor: String = "") = go(ctx, "gate", road, pkg, unsure, line, at, trial, why, floor)
        fun self(ctx: Context, road: String) = go(ctx, "self", road)
        fun worth(ctx: Context, road: String, pkg: String) = go(ctx, "worth", road, pkg)
        fun calm(ctx: Context, pkg: String) = go(ctx, "calm", Roads.BORED, pkg)
        fun selfIntent(ctx: Context, road: String): Intent = Intent(ctx, RoadActivity::class.java).putExtra("mode", "self").putExtra("road", road)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)

        private val art = HashMap<String, Bitmap?>()
        /** 不动的图：手机画不了会动的画面时用；材质（tex/）也从这里拿 */
        internal fun picture(ctx: Context, file: String): Bitmap? = art.getOrPut(file) {
            try { ctx.assets.open("flutter_assets/assets/$file.webp").use { BitmapFactory.decodeStream(it) } } catch (_: Throwable) { null } // 内存不够也算读不出来
        }

        /** 大图用完就放掉（材质留着，下次还要用） */
        internal fun drop() { art.keys.removeAll { it.startsWith("trip/") || it == "lamp/wide" } }

        /** 亮的拉丝（主按钮） */
        internal fun steel(ctx: Context): Drawable = picture(ctx, "lamp/steel")?.let { Slab(it, 101, 361, 1f) } ?: flat(ctx, "#B8B8B8")
        /** 暗的喷砂（别的按钮） */
        internal fun iron(ctx: Context): Drawable = picture(ctx, "lamp/pill")?.let { Slab(it, 80, 380, 0.62f) } ?: flat(ctx, "#2E2E2E")
        /** 照片读不出来：一块平的 */
        private fun flat(ctx: Context, c: String) = GradientDrawable().apply { cornerRadius = 30 * ctx.resources.displayMetrics.density; setColor(Color.parseColor(c)) }
    }

    private val h = Handler(Looper.getMainLooper())
    private var mode = "gate"
    private var road = Roads.BORED
    private var pkg = ""
    private var line = ""
    private var trial = false
    /** 现在为什么出来（认原因时的那句） */
    private var cause = ""
    /** 这一次牵涉过的路：改原因以后，门按里面最紧的算 */
    private val floor = HashSet<String>()
    /** 这一页已经有结果了（记过了），离开时不用再记「直接离开」 */
    private var settled = false
    /** 新习惯做到最小的了 */
    private var did = false
    private var hit: Roads.Hit? = null
    private var screen = ""
    private var raining = false
    private var guessed = Roads.BORED
    /** 屏幕关着、这一页留在下面，是从什么时候开始的 */
    private var dozed = 0L
    /** 画面半路坏了，等着镜头的那一步不用再等 */
    private var broken: (() -> Unit)? = null
    /** 这一页拿着的声音焦点是第几号 */
    private var turn = 0

    private val ink = Color.parseColor("#F1F3F5")
    private val dim = Color.parseColor("#B4BAC1")
    private val dark = Color.parseColor("#0B0C0E")
    /** 纸上的字 */
    private val pen = Color.parseColor("#1A1C1F")
    /** 镜头推不到纸上时，字垫的纸色 */
    private val sheet = Color.parseColor("#E4E6E5")

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        edge(window)
        load(intent)
    }

    // 「正在显示」跟着看不看得见走：按了主页键、来了电话，页面就收掉，下次伸手才能再出来
    override fun onStart() {
        super.onStart()
        cover.show(this)
        // 从相机回来了
        if (screen == "out") screen = "do"
        // 屏幕关了好一会儿才回来：那次伸手早过去了，回桌面，再点开时重新认
        val old = dozed > 0 && SystemClock.elapsedRealtime() - dozed > 3 * 60_000L && screen !in setOf("do", "write")
        dozed = 0L
        if (old) { settleLeft(); home() }
    }

    // 安卓 15 起，后台的服务抢不到声音焦点：页面到了最前面再抢一次，放着的声音才会停
    override fun onResume() {
        super.onResume()
        if (!Hush.got && mode != "self" && !isFinishing && screen in setOf("breathe", "ask", "which", "why", "worth")) turn = Hush.on(this)
    }

    // 一决定要走就算走了：系统收页面有时要好几秒，这几秒里重新点开也要接得住
    override fun finish() {
        cover.hide(this)
        super.finish()
    }

    /** 转了屏：不动的图换成合适的那张（会动的画面自己会换） */
    override fun onConfigurationChanged(c: android.content.res.Configuration) {
        super.onConfigurationChanged(c)
        stage?.let { if (it.gl == null) still(it) }
    }

    override fun onStop() {
        super.onStop()
        cover.hide(this)
        if (!lit()) dozed = SystemClock.elapsedRealtime()
        // 屏幕关了：雨声接着放，这一页留着。去拍照了：等你回来
        if (isFinishing || isChangingConfigurations || screen == "out" || !lit()) return
        settleLeft()
        finish()
    }

    private fun lit() = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive

    override fun onNewIntent(i: Intent) {
        super.onNewIntent(i)
        // 上一页刚要关、又伸手了：这一页已经收不回来，重新开一页，不漏过去
        if (isFinishing) {
            try { applicationContext.startActivity(Intent(i).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) {}
            return
        }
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
        broken = null
        dozed = 0L
        // 上一页听雨时把屏幕调暗了、计时时不让屏幕关：新的一页从头来
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        dimScreen(-1f)
        mode = i.getStringExtra("mode") ?: "gate"
        road = i.getStringExtra("road")?.takeIf { it in Roads.ALL } ?: Roads.BORED
        guessed = road
        floor.clear()
        floor.add(road)
        i.getStringExtra("floor")?.takeIf { it in Roads.ALL }?.let { floor.add(it) }
        pkg = i.getStringExtra("pkg") ?: ""
        line = i.getStringExtra("line") ?: ""
        trial = i.getBooleanExtra("trial", false)
        cause = i.getStringExtra("why") ?: ""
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
        if (RoadStore.opt(this, "stuck").isNotEmpty()) RoadStore.setOpt(this, "stuck", "")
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
        if (!showing) drop()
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

    private fun gateNow(): Roads.Gate? = RoadStore.read(this) { Roads.gate(it, road, System.currentTimeMillis(), floor) ?: if (trial) Roads.trial(it, road) else null }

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
        // 字压在画面上：带一点影子
        setShadowLayer(dp(8).toFloat(), 0f, dp(1).toFloat(), Color.parseColor("#99000000"))
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(top) }
    }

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
            background = steel(context)
            clipToOutline = true
            outlineProvider = android.view.ViewOutlineProvider.BACKGROUND
            layoutParams = LinearLayout.LayoutParams(-1, dp(60)).apply { topMargin = dp(20) }
            addView(View(this@RoadActivity).apply { tag = "fill"; setBackgroundColor(Color.parseColor("#52101418")); scaleX = 0f; pivotX = 0f }, FrameLayout.LayoutParams(-1, -1))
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
        background = iron(context)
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

    /** 纸上的按钮：实心墨色是主要的，另一个描边 */
    private fun inked(s: String, solid: Boolean = true, onClick: () -> Unit) = TextView(this).apply {
        text = s
        textSize = 17f
        gravity = Gravity.CENTER
        typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
        setTextColor(if (solid) Color.parseColor("#EEF0F2") else pen)
        background = if (solid) pill(28, intArrayOf(pen, pen)) else pill(28, intArrayOf(Color.parseColor("#141A1C1F"), Color.parseColor("#141A1C1F")), Color.parseColor("#661A1C1F"))
        isClickable = true
        setOnClickListener { onClick() }
    }

    private fun inks(vararg items: View) = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) }
        items.forEachIndexed { i, v -> addView(v, LinearLayout.LayoutParams(0, dp(56), 1f).apply { if (i > 0) leftMargin = dp(10) }) }
    }

    /** 纸上的字：深色，不带影子 */
    private fun penned(s: String, size: Float, color: Int = pen, top: Int = 0) = text(s, size, color, false, top).apply { setShadowLayer(0f, 0f, 0f, 0) }

    /** 画面和字之间一层很淡的暗：横屏压右边，竖屏压下边 */
    internal class Shade(ctx: Context) : View(ctx) {
        private val p = Paint()
        init { importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO; alpha = 0f }
        private fun dark(a: Int) = Color.argb(a, 11, 12, 14)
        override fun onDraw(c: Canvas) {
            val w = width.toFloat()
            val h = height.toFloat()
            p.shader = if (Trip.wide(width, height))
                android.graphics.LinearGradient(0f, 0f, w, 0f, intArrayOf(dark(0), dark(0), dark(40), dark(105), dark(160), dark(185)), floatArrayOf(0f, 0.30f, 0.44f, 0.58f, 0.72f, 1f), Shader.TileMode.CLAMP)
            else android.graphics.LinearGradient(0f, 0f, 0f, h, intArrayOf(dark(0), dark(0), dark(120), dark(180), dark(200)), floatArrayOf(0f, 0.28f, 0.52f, 0.72f, 1f), Shader.TileMode.CLAMP)
            c.drawRect(0f, 0f, w, h, p)
        }
    }

    /** 底下的画面和上面的内容分开：换一屏只换内容，画面一直在动，不会闪 */
    private class Stage(ctx: Context) : FrameLayout(ctx) {
        var gl: TripGL? = null
        val shade = Shade(ctx)
        /** 静止的图现在是哪个地方 */
        var still = ""
    }
    private var stage: Stage? = null

    /** 铺好画面。gate 从小屋开始，别的直接站在这条路的地方 */
    private fun stage(): Stage = stage ?: Stage(this).also { s ->
        s.setBackgroundColor(dark)
        s.addView(s.shade, FrameLayout.LayoutParams(-1, -1))
        val gl = TripGL(this, if (mode == "gate") "now" else road, mode == "gate")
        gl.failed = { still(s); if (s === stage) broken?.invoke() }
        s.gl = gl
        s.addView(gl, 0, FrameLayout.LayoutParams(-1, -1))
        stage = s
        setContentView(s)
    }

    /** 手机画不了会动的画面：换成一张不动的 */
    private fun still(st: Stage) {
        st.gl?.let { st.removeView(it) }
        st.gl = null
        st.findViewWithTag<View>("still")?.let { st.removeView(it) }
        st.still = road
        val box = FrameLayout(this).apply { tag = "still" }
        val wide = resources.configuration.let { it.screenWidthDp > it.screenHeightDp * 1.1 }
        val c = java.util.Calendar.getInstance()
        val sky = Trip.sky(c.get(java.util.Calendar.HOUR_OF_DAY) + c.get(java.util.Calendar.MINUTE) / 60.0)
        picture(this, "trip/${Trip.file(road, sky, wide)}")?.let { bmp ->
            box.addView(ImageView(this).apply { setImageBitmap(bmp); scaleType = ImageView.ScaleType.CENTER_CROP }, FrameLayout.LayoutParams(-1, -1))
            box.addView(View(this).apply {
                background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.TRANSPARENT, Color.TRANSPARENT, Color.parseColor("#CC0B0C0E"), dark))
            }, FrameLayout.LayoutParams(-1, -1))
        }
        box.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        st.addView(box, 0, FrameLayout.LayoutParams(-1, -1))
        // 正在纸上：没有纸了，垫一张纸色，字才看得见
        (st.findViewWithTag<View>("content") as? Sheet)?.let { if (it.paper) it.setBackgroundColor(sheet) }
    }

    /**
     * 一屏的内容放哪：竖屏靠下居中，横屏（平板）放在右边。纸上的字从上往下排。
     * 放在能滚动的框里，字调大了也不会被切掉。
     */
    private inner class Sheet(val paper: Boolean, private val middle: Boolean, private val center: Boolean, private val drop: Float) : FrameLayout(this@RoadActivity) {
        val col = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
        private val scroll = ScrollView(context).apply {
            isFillViewport = true
            isVerticalScrollBarEnabled = false
            addView(col, ViewGroup.LayoutParams(-1, -1))
        }
        var barTop = 0
        var barBottom = 0
        init { addView(scroll, LayoutParams(-1, -1)) }

        override fun onMeasure(ws: Int, hs: Int) {
            val h = View.MeasureSpec.getSize(hs)
            val wide = Trip.wide(View.MeasureSpec.getSize(ws), h)
            val w = View.MeasureSpec.getSize(ws) - paddingLeft - paddingRight
            val side = wide && !paper && !middle
            val lp = scroll.layoutParams as LayoutParams
            lp.width = minOf(w, if (paper) dp(680) else if (side) dp(500) else dp(520))
            lp.gravity = if (side) Gravity.END else Gravity.CENTER_HORIZONTAL
            lp.marginEnd = if (side) minOf((w * 0.06f).toInt(), w - lp.width) else 0
            col.gravity = when { paper || drop > 0 -> Gravity.TOP; wide || center -> Gravity.CENTER_VERTICAL; else -> Gravity.BOTTOM }
            val x = dp(if (paper) 30 else 24)
            // 按这一刻的高度算，转了屏也对；底下的三个键再高也压不到
            if (drop > 0) col.setPadding(x, minOf((h * drop).toInt(), h - barBottom - dp(52)), x, 0)
            else if (paper) col.setPadding(x, barTop + dp(if (wide) 40 else 28), x, barBottom + dp(22))
            else col.setPadding(x, if (wide) barTop + dp(56) else dp(96), x, dp(28) + barBottom)
            super.onMeasure(ws, hs)
        }
    }

    /**
     * 一屏：底下是会动的画面，内容见 [Sheet]。corner 是左上角的小按钮。
     * paper：字直接印在画面的纸上；arrived = 镜头真的到纸上了。fade：淡入多少毫秒。drop：从屏幕这么高的地方开始排
     */
    private fun show(name: String, corner: TextView? = null, center: Boolean = false, middle: Boolean = false, paper: Boolean = false, arrived: Boolean = false,
                     fade: Long = 420, drop: Float = 0f, build: LinearLayout.() -> Unit) {
        screen = name
        darkIcons(window, paper)
        val st = stage()
        // 静止的图跟着改过的路换
        if (st.gl == null && st.still != road) still(st)
        val root = Sheet(paper, middle, center, drop)
        root.col.build()
        if (paper && (!arrived || st.gl == null)) root.setBackgroundColor(sheet)
        var top: View? = null
        corner?.let {
            it.background = iron(this)
            it.setPadding(dp(18), 0, dp(18), 0)
            root.addView(it, FrameLayout.LayoutParams(-2, dp(44), Gravity.TOP or Gravity.START).apply { topMargin = dp(48); leftMargin = dp(20) })
            top = it
        }
        // 让开状态栏、底部的三个键和键盘
        root.setOnApplyWindowInsetsListener { _, i ->
            val (t, b) = bars(i)
            val (l, r) = sides(i)
            root.barTop = t
            root.barBottom = b
            // 手机横过来，摄像头那个洞、三个键在左右两边
            root.setPadding(l, 0, r, 0)
            root.requestLayout()
            top?.let { v -> v.layoutParams = (v.layoutParams as FrameLayout.LayoutParams).apply { topMargin = maxOf(dp(48), t + dp(12)) } }
            i
        }
        val shade = if (paper || name == "breathe" || root.col.childCount == 0) 0f else if (middle) 0.3f else 1f
        if (fast) st.shade.alpha = shade else st.shade.animate().alpha(shade).setDuration(500).start()
        val old = st.findViewWithTag<View>("content")
        root.tag = "content"
        st.addView(root, FrameLayout.LayoutParams(-1, -1))
        if (old != null) {
            st.removeView(old)
            if (!fast && !(name == "do" && screenBefore == "do" && fade == 420L)) {
                root.alpha = 0f
                if (!paper) root.translationY = dp(14).toFloat()
                root.animate().alpha(1f).translationY(0f).setDuration(fade).setInterpolator(DecelerateInterpolator(1.6f)).start()
            }
        }
        screenBefore = name
        root.requestApplyInsets()
    }
    private var screenBefore = ""

    /** 镜头推到纸上，到了再叫 then(true)；手机画不了、等太久就 then(false)，字自己垫纸色 */
    private fun toPaper(name: String, p: Double, then: (Boolean) -> Unit) {
        val st = stage()
        val gl = st.gl
        if (gl == null || fast) { then(false); return }
        // 路上先只留画面
        show(name) {}
        var done = false
        fun go(ok: Boolean) {
            if (done || st !== stage || screen != name || isFinishing) return
            done = true
            then(ok)
        }
        broken = { go(false) }
        gl.go(Trip.Spot("bored_avoid", p), Trip.PAPER) { go(true) }
        h.postDelayed({ go(false) }, (Trip.PAPER * 1000).toLong() + 3000)
    }

    /** 这条路做事时要推到纸上的话，是纸上哪里（提前备好） */
    private fun paperSpot(): Trip.Spot? = when (habitNow().first.kind) {
        "read" -> Trip.Spot("bored_avoid", Trip.READ_P)
        "step" -> Trip.Spot("bored_avoid", Trip.WRITE_P)
        else -> null
    }

    // ======================= 一、呼一口气 =======================

    private fun breathe(unsure: Boolean) {
        val times = if (road == Roads.AVOID) 2 else 1
        val ms = 3000L
        // 吸气的时候光球胀大，呼气的时候它飞进小屋；字跟着这口气亮起来、淡下去
        // 字放在水面倒影的尾巴下面，光球和最亮的那几道光都不压着它
        show("breathe", center = true, middle = true, drop = 0.84f) {
            val word = text("呼一口气", 21f, ink, false).apply { gravity = Gravity.CENTER; alpha = 0.3f; setShadowLayer(dp(10).toFloat(), 0f, 0f, Color.parseColor("#CC000000")) }
            addView(word)
            ValueAnimator.ofFloat(0f, 1f).apply {
                duration = ms
                interpolator = null
                repeatCount = times - 1
                addUpdateListener {
                    val x = it.animatedFraction / Trip.INHALE.toFloat()
                    val b = Trip.smooth(if (x < 1) x.toDouble() else 1 - (it.animatedFraction - Trip.INHALE) / (1 - Trip.INHALE)).toFloat()
                    word.alpha = 0.3f + 0.7f * b
                    word.letterSpacing = 0.22f + 0.20f * b
                }
                start()
            }
        }
        val st = stage()
        // 先备小屋，再备这段镜头、走到的地方、做事要用的
        st.gl?.want(*listOfNotNull(Trip.Spot("now_$road"), Trip.Spot(road), paperSpot()).toTypedArray())
        val total = ms * times
        val began = SystemClock.uptimeMillis()
        fun next() {
            if (st !== stage || screen != "breathe" || isFinishing) return
            // 画面不动的手机，镜头一下就到了：这口气还是要呼完
            val left = began + total - SystemClock.uptimeMillis()
            if (left > 0 && !fast) h.postDelayed({ next() }, left) else if (unsure) which() else ask()
        }
        if (fast) { h.post { next() }; return }
        // 画面半路坏了：呼完就走，不等镜头
        broken = { next() }
        // 最后一口气开始往这条路走，快到了下一屏出来
        h.postDelayed({ st.gl?.go(Trip.Spot(road), Trip.RIDE, Trip.EARLY) { next() } }, Trip.rideStart(total))
        h.postDelayed({
            if (st.gl == null) next()
            else st.findViewWithTag<View>("content")?.animate()?.alpha(0f)?.setDuration(500)?.start()
        }, total)
        // 图迟迟备不好：不让人干等
        h.postDelayed({ next() }, Trip.nextAt(total) + 2500)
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
        val task = GuardStore(this).next()
        val worth = RoadStore.read(this) { Roads.worthLine(it.road(road)) }
        val app = g.habit.kind == "app"
        if (app && RoadStore.opt(this, "app").isEmpty()) { RoadStore.edit(this) { Roads.setHabit(it, road, "read") }; ask(); return }
        val corner = if (works) null else TextView(this).apply {
            text = "我来做事"; textSize = 15f; gravity = Gravity.CENTER; setTextColor(ink); setOnClickListener { work() }
        }
        var fill: View? = null
        // 改了路：镜头接着走过去
        stage().gl?.let { gl ->
            gl.close(false)
            gl.go(Trip.Spot(road), Trip.CHANGE)
            gl.want(*listOfNotNull(paperSpot()).toTypedArray())
        }
        show("ask", corner) {
            addView(text(line.ifEmpty { g.habit.say(g.amount) }, 34f, ink, true))
            if (line.isNotEmpty()) addView(text(g.habit.say(g.amount), 17f, ink, false, 8))
            // 躲事：要做的就是这件事，字放大
            if (task.isNotEmpty()) addView(text("下一件：$task", if (road == Roads.AVOID) 21f else 16f, ink, road == Roads.AVOID, 10).apply {
                maxLines = 2
                ellipsize = android.text.TextUtils.TruncateAt.END
            })
            // 你改过原因以后，原来那句就不对了
            if (cause.isNotEmpty() && road == guessed) addView(text("现在出来是因为：$cause", 13f, dim, false, 6))
            if (worth.isNotEmpty()) addView(text(worth, 15f, dim, false, 8))
            if (g.enter == 2) addView(text("这个时候，刷的 App 打不开。", 15f, dim, false, 8))
            val b = cta(if (app) RoadStore.habitName(this@RoadActivity, g.habit).take(10) else "开始") { habit() }
            fill = b.findViewWithTag("fill")
            addView(b)
            if (works) addView(outline("我来做事") { work() })
            addView(low("不看了", ink) { leave() })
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
                    floor.add(id)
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
            setOnClickListener { play(!on) } // 和刚进来时一样要拿着声音焦点，来电话才会停
        }
        play(on)
        stage().gl?.close(true)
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
        val task = GuardStore(this).next()
        val big = text("", 60f).apply { typeface = Typeface.create("sans-serif-light", Typeface.NORMAL) }
        val sub = text(when (hb.k) {
            "eyes" -> "闭上眼睛，到了会轻轻震一下。"
            "stretch" -> "站起来，伸一伸肩膀和腰。"
            "desk" -> "只收眼前这一块。"
            else -> "写差一点也行，先写第一句。"
        }, 16f, dim, false, 12)
        lateinit var col: LinearLayout
        stage().gl?.close(true)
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
        val st = stage()
        if (Reader.heavy(this)) {
            show("do") { addView(text("正在翻开你的书…", 17f, dim)) }
            Thread { try { Reader.open(applicationContext) } catch (_: Throwable) {}; h.post { if (!isFinishing && st === stage && screen == "do") read(pages) } }.start()
            return
        }
        val book = Reader.open(this)
        var turned = 0
        var shown = 0L
        var there = false
        fun draw(fade: Long = 420) {
            val p = Reader.page(this, book)
            shown = SystemClock.elapsedRealtime()
            show("do", paper = true, arrived = there, fade = fade) {
                addView(penned(p.title, 22f))
                addView(penned(p.text, 18f, pen, 14).apply { setLineSpacing(0f, 1.7f) })
                addView(View(this@RoadActivity), LinearLayout.LayoutParams(-1, 0, 1f))
                if (did) addView(penned(if (turned < pages) "读了 $turned 页" else "够了。想读就接着读", 14f, Color.parseColor("#CC1A1C1F"), 10).apply { gravity = Gravity.CENTER })
                addView(inks(inked("就读到这里", false) {
                    if (!did && SystemClock.elapsedRealtime() - shown >= 8000L) { turned++; achieved() }
                    if (did) after() else leave()
                }, inked("下一页") {
                    // 太快翻过去的不算读
                    if (SystemClock.elapsedRealtime() - shown >= (if (fast) 0L else 4000L)) { turned++; achieved() }
                    Reader.next(this@RoadActivity, book)
                    draw()
                }))
            }
        }
        toPaper("do", Trip.READ_P) { there = it; draw(700) }
    }

    private fun camera(n: Int) {
        Hush.off(this)
        show("do") {
            addView(text("去拍 $n 张照片", 32f, ink, true))
            addView(text("看看周围，找一样平时没注意的东西。拍完回来按一下。", 16f, dim, false, 10))
            addView(cta("打开相机") {
                screen = "out"
                try { startActivity(Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)) } catch (_: Exception) { screen = "do"; toast("没找到相机") }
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
        try { startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) { toast("那个 App 打不开。") }
        finish()
    }

    private fun step() {
        Hush.off(this)
        val task = GuardStore(this).next()
        val box = EditText(this).apply {
            hint = "小到 2 分钟能做完，比如「打开文档」"
            textSize = 19f
            setTextColor(pen)
            setHintTextColor(Color.parseColor("#991A1C1F"))
            background = null
            setPadding(0, 0, 0, 0)
            gravity = Gravity.TOP or Gravity.START
            minLines = 3
            layoutParams = LinearLayout.LayoutParams(-1, 0, 1f).apply { topMargin = dp(14) }
        }
        toPaper("write", Trip.WRITE_P) { there ->
            show("write", paper = true, arrived = there, fade = 700) {
                addView(penned(task.ifEmpty { "写下第一步" }, 24f))
                addView(box)
                addView(inks(inked("先不写", false) { leave() }, inked("写好了") {
                    val s = box.text.toString().trim()
                    if (s.length < 2) toast("写几个字就行。") else {
                        RoadStore.setFirstStep(this@RoadActivity, s)
                        achieved()
                        after()
                    }
                }))
            }
        }
    }

    // ======================= 四、好点了吗 / 值吗 =======================

    private fun after() {
        h.removeCallbacksAndMessages(null)
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        dimScreen(-1f)
        if (raining) { Noise.stop(); raining = false }
        val g = if (mode == "gate") gateNow() else null
        // 从纸上退回这个地方，问题跟着浮出来；问的时候镜头近一点
        stage().gl?.let { gl ->
            gl.want()
            gl.slow = false
            gl.close(true)
            gl.go(Trip.Spot(road), Trip.BACK)
        }
        show("after", fade = 1200) {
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
        toast(if (v == 0) "记下了。主页的「拦截」里能换一个新习惯。" else "这周走新路第 $n 次。")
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

/** 照片里的那块金属：两头按照片原样，中间拉长（和 metal.dart 的 Slab 一样）。light 是压暗多少 */
internal class Slab(private val bmp: Bitmap, private val left: Int, private val right: Int, light: Float) : Drawable() {
    private val p = Paint(Paint.FILTER_BITMAP_FLAG or Paint.DITHER_FLAG).apply {
        val v = (light * 255).toInt()
        if (v < 255) colorFilter = android.graphics.PorterDuffColorFilter(Color.rgb(v, v, v), android.graphics.PorterDuff.Mode.MULTIPLY)
    }
    private val from = Rect()
    private val to = RectF()
    override fun draw(c: Canvas) {
        val b = bounds
        val k = b.height() / bmp.height.toFloat()
        // 接缝落在整像素上，不然拉宽了会露出两道竖线
        val l = Math.round(b.left + left * k).toFloat()
        val r = maxOf(l, Math.round(b.right - (bmp.width - right) * k).toFloat())
        fun part(a: Int, z: Int, x: Float, y: Float) {
            from.set(a, 0, z, bmp.height)
            to.set(x, b.top.toFloat(), y, b.bottom.toFloat())
            c.drawBitmap(bmp, from, to, p)
        }
        part(0, left, b.left.toFloat(), l)
        part(left, right, l, r)
        part(right, bmp.width, r, b.right.toFloat())
    }
    override fun getOutline(o: Outline) = o.setRoundRect(bounds, bounds.height() / 2f)
    override fun setAlpha(a: Int) { p.alpha = a }
    override fun setColorFilter(f: ColorFilter?) { p.colorFilter = f }
    @Deprecated("") override fun getOpacity() = PixelFormat.TRANSLUCENT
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

/** 浅色的纸上，顶上的时间、电量和底下的键要用深色的字，不然看不见 */
internal fun darkIcons(w: android.view.Window, on: Boolean) {
    if (Build.VERSION.SDK_INT >= 30) {
        val m = android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
        w.decorView // 页面还没铺上时，要先有它，不然下一句会崩
        w.insetsController?.setSystemBarsAppearance(if (on) m else 0, m)
    } else @Suppress("DEPRECATION") w.decorView.let {
        // 旧系统底下的键垫着黑底，只换上面的
        it.systemUiVisibility = if (on) it.systemUiVisibility or View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR else it.systemUiVisibility and View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR.inv()
    }
}

/** 上面、下面要让开多少：状态栏，底部的键或者键盘 */
internal fun bars(i: android.view.WindowInsets): Pair<Int, Int> =
    if (Build.VERSION.SDK_INT >= 30) {
        val b = i.getInsets(android.view.WindowInsets.Type.systemBars() or android.view.WindowInsets.Type.ime() or android.view.WindowInsets.Type.displayCutout())
        b.top to b.bottom
    } else @Suppress("DEPRECATION") (i.systemWindowInsetTop to i.systemWindowInsetBottom)

/** 左边、右边要让开多少：横着拿时的摄像头和三个键 */
internal fun sides(i: android.view.WindowInsets): Pair<Int, Int> =
    if (Build.VERSION.SDK_INT >= 30) {
        val b = i.getInsets(android.view.WindowInsets.Type.systemBars() or android.view.WindowInsets.Type.displayCutout())
        b.left to b.right
    } else @Suppress("DEPRECATION") (i.systemWindowInsetLeft to i.systemWindowInsetRight)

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
        val own = try {
            if (f.length() > 50) split(f.readText()).map { (RoadStore.opt(ctx, "book").ifEmpty { "我的书" }) to it } else emptyList()
        } catch (_: Throwable) { emptyList() }
        // 自己的书读不出来（太大、是空的）：先读自带的短文
        val b = if (own.isNotEmpty()) Book(own, "book") else Book(shorts(ctx), "short")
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
