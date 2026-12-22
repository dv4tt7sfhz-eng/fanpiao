package com.benwo.benwo

import com.benwo.benwo.Roads.AVOID
import com.benwo.benwo.Roads.BORED
import com.benwo.benwo.Roads.BUILD
import com.benwo.benwo.Roads.DAY
import com.benwo.benwo.Roads.FIRM
import com.benwo.benwo.Roads.HOLD
import com.benwo.benwo.Roads.HOUR
import com.benwo.benwo.Roads.LEFT
import com.benwo.benwo.Roads.MIN
import com.benwo.benwo.Roads.NEW
import com.benwo.benwo.Roads.OBSERVE
import com.benwo.benwo.Roads.OLD
import com.benwo.benwo.Roads.SEEN
import com.benwo.benwo.Roads.SELF
import com.benwo.benwo.Roads.TIRED
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.SQLiteMode
import java.util.Calendar
import java.util.Random

/** 「三条路」判断程序的独立考题：以任务书的规则为准 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
@SQLiteMode(SQLiteMode.Mode.LEGACY)
class RoadsTest {
    /** 2026-12-01 12:00 本地时间 */
    private val t0: Long = Calendar.getInstance().apply { clear(); set(2026, Calendar.DECEMBER, 1, 12, 0, 0) }.timeInMillis

    private fun at(day: Int, h: Int, m: Int = 0) = t0 + day * DAY + (h - 12) * HOUR + m * MIN
    private fun sig(
        h: Int, m: Int = 0, sleep: Int = 23 * 60, wake: Int = 390, screen: Int = 0, study: Int = 0,
        pending: Boolean = false, switches: Int = 0, pickups: Int = 0,
    ) = Roads.Sig(h * 60 + m, sleep, wake, screen, study, pending, switches, pickups)

    private fun state(stage: Int = BUILD, amount: Int = 0): Roads.State {
        val s = Roads.State()
        s.started = t0 - 10 * DAY
        s.buildAt = t0 - 7 * DAY
        for (r in s.roads.values) { r.stage = stage; r.stageAt = t0 - 7 * DAY; r.amount = amount }
        return s
    }

    /** 直接往记录里塞：good 次做到（其中 self 次自己走），bad 次旧路，每条隔 1 小时 */
    private fun fill(r: Roads.Road, from: Long, good: Int, self: Int, bad: Int) {
        var t = from
        repeat(bad) { r.hits.add(Roads.Hit(t, OLD)); t += HOUR }
        repeat(good - self) { r.hits.add(Roads.Hit(t, NEW)); t += HOUR }
        repeat(self) { r.hits.add(Roads.Hit(t, SELF)); t += HOUR }
    }

    private fun rec(s: Roads.State, result: String, now: Long, road: String = TIRED) = Roads.record(s, road, result, "p", now)

    // ================= 一、走哪条路 =================

    @Test fun r1_yourCorrectionWinsOverEverything() {
        val s = Roads.State()
        val x = sig(23, 40, study = 120)
        Roads.correct(s, x, TIRED, BORED)
        assertEquals(BORED, Roads.recognise(s, x, t0).road)
        assertEquals(1, s.wrongs)
    }

    @Test fun r1_correctionSameAsGuessNotWrong_otherSituationUnaffected() {
        val s = Roads.State()
        Roads.correct(s, sig(15), BORED, BORED)
        assertEquals(0, s.wrongs)
        Roads.correct(s, sig(15), BORED, AVOID)
        assertEquals(1, s.wrongs)
        assertEquals(BORED, Roads.recognise(s, sig(9), t0).road)
        assertEquals(TIRED, Roads.recognise(s, sig(23, 40), t0).road)
    }

    @Test fun r2_sleepTimeAcrossMidnight() {
        val s = Roads.State()
        for (x in listOf(sig(23, 0), sig(23, 59), sig(0, 0), sig(6, 29))) {
            val g = Roads.recognise(s, x, t0)
            assertEquals("minute ${x.minute}", TIRED, g.road)
            assertFalse(g.unsure)
        }
        assertEquals(BORED, Roads.recognise(s, sig(22, 59), t0).road)
        assertEquals(BORED, Roads.recognise(s, sig(6, 30), t0).road)
    }

    @Test fun r2_sleepTimeAfterMidnight() {
        val s = Roads.State()
        assertEquals(BORED, Roads.recognise(s, sig(0, 30, sleep = 60, wake = 480), t0).road)
        assertEquals(TIRED, Roads.recognise(s, sig(1, 0, sleep = 60, wake = 480), t0).road)
    }

    @Test fun r3_study89_90() {
        val s = Roads.State()
        assertEquals(BORED, Roads.recognise(s, sig(15, study = 89), t0).road)
        val g = Roads.recognise(s, sig(15, study = 90, pending = true, switches = 30), t0)
        assertEquals(TIRED, g.road); assertFalse(g.unsure)
    }

    @Test fun r4_screen44_45() {
        val s = Roads.State()
        assertEquals(BORED, Roads.recognise(s, sig(15, screen = 44), t0).road)
        val g = Roads.recognise(s, sig(15, screen = 45, pending = true, switches = 30), t0)
        assertEquals(TIRED, g.road); assertFalse(g.unsure)
    }

    @Test fun r5_fixedThresholds() {
        val s = Roads.State()
        fun g(sw: Int, pk: Int) = Roads.recognise(s, sig(15, pending = true, switches = sw, pickups = pk), t0)
        assertTrue(g(11, 9).unsure); assertEquals(AVOID, g(11, 9).road)
        assertFalse(g(12, 0).unsure); assertEquals(AVOID, g(12, 0).road)
        assertFalse(g(0, 10).unsure); assertEquals(AVOID, g(0, 10).road)
    }

    @Test fun r6_otherwiseBored() {
        val g = Roads.recognise(Roads.State(), sig(15, switches = 30, pickups = 30), t0)
        assertEquals(BORED, g.road); assertFalse(g.unsure)
    }

    private fun baseState(sw: Double, pk: Double, n: Int) = Roads.State().also {
        it.started = t0
        it.base[Roads.bucket(15 * 60)] = doubleArrayOf(sw, pk, n.toDouble())
    }

    @Test fun r_many_personalAfter7DaysAnd40Records() {
        val s = baseState(8.0, 6.0, 40)
        assertEquals(12 to 10, Roads.limits(s, 900, t0 + 7 * DAY - HOUR))
        assertEquals(12 to 9, Roads.limits(s, 900, t0 + 7 * DAY))
        assertEquals(12 to 10, Roads.limits(baseState(8.0, 6.0, 39), 900, t0 + 8 * DAY))
        assertEquals(12 to 10, Roads.limits(s, 9 * 60, t0 + 8 * DAY))
    }

    @Test fun r_many_clamped() {
        assertEquals(6 to 5, Roads.limits(baseState(1.0, 1.0, 100), 900, t0 + 8 * DAY))
        assertEquals(24 to 20, Roads.limits(baseState(40.0, 40.0, 100), 900, t0 + 8 * DAY))
        assertEquals(15 to 12, Roads.limits(baseState(10.0, 8.0, 100), 900, t0 + 8 * DAY))
    }

    @Test fun r_many_learnBaseAccumulates() {
        val s = Roads.State()
        s.started = t0
        repeat(40) { Roads.learnBase(s, 900, 4, 4) }
        assertEquals(6 to 6, Roads.limits(s, 900, t0 + 8 * DAY))
    }

    // ================= 二、做多少 =================

    @Test fun m_threeGoodInARowAddsOneStep() {
        val s = state()
        rec(s, SELF, t0); rec(s, NEW, t0 + HOUR)
        assertEquals(0, s.road(TIRED).amount)
        rec(s, LEFT, t0 + 2 * HOUR)
        assertEquals(1, s.road(TIRED).amount)
    }

    @Test fun m_canReachTopOfLadder() {
        val s = state()
        repeat(12) { rec(s, NEW, t0 + it * HOUR) }
        assertEquals("连续做到 12 次应到最高档 4", 4, s.road(TIRED).amount)
    }

    @Test fun m_oldHalvesAndResetsStreak() {
        val s = state(amount = 3)
        rec(s, NEW, t0); rec(s, NEW, t0 + HOUR)
        rec(s, OLD, t0 + 2 * HOUR)
        assertEquals(1, s.road(TIRED).amount)
        assertEquals(0, s.road(TIRED).okRow)
        rec(s, NEW, t0 + 3 * HOUR)
        assertEquals(1, s.road(TIRED).amount)
    }

    @Test fun m_fiveOldInARowSwap() {
        val s = state()
        repeat(4) { rec(s, OLD, t0 + it * HOUR) }
        assertFalse(s.road(TIRED).swap)
        rec(s, OLD, t0 + 5 * HOUR)
        assertTrue(s.road(TIRED).swap)
    }

    @Test fun m_goodInTheMiddleRestartsSwapCount() {
        val s = state()
        repeat(4) { rec(s, OLD, t0 + it * HOUR) }
        rec(s, NEW, t0 + 5 * HOUR)
        repeat(4) { rec(s, OLD, t0 + (6 + it) * HOUR) }
        assertFalse(s.road(TIRED).swap)
    }

    @Test fun m_repeatedReachAndLeaveCountsOnce() {
        val s = state()
        rec(s, LEFT, t0); rec(s, LEFT, t0 + MIN); rec(s, LEFT, t0 + 5 * MIN - 1)
        assertEquals(1, s.road(TIRED).hits.size)
        assertEquals(1, s.road(TIRED).okRow)
        rec(s, LEFT, t0 + 5 * MIN)
        assertEquals(2, s.road(TIRED).hits.size)
    }

    @Test fun m_leftThenOldBecomesOneOld() {
        val s = state(amount = 3)
        rec(s, LEFT, t0); rec(s, OLD, t0 + 2 * MIN)
        assertEquals(listOf(OLD), s.road(TIRED).hits.map { it.r })
        assertEquals(1, s.road(TIRED).amount)
        assertEquals(0, s.road(TIRED).okRow)
    }

    /** 那一次是「旧路」，它之前的 LEFT 不该让数量先加一档 */
    @Test fun m_leftThenOldAfterTwoGoodSameAsPlainOld() {
        val s = state(amount = 1)
        rec(s, NEW, t0); rec(s, NEW, t0 + HOUR)
        rec(s, LEFT, t0 + 2 * HOUR); rec(s, OLD, t0 + 2 * HOUR + MIN)
        assertEquals("1 档走旧路应减半到 0", 0, s.road(TIRED).amount)
    }

    @Test fun m_leftThenOldKeepsOldStreakForSwap() {
        val s = state()
        repeat(4) { rec(s, OLD, t0 + it * HOUR) }
        rec(s, LEFT, t0 + 5 * HOUR); rec(s, OLD, t0 + 5 * HOUR + MIN)
        assertEquals(5, s.road(TIRED).hits.count { it.r == OLD })
        assertTrue("第 5 次连着走旧路应建议换", s.road(TIRED).swap)
    }

    @Test fun m_newThenOldCountsBoth() {
        val s = state()
        rec(s, NEW, t0); rec(s, OLD, t0 + 2 * MIN)
        assertEquals(listOf(NEW, OLD), s.road(TIRED).hits.map { it.r })
    }

    @Test fun m_selfOncePerHalfHour() {
        val s = state()
        rec(s, SELF, t0); rec(s, SELF, t0 + 29 * MIN)
        assertEquals(1, s.road(TIRED).hits.size)
        rec(s, SELF, t0 + 30 * MIN)
        assertEquals(2, s.road(TIRED).hits.size)
    }

    @Test fun m_selfOncePerHalfHourEvenWithOtherHitBetween() {
        val s = state()
        rec(s, SELF, t0); rec(s, NEW, t0 + 10 * MIN); rec(s, SELF, t0 + 20 * MIN)
        assertEquals("半小时里自己走只算一次", 1, s.road(TIRED).hits.count { it.r == SELF })
    }

    @Test fun m_observeAndPausedOnlyRecord() {
        for (paused in listOf(false, true)) {
            val s = state(stage = if (paused) BUILD else OBSERVE, amount = 3)
            s.road(TIRED).paused = paused
            repeat(6) { rec(s, OLD, t0 + it * HOUR) }
            repeat(6) { rec(s, NEW, t0 + (10 + it) * HOUR) }
            assertEquals(3, s.road(TIRED).amount)
            assertEquals(12, s.road(TIRED).hits.size)
            assertFalse(s.road(TIRED).swap)
        }
    }

    @Test fun m_pausedRoadLeftThenOldDoesNotChangeAmount() {
        val s = state(amount = 3)
        s.road(TIRED).paused = true
        rec(s, LEFT, t0); rec(s, OLD, t0 + MIN)
        assertEquals(3, s.road(TIRED).amount)
    }

    @Test fun m_observeRoadLeftThenOldDoesNotSuggestSwap() {
        val s = state(stage = OBSERVE)
        repeat(5) { rec(s, LEFT, t0 + it * HOUR); rec(s, OLD, t0 + it * HOUR + MIN) }
        assertFalse(s.road(TIRED).swap)
    }

    @Test fun m_keepsAtMost240() {
        val s = state()
        repeat(260) { rec(s, NEW, t0 + it * HOUR) }
        assertEquals(240, s.road(TIRED).hits.size)
        assertEquals(t0 + 20 * HOUR, s.road(TIRED).hits.first().t)
    }

    // ================= 三、门 =================

    @Test fun g_observeThreeDaysThenBuildAllWithNotice() {
        val s = Roads.State()
        Roads.advance(s, t0)
        Roads.advance(s, t0 + 3 * DAY - 1)
        for (id in Roads.ALL) { assertEquals(OBSERVE, s.road(id).stage); assertNull(Roads.gate(s, id, t0 + 3 * DAY - 1)) }
        assertEquals("", s.notice)
        Roads.advance(s, t0 + 3 * DAY)
        for (id in Roads.ALL) assertEquals(BUILD, s.road(id).stage)
        assertTrue(s.notice.isNotEmpty())
    }

    @Test fun g_gateEnterAndAuto() {
        for ((stage, enter) in listOf(BUILD to 0, FIRM to 1, HOLD to 2)) {
            val s = state(stage)
            for (id in Roads.ALL) {
                val g = Roads.gate(s, id, t0)!!
                assertEquals(enter, g.enter)
                assertEquals(id == TIRED, g.auto)
            }
        }
    }

    @Test fun g_pausedAndCalmNoGate_resume() {
        val s = state()
        s.road(TIRED).paused = true
        assertNull(Roads.gate(s, TIRED, t0))
        Roads.resume(s, TIRED)
        assertNotNull(Roads.gate(s, TIRED, t0))
        s.calms.add(Roads.Calm(t0, t0 + HOUR))
        assertNull(Roads.gate(s, TIRED, t0))
        assertNotNull(Roads.gate(s, TIRED, t0 + HOUR))
    }

    private fun only(stage: Int, good: Int, self: Int, bad: Int): Roads.Road {
        val r = Roads.Road(TIRED)
        r.stage = stage; r.stageAt = t0
        fill(r, t0 + HOUR, good, self, bad)
        return r
    }

    @Test fun g_buildToFirmBoundaries() {
        val r = only(BUILD, 7, 0, 3)
        assertFalse(Roads.ready(r, t0 + 7 * DAY - HOUR))
        assertTrue(Roads.ready(r, t0 + 7 * DAY))
        assertFalse(Roads.ready(only(BUILD, 9, 0, 0), t0 + 8 * DAY))
        assertFalse(Roads.ready(only(BUILD, 6, 0, 4), t0 + 8 * DAY))
    }

    @Test fun g_buildToFirmIgnoresRecordsBeforeStage() {
        val r = only(BUILD, 5, 0, 0)
        fill(r, t0 - 2 * DAY, 10, 0, 0)
        r.hits.sortBy { it.t }
        assertFalse(Roads.ready(r, t0 + 8 * DAY))
    }

    @Test fun g_firmToHoldBoundaries() {
        assertTrue(Roads.ready(only(FIRM, 16, 8, 4), t0 + 7 * DAY))
        assertFalse(Roads.ready(only(FIRM, 16, 8, 4), t0 + 7 * DAY - HOUR))
        assertFalse(Roads.ready(only(FIRM, 19, 10, 0), t0 + 8 * DAY))
        assertFalse(Roads.ready(only(FIRM, 15, 10, 5), t0 + 8 * DAY))
        assertFalse(Roads.ready(only(FIRM, 16, 7, 4), t0 + 8 * DAY))
    }

    @Test fun g_neverLoosens() {
        for (stage in listOf(BUILD, FIRM, HOLD)) {
            val s = state(stage)
            repeat(100) { rec(s, OLD, t0 + it * HOUR); Roads.advance(s, t0 + it * HOUR) }
            assertEquals(stage, s.road(TIRED).stage)
        }
    }

    @Test fun g_onlyOneTighteningPerWeek() {
        val s = state()
        s.checked = true
        for (r in s.roads.values) fill(r, t0 - 6 * DAY, 10, 0, 0)
        fun firm() = s.roads.values.count { it.stage == FIRM }
        Roads.advance(s, t0)
        assertEquals(1, firm())
        Roads.advance(s, t0)
        Roads.advance(s, t0 + 7 * DAY - 1)
        assertEquals(1, firm())
        Roads.advance(s, t0 + 7 * DAY)
        assertEquals(2, firm())
    }

    private fun built(): Roads.State {
        val s = Roads.State()
        Roads.advance(s, t0 - 3 * DAY)
        Roads.advance(s, t0)
        return s
    }

    /** 某一周里塞 n 条，其中 good 条做到 */
    private fun week(r: Roads.Road, weekStart: Long, good: Int, n: Int) = fill(r, weekStart + HOUR, good, 0, n - good)

    @Test fun g_day21_noProgressKeepsOnlyOne_checkedOnce() {
        val s = built()
        for (r in s.roads.values) { week(r, t0, 2, 8); week(r, t0 + 14 * DAY, 2, 8) }
        Roads.advance(s, t0 + 21 * DAY - 1)
        assertEquals(0, s.roads.values.count { it.paused })
        s.notice = ""
        Roads.advance(s, t0 + 21 * DAY)
        assertEquals(2, s.roads.values.count { it.paused })
        assertTrue(s.notice.isNotEmpty())
        for (id in Roads.ALL) Roads.resume(s, id)
        Roads.advance(s, t0 + 22 * DAY)
        assertEquals(0, s.roads.values.count { it.paused })
    }

    @Test fun g_day21_oneFirmPausesNothing() {
        val s = built()
        s.road(AVOID).stage = FIRM
        Roads.advance(s, t0 + 21 * DAY)
        assertEquals(0, s.roads.values.count { it.paused })
    }

    @Test fun g_day21_oneImprovedPausesNothing() {
        val s = built()
        week(s.road(BORED), t0, 2, 8)
        week(s.road(BORED), t0 + 14 * DAY, 6, 8)
        Roads.advance(s, t0 + 21 * DAY)
        assertEquals(0, s.roads.values.count { it.paused })
    }

    @Test fun g_improvedExactlyPointOne() {
        for (a in 0..9) {
            val r = Roads.Road(TIRED)
            week(r, t0, a, 10); week(r, t0 + 14 * DAY, a + 1, 10)
            assertTrue("$a/10 → ${a + 1}/10 应算变好", Roads.improved(r, t0, t0 + 21 * DAY))
        }
    }

    /** 规则补充：最近一周一次都没伸手，而头一周走过旧路 = 旧习惯安静了，算变好 */
    @Test fun g_improvedWhenYouStoppedReaching() {
        val r = Roads.Road(TIRED)
        week(r, t0, 2, 8)
        assertTrue(Roads.improved(r, t0, t0 + 21 * DAY))
        val never = Roads.Road(BORED)
        assertFalse("从来没有记录的，不算变好", Roads.improved(never, t0, t0 + 21 * DAY))
        val fine = Roads.Road(BORED)
        week(fine, t0, 8, 8)
        assertFalse("头一周就全做到，没有可变好的", Roads.improved(fine, t0, t0 + 21 * DAY))
    }

    // ================= 四、对账 =================

    private fun worthRoad(vararg w: Int) = Roads.Road(TIRED).also { r ->
        w.forEachIndexed { i, v -> r.hits.add(Roads.Hit(t0 + i * HOUR, OLD, worth = v)) }
    }

    @Test fun w_fewerThanTwoSilent() {
        assertEquals("", Roads.worthLine(worthRoad()))
        assertEquals("", Roads.worthLine(worthRoad(0, -1, -1)))
        val r = worthRoad(0)
        r.hits.add(Roads.Hit(t0, NEW, worth = 0))
        assertEquals("", Roads.worthLine(r))
    }

    @Test fun w_lastFiveMajorityAndBadCount() {
        val l = Roads.worthLine(worthRoad(2, 2, 2, 0, 0, 1, 1, 1))
        assertEquals(5, Roads.worth(worthRoad(2, 2, 2, 0, 0, 1, 1, 1)).n)
        assertFalse(l, l.contains("安心刷"))
        val good = Roads.worthLine(worthRoad(0, 0, 2, 2, 2, 2, 1))
        assertTrue(good, good.contains("4") && good.contains("安心刷"))
        val bad = Roads.worthLine(worthRoad(0, 0, 0, 1, 1))
        assertTrue(bad, bad.contains("3") && bad.contains("不值"))
    }

    @Test fun w_noScoldingWords() {
        val v = listOf(0, 1, 2)
        for (n in 2..5) for (code in 0 until Math.pow(3.0, n.toDouble()).toInt()) {
            var c = code
            val a = IntArray(n) { val x = v[c % 3]; c /= 3; x }
            val l = Roads.worthLine(worthRoad(*a))
            for (bad in listOf("别", "不要", "又")) assertFalse(l, l.contains(bad))
        }
        assertEquals("上 2 次进去，1 次你说值，其余一般。", Roads.worthLine(worthRoad(2, 1)))
        assertEquals("上 5 次进去，3 次你说值，2 次不值。可以改成安心刷。", Roads.worthLine(worthRoad(2, 2, 2, 0, 0)))
    }

    // ================= 五、安心刷 =================

    private fun plan(s: Roads.State, start: Long, len: Long = HOUR) = Roads.planCalm(s, start, start + len, t0)

    @Test fun c_ahead60Ok() = assertEquals("", plan(Roads.State(), t0 + 60 * MIN))

    @Test fun c_ahead59Rejected() {
        val s = Roads.State()
        assertTrue("提前 59 分钟应拒绝", plan(s, t0 + 59 * MIN).isNotEmpty())
        assertTrue(s.calms.isEmpty())
    }

    @Test fun c_length120_121_andOrder() {
        assertEquals("", plan(Roads.State(), t0 + 2 * HOUR, 120 * MIN))
        val s = Roads.State()
        assertTrue(plan(s, t0 + 2 * HOUR, 121 * MIN).isNotEmpty())
        assertTrue(plan(s, t0 + 2 * HOUR, 0).isNotEmpty())
        assertTrue(plan(s, t0 + 2 * HOUR, -MIN).isNotEmpty())
        assertTrue(s.calms.isEmpty())
    }

    @Test fun c_sevenDaysAndOnePerDay() {
        assertEquals("", plan(Roads.State(), t0 + 7 * DAY))
        assertTrue(plan(Roads.State(), t0 + 7 * DAY + MIN).isNotEmpty())
        val s = Roads.State()
        assertEquals("", plan(s, at(1, 9)))
        assertTrue(plan(s, at(1, 20)).isNotEmpty())
        assertEquals("", plan(s, at(2, 0)))
        assertEquals(2, s.calms.size)
    }

    @Test fun c_cancelOnlyBeforeStart() {
        val s = Roads.State()
        plan(s, t0 + 2 * HOUR)
        assertFalse(Roads.cancelCalm(s, t0 + 2 * HOUR, t0 + 2 * HOUR))
        assertTrue(Roads.cancelCalm(s, t0 + 2 * HOUR, t0 + 2 * HOUR - 1))
        assertTrue(s.calms.isEmpty())
    }

    @Test fun c_calmOverWindow() {
        val s = Roads.State()
        plan(s, t0 + 2 * HOUR)
        val end = t0 + 3 * HOUR
        assertNull(Roads.calmOver(s, end - 1))
        assertNotNull(Roads.calmOver(s, end))
        assertNotNull(Roads.calmOver(s, end + 30 * MIN - 1))
        assertNull(Roads.calmOver(s, end + 31 * MIN))
        s.calms[0].asked = true
        assertNull(Roads.calmOver(s, end + MIN))
    }

    // ================= 六、七、八 =================

    @Test fun s_softenTodayOnlyMinimum() {
        val s = state(FIRM, amount = 3)
        assertTrue(Roads.soften(s, t0))
        val g = Roads.gate(s, TIRED, t0)!!
        assertEquals(s.road(TIRED).h().ladder[0], g.amount)
        assertEquals(1, g.enter); assertEquals(FIRM, g.stage)
        assertEquals(s.road(TIRED).h().ladder[3], Roads.gate(s, TIRED, t0 + DAY)!!.amount)
    }

    @Test fun s_softenTwicePerSevenDays() {
        val s = state()
        assertTrue(Roads.soften(s, at(0, 9)))
        assertTrue(Roads.soften(s, at(0, 20)))
        assertEquals(1, s.softDays.size)
        assertTrue(Roads.soften(s, at(1, 9)))
        assertFalse(Roads.soften(s, at(2, 9)))
        assertFalse(Roads.soften(s, at(6, 23)))
        assertTrue(Roads.soften(s, at(7, 9)))
        assertFalse(Roads.soften(s, at(7, 9) - 5 * DAY))
    }

    @Test fun s_movedResetsAmountKeepsStage() {
        val s = state(HOLD, amount = 3)
        Roads.moved(s)
        for (r in s.roads.values) { assertEquals(0, r.amount); assertEquals(HOLD, r.stage) }
    }

    @Test fun s_workDoneThreeInARow() {
        val s = Roads.State()
        repeat(2) { Roads.workDone(s, "a", 900, false) }
        assertFalse(Roads.oftenWorks(s, "a", 900))
        Roads.workDone(s, "a", 900, false)
        assertTrue(Roads.oftenWorks(s, "a", 900))
        assertFalse(Roads.oftenWorks(s, "b", 900))
        assertFalse(Roads.oftenWorks(s, "a", 540))
        Roads.workDone(s, "a", 900, true)
        assertFalse(Roads.oftenWorks(s, "a", 900))
    }

    // ================= 九、存取 =================

    private fun dump(s: Roads.State) = listOf(
        s.started, s.buildAt, s.tightenAt, s.checked, s.notice, s.guesses, s.wrongs,
        s.roads.values.map { r -> listOf(r.id, r.habit, r.stage, r.stageAt, r.amount, r.okRow, r.oldRow, r.paused, r.swap,
            r.hits.map { listOf(it.t, it.r, it.p, it.worth, it.feel) }) },
        s.calms.map { listOf(it.start, it.end, it.asked) }, s.softDays.toList(), s.fixes.toSortedMap(),
        s.base.toSortedMap().map { (k, v) -> listOf(k, v.toList()) }, s.works.toSortedMap(),
    )

    @Test fun p_roundTripAllFields() {
        val s = state(FIRM, 3)
        s.tightenAt = t0; s.checked = true; s.notice = "你好"; s.guesses = 7; s.wrongs = 2
        val r = s.road(BORED)
        r.habit = "photo"; r.okRow = 2; r.oldRow = 4; r.paused = true; r.swap = true
        r.hits.add(Roads.Hit(t0, OLD, "com.x", 2, 0))
        s.calms.add(Roads.Calm(t0, t0 + HOUR, true))
        s.softDays.add(Roads.dayStart(t0))
        s.fixes["3_0_1"] = AVOID
        s.base[3] = doubleArrayOf(7.25, 3.5, 41.0)
        s.works["com.x@3"] = 3
        assertEquals(dump(s), dump(Roads.State.of(JSONObject(s.json().toString()))))
    }

    @Test fun p_badData_emptyStage99UnknownHabit() {
        val e = Roads.State.of(JSONObject())
        for (r in e.roads.values) { assertEquals(OBSERVE, r.stage); assertEquals(0, r.amount) }
        val b = Roads.State.of(JSONObject("""{"roads":[{"id":"tired","stage":99,"habit":"nope","amount":99},{"id":"zzz"},5],"fixes":{"3_0_0":"zzz"}}"""))
        assertEquals(HOLD, b.road(TIRED).stage)
        assertEquals("rain", b.road(TIRED).habit)
        assertEquals(4, b.road(TIRED).amount)
        assertEquals(3, b.roads.size)
        assertEquals(BORED, Roads.recognise(b, sig(15), t0).road)
    }

    @Test fun p_badData_nonNumericBaseKey() {
        Roads.State.of(JSONObject("""{"base":{"abc":[1,2,3]}}"""))
    }

    @Test fun p_badData_shortBaseArrayCanStillBeSaved() {
        Roads.State.of(JSONObject("""{"base":{"3":[]}}""")).json()
    }

    // ================= B 十个场景 =================

    @Test fun scene01_2340LyingDownOpensShortVideo() {
        val s = state()
        val g = Roads.recognise(s, sig(23, 40), at(0, 23, 40))
        assertEquals(TIRED, g.road); assertFalse(g.unsure)
        assertTrue(Roads.gate(s, g.road, at(0, 23, 40))!!.auto)
    }

    @Test fun scene02_after95MinutesStudy() {
        val g = Roads.recognise(Roads.State(), sig(16, study = 95), t0)
        assertEquals(TIRED, g.road); assertFalse(g.unsure)
    }

    @Test fun scene03_idleAfternoon() {
        val g = Roads.recognise(Roads.State(), sig(15), t0)
        assertEquals(BORED, g.road); assertFalse(g.unsure)
    }

    @Test fun scene04_homeworkDueAnd14Switches() {
        val g = Roads.recognise(Roads.State(), sig(20, pending = true, switches = 14), t0)
        assertEquals(AVOID, g.road); assertFalse(g.unsure)
    }

    @Test fun scene05_pendingButQuietAsks() {
        val g = Roads.recognise(Roads.State(), sig(15, pending = true, switches = 2, pickups = 2), t0)
        assertEquals(AVOID, g.road); assertTrue(g.unsure)
    }

    @Test fun scene06_wrongGuessFixedThenRight() {
        val s = Roads.State()
        val x = sig(15)
        Roads.correct(s, x, Roads.recognise(s, x, t0).road, AVOID)
        val g = Roads.recognise(Roads.State.of(s.json()), sig(15, 20), t0 + DAY)
        assertEquals(AVOID, g.road); assertFalse(g.unsure)
        assertEquals(1, s.wrongs)
    }

    @Test fun scene07_threeReachesInFiveMinutes() {
        val s = state()
        for (i in 0..2) rec(s, LEFT, t0 + i * 2 * MIN)
        assertEquals(1, s.road(TIRED).hits.size)
    }

    @Test fun scene08_leftThenBackIn2Minutes() {
        val s = state()
        rec(s, LEFT, t0); rec(s, OLD, t0 + 2 * MIN)
        assertEquals(listOf(OLD), s.road(TIRED).hits.map { it.r })
    }

    @Test fun scene09_openDuringCalm() {
        val s = state(HOLD)
        assertEquals("", plan(s, t0 + 2 * HOUR))
        for (id in Roads.ALL) assertNull(Roads.gate(s, id, t0 + 2 * HOUR + 10 * MIN))
    }

    @Test fun scene10_holidayAtHome() {
        val s = state(FIRM, 3)
        Roads.moved(s)
        for (id in Roads.ALL) {
            val g = Roads.gate(s, id, t0)!!
            assertEquals(FIRM, g.stage)
            assertEquals(s.road(id).h().ladder[0], g.amount)
        }
    }

    // ================= C 30 天模拟 =================

    /** ok(day, road, 第几次) → 是否做到；selfShare(day) → 做到里自己走的比例 */
    private fun simulate(name: String, seed: Long, ok: (Int, Random, Int) -> Boolean, selfShare: (Int) -> Double): Roads.State {
        val rnd = Random(seed)
        val s = Roads.State()
        val count = IntArray(3)
        val stages = IntArray(3)
        val tightenings = ArrayList<Long>()
        fun check(now: Long, day: Int) {
            Roads.advance(s, now)
            Roads.ALL.forEachIndexed { i, id ->
                val r = s.road(id)
                assertTrue("$name 第$day 天 阶段减小", r.stage >= stages[i])
                if (r.stage > stages[i] && r.stage >= FIRM) tightenings.add(now)
                stages[i] = r.stage
                assertTrue("$name 数量越界 ${r.amount}", r.amount in 0..4)
                if (day <= 3) assertNull("$name 第$day 天出手了", Roads.gate(s, id, now))
            }
        }
        println("TABLE $name（阶段/数量，P=暂停）累 | 无聊 | 躲事")
        for (day in 1..30) {
            check(at(day - 1, 8), day)
            Roads.ALL.forEachIndexed { i, id ->
                val n = 4 + rnd.nextInt(3)
                for (k in 0 until n) {
                    val now = at(day - 1, 9, i * 7) + k * 2 * HOUR
                    val good = ok(day, rnd, count[i]++)
                    val self = rnd.nextDouble() < selfShare(day)
                    val other = if (rnd.nextBoolean()) NEW else LEFT
                    val active = Roads.gate(s, id, now) != null
                    val result = when { good && self -> SELF; !active -> SEEN; good -> other; else -> OLD }
                    Roads.record(s, id, result, "p", now)
                    check(now, day)
                }
            }
            if (day in listOf(3, 7, 14, 21, 30)) println("TABLE $name 第$day 天: " +
                s.roads.values.joinToString(" | ") { "${Roads.STAGES[it.stage]}/${it.amount}${if (it.paused) " P" else ""}" })
        }
        for (i in 1 until tightenings.size) assertTrue("$name 7 天里收紧两次", tightenings[i] - tightenings[i - 1] >= 7 * DAY)
        println("TABLE $name 收紧发生在第 ${tightenings.map { (it - at(0, 0)) / DAY + 1 }} 天；暂停 ${s.roads.values.filter { it.paused }.map { Roads.NAMES[it.id] }}")
        return s
    }

    @Test fun sim_steadilyImproving() {
        val s = simulate("稳步变好", 11L, { d, r, _ -> r.nextDouble() < 0.40 + 0.55 * (d - 1) / 29.0 }, { d -> 0.1 + 0.6 * (d - 1) / 29.0 })
        assertTrue(s.checked)
        assertEquals(0, s.roads.values.count { it.paused })
    }

    @Test fun sim_neverChanges() {
        val s = simulate("一直25%", 22L, { _, _, n -> n % 4 == 3 }, { 0.2 })
        assertTrue(s.checked)
        assertEquals(2, s.roads.values.count { it.paused })
        assertEquals(1, Roads.ALL.count { Roads.gate(s, it, at(29, 22)) != null })
    }

    @Test fun sim_hardWorkerWithBadWeek() {
        simulate("崩一周", 33L, { d, r, _ -> r.nextDouble() < if (d in 15..21) 0.1 else 0.8 }, { 0.5 })
    }

    // ================= D 找漏洞 =================

    @Test fun d_clockSetBackDoesNotSwallowRecords() {
        val s = state()
        rec(s, LEFT, t0)
        rec(s, LEFT, t0 - DAY)
        assertEquals("相隔一天不是 5 分钟内", 2, s.road(TIRED).hits.size)
    }

    @Test fun d_clockSetBackOldDoesNotRewriteTomorrowsLeft() {
        val s = state()
        rec(s, LEFT, t0)
        rec(s, OLD, t0 - DAY)
        assertEquals(listOf(LEFT, OLD), s.road(TIRED).hits.map { it.r })
    }

    @Test fun d_clockSetBackNeverLoosensStage() {
        val s = state(FIRM)
        Roads.advance(s, t0)
        Roads.advance(s, t0 - 100 * DAY)
        for (r in s.roads.values) assertEquals(FIRM, r.stage)
    }

    @Test fun d_calmAcrossMidnightThenNextDay() {
        val s = Roads.State()
        assertEquals("", plan(s, at(0, 23), 2 * HOUR))
        assertNotNull(Roads.calmNow(s, at(1, 0, 30)))
        val second = plan(s, at(1, 0, 0), 2 * HOUR)
        assertTrue("同一夜不能再接一段", second.isNotEmpty())
        assertEquals(1, s.calms.size)
        assertEquals("第二天晚上可以", "", plan(s, at(1, 21), 2 * HOUR))
    }

    @Test fun d_advanceTwiceSameInstant() {
        val s = Roads.State()
        Roads.advance(s, t0)
        Roads.advance(s, t0 + 3 * DAY)
        val a = dump(s)
        Roads.advance(s, t0 + 3 * DAY)
        assertEquals(a, dump(s))
    }

    @Test fun d_roadWithNoRecordsAndNoRecordsAtAll() {
        val s = built()
        Roads.advance(s, t0 + 21 * DAY)
        // 规则补充：一共不到 10 次记录，看不出好坏，先不检查；攒够了再看
        assertEquals(0, s.roads.values.count { it.paused })
        assertFalse(s.checked)
        for (r in s.roads.values) assertEquals(BUILD, r.stage)
        week(s.road(TIRED), t0 + 22 * DAY, 2, 10)
        Roads.advance(s, t0 + 29 * DAY)
        assertTrue("攒够 10 次以后补上这次检查", s.checked)
    }

    @Test fun d_full240CanStillReachHold() {
        val s = state(FIRM)
        s.checked = true
        val r = s.road(TIRED)
        repeat(240) { r.hits.add(Roads.Hit(t0 - 40 * DAY + it * HOUR, OLD)) }
        repeat(20) { rec(s, SELF, t0 + it * HOUR) }
        Roads.advance(s, t0 + DAY)
        assertEquals(240, r.hits.size)
        assertEquals(HOLD, r.stage)
    }

    /** 每天伸手很多次的人：头 7 天的记录会被 240 上限挤掉，一直 60% 不该算变好 */
    @Test fun d_heavyUserFlatRateIsNotImprovedAfterCap() {
        val s = built()
        val r = s.road(TIRED)
        var n = 0
        for (day in 0 until 21) for (k in 0 until 20) {
            rec(s, if (n++ % 5 < 3) NEW else OLD, t0 + day * DAY + k * 30 * MIN)
            s.tightenAt = t0 + day * DAY // 只看「变好」，不让它进下一阶段
            Roads.advance(s, t0 + day * DAY + k * 30 * MIN)
        }
        assertFalse("一直 60% 却算变好", Roads.improved(r, s.buildAt, t0 + 21 * DAY))
    }

    @Test fun d_leftOldLeftOldWithinFiveMinutes() {
        val s = state(amount = 3)
        for (i in 0..3) rec(s, if (i % 2 == 0) LEFT else OLD, t0 + i * MIN)
        println("HOLE 4分钟内 走开/进去×2: ${s.road(TIRED).hits.map { it.r }} amount=${s.road(TIRED).amount} oldRow=${s.road(TIRED).oldRow}")
    }

    @Test fun d_softDayMissChangesTomorrow() {
        val s = state(amount = 3)
        Roads.soften(s, t0)
        rec(s, OLD, t0)
        assertEquals("放轻那天走了旧路，明天还是原来的数量", 3, Roads.amountIdx(s, s.road(TIRED), t0 + DAY))
    }
}
