package com.benwo.benwo

import android.app.Application
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** 5.1 要接的事：当天的任务、第一步、到点提醒、「值吗」、删除记录 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class Native51Test {
    private lateinit var ctx: Application
    private lateinit var st: GuardStore

    @Before
    fun setUp() {
        ctx = RuntimeEnvironment.getApplication()
        for (n in listOf("benwo_roads", "benwo_guard")) ctx.getSharedPreferences(n, Context.MODE_PRIVATE).edit().clear().commit()
        RoadStore.forget()
        st = GuardStore(ctx)
    }

    /** 某天某时刻（本地时间） */
    private fun at(s: String) = SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US).parse(s)!!.time

    private fun task(id: String, title: String, time: String, done: Boolean = false, cue: String = "", min: Int = 0) =
        JSONObject().put("id", id).put("t", title).put("at", time).put("done", done).put("cue", cue).put("min", min)

    private fun day(date: String, vararg t: JSONObject) = JSONObject().put("date", date).put("tasks", JSONArray().also { a -> t.forEach { a.put(it) } })

    private fun config(vararg days: JSONObject, extra: JSONObject.() -> Unit = {}) {
        val g = JSONObject().put("title", "英语").put("days", JSONArray().also { a -> days.forEach { a.put(it) } })
        st.setConfig(JSONObject().put("goal", g).apply(extra).toString())
    }

    @Test
    fun todayIsPickedByTodaysDateAndComputedNow() {
        // 早上没打开过本我：推送是前一天的，里面带着今天
        config(
            day("2026-03-01", task("a", "昨天的", "08:00")),
            day("2026-03-02", task("b", "跑步", "07:00", done = true), task("c", "背 10 个单词", "19:30"), task("d", "整理", "")),
        )
        val g = st.goal(at("2026-03-02 09:00"))
        assertEquals("19:30 背 10 个单词", g.getString("nextTask"))
        assertFalse("做完的不算过点", g.getBoolean("behind"))
        assertEquals(1, g.getInt("todayDone"))
        assertEquals(3, g.getInt("todayTotal"))
        assertTrue(st.goal(at("2026-03-02 20:00")).getBoolean("behind"))
        assertEquals("推送里没有的那天，不拿别天的顶", "", st.goal(at("2026-03-05 09:00")).getString("nextTask"))
    }

    @Test
    fun settingsSavedBy50StillWork() {
        val t = JSONArray().put(JSONObject().put("time", "07:00").put("title", "跳过的").put("skip", true))
            .put(JSONObject().put("time", "19:30").put("title", "背单词").put("done", false))
        st.setConfig(JSONObject().put("goal", JSONObject().put("date", "2026-03-02").put("tasks", t)).toString())
        val g = st.goal(at("2026-03-02 20:00"))
        assertEquals("19:30 背单词", g.getString("nextTask"))
        assertTrue(g.getBoolean("behind"))
        assertEquals("", st.goal(at("2026-03-03 20:00")).getString("nextTask"))
    }
}
