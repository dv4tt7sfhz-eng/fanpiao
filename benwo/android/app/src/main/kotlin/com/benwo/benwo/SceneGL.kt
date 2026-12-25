package com.benwo.benwo

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.SurfaceTexture
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLSurface
import android.opengl.GLES30
import android.opengl.GLUtils
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.LruCache
import android.view.TextureView
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

/** 手机倾斜，-1 到 1。拿着的姿势慢慢当成「正」 */
object Tilt : SensorEventListener {
    @Volatile var x = 0f
        private set
    @Volatile var y = 0f
        private set
    private var users = 0
    private var zx = Float.NaN
    private var zy = 0f
    val listeners = CopyOnWriteArrayList<(Float, Float) -> Unit>()

    @Synchronized fun use(ctx: Context, on: Boolean) {
        users = maxOf(0, users + if (on) 1 else -1)
        val sm = ctx.applicationContext.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        if (users == 1 && on) {
            zx = Float.NaN
            sm.getDefaultSensor(Sensor.TYPE_GRAVITY)?.let { sm.registerListener(this, it, SensorManager.SENSOR_DELAY_UI) }
        } else if (users == 0) sm.unregisterListener(this)
    }

    override fun onSensorChanged(e: SensorEvent) {
        val a = -e.values[0] / 9.8f
        val b = e.values[1] / 9.8f
        if (zx.isNaN()) { zx = a; zy = b }
        zx += (a - zx) * 0.012f
        zy += (b - zy) * 0.012f
        x = ((a - zx) * 2.4f).coerceIn(-1f, 1f)
        y = ((b - zy) * 2.4f).coerceIn(-1f, 1f)
        for (l in listeners) l(x, y)
    }

    override fun onAccuracyChanged(s: Sensor?, a: Int) {}
}

/**
 * 会动的画面（换路页用）：和 Flutter、苹果是同一份着色器和参数表，由 tool/scene/ 生成。
 * 自己开一条线程画，手机不支持时 [failed] 会叫一声，外面换成静止的图。
 */
class SceneGL(ctx: Context) : TextureView(ctx), TextureView.SurfaceTextureListener {
    private class Ring(val x: Float, val y: Float, val at: Double, val power: Float)

    var failed: (() -> Unit)? = null
    private val main = Handler(Looper.getMainLooper())
    private val rings = CopyOnWriteArrayList<Ring>()
    @Volatile private var name = ""
    @Volatile private var next = ""
    @Volatile private var wipeAt = -1.0
    @Volatile private var wiped: (() -> Unit)? = null
    @Volatile private var alive = false
    @Volatile private var instant = false
    /** 有字的那几屏：下半边再暗一点，字压在白纸上也看得清 */
    @Volatile var words = false
    private var dusk = 0f
    /** 听雨听久了：屏幕已经暗下来，画慢一点省电 */
    @Volatile var slow = false
    private var thread: Thread? = null
    private val still = Settings.Global.getFloat(ctx.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f ||
        ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getBoolean("flutter.sceneStill", false)

    init {
        surfaceTextureListener = this
        isOpaque = true
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    /** next：静水推开以后露出来的那条路。now = true 时不从黑里淡入 */
    fun show(scene: String, then: String = "", now: Boolean = false) {
        instant = now
        slow = false
        next = then
        name = scene
        wipeAt = -1.0
    }

    fun ripple(x: Float = 0.5f, y: Float = 0.47f, power: Float = 1f) {
        rings.add(0, Ring(x, y, clock(), power))
        while (rings.size > 4) rings.removeAt(rings.size - 1)
    }

    /** 涟漪推开水面，做完在主线程叫 done */
    fun wipe(done: () -> Unit) {
        wiped = done
        wipeAt = clock()
        if (!alive || still) main.postDelayed({ finishWipe() }, if (still) 0 else 1950)
    }

    private fun finishWipe() {
        val f = wiped ?: return
        wiped = null
        f()
    }

    override fun onAttachedToWindow() { super.onAttachedToWindow(); Tilt.use(context, true) }
    override fun onDetachedFromWindow() { Tilt.use(context, false); stop(); super.onDetachedFromWindow() }

    override fun onSurfaceTextureAvailable(s: SurfaceTexture, w: Int, h: Int) {
        alive = true
        thread = Thread({ loop(s) }, "benwo-scene").apply { priority = Thread.NORM_PRIORITY + 1; start() }
    }
    override fun onSurfaceTextureSizeChanged(s: SurfaceTexture, w: Int, h: Int) {}
    override fun onSurfaceTextureDestroyed(s: SurfaceTexture): Boolean { stop(); return true }
    override fun onSurfaceTextureUpdated(s: SurfaceTexture) {}

    private fun stop() {
        alive = false
        thread?.join(600)
        thread = null
    }

    // ======================= 画的线程 =======================

    private var dpy: EGLDisplay? = null
    private var con: EGLContext? = null
    private var sur: EGLSurface? = null

    private fun open(s: SurfaceTexture): Boolean {
        dpy = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        val v = IntArray(2)
        if (!EGL14.eglInitialize(dpy, v, 0, v, 1)) return false
        val cfg = arrayOfNulls<EGLConfig>(1)
        val n = IntArray(1)
        EGL14.eglChooseConfig(dpy, intArrayOf(EGL14.EGL_RENDERABLE_TYPE, 0x40, EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_NONE), 0, cfg, 0, 1, n, 0)
        val c = cfg[0] ?: return false
        con = EGL14.eglCreateContext(dpy, c, EGL14.EGL_NO_CONTEXT, intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE), 0)
        sur = EGL14.eglCreateWindowSurface(dpy, c, s, intArrayOf(EGL14.EGL_NONE), 0)
        return con != null && con != EGL14.EGL_NO_CONTEXT && sur != null && sur != EGL14.EGL_NO_SURFACE && EGL14.eglMakeCurrent(dpy, sur, sur, con)
    }

    private class Prog(val id: Int) { private val at = HashMap<String, Int>(); fun loc(n: String) = at.getOrPut(n) { GLES30.glGetUniformLocation(id, n) } }

    private val progs = HashMap<String, Prog>()
    private val texs = HashMap<String, IntArray>() // 贴图号、宽、高

    private fun prog(fx: String): Prog = progs.getOrPut(fx) {
        fun sh(t: Int, src: String): Int {
            val i = GLES30.glCreateShader(t)
            GLES30.glShaderSource(i, src)
            GLES30.glCompileShader(i)
            val ok = IntArray(1)
            GLES30.glGetShaderiv(i, GLES30.GL_COMPILE_STATUS, ok, 0)
            if (ok[0] == 0) error("着色器 $fx：${GLES30.glGetShaderInfoLog(i)}")
            return i
        }
        val p = GLES30.glCreateProgram()
        GLES30.glAttachShader(p, sh(GLES30.GL_VERTEX_SHADER, "#version 300 es\nvoid main(){vec2 p=vec2(float((gl_VertexID<<1)&2),float(gl_VertexID&2));gl_Position=vec4(p*2.0-1.0,0.0,1.0);}"))
        GLES30.glAttachShader(p, sh(GLES30.GL_FRAGMENT_SHADER, context.assets.open("scene/$fx.frag").use { it.reader().readText() }))
        GLES30.glLinkProgram(p)
        val ok = IntArray(1)
        GLES30.glGetProgramiv(p, GLES30.GL_LINK_STATUS, ok, 0)
        if (ok[0] == 0) error("着色器 $fx 连不上：${GLES30.glGetProgramInfoLog(p)}")
        Prog(p)
    }

    private fun tex(file: String): IntArray = texs.getOrPut(file) {
        val b = bitmap(context, file) ?: error("没有图 $file")
        val id = IntArray(1)
        GLES30.glGenTextures(1, id, 0)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, id[0])
        for (k in intArrayOf(GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_TEXTURE_MAG_FILTER)) GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, k, GLES30.GL_LINEAR)
        for (k in intArrayOf(GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_TEXTURE_WRAP_T)) GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, k, GLES30.GL_CLAMP_TO_EDGE)
        GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, b, 0)
        intArrayOf(id[0], b.width, b.height)
    }

    private fun loop(s: SurfaceTexture) {
        try {
            if (!open(s)) error("没有 OpenGL ES 3")
            var shown = ""
            var born = clock()
            var tx = 0f
            var ty = 0f
            var frames = 0
            while (alive) {
                val t0 = SystemClock.elapsedRealtime()
                val n = name
                val d = SceneTable.all[n]
                if (d == null) { Thread.sleep(16); continue }
                val water = d.fx == "water"
                val two = when { water && next.isNotEmpty() -> SceneTable.all[next]!!.im; d.im2.isEmpty() -> d.im; d.im2.endsWith("_blur") -> "m/" + d.im2; else -> d.im2 }
                val p = prog(d.fx)
                val a = tex(d.im)
                val b = tex(two)
                val m = tex("m/" + d.map)
                // 静水的时候把下一个地方先备好，接上时不卡
                if (water && next.isNotEmpty() && frames == 2) SceneTable.all[next]?.let { x -> prog(x.fx); if (x.im2.endsWith("_blur")) tex("m/" + x.im2); tex("m/" + x.map) }
                if (shown != n) { shown = n; born = if (instant) clock() - 9 else clock() }
                val w = width
                val h = height
                if (w <= 0 || h <= 0) { Thread.sleep(16); continue }
                tx += (Tilt.x - tx) * 0.06f
                ty += (Tilt.y - ty) * 0.06f
                val t = clock()
                var mix = 0f
                if (wipeAt >= 0) {
                    val k = min(1.0, (t - wipeAt) / 1.9)
                    mix = (0.5 - 0.5 * cos(k * PI)).toFloat()
                    if (k >= 1 && wiped != null) main.post { finishWipe() }
                }
                val o = min(1.0, (t - born) / 0.8).toFloat()
                GLES30.glViewport(0, 0, w, h)
                GLES30.glUseProgram(p.id)
                fun f1(k: String, v: Float) = GLES30.glUniform1f(p.loc(k), v)
                fun f2(k: String, x: Float, y: Float) = GLES30.glUniform2f(p.loc(k), x, y)
                fun f4(k: String, i: Int) = GLES30.glUniform4f(p.loc(k), d.v[i], d.v[i + 1], d.v[i + 2], d.v[i + 3])
                f2("uSize", w.toFloat(), h.toFloat())
                f1("uTime", t.toFloat())
                f1("uMix", mix)
                f2("uTilt", tx, ty)
                f2("uFocus", d.v[0], d.v[1])
                f2("uImg", a[1].toFloat(), a[2].toFloat())
                f1("uExpo", 1 - (1 - o) * (1 - o))
                f1("uGlow", 1f)
                dusk += ((if (words && !water) 1f else 0f) - dusk) * 0.08f
                GLES30.glUniform4f(p.loc("uFade"), d.v[2] + (0.46f - d.v[2]) * dusk, d.v[3] + (0.80f - d.v[3]) * dusk, d.v[4], d.v[5])
                GLES30.glUniform3f(p.loc("uInk"), 0.043f, 0.047f, 0.055f)
                f1("uPhase", 0.5f + 0.5f * sin(t * 0.21).toFloat())
                f4("uA", 6)
                f4("uB", 10)
                f4("uC", 14)
                if (water) for (i in 0..3) {
                    val g = rings.getOrNull(i)?.takeIf { t - it.at < 9 }
                    GLES30.glUniform4f(p.loc("uR$i"), g?.x ?: 0f, g?.y ?: 0f, g?.let { (t - it.at).toFloat() } ?: -1f, g?.power ?: 0f)
                } else { f4("uR0", 18); f4("uR1", 22) }
                for ((i, x) in listOf(a, b, m).withIndex()) {
                    GLES30.glActiveTexture(GLES30.GL_TEXTURE0 + i)
                    GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, x[0])
                    GLES30.glUniform1i(p.loc(listOf("tIMG", "tIM2", "tMAP")[i]), i)
                }
                GLES30.glDrawArrays(GLES30.GL_TRIANGLES, 0, 3)
                if (!EGL14.eglSwapBuffers(dpy, sur)) break
                frames++
                // 静水和雨要跟手，别的慢慢动，30 帧就够
                val gap = if (still) 500L else if (slow) 80L else if (water || d.fx == "rain") 0L else 30L
                val left = gap - (SystemClock.elapsedRealtime() - t0)
                if (left > 0) Thread.sleep(left)
            }
        } catch (e: Throwable) {
            android.util.Log.w("benwo", "画面画不出来", e)
            main.post { failed?.invoke(); finishWipe() }
        } finally {
            try {
                EGL14.eglMakeCurrent(dpy, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
                if (sur != null && sur != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(dpy, sur)
                if (con != null && con != EGL14.EGL_NO_CONTEXT) EGL14.eglDestroyContext(dpy, con)
            } catch (_: Throwable) {}
            sur = null
            con = null
            progs.clear()
            texs.clear()
        }
    }

    companion object {
        private val t0 = SystemClock.elapsedRealtimeNanos()
        fun clock() = 9 + (SystemClock.elapsedRealtimeNanos() - t0) / 1e9

        private val cache = object : LruCache<String, Bitmap>(48 * 1024 * 1024) { override fun sizeOf(k: String, v: Bitmap) = v.byteCount }

        /** assets/scene/ 里的图 */
        fun bitmap(ctx: Context, file: String): Bitmap? = cache.get(file) ?: try {
            ctx.assets.open("flutter_assets/assets/scene/$file.webp").use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inScaled = false; inPreferredConfig = Bitmap.Config.ARGB_8888 }) }?.also { cache.put(file, it) }
        } catch (_: Exception) { null }

        /** 换路页关了，把图还给系统 */
        fun forget() = cache.evictAll()
    }
}
