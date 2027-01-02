package com.benwo.benwo

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build
import android.app.Notification

/** 提醒：计划到点、晚上复盘、习惯打卡、专注结束、大五人格该重测了 */
object Notifier {
    private const val CH = "benwo_remind"

    fun allowed(ctx: Context): Boolean =
        Build.VERSION.SDK_INT < 33 || ctx.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    fun show(ctx: Context, id: Int, title: String, text: String, route: String) {
        if (!allowed(ctx)) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CH) == null) {
            nm.createNotificationChannel(NotificationChannel(CH, "本我的提醒", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "计划到点、晚上复盘、习惯打卡、专注结束等提醒"
            })
        }
        val pi = PendingIntent.getActivity(
            ctx, id,
            Intent(ctx, MainActivity::class.java).putExtra("route", route).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, CH) else @Suppress("DEPRECATION") Notification.Builder(ctx)
        // 小图标是湖上的光球，旁边放那张照片；颜色只用钢灰
        b.setColor(0xFF8E959C.toInt()).setLargeIcon(Icon.createWithResource(ctx, R.drawable.lake))
        b.setSmallIcon(R.drawable.ic_stat).setContentTitle(title).setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text)).setAutoCancel(true).setContentIntent(pi)
        nm.notify(id, b.build())
    }

    fun clear(ctx: Context, id: Int) = try { (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id) } catch (_: Throwable) {}

    /** 界面推过来的名单可能是昨天的：哪几天做、哪天做完的，都按今天重新看 */
    private fun onToday(h: org.json.JSONObject, now: java.util.Calendar): Boolean {
        val d = h.optJSONArray("days") ?: return true
        val dow = (now.get(java.util.Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        return (0 until d.length()).any { d.optInt(it) == dow }
    }
    private fun doneToday(h: org.json.JSONObject, today: String) = if (h.has("doneOn")) h.optString("doneOn") == today else h.optBoolean("done")

    /** 下一次要叫的是什么时候（专注结束、番茄钟换段、复盘、习惯）；没有就是 0。给系统闹钟用 */
    fun next(st: GuardStore, now: Long): Long {
        val t = ArrayList<Long>()
        st.config().optJSONObject("session")?.takeIf { !st.ended(it.optString("id")) }?.let { s ->
            t.add(s.optLong("end"))
            st.cyclePhase(s, now)?.let { t.add(it.segmentEnd) }
        }
        fun at(hm: String, days: Int): Long? = RuleEngine.parseHm(hm)?.let { m ->
            java.util.Calendar.getInstance().apply {
                timeInMillis = now; add(java.util.Calendar.DAY_OF_YEAR, days)
                set(java.util.Calendar.HOUR_OF_DAY, m / 60); set(java.util.Calendar.MINUTE, m % 60); set(java.util.Calendar.SECOND, 0); set(java.util.Calendar.MILLISECOND, 0)
            }.timeInMillis
        }
        val r = st.remind()
        val hms = ArrayList<String>().apply { add(r.optString("reviewAt", "21:30")) }
        r.optJSONArray("habits")?.let { a -> for (i in 0 until a.length()) a.optJSONObject(i)?.optString("time")?.let { hms.add(it) } }
        for (x in hms) for (d in 0..1) at(x, d)?.let { t.add(it) }
        return t.filter { it > now }.minOrNull() ?: 0L
    }

    /** 番茄钟：一轮专注完了提醒休息，休息完了提醒回来 */
    private fun cycleNotice(ctx: Context, st: GuardStore, now: Long) {
        val s = st.config().optJSONObject("session") ?: return
        val id = s.optString("id")
        if (id.isEmpty() || st.ended(id) || now < s.optLong("start") || now >= s.optLong("end")) return
        val ph = st.cyclePhase(s, now) ?: return
        val key = "cyc_${id}_${ph.round}_${if (ph.resting) "rest" else "work"}"
        if (!st.cooled(key, 24 * 3_600_000L)) return
        st.mark(key)
        if (!ph.resting && ph.round == 1) return
        val rounds = s.optInt("rounds")
        if (ph.resting) {
            show(ctx, 104, "第 ${ph.round}/$rounds 轮专注完成了", "休息 ${s.optInt("rest")} 分钟：起来走一走、看看远处，让眼睛歇一歇。", "focus")
        } else {
            show(ctx, 104, "回来专注：第 ${ph.round}/$rounds 轮", s.optString("title").ifEmpty { "继续刚才的事" }, "focus")
        }
    }

    /** 专注 / 见面到时间了：发个通知。提前结束的不发 */
    private fun lockEndNotice(ctx: Context, st: GuardStore, now: Long) {
        val s = st.config().optJSONObject("session") ?: return
        val id = s.optString("id")
        val end = s.optLong("end")
        if (id.isEmpty() || st.ended(id) || now < end || now - end > 15 * 60_000L || !st.cooled("lockend_$id", 24 * 3_600_000L)) return
        // 救大脑到点时页面就开着：页面自己会换成三件慢的事
        if (s.optString("kind") == "save" && MainActivity.front) return
        st.mark("lockend_$id")
        Noise.stop()
        val meet = s.optString("kind") == "meet"
        if (s.optString("kind") == "save") { show(ctx, 103, "好了", "回到本我，挑一件慢的事。", "focus"); return }
        show(ctx, 103, if (meet) "见面时间到了" else "专注结束了", if (meet) "回到本我，花 30 秒记下今天聊了什么。" else "回到本我记一下做完了什么，然后起来走一走。", "focus")
    }

    /** 守护服务每分钟叫一次，系统闹钟到点也叫（平板熄屏睡着时服务不走，靠闹钟）：到点就提醒，每件事每天最多一次 */
    @Synchronized
    fun tick(ctx: Context) {
        // 计划里的事有自己的闹钟；有的手机会把闹钟收掉，这里再看一眼
        PlanBell.run(ctx)
        val st = GuardStore(ctx)
        try { cycleNotice(ctx, st, System.currentTimeMillis()); lockEndNotice(ctx, st, System.currentTimeMillis()) } catch (_: Throwable) {}
        val r = st.remind()
        val now = java.util.Calendar.getInstance()
        val hm = "%02d:%02d".format(now.get(java.util.Calendar.HOUR_OF_DAY), now.get(java.util.Calendar.MINUTE))
        val today = GuardStore.today()
        // 晚上复盘
        val at = r.optString("reviewAt", "21:30")
        if (at.isNotEmpty() && hm >= at && r.optString("reviewDone") != today && !st.notifiedToday("review")) {
            st.markNotified("review")
            show(ctx, 101, "今天复盘一下？", "花 2 分钟写下：今天做成了什么、卡在哪、明天第一件事。睡前复盘能帮大脑整理一天的记忆。", "review")
        }
        // 习惯
        val hs = r.optJSONArray("habits")
        if (hs != null) for (i in 0 until hs.length()) {
            val h = hs.optJSONObject(i) ?: continue
            val t = h.optString("time")
            val key = "habit_" + h.optString("id")
            if (t.isNotEmpty() && hm >= t && onToday(h, now) && !doneToday(h, today) && !st.notifiedToday(key)) {
                st.markNotified(key)
                val cue = h.optString("cue")
                show(ctx, 200 + i, "该做「${h.optString("name")}」了", if (cue.isNotEmpty()) "$cue。做不完整也没关系，先做最小的那一步。" else "先做最小的那一步就算数。", "today")
            }
        }
        // 大五人格重测
        val due = r.optString("retestDue")
        if (due.isNotEmpty() && today >= due && !st.notifiedToday("retest")) {
            st.markNotified("retest")
            show(ctx, 102, "可以重新测一次大五人格了", "过了两三个月，看看你练习的那一面有没有变化。", "growth")
        }
    }
}
