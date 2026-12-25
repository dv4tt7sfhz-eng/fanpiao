package com.benwo.benwo

import kotlin.math.exp
import kotlin.math.min
import kotlin.math.sqrt

/**
 * 一镜到底：换路页镜头怎么走。这里只算数，不碰界面和显卡，电脑上能直接测。
 * 着色器在 assets/trip/（tool/trip/ 生成），图在 Flutter 的 assets/trip/。
 */
object Trip {
    /** 有哪几段镜头（从哪_到哪）。反过来走就是倒着放 */
    val SHOTS = listOf("now_tired", "now_bored", "now_avoid", "bored_avoid")

    const val LAMP = 2.8    // 开头：光球从湖上飞进小屋的窗
    const val INHALE = 0.35 // 开头里前面这一截是吸气，光球胀大；后面呼气，它飞走
    const val RIDE = 4.4    // 从小屋走到这条路
    const val EARLY = 0.4   // 快到的时候下一屏先出来
    const val CHANGE = 2.7  // 改了一条路
    const val PAPER = 2.3   // 推到纸上
    const val BACK = 2.0    // 从纸上退回来
    const val DIP = 0.7     // 两个地方之间没有镜头：暗下去再亮起来
    const val READ_P = 0.47
    const val WRITE_P = 0.53

    fun smooth(x: Double): Double { val t = x.coerceIn(0.0, 1.0); return t * t * (3 - 2 * t) }

    /** 走了 t 秒，镜头在哪 */
    fun rideP(from: Double, to: Double, t: Double, sec: Double) = from + (to - from) * smooth(t / sec)

    /** 走近、退回：慢慢靠过去 */
    fun ease(close: Double, target: Double, dt: Double): Double {
        val c = close + (target - close) * (1 - exp(-dt * 1.9))
        return if (kotlin.math.abs(target - c) < 5e-4) target else c
    }

    /** 呼吸一共 breath 毫秒：最后 3 秒那一口开始走；光球还没进屋就等它进屋 */
    fun rideStart(breath: Long) = maxOf(0L, breath - 3000L)
    /** 下一屏什么时候出来 */
    fun nextAt(breath: Long) = maxOf(rideStart(breath), (LAMP * 1000).toLong()) + ((RIDE - EARLY) * 1000).toLong()

    class Move(val shot: String?, val back: Boolean)
    /** 两个地方之间用哪一段：正着放、倒着放，没有就 shot = null（暗下去换） */
    fun between(from: String, to: String): Move = when {
        "${from}_$to" in SHOTS -> Move("${from}_$to", false)
        "${to}_$from" in SHOTS -> Move("${to}_$from", true)
        else -> Move(null, false)
    }

    /** 「现在」按钟点换：清晨、白天、傍晚、晚上（和 trip.dart 一样） */
    fun sky(hour: Double) = if (hour < 5.6 || hour >= 19.4) "now" else if (hour < 8) "now_dawn" else if (hour < 17) "now_day" else "now_dusk"

    fun wide(w: Int, h: Int) = w > h * 1.1
    fun file(place: String, sky: String, wide: Boolean) = (if (place == "now") sky else place) + if (wide) "_w" else ""
    fun shader(name: String, wide: Boolean) = (if ('_' in name) "trip_" else "place_") + name + if (wide) "_w" else ""

    /** 开头那段盖在「现在」上面，用这三张湖：近的、远的、宽的 */
    val LAKE = listOf("lamp/near", "lamp/far", "lamp/wide")
    fun lamp(wide: Boolean) = "lamp_in" + if (wide) "_w" else ""

    /** 这个地方（或这段镜头）要哪些图，按着色器里 IMGA、AUXA、IMGB、AUXB、CLOUD 的顺序 */
    fun images(name: String, sky: String, wide: Boolean): List<String> =
        name.split('_').flatMap { val f = file(it, sky, wide); listOf(f, "${f}_aux") } + if (name == "now_bored") listOf("cloud") else emptyList()

    /** 画多大：先不超过 160 万像素；slow 是嫌慢以后又缩了多少。最小到全分辨率的 0.4 */
    fun scale(w: Int, h: Int, slow: Double): Double {
        val cap = min(1.0, sqrt(1_600_000.0 / (w.toDouble() * h)))
        return maxOf(min(cap, 0.4), cap * slow)
    }

    /** 已经画到最小（k），一帧还要 60 毫秒以上：带不动 */
    fun weak(ms: Double, k: Double) = ms > 60 && k <= 0.4 + 1e-9

    /** 停着的位置：name 是地方（"bored"），或者镜头（"bored_avoid"）加走到哪 p */
    data class Spot(val name: String, val p: Double = 0.0) { val onShot get() = '_' in name }

    /** 正要走的一段。shot = null 是暗下去换地方 */
    class Leg(val shot: String?, val from: Double, val to: Double, val end: Spot, val sec: Double) {
        var t = 0.0
        /** 图和着色器齐了才开始走 */
        var going = false
        val p get() = rideP(from, to, t, sec)
    }

    class View(val name: String, val p: Double, val light: Double)

    fun plan(pos: Spot, goal: Spot, sec: Double): Leg {
        if (pos.onShot) {
            if (goal.name == pos.name) return Leg(pos.name, pos.p, goal.p, goal, sec)
            val (a, b) = pos.name.split('_')
            val toA = goal.name == a || (goal.name != b && pos.p < 0.5)
            return Leg(pos.name, pos.p, if (toA) 0.0 else 1.0, Spot(if (toA) a else b), sec)
        }
        if (goal.onShot) {
            val (a, b) = goal.name.split('_')
            return when (pos.name) {
                a -> Leg(goal.name, 0.0, goal.p, goal, sec)
                b -> Leg(goal.name, 1.0, goal.p, goal, sec)
                else -> plan(pos, Spot(a), sec)
            }
        }
        val m = between(pos.name, goal.name)
        return if (m.shot == null) Leg(null, 0.0, 1.0, goal, DIP) else Leg(m.shot, if (m.back) 1.0 else 0.0, if (m.back) 0.0 else 1.0, goal, sec)
    }

    /** 镜头。界面说去哪（[go]），画的线程一帧帧走（[step]）；两边都要先拿锁 */
    class Cam(start: String, lamp: Boolean = false) {
        /** 开头走了多少：0 光球在湖上，1 已经在窗里（没有开头也是 1） */
        var intro = if (lamp) 0.0 else 1.0
            private set
        var pos = Spot(start)
            private set
        var goal = pos
            private set
        var leg: Leg? = null
            private set
        var close = 0.0
            private set
        var closeTo = 0.0
        /** 这一段是照着哪个目的地排的 */
        private var planned = pos
        private var sec = CHANGE
        private var early = 0.0
        private var done: (() -> Unit)? = null

        fun go(to: Spot, sec: Double, early: Double = 0.0, done: (() -> Unit)? = null) {
            if (to == goal && done == null) return
            goal = to
            this.sec = sec
            this.early = early
            this.done = done
        }

        val moving get() = intro > 0 && intro < 1 || leg?.going == true || (leg == null && !pos.onShot && close != closeTo)

        /** 走 dt 秒。still：不动画，直接到。返回到了要叫的那一下 */
        fun step(dt: Double, still: Boolean, here: Boolean = true, ready: (Leg) -> Boolean): (() -> Unit)? {
            // 小屋备好了光球才动身；卡一下也不跳过去
            if (intro < 1) {
                if (still) intro = 1.0 else if (here) intro = (intro + min(dt, 0.05) / LAMP).coerceAtMost(1.0)
                if (intro < 1) return null
            }
            // 还没出发又改了主意：重新排
            if (leg?.going == false && planned != goal) leg = null
            if (leg == null && pos != goal) { leg = plan(pos, goal, sec); planned = goal }
            val l = leg
            if (l != null) {
                if (!l.going) { if (!ready(l)) return null; l.going = true } else l.t += dt
                if (still) l.t = l.sec
                if (l.t >= l.sec) { pos = l.end; leg = null }
            } else if (!pos.onShot) {
                // 在镜头上时不走近：着色器看不出来，到了会跳一下
                close = if (still) closeTo else ease(close, closeTo, dt)
            }
            val now = leg
            val there = if (now == null) pos == goal else now.going && now.end == goal && now.t >= now.sec - early
            if (!there) return null
            return done.also { done = null }
        }

        /** 这一帧画什么 */
        fun view(): View {
            val l = leg
            if (l == null || !l.going) return View(pos.name, pos.p, 1.0)
            if (l.shot != null) return View(l.shot, l.p, 1.0)
            val half = l.sec / 2
            return if (l.t < half) View(pos.name, pos.p, 1 - l.t / half) else View(l.end.name, l.end.p, ((l.t - half) / half).coerceAtMost(1.0))
        }
    }
}
