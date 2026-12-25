package com.benwo.benwo

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.SurfaceTexture
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLSurface
import android.opengl.GLES30
import android.opengl.GLUtils
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.TextureView
import android.view.View
import java.io.File
import java.nio.ByteBuffer
import java.util.Calendar
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.locks.LockSupport

/**
 * 一镜到底的画面（换路页用）。自己开一条线程画，图在另外两条线程上解开；
 * 手机画不了时 [failed] 会叫一声，外面换成静止的图。镜头怎么走见 [Trip]。
 */
class TripGL(ctx: Context, start: String, lamp: Boolean = false) : TextureView(ctx), TextureView.SurfaceTextureListener {
    var failed: (() -> Unit)? = null
    private val main = Handler(Looper.getMainLooper())
    private val cam = Trip.Cam(start, lamp)
    /** 眼下不画、但马上要用的：先备好 */
    @Volatile private var soon = emptyList<Trip.Spot>()
    @Volatile private var alive = false
    @Volatile private var visible = true
    @Volatile private var resized = false
    /** 听雨听久了：屏幕已经暗下来，画慢一点省电 */
    @Volatile var slow = false
    private var thread: Thread? = null
    /** 画面已经拆了，画的线程收尾时要放掉它 */
    @Volatile private var release = false
    private val born = SystemClock.uptimeMillis()
    private val sky = Calendar.getInstance().let { Trip.sky(it.get(Calendar.HOUR_OF_DAY) + it.get(Calendar.MINUTE) / 60.0) }
    /** 不走镜头，直接到。关了动画、自己关了「画面会动」、或者这台手机带不动 */
    @Volatile var still = weak || Settings.Global.getFloat(ctx.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f ||
        ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getBoolean("flutter.sceneStill", false)

    init {
        surfaceTextureListener = this
        isOpaque = false
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    /** 镜头去哪；到了（或者提前 early 秒）在主线程叫 done */
    fun go(to: Trip.Spot, sec: Double, early: Double = 0.0, done: (() -> Unit)? = null) = synchronized(cam) { cam.go(to, sec, early, done) }
    /** 走近（开始做事）/ 退回 */
    fun close(on: Boolean) = synchronized(cam) { cam.closeTo = if (on) 1.0 else 0.0 }
    fun want(vararg spots: Trip.Spot) { soon = spots.toList() }

    /** 重力感应只在看得见的时候开着：听雨时屏幕一关能听一个小时 */
    private var tilting = false
    private fun tilt(on: Boolean) { if (on != tilting) { tilting = on; Tilt.use(context, on) } }

    override fun onDetachedFromWindow() { tilt(false); quit(); super.onDetachedFromWindow() }
    override fun onWindowVisibilityChanged(v: Int) {
        super.onWindowVisibilityChanged(v)
        visible = v == View.VISIBLE
        tilt(visible && !still)
        LockSupport.unpark(thread)
    }

    override fun onSurfaceTextureAvailable(s: SurfaceTexture, w: Int, h: Int) {
        // 上一条画的线程还没收完（两条一起画会乱），或者这里已经画完过一轮：换成不动的图
        if (thread != null) { main.post { failed?.invoke() }; return }
        alive = true
        resized = true
        release = false
        thread = Thread({ loop(s) }, "benwo-trip").apply { priority = Thread.NORM_PRIORITY + 1; start() }
    }
    override fun onSurfaceTextureSizeChanged(s: SurfaceTexture, w: Int, h: Int) { resized = true }
    // 画的线程可能正画到一半：由它自己收尾时放掉
    override fun onSurfaceTextureDestroyed(s: SurfaceTexture): Boolean {
        release = true
        quit()
        val t = thread ?: return true
        t.join(150)
        if (!t.isAlive) return true
        // 还没停：在编着色器，或者没人来取画面、卡在换帧里。过两秒替它放掉，卡着的那条会醒过来收尾，不会一直占着显存
        main.postDelayed({ if (t.isAlive) try { s.release() } catch (_: Throwable) {} }, 2000)
        return false
    }
    override fun onSurfaceTextureUpdated(s: SurfaceTexture) {}

    private fun quit() { alive = false; LockSupport.unpark(thread) }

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
    private val texs = HashMap<String, Int>()
    /** 解开了、还没传给显卡的图（读不出来的放错误） */
    private val bitmaps = ConcurrentHashMap<String, Any>()
    private val asked = HashSet<String>()
    private val pool = Executors.newFixedThreadPool(2)

    private fun decode(n: String) {
        if (n in texs || !asked.add(n)) return
        pool.execute {
            if (!alive) return@execute
            bitmaps[n] = try {
                val o = BitmapFactory.Options().apply { inScaled = false; inPreferredConfig = Bitmap.Config.ARGB_8888 }
                context.assets.open("flutter_assets/assets/${if ('/' in n) n else "trip/$n"}.webp").use { BitmapFactory.decodeStream(it, null, o) } ?: IllegalStateException("没有图 $n")
            } catch (e: Throwable) { e }
        }
    }

    private fun upload() {
        for (n in bitmaps.keys.toList()) {
            val b = bitmaps.remove(n) ?: continue
            if (b !is Bitmap) throw b as Throwable
            val id = IntArray(1)
            GLES30.glGenTextures(1, id, 0)
            GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, id[0])
            for (k in intArrayOf(GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_TEXTURE_MAG_FILTER)) GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, k, GLES30.GL_LINEAR)
            for (k in intArrayOf(GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_TEXTURE_WRAP_T)) GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, k, GLES30.GL_CLAMP_TO_EDGE)
            GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, b, 0)
            b.recycle()
            texs[n] = id[0]
        }
    }

    /** 不用了的地方，把图还给系统 */
    private fun trim(keep: Set<String>) {
        for (n in texs.keys.toList()) if (n !in keep) {
            GLES30.glDeleteTextures(1, intArrayOf(texs.remove(n)!!), 0)
            asked.remove(n)
        }
    }

    /** 编好的存一份：换路页一天要开很多次，第二次起不用再编 */
    private val store by lazy {
        val v = try { context.packageManager.getPackageInfo(context.packageName, 0).lastUpdateTime } catch (_: Exception) { 0L }
        val id = Integer.toHexString("$v ${GLES30.glGetString(GLES30.GL_RENDERER)} ${GLES30.glGetString(GLES30.GL_VERSION)}".hashCode())
        File(context.cacheDir, "trip").apply { mkdirs(); listFiles()?.forEach { if (!it.name.startsWith(id)) it.delete() } } to id
    }

    private fun load(fx: String): Prog? {
        val f = File(store.first, "${store.second}_$fx")
        if (!f.exists()) return null
        try {
            val b = f.readBytes()
            val p = GLES30.glCreateProgram()
            val body = ByteBuffer.allocateDirect(b.size - 4).put(b, 4, b.size - 4).apply { position(0) }
            GLES30.glProgramBinary(p, ByteBuffer.wrap(b).int, body, b.size - 4)
            val ok = IntArray(1)
            GLES30.glGetProgramiv(p, GLES30.GL_LINK_STATUS, ok, 0)
            while (GLES30.glGetError() != GLES30.GL_NO_ERROR) {}
            if (ok[0] != 0) return Prog(p)
            GLES30.glDeleteProgram(p)
        } catch (_: Exception) {}
        f.delete()
        return null
    }

    private fun save(fx: String, p: Prog) {
        try {
            val n = IntArray(1)
            GLES30.glGetProgramiv(p.id, GLES30.GL_PROGRAM_BINARY_LENGTH, n, 0)
            if (n[0] <= 0) return
            val body = ByteBuffer.allocateDirect(n[0])
            val len = IntArray(1)
            val kind = IntArray(1)
            GLES30.glGetProgramBinary(p.id, n[0], len, 0, kind, 0, body)
            if (GLES30.glGetError() != GLES30.GL_NO_ERROR || len[0] <= 0) return
            val b = ByteArray(len[0] + 4)
            ByteBuffer.wrap(b).putInt(kind[0])
            body.position(0)
            body.get(b, 4, len[0])
            // 先写到旁边再改名：写到一半被关掉也不会留下坏的
            val t = File(store.first, "${store.second}_$fx.new")
            t.writeBytes(b)
            t.renameTo(File(store.first, "${store.second}_$fx"))
        } catch (_: Exception) {}
    }

    private fun compile(fx: String): Prog {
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
        GLES30.glAttachShader(p, sh(GLES30.GL_FRAGMENT_SHADER, context.assets.open("trip/$fx.frag").use { it.reader().readText() }))
        GLES30.glProgramParameteri(p, GLES30.GL_PROGRAM_BINARY_RETRIEVABLE_HINT, GLES30.GL_TRUE)
        GLES30.glLinkProgram(p)
        val ok = IntArray(1)
        GLES30.glGetProgramiv(p, GLES30.GL_LINK_STATUS, ok, 0)
        if (ok[0] == 0) error("着色器 $fx 连不上：${GLES30.glGetProgramInfoLog(p)}")
        return Prog(p)
    }

    private fun draw(p: Prog, images: List<String>, w: Int, h: Int, t: Float, at: Float, close: Float, expo: Float, tx: Float, ty: Float) {
        GLES30.glViewport(0, 0, w, h)
        GLES30.glUseProgram(p.id)
        fun f1(k: String, v: Float) = GLES30.glUniform1f(p.loc(k), v)
        GLES30.glUniform2f(p.loc("uSize"), w.toFloat(), h.toFloat())
        GLES30.glUniform2f(p.loc("uTilt"), tx, ty)
        f1("uH", h.toFloat())
        f1("uTime", t)
        f1("uP", at)
        f1("uClose", close)
        f1("uGlow", 1f)
        f1("uExpo", expo)
        for ((i, k) in SAMPLERS.take(images.size).withIndex()) {
            GLES30.glActiveTexture(GLES30.GL_TEXTURE0 + i)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, texs.getValue(images[i]))
            GLES30.glUniform1i(p.loc(k), i)
        }
        GLES30.glDrawArrays(GLES30.GL_TRIANGLES, 0, 3)
    }

    private fun lampReady(wide: Boolean) = Trip.lamp(wide) in progs && Trip.LAKE.all { it in texs }
    private fun ready(name: String, wide: Boolean) = Trip.shader(name, wide) in progs && Trip.images(name, sky, wide).all { it in texs }
    private fun ready(l: Trip.Leg, wide: Boolean) = (l.shot == null || ready(l.shot, wide)) && ready(l.end.name, wide)

    private fun loop(s: SurfaceTexture) {
        try {
            if (!open(s)) error("没有 OpenGL ES 3")
            var wide: Boolean? = null
            var last = clock()
            var shown = -1.0
            var tx = 0f
            var ty = 0f
            var slower = 1.0
            var spent = 0.0
            var counted = 0
            var hard = 0
            var prev = 0L
            var bw = 0
            var bh = 0
            while (alive) {
                val t0 = SystemClock.elapsedRealtime()
                val w = width
                val h = height
                // 看不见：睡着等，看得见了会被叫醒
                if (!visible) { prev = 0L; LockSupport.parkNanos(2_000_000_000L); continue }
                if (w <= 0 || h <= 0) { prev = 0L; Thread.sleep(16); continue }
                val want = Trip.wide(w, h)
                val now = wide ?: want
                wide = now

                // 一、备图。顺序：眼前的、要走的那段、走到的地方、待会儿要用的
                val spots = synchronized(cam) {
                    val v = cam.view()
                    val l = cam.leg
                    listOfNotNull(v.name, cam.pos.name, l?.shot, l?.end?.name, cam.goal.name)
                } + soon.map { it.name }
                val art = spots.distinct().flatMap { n -> listOf(n to now, n to want) }.distinct()
                val lake = synchronized(cam) { cam.intro < 1 } && !still
                val keep = LinkedHashSet<String>()
                if (lake) keep += Trip.LAKE
                art.flatMapTo(keep) { (n, wd) -> Trip.images(n, sky, wd) }
                trim(keep)
                keep.forEach { decode(it) }
                upload()
                // 二、编着色器：一圈最多一个，镜头在动时先等等。顺手在一小块上画一次，第一次画会卡
                var worked = false
                // 开头的光球最先：它简单，编得快，人先看到它
                if (lake) for (wd in setOf(now, want)) if (Trip.lamp(wd) !in progs && Trip.LAKE.all { it in texs }) {
                    val fx = Trip.lamp(wd)
                    val old = load(fx)
                    progs[fx] = old ?: compile(fx).also { save(fx, it) }
                }
                // 眼前的还没画出来：先只管它
                val eye = synchronized(cam) { cam.view().name }
                val todo = if (lake && !lampReady(now)) emptyList() else if (ready(eye, now)) art else listOf(eye to now)
                if (synchronized(cam) { !cam.moving }) todo.firstOrNull { (n, wd) -> Trip.shader(n, wd) !in progs && Trip.images(n, sky, wd).all { it in texs } }?.let { (n, wd) ->
                    val fx = Trip.shader(n, wd)
                    val a = SystemClock.elapsedRealtime()
                    val old = load(fx)
                    val p = old ?: compile(fx)
                    draw(p, Trip.images(n, sky, wd), 16, 16, 9f, 0.5f, 0f, 1f, 0f, 0f)
                    GLES30.glFinish()
                    progs[fx] = p
                    Log.i("benwo", "第一次画 $fx：${SystemClock.elapsedRealtime() - a} 毫秒${if (old != null) "（存过的）" else ""}")
                    if (old == null) save(fx, p)
                    worked = true
                }

                // 三、走镜头
                val t = clock()
                val dt = (t - last).coerceIn(0.0, 0.25)
                last = t
                var wd = now
                var intro = 1.0
                val (v, close, moving) = synchronized(cam) {
                    // 转了屏：新的那套图齐了再换
                    if (want != wd && ready(cam.view().name, want) && (!lake || lampReady(want)) && (cam.leg?.let { ready(it, want) } != false)) wd = want
                    // 要先看清光球：亮起来以后再动身
                    cam.step(dt, still, ready(cam.view().name, wd) && (!lake || shown > 0 && t - shown > 0.35)) { ready(it, wd) }?.let { f -> main.post { if (alive) f() } }
                    intro = cam.intro
                    Triple(cam.view(), cam.close, cam.moving)
                }
                wide = wd
                val here = ready(v.name, wd)
                if (if (intro < 1) !lampReady(wd) else !here) { prev = 0L; Thread.sleep(10); continue }

                // 四、画
                val k = Trip.scale(w, h, slower)
                val rw = maxOf(1, (w * k).toInt())
                val rh = maxOf(1, (h * k).toInt())
                if (resized || rw != bw || rh != bh) { resized = false; bw = rw; bh = rh; s.setDefaultBufferSize(rw, rh) }
                val q = IntArray(2)
                EGL14.eglQuerySurface(dpy, sur, EGL14.EGL_WIDTH, q, 0)
                EGL14.eglQuerySurface(dpy, sur, EGL14.EGL_HEIGHT, q, 1)
                if (!still) {
                    tx += (Tilt.x * 0.8f - tx) * 0.06f
                    ty += (Tilt.y * 0.8f - ty) * 0.06f
                }
                val first = shown < 0
                if (first) shown = t
                // 从黑里亮起来 0.8 秒
                val o = if (still) 1.0 else ((t - shown) / 0.8).coerceAtMost(1.0)
                val pw = if (q[0] > 0) q[0] else rw
                val ph = if (q[1] > 0) q[1] else rh
                val time = if (still) 9f else t.toFloat()
                val lit = (1 - (1 - o) * (1 - o)).toFloat()
                // 光球还在湖上、把小屋全盖住的时候，小屋不用画
                if (here && (intro >= 1 || intro > 0.44)) {
                    draw(progs.getValue(Trip.shader(v.name, wd)), Trip.images(v.name, sky, wd), pw, ph, time, v.p.toFloat(), close.toFloat(), lit * v.light.toFloat(), tx, ty)
                } else {
                    GLES30.glClearColor(0f, 0f, 0f, 1f)
                    GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
                }
                if (intro < 1) {
                    GLES30.glEnable(GLES30.GL_BLEND)
                    GLES30.glBlendFunc(GLES30.GL_ONE, GLES30.GL_ONE_MINUS_SRC_ALPHA)
                    draw(progs.getValue(Trip.lamp(wd)), Trip.LAKE, pw, ph, time, intro.toFloat(), 0f, lit, tx, ty)
                    GLES30.glDisable(GLES30.GL_BLEND)
                }
                if (!EGL14.eglSwapBuffers(dpy, sur)) error("换不了帧 ${EGL14.eglGetError()}")
                if (first) Log.i("benwo", "换路页第一帧：${SystemClock.uptimeMillis() - born} 毫秒")

                // 镜头在动时一帧超过 18 毫秒：画小一点
                val end = SystemClock.elapsedRealtime()
                if (moving && !worked && prev > 0) {
                    spent += end - prev
                    if (++counted >= 10) {
                        if (Trip.weak(spent / counted, k)) hard++ else hard = 0
                        if (spent / counted > 18 && k > 0.4) slower *= 0.8
                        // 画到最小还是一卡一卡的：这台手机带不动，不走镜头了，直接到（模拟器没有显卡，不算）
                        if (hard >= 2 && Build.HARDWARE != "ranchu") { still = true; weak = true; main.post { tilt(false) }; Log.i("benwo", "这台手机带不动会动的画面") }
                        spent = 0.0
                        counted = 0
                    }
                }
                prev = if (moving) end else 0L
                // 走的时候跟着屏幕刷新；停着 30 帧就够
                val loading = progs.isEmpty() || synchronized(cam) { cam.leg != null && !cam.moving }
                val gap = if (moving) 8L else if (loading || o < 1) 16L else if (still) 500L else if (slow) 80L else 33L
                val left = gap - (SystemClock.elapsedRealtime() - t0)
                if (left > 0) LockSupport.parkNanos(left * 1_000_000)
            }
        } catch (e: Throwable) {
            // 页面已经在关了，出错不算
            if (alive) {
                Log.w("benwo", "画面画不出来", e)
                main.post { failed?.invoke() }
            }
        } finally {
            alive = false
            pool.shutdownNow()
            try {
                if (con != null && con != EGL14.EGL_NO_CONTEXT) trim(emptySet())
                EGL14.eglMakeCurrent(dpy, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
                if (sur != null && sur != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(dpy, sur)
                if (con != null && con != EGL14.EGL_NO_CONTEXT) EGL14.eglDestroyContext(dpy, con)
            } catch (_: Throwable) {}
            sur = null
            con = null
            progs.clear()
            texs.clear()
            bitmaps.clear()
            if (release) s.release()
        }
    }

    companion object {
        /** 带不动会动的画面。记到 App 关掉为止 */
        @Volatile private var weak = false
        private val SAMPLERS = listOf("IMGA", "AUXA", "IMGB", "AUXB", "CLOUD")
        private val t0 = SystemClock.elapsedRealtimeNanos()
        fun clock() = 9 + (SystemClock.elapsedRealtimeNanos() - t0) / 1e9
    }
}
