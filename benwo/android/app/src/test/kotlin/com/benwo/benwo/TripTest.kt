package com.benwo.benwo

import com.benwo.benwo.Trip.Spot
import org.junit.Assert.*
import org.junit.Test
import java.io.File

/** 一镜到底：镜头什么时候走到哪、两个地方之间用哪一段、要用的着色器和图在不在 */
class TripTest {
    private fun run(cam: Trip.Cam, sec: Double, still: Boolean = false, ready: Boolean = true, at: (Double) -> Unit = {}) {
        var t = 0.0
        while (t < sec - 1e-9) {
            cam.step(0.01, still) { ready }?.invoke()
            t += 0.01
            at(t)
        }
    }

    @Test
    fun timingAndEasing() {
        assertEquals(0.0, Trip.smooth(-1.0), 0.0)
        assertEquals(0.5, Trip.smooth(0.5), 1e-9)
        assertEquals(0.15625, Trip.smooth(0.25), 1e-9)
        assertEquals(1.0, Trip.smooth(2.0), 0.0)
        assertEquals(0.5, Trip.rideP(0.0, 1.0, 2.7, 5.4), 1e-9)
        assertEquals("倒着走", 1 - 0.15625, Trip.rideP(1.0, 0.0, 1.35, 5.4), 1e-9)
        // 一口（3 秒）：光球进了屋（2.8 秒）就走；两口（6 秒）：第二口才走。提前 0.4 秒出下一屏
        assertEquals(0L, Trip.rideStart(3000))
        assertEquals(3000L, Trip.rideStart(6000))
        assertEquals(6800L, Trip.nextAt(3000))
        assertEquals(7000L, Trip.nextAt(6000))
        assertEquals(1 - Math.exp(-1.9), Trip.ease(0.0, 1.0, 1.0), 1e-9)
        assertEquals(1.0, Trip.ease(0.9999, 1.0, 0.016), 0.0)
    }

    @Test
    fun whichShotBetweenTwoPlaces() {
        fun m(a: String, b: String) = Trip.between(a, b).let { it.shot to it.back }
        for (r in Roads.ALL) assertEquals("now_$r" to false, m("now", r))
        assertEquals("bored_avoid" to false, m("bored", "avoid"))
        assertEquals("bored_avoid" to true, m("avoid", "bored"))
        assertEquals("累和无聊之间没有镜头：暗下去换", null to false, m("tired", "bored"))
        assertEquals(null to false, m("avoid", "tired"))
    }

    @Test
    fun rideArrivesAndCallsEarly() {
        val cam = Trip.Cam("now")
        var at = -1.0
        var t = 0.0
        var p = 0.0
        cam.go(Spot("bored"), Trip.RIDE, Trip.EARLY) { at = t }
        run(cam, Trip.RIDE / 2) { t = it }
        assertEquals("now_bored", cam.view().name)
        assertEquals(0.5, cam.view().p, 0.01)
        var last = 0.0
        while (t < 6.0) {
            t += 0.01
            cam.step(0.01, false) { true }?.invoke()
            val v = cam.view()
            if (v.name == "now_bored") { p = v.p; assertTrue(p >= last); last = p }
        }
        assertEquals(Trip.RIDE - Trip.EARLY, at, 0.05)
        assertEquals(Spot("bored"), cam.pos)
        assertEquals("bored", cam.view().name)
    }

    @Test
    fun lampFliesInFirst() {
        val cam = Trip.Cam("now", lamp = true)
        cam.go(Spot("tired"), Trip.RIDE)
        // 小屋还没备好：光球停在湖上等
        repeat(100) { cam.step(0.02, false, here = false) { true } }
        assertEquals(0.0, cam.intro, 0.0)
        assertFalse(cam.moving)
        // 备好了：先飞进屋，镜头不抢着走
        repeat(100) { cam.step(0.02, false) { true } }
        assertEquals(2.0 / Trip.LAMP, cam.intro, 0.01)
        assertTrue(cam.moving)
        assertEquals("now", cam.view().name)
        repeat(60) { cam.step(0.02, false) { true } }
        assertEquals(1.0, cam.intro, 0.0)
        assertEquals("now_tired", cam.view().name)
        // 画面不动的手机：直接在屋里
        val calm = Trip.Cam("now", lamp = true)
        calm.step(0.02, true) { true }
        assertEquals(1.0, calm.intro, 0.0)
        // 卡了一下不会跳过去
        val slow = Trip.Cam("now", lamp = true)
        slow.step(2.0, false) { true }
        assertTrue(slow.intro < 0.05)
    }

    @Test
    fun rideWaitsUntilReady() {
        val cam = Trip.Cam("now")
        var there = false
        cam.go(Spot("tired"), Trip.RIDE) { there = true }
        run(cam, 8.0, ready = false)
        assertEquals("图没齐不出发", "now", cam.view().name)
        assertFalse(there || cam.moving)
        run(cam, 5.5)
        assertTrue(there)
    }

    @Test
    fun correctionDipsOrPlaysBackwards() {
        val cam = Trip.Cam("avoid")
        cam.go(Spot("bored"), Trip.CHANGE)
        run(cam, 0.05)
        assertEquals("bored_avoid", cam.view().name)
        assertTrue("倒着放，p 从 1 开始", cam.view().p > 0.99)
        run(cam, 3.0)
        cam.go(Spot("tired"), Trip.CHANGE)
        run(cam, 0.1)
        assertEquals("bored", cam.view().name)
        assertTrue(cam.view().light < 1)
        run(cam, 0.35)
        assertEquals("tired", cam.view().name)
        run(cam, 0.4)
        assertEquals(Spot("tired"), cam.pos)
        assertEquals(1.0, cam.view().light, 0.0)
    }

    @Test
    fun paperAndBack() {
        for ((road, p) in listOf(Roads.BORED to Trip.READ_P, Roads.AVOID to Trip.WRITE_P)) {
            val cam = Trip.Cam(road)
            var there = false
            cam.go(Spot("bored_avoid", p), Trip.PAPER) { there = true }
            run(cam, 2.4)
            assertTrue(there)
            assertEquals("bored_avoid", cam.view().name)
            assertEquals(p, cam.view().p, 1e-9)
            cam.closeTo = 1.0
            cam.go(Spot(road), Trip.BACK)
            run(cam, 1.0)
            assertEquals("在纸上、路上不走近", 0.0, cam.close, 0.0)
            run(cam, 1.1)
            assertEquals(Spot(road), cam.pos)
            run(cam, 4.0)
            assertEquals(1.0, cam.close, 0.01)
        }
    }

    /** 还在路上就点了「开始」或者改了路：这一段走完接着走 */
    @Test
    fun newGoalMidRideContinuesAfterArrival() {
        val cam = Trip.Cam("now")
        cam.go(Spot("bored"), Trip.RIDE)
        run(cam, Trip.RIDE - 0.4)
        var there = false
        cam.go(Spot("bored_avoid", Trip.READ_P), Trip.PAPER) { there = true }
        run(cam, 0.3)
        assertEquals("now_bored", cam.view().name)
        run(cam, 2.6)
        assertTrue(there)
        // 从别的地方去纸上：先走到镜头的一头
        val far = Trip.Cam("tired")
        far.go(Spot("bored_avoid", Trip.READ_P), Trip.PAPER)
        run(far, 4.0)
        assertEquals(Spot("bored_avoid", Trip.READ_P), far.pos)
    }

    @Test
    fun reducedMotionJumps() {
        val cam = Trip.Cam("now")
        var there = false
        cam.closeTo = 1.0
        cam.go(Spot("avoid"), Trip.RIDE) { there = true }
        cam.step(0.0, true) { true }?.invoke()
        assertTrue(there)
        assertEquals("avoid", cam.view().name)
        cam.step(0.0, true) { true }
        assertEquals(1.0, cam.close, 0.0)
    }

    @Test
    fun weakPhonesAreSpottedOnlyAtTheSmallestSize() {
        assertFalse("还能再缩小：先缩小", Trip.weak(80.0, 0.625))
        assertTrue(Trip.weak(80.0, Trip.scale(2560, 1600, 0.1)))
        assertFalse(Trip.weak(33.0, 0.4))
    }

    @Test
    fun skyAndScale() {
        assertEquals(listOf("now", "now_dawn", "now_day", "now_dusk", "now"), listOf(5.0, 7.0, 12.0, 18.0, 20.0).map { Trip.sky(it) })
        val s = Trip.scale(2560, 1600, 1.0)
        assertTrue(2560 * s * 1600 * s <= 1_600_001)
        assertEquals(1.0, Trip.scale(800, 1280, 1.0), 0.0)
        assertEquals(0.4, Trip.scale(2560, 1600, 0.1), 1e-9)
    }

    @Test
    fun everyShaderAndPictureExists() {
        val places = listOf("now") + Roads.ALL
        val skies = listOf("now", "now_dawn", "now_day", "now_dusk")
        for (wide in listOf(false, true)) for (name in places + Trip.SHOTS) {
            val fx = File("src/main/assets/trip/${Trip.shader(name, wide)}.frag")
            assertTrue("$fx", fx.isFile)
            val src = fx.readText()
            for (sky in skies) {
                val im = Trip.images(name, sky, wide)
                for (n in im) assertTrue(n, File("../../assets/trip/$n.webp").isFile)
                // 着色器里用到几张图，就要给几张
                assertEquals(fx.name, im.size, Regex("uniform sampler2D ([A-Z,]+);").find(src)!!.groupValues[1].split(',').size)
            }
        }
    }
}
