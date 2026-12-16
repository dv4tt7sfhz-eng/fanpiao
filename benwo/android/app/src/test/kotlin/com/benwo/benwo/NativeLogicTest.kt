package com.benwo.benwo

import android.content.Context
import android.content.Intent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.test.core.app.ApplicationProvider
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.annotation.SQLiteMode
import java.util.Calendar

/** 原生逻辑测试：锁机时间、自控规则、用量统计、本地大脑回答的解析、拦截页每种样子都能打开 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
@SQLiteMode(SQLiteMode.Mode.LEGACY)
@GraphicsMode(GraphicsMode.Mode.LEGACY)
class NativeLogicTest {
    private lateinit var ctx: Context
    private lateinit var st: GuardStore

    @Before
    fun setUp() {
        ctx = ApplicationProvider.getApplicationContext()
        ctx.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE).edit().clear().commit()
        st = GuardStore(ctx)
    }

    private fun hm(c: Calendar) = "%02d:%02d".format(c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE))

    @Test
    fun focusSessionLocksAndCanEndEarly() {
        val now = System.currentTimeMillis()
        st.setConfig(JSONObject().put("session", JSONObject().put("id", "s1").put("kind", "focus").put("title", "背单词")
            .put("start", now).put("end", now + 25 * 60_000).put("allow", JSONArray(listOf("com.youdao.dict"))).put("strict", false)).toString())
        val l = st.activeLock()
        assertNotNull(l)
        assertEquals("focus", l!!.optString("kind"))
        assertTrue(GuardService.lockAllows(ctx, l, "com.youdao.dict"))
        assertFalse(GuardService.lockAllows(ctx, l, "com.ss.android.ugc.aweme"))
        assertTrue("本我自己永远能用", GuardService.lockAllows(ctx, l, ctx.packageName))
        st.endLock(l, "有急事")
        assertNull(st.activeLock())
    }

    @Test
    fun scheduleWindowAndSkipOnce() {
        val from = Calendar.getInstance().apply { add(Calendar.MINUTE, -30) }
        val to = Calendar.getInstance().apply { add(Calendar.MINUTE, 30) }
        if (from.get(Calendar.DAY_OF_YEAR) != to.get(Calendar.DAY_OF_YEAR)) return // 刚好跨零点就跳过
        st.setConfig(JSONObject().put("schedules", JSONArray().put(JSONObject().put("id", "sleep").put("name", "睡觉")
            .put("start", hm(from)).put("end", hm(to)).put("days", JSONArray(listOf(1, 2, 3, 4, 5, 6, 7))).put("on", true))).toString())
        val l = st.activeLock()
        assertNotNull(l)
        assertEquals("schedule", l!!.optString("kind"))
        st.endLock(l, "今天例外")
        assertNull("跳过这一次以后不再锁", st.activeLock())
    }

    @Test
    fun scheduleOffOrOtherTimeDoesNotLock() {
        val a = Calendar.getInstance().apply { add(Calendar.HOUR_OF_DAY, 2) }
        val b = Calendar.getInstance().apply { add(Calendar.HOUR_OF_DAY, 3) }
        st.setConfig(JSONObject().put("schedules", JSONArray()
            .put(JSONObject().put("id", "x").put("start", hm(a)).put("end", hm(b)).put("on", true))
            .put(JSONObject().put("id", "y").put("start", "00:00").put("end", "23:59").put("on", false))).toString())
        assertNull(st.activeLock())
    }

    @Test
    fun usageMinutesStreakAndRecat() {
        repeat(4) { st.addUsage("com.ss.android.ugc.aweme", "shortvideo", 30) }
        assertEquals(2, st.todayCatMinutes("shortvideo"))
        val junk = setOf("shortvideo", "feed", "video", "game", "shopping")
        assertEquals(2, st.junkStreakMinutes(junk))
        st.addUsage("com.tencent.mm", "other", 30)
        st.recat("com.tencent.mm", "other", "shortvideo", 30)
        assertEquals("4 次抖音 + 1 次挪过来的视频号 = 150 秒", 2, st.todayCatMinutes("shortvideo"))
        assertEquals(0, st.todayCatMinutes("other"))
        assertEquals("视频号算进短视频以后，连续刷的时间也接上了", 2, st.junkStreakMinutes(junk))
        st.addUsage("com.youdao.dict", "study", 30)
        assertEquals("学了一会儿，连续就断了", 0, st.junkStreakMinutes(junk))
    }

    @Test
    fun levelsGetStricter() {
        st.setConfig(JSONObject().put("mode", "loose").toString())
        assertEquals(1, st.level(1))
        st.setConfig(JSONObject().put("mode", "strict").put("goal", JSONObject().put("behind", true)).toString())
        assertEquals(4, st.level(1))
        st.setConfig(JSONObject().put("mode", "normal").toString())
        assertEquals(3, st.level(3))
        assertEquals(4, st.level(6))
    }

    @Test
    fun rulesConfig() {
        st.setConfig(JSONObject().put("limits", JSONObject().put("shortvideo", 30)).put("contPlay", 15).put("contRest", 10)
            .put("pages", JSONArray().put(JSONObject().put("pkg", "com.tencent.mm").put("word", "视频号"))).toString())
        assertEquals(30, st.limitFor("shortvideo"))
        assertEquals(0, st.limitFor("game"))
        assertEquals(15, st.contPlay())
        assertEquals(listOf("视频号"), st.pageRules("com.tencent.mm"))
        assertTrue(st.pageRules("com.ss.android.ugc.aweme").isEmpty())
    }

    @Test
    fun brainAnswerParsing() {
        val full = BrainCore.parseJson("""{"doing":"在抖音刷视频","cat":"shortvideo","on_goal":false,"risk":70,"action":"wait","say":"先背单词吧"}""")
        assertEquals("wait", BrainCore.normDecision(full).optString("action"))
        // 小模型偶尔没写完、或者在后面带出多余的符号
        val cut = BrainCore.parseJson("""{ "minutes": 0, "say": "先完成任务再玩游戏哦。" """ + "\n  \n  ")
        assertEquals(0, cut.optInt("minutes"))
        assertEquals("先完成任务再玩游戏哦。", BrainCore.clean(cut.optString("say")))
        assertEquals("好的，请先看完视频", BrainCore.clean("好的，请先看完视频'}<tool_call|># 思考过程"))
        // 色情内容一律锁住；不认识的类别和动作改成安全的默认值
        assertEquals("lock", BrainCore.normDecision(JSONObject().put("cat", "adult").put("action", "none")).optString("action"))
        val odd = BrainCore.normDecision(JSONObject().put("cat", "xxx").put("action", "explode"))
        assertEquals("other", odd.optString("cat"))
        assertEquals("none", odd.optString("action"))
    }

    private fun texts(v: View, out: MutableList<String> = mutableListOf()): List<String> {
        if (v is TextView) out.add(v.text.toString())
        if (v is ViewGroup) for (i in 0 until v.childCount) texts(v.getChildAt(i), out)
        return out
    }

    private fun open(i: Intent): List<String> {
        val c = Robolectric.buildActivity(InterceptActivity::class.java, i).setup()
        val t = texts(c.get().window.decorView)
        c.pause().stop().destroy()
        return t
    }

    @Test
    fun interceptPageEveryKindOpens() {
        st.setConfig(JSONObject().put("labels", JSONObject().put("com.ss.android.ugc.aweme", "抖音"))
            .put("goal", JSONObject().put("week", "背完 300 个单词").put("nextTask", "21:00 背单词")).toString())
        fun intent(kind: String, level: Int, say: String = "") = Intent(ctx, InterceptActivity::class.java)
            .putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("level", level).putExtra("kind", kind).putExtra("say", say).putExtra("doing", "在抖音刷视频")
        assertTrue(open(intent("open", 1)).any { it.contains("等一下") })
        assertTrue(open(intent("open", 3)).any { it.contains("还是要用") })
        assertTrue(open(intent("open", 4)).any { it.contains("这一阵先锁住了") })
        assertTrue(open(intent("brain", 2, "先把背单词做了吧")).any { it.contains("先把背单词做了吧") })
        assertTrue(open(intent("adult", 4, "画面识别")).any { it.contains("成人内容") })
        assertTrue(open(intent("limit", 4, "今天「短视频」已经用了 60 分钟")).any { it.contains("额度用完") })
        assertTrue(open(intent("rest", 4, "休息到 22:10")).any { it.contains("休息一下") })
        val now = System.currentTimeMillis()
        val lock = JSONObject().put("id", "s1").put("kind", "focus").put("title", "背单词").put("until", now + 600_000)
            .put("allow", JSONArray()).put("strict", true)
        assertTrue(open(Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("kind", "lock")
            .putExtra("lock", lock.toString())).any { it.contains("专注中") })
        assertTrue(open(Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.android.settings").putExtra("kind", "protect")
            .putExtra("lock", lock.toString())).any { it.contains("先别关掉守护") })
    }

    @Test
    fun tipsMatchTheSituation() {
        assertEquals(listOf("睡眠"), Tips.catsFor("lock", "schedule", "睡觉"))
        assertEquals(listOf("社交与人际连接"), Tips.catsFor("lock", "meet", ""))
        assertTrue(Tips.catsFor("rest").contains("休息、恢复与自然"))
        assertTrue(Tips.catsFor("open").contains("手机与碎片化"))
        assertTrue(Tips.catsFor("lock", "focus", "背单词").contains("注意力与专注"))
    }

    @Test
    fun remindersDoNotCrash() {
        st.setConfig(JSONObject().put("remind", JSONObject().put("reviewAt", "00:00").put("retestDue", "2000-01-01")
            .put("habits", JSONArray().put(JSONObject().put("id", "h1").put("name", "背单词").put("time", "00:00").put("done", false)))).toString())
        Notifier.tick(ctx)
        assertTrue(st.notifiedToday("review"))
        assertTrue(st.notifiedToday("habit_h1"))
    }
}
