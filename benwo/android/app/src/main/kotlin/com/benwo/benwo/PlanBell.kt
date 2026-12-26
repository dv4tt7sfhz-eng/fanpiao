package com.benwo.benwo

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * 计划里的事到点提醒一次，点一下打开那一件（和苹果、电脑版一样）。
 * 用系统的闹钟，不靠守护服务：手机熄着屏、守护没开，也会响。
 * 睡觉时间里的不响；专注的时候不响，专注完了还没过 30 分钟就补上。
 */
object PlanBell {
    /** 晚了这么久就不补了 */
    const val LATE = 30 * 60_000L
    private const val DAY = 24 * 3_600_000L

    /** key 带着时间：挪到晚一点再做的，到新的时间会再叫一次。id 不带，新的盖掉旧的 */
    class Bell(val key: String, val id: Int, val taskId: String, val title: String, val body: String, val at: Long)

    /** 接下来该做什么：现在就响的，和下一次什么时候再来看（0 = 不用了） */
    class Look(val due: List<Bell>, val next: Long)

    private fun ymd(t: Long) = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(t))

    /** date 那天的 hm（"19:30"）是哪一刻 */
    private fun moment(date: String, hm: String): Long? = try {
        SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US).apply { isLenient = false }.parse("$date $hm")?.time
    } catch (_: java.text.ParseException) { null }

    /** 正在专注（或见面）的话，到什么时候完；没有就是 0 */
    private fun busyUntil(st: GuardStore, now: Long): Long {
        val s = st.config().optJSONObject("session") ?: return 0L
        return if (now >= s.optLong("start") && now < s.optLong("end") && !st.ended(s.optString("id"))) s.optLong("end") else 0L
    }

    /** 最近这次专注做的是计划里的哪件；没有、或者中途退出了就是空的 */
    private fun lately(st: GuardStore): Pair<String, Long> {
        val s = st.config().optJSONObject("session") ?: return "" to 0L
        return if (st.ended(s.optString("id"))) "" to 0L else s.optString("taskId") to s.optLong("end")
    }

    fun look(st: GuardStore, now: Long): Look {
        val (doing, till) = lately(st)
        val prof = st.profile()
        val sleep = RuleEngine.parseHm(prof.optString("sleep")) ?: (23 * 60)
        val wake = RuleEngine.parseHm(prof.optString("wake")) ?: (6 * 60 + 30)
        val sent = st.belled()
        val busy = busyUntil(st, now)
        val due = ArrayList<Bell>()
        var next = 0L
        // App 只推今天起 3 天；从昨天看起，是怕半夜 0 点刚过
        val c = Calendar.getInstance().apply { timeInMillis = now; add(Calendar.DAY_OF_YEAR, -1) }
        repeat(4) {
            val date = ymd(c.timeInMillis)
            c.add(Calendar.DAY_OF_YEAR, 1)
            for (k in st.tasks(date) ?: emptyList()) {
                if (k.done || k.at.isEmpty()) continue
                val at = moment(date, k.at) ?: continue
                // 睡觉那段不响；他自己定在早上 6 点的，就照他说的
                if (now - at > LATE || !k.own && RuleEngine.inWindow(RuleEngine.parseHm(k.at) ?: 0, sleep, wake)) continue
                if (k.id == doing && at <= till + LATE) continue // 正在做、或者刚专注完的就是这件
                val key = keyOf(date, k.id, k.at)
                if (sent.has(key)) continue
                // 专注中：等专注完再看；那时已经晚了 30 分钟以上，就不响了
                val t = maxOf(at, busy)
                if (t - at > LATE) continue
                if (t <= now) {
                    due.add(Bell(key, idOf("$date|${k.id}"), k.id, "该${k.title}了", if (k.cue.isNotEmpty()) k.cue else if (k.min > 0) "${k.min} 分钟就好。" else "现在开始就好。", at))
                } else if (next == 0L || t < next) next = t
            }
        }
        return Look(due.sortedBy { it.at }, next)
    }

    private fun keyOf(date: String, id: String, at: String) = "$date|$id|$at"
    fun idOf(key: String) = 1000 + (key.hashCode() and 0xFFFF)

    /** 看一眼：到点的响，做完了的收走，定好下一次。重复叫没关系 */
    @Synchronized
    fun run(ctx: Context, now: Long = System.currentTimeMillis()) {
        val st = GuardStore(ctx)
        // 不让发通知时先不算响过：半小时内允许了还能补上
        if (Notifier.allowed(ctx)) {
            val due = look(st, now).due
            for (b in due) {
                st.markBell(b.key, now)
                Notifier.show(ctx, b.id, b.title, b.body, "focus:${b.taskId}")
            }
        }
        val today = ymd(now)
        val sent = st.belled()
        for (k in st.tasks(today) ?: emptyList()) if (k.done && sent.has(keyOf(today, k.id, k.at))) Notifier.clear(ctx, idOf("$today|${k.id}"))
        // 别的提醒（专注结束、番茄钟、复盘、习惯）也搭这个闹钟，睡着的平板才叫得醒
        arm(ctx, listOf(look(st, now).next, Notifier.next(st, now)).filter { it > now }.minOrNull() ?: 0L)
    }

    private fun arm(ctx: Context, at: Long) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(ctx, 1, Intent(ctx, PlanReceiver::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (at <= 0L) { am.cancel(pi); return }
        try {
            if (exact(ctx)) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi) else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    /** 系统让不让一分不差地响。「省电不限制」打开就行；不行的话会晚几分钟 */
    fun exact(ctx: Context) = Build.VERSION.SDK_INT < 31 || (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()

    /** 只留最近 4 天响过的 */
    fun prune(o: JSONObject, now: Long): JSONObject {
        for (k in o.keys().asSequence().toList()) if (now - o.optLong(k) > 4 * DAY) o.remove(k)
        return o
    }
}

/** 闹钟到了、重启了、更新了 App、改了时间：都重新看一眼 */
class PlanReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, i: Intent) {
        try { Notifier.tick(ctx.applicationContext) } catch (_: Throwable) {}
    }
}
