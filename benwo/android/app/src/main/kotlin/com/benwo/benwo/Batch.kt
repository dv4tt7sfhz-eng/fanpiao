package com.benwo.benwo

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONObject
import java.util.Calendar

/**
 * 通知攒着给：刷的 App 的通知先收起来，一天三个时间一起给。聊天和电话照常。
 * 通知的标题和内容一概不读、不存，只数条数。
 */
object Batch {
    /** 到点以后放行这么久：系统把收起来的通知重新发出来时，不能又被收走 */
    private const val OPEN_MS = 3 * 60_000L
    private val DEFAULT = listOf(12 * 60 + 30, 18 * 60, 21 * 60)
    private val HM = Regex("(\\d{1,2}):(\\d{2})")
    private val PASS = setOf(
        Notification.CATEGORY_CALL, Notification.CATEGORY_MESSAGE, Notification.CATEGORY_ALARM, Notification.CATEGORY_TRANSPORT,
        Notification.CATEGORY_PROGRESS, Notification.CATEGORY_SERVICE, Notification.CATEGORY_SYSTEM,
    )

    /** 今天数过的通知（只记在内存里），同一条更新好几次只算一次 */
    private val seen = HashSet<Int>()
    private var seenDay = ""

    fun on(conf: JSONObject): Boolean = conf.optJSONObject("batch")?.optBoolean("on") == true

    /** 一天里给通知的时间（从零点起的分钟数） */
    fun slots(conf: JSONObject): List<Int> {
        val a = conf.optJSONObject("batch")?.optJSONArray("at") ?: return DEFAULT
        val out = (0 until a.length()).mapNotNull { i ->
            val m = HM.matchEntire(a.optString(i)) ?: return@mapNotNull null
            val h = m.groupValues[1].toInt()
            val min = m.groupValues[2].toInt()
            if (h < 24 && min < 60) h * 60 + min else null
        }
        return out.distinct().sorted().ifEmpty { DEFAULT }
    }

    /** 某天（0 今天，1 明天，-1 昨天）的这个时间点 */
    private fun at(now: Long, addDays: Int, minutes: Int): Long = Calendar.getInstance().apply {
        timeInMillis = now
        add(Calendar.DAY_OF_YEAR, addDays)
        set(Calendar.HOUR_OF_DAY, minutes / 60)
        set(Calendar.MINUTE, minutes % 60)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    /** 下一个给通知的时刻；今天的都过了就是明天第一个 */
    fun next(slots: List<Int>, now: Long): Long =
        slots.map { at(now, 0, it) }.filter { it > now }.minOrNull() ?: at(now, 1, slots.minOrNull() ?: DEFAULT[0])

    /** 刚过某个时间点：放行。昨天的也看，23:59 的放行要跨过零点 */
    fun open(slots: List<Int>, now: Long): Boolean =
        slots.any { m -> (-1..0).any { d -> now - at(now, d, m) in 0 until OPEN_MS } }

    /** 这条通知要不要攒。scrolls 放在最后才问：别的条件不用查 App 类别 */
    fun hold(
        conf: JSONObject, n: Notification, pkg: String, self: String, clearable: Boolean, now: Long,
        scrolls: () -> Boolean,
    ): Boolean {
        if (!on(conf) || pkg == self || !clearable) return false
        if (n.flags and (Notification.FLAG_FOREGROUND_SERVICE or Notification.FLAG_ONGOING_EVENT) != 0) return false
        if (n.category in PASS) return false
        // 只看有没有这两项，不打开里面的东西：有消息列表的是真人私信，有播放控制的是在听在看
        val x = n.extras
        if (x != null && (x.containsKey(Notification.EXTRA_MESSAGES) || x.containsKey(Notification.EXTRA_MEDIA_SESSION))) return false
        if (open(slots(conf), now)) return false
        return scrolls()
    }

    private fun sp(ctx: Context) = ctx.applicationContext.getSharedPreferences("benwo_guard", Context.MODE_PRIVATE)

    /** 攒了一条：只记今天的总数 */
    @Synchronized
    fun count(ctx: Context, key: String, day: String = GuardStore.today()) {
        if (seenDay != day) {
            seen.clear()
            seenDay = day
        }
        if (!seen.add(key.hashCode())) return
        val p = sp(ctx)
        val k = "batch_$day"
        val e = p.edit().putInt(k, p.getInt(k, 0) + 1)
        p.all.keys.filter { it.startsWith("batch_") && it != k }.forEach { e.remove(it) }
        e.apply()
    }

    fun today(ctx: Context, day: String = GuardStore.today()): Int = sp(ctx).getInt("batch_$day", 0)

    /** 给界面：今天攒了几条、下一次几点给 */
    fun status(ctx: Context, now: Long = System.currentTimeMillis()): JSONObject {
        val conf = GuardStore(ctx).config()
        val next = if (!on(conf)) "" else {
            val c = Calendar.getInstance().apply { timeInMillis = next(slots(conf), now) }
            "%02d:%02d".format(c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE))
        }
        return JSONObject().put("today", today(ctx)).put("next", next)
    }

    // 收起来的通知该几点回来：编号 → 时刻。系统有时晚很多才发回来（关过机、被省电拖住），认得出就放行一次
    private const val DUE = "batchdue"

    private fun dues(ctx: Context) = try { JSONObject(sp(ctx).getString(DUE, "{}") ?: "{}") } catch (_: Exception) { JSONObject() }

    @Synchronized
    fun promise(ctx: Context, key: String, at: Long, now: Long) {
        val d = dues(ctx)
        // 两天前就该回来的，不会再来了
        d.keys().asSequence().toList().forEach { if (now - d.optLong(it) > 2 * 86_400_000L) d.remove(it) }
        if (d.length() < 400) d.put("${key.hashCode()}", at)
        sp(ctx).edit().putString(DUE, d.toString()).apply()
    }

    /** 是不是到点回来的那条。是就放行，并且忘掉它：同一个编号下次来的是新通知 */
    @Synchronized
    fun back(ctx: Context, key: String, now: Long): Boolean {
        val d = dues(ctx)
        val k = "${key.hashCode()}"
        // 系统可能早几秒发回来
        if (!d.has(k) || now < d.optLong(k) - 5_000L) return false
        d.remove(k)
        sp(ctx).edit().putString(DUE, d.toString()).apply()
        return true
    }

    /** 只给测试用：当作进程刚启动 */
    @Synchronized
    fun forget() {
        seen.clear()
        seenDay = ""
    }

    fun granted(ctx: Context): Boolean {
        val s = Settings.Secure.getString(ctx.contentResolver, "enabled_notification_listeners") ?: return false
        val cn = ComponentName(ctx, BatchService::class.java)
        return s.split(':').any {
            it.equals(cn.flattenToString(), ignoreCase = true) || it.equals(cn.flattenToShortString(), ignoreCase = true)
        }
    }
}

/** 通知使用权：新通知来了，该攒的让系统先收起来，到点系统自己再发出来 */
class BatchService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        // 安卓 8 以前没有「过一会儿再发」
        if (sbn == null || Build.VERSION.SDK_INT < 26) return
        try {
            handle(sbn, System.currentTimeMillis()) { key, ms -> snoozeNotification(key, ms) }
        } catch (_: Throwable) {
            // 出错就让通知照常响
        }
    }

    /** 系统有时自己断开（进程被清过）：请它接回来，不然通知就不再攒了 */
    override fun onListenerDisconnected() {
        try { requestRebind(ComponentName(this, BatchService::class.java)) } catch (_: Throwable) {}
    }

    /** 和系统分开，方便测试 */
    fun handle(sbn: StatusBarNotification, now: Long, snooze: (String, Long) -> Unit) {
        val st = GuardStore(this)
        val conf = st.config()
        val n = sbn.notification
        if (!Batch.hold(conf, n, sbn.packageName, packageName, sbn.isClearable, now) { st.scrolls(sbn.packageName, conf) }) return
        if (Batch.back(this, sbn.key, now)) return
        val at = Batch.next(Batch.slots(conf), now)
        Batch.promise(this, sbn.key, at, now)
        snooze(sbn.key, at - now)
        // 一组通知的「总条目」跟着收起来，但它不算一条
        if (n.flags and Notification.FLAG_GROUP_SUMMARY == 0) Batch.count(this, sbn.key)
    }
}
