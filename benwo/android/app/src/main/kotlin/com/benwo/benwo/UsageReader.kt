package com.benwo.benwo

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Process
import android.provider.AlarmClock
import android.provider.Telephony
import android.telecom.TelecomManager
import android.view.inputmethod.InputMethodManager
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * 「使用情况访问权限」：系统记录的精确屏幕使用时间（每个 App 用了多久、拿起手机几次）。
 * 只在手机上统计，给报告页用。
 */
object UsageReader {
    fun granted(ctx: Context): Boolean {
        val ops = ctx.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= 29)
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), ctx.packageName)
        else @Suppress("DEPRECATION") ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), ctx.packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun dayStart(daysAgo: Int): Long {
        val c = Calendar.getInstance()
        c.add(Calendar.DAY_OF_YEAR, -daysAgo)
        c.set(Calendar.HOUR_OF_DAY, 0); c.set(Calendar.MINUTE, 0); c.set(Calendar.SECOND, 0); c.set(Calendar.MILLISECOND, 0)
        return c.timeInMillis
    }

    /** 最近 days 天，每天：总时长（分钟）、拿起次数、用得最多的 App */
    fun daily(ctx: Context, days: Int): JSONObject {
        if (!granted(ctx)) return JSONObject().put("granted", false)
        val usm = ctx.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val st = GuardStore(ctx)
        val out = JSONArray()
        val ignore = Essentials.launchers(ctx) + setOf(ctx.packageName, "com.android.systemui", "android")
        for (d in days - 1 downTo 0) {
            val from = dayStart(d)
            val to = if (d == 0) System.currentTimeMillis() else dayStart(d - 1)
            val ev = usm.queryEvents(from - 3 * 3_600_000L, to)
            val e = UsageEvents.Event()
            val per = HashMap<String, Long>()
            var cur: String? = null
            var curStart = 0L
            var pickups = 0
            fun close(t: Long) {
                val p = cur ?: return
                val s = maxOf(curStart, from)
                if (t > s) per[p] = (per[p] ?: 0L) + (t - s)
                cur = null
            }
            while (ev.hasNextEvent()) {
                ev.getNextEvent(e)
                val t = e.timeStamp
                when (e.eventType) {
                    UsageEvents.Event.ACTIVITY_RESUMED -> {
                        if (cur != e.packageName) { close(t); cur = e.packageName; curStart = t }
                    }
                    UsageEvents.Event.ACTIVITY_PAUSED -> if (cur == e.packageName) close(t)
                    UsageEvents.Event.SCREEN_NON_INTERACTIVE -> close(t)
                    UsageEvents.Event.KEYGUARD_HIDDEN -> if (t >= from) pickups++
                }
            }
            close(to)
            per.keys.removeAll(ignore)
            val total = per.values.sum()
            val top = JSONArray()
            per.entries.sortedByDescending { it.value }.take(12).forEach {
                top.put(JSONObject().put("pkg", it.key).put("label", st.label(it.key).let { l -> if (l == it.key) appLabel(ctx, it.key) else l })
                    .put("min", (it.value / 60_000L).toInt()).put("cat", Classifier.categoryOf(it.key)))
            }
            val c = Calendar.getInstance().apply { timeInMillis = from }
            out.put(JSONObject()
                .put("date", "%04d-%02d-%02d".format(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH)))
                .put("total", (total / 60_000L).toInt()).put("pickups", pickups).put("top", top))
        }
        return JSONObject().put("granted", true).put("days", out)
    }

    /** 最近几天，一天里哪几个小时刷得最多（系统只留几天的记录）：{granted, peaks:[{h, min}]} */
    fun peaks(ctx: Context, days: Int = 7): JSONObject {
        if (!granted(ctx)) return JSONObject().put("granted", false).put("peaks", JSONArray())
        val usm = ctx.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val from = dayStart(days)
        val to = dayStart(0)
        val ms = LongArray(24)
        val seen = HashSet<Long>()
        val ev = usm.queryEvents(from, to)
        val e = UsageEvents.Event()
        var start = 0L
        fun close(t: Long) {
            var a = start
            start = 0L
            if (a == 0L) return
            // 跨过整点的分到各自的小时里
            while (a < t) {
                val c = Calendar.getInstance().apply { timeInMillis = a }
                val next = a - (a % 3_600_000L) + 3_600_000L
                val b = minOf(t, next)
                ms[c.get(Calendar.HOUR_OF_DAY)] += b - a
                seen.add(a / 86_400_000L)
                a = b
            }
        }
        while (ev.hasNextEvent()) {
            ev.getNextEvent(e)
            when (e.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED -> { close(e.timeStamp); if (Classifier.categoryOf(e.packageName) in setOf("shortvideo", "feed", "video", "game")) start = e.timeStamp }
                UsageEvents.Event.ACTIVITY_PAUSED, UsageEvents.Event.SCREEN_NON_INTERACTIVE -> close(e.timeStamp)
            }
        }
        val n = maxOf(1, seen.size)
        val out = JSONArray()
        ms.indices.sortedByDescending { ms[it] }.take(3).filter { ms[it] / n >= 60_000L }.forEach { out.put(JSONObject().put("h", it).put("min", (ms[it] / n / 60_000L).toInt())) }
        return JSONObject().put("granted", true).put("peaks", out)
    }

    // 界面和后台线程都会来问
    private val labels = java.util.concurrent.ConcurrentHashMap<String, String>()
    fun appLabel(ctx: Context, p: String): String = labels.getOrPut(p) {
        try { ctx.packageManager.getApplicationLabel(ctx.packageManager.getApplicationInfo(p, 0)).toString() } catch (_: Exception) { p }
    }
}

/** 锁机时永远可以用的 App：电话、短信、闹钟、桌面、输入法、本我自己 */
object Essentials {
    private var cache: Set<String> = emptySet()
    private var at = 0L

    fun launchers(ctx: Context): Set<String> =
        ctx.packageManager.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)
            .map { it.activityInfo.packageName }.toSet()

    fun of(ctx: Context): Set<String> {
        if (System.currentTimeMillis() - at < 600_000L && cache.isNotEmpty()) return cache
        val s = HashSet<String>()
        s.add(ctx.packageName)
        s.addAll(launchers(ctx))
        s.addAll(listOf("android", "com.android.systemui", "com.android.phone", "com.android.server.telecom", "com.android.incallui",
            "com.android.emergency", "com.google.android.dialer", "com.android.dialer", "com.android.contacts"))
        try { (ctx.getSystemService(Context.TELECOM_SERVICE) as TelecomManager).defaultDialerPackage?.let { s.add(it) } } catch (_: Exception) {}
        try { Telephony.Sms.getDefaultSmsPackage(ctx)?.let { s.add(it) } } catch (_: Exception) {}
        try {
            ctx.packageManager.queryIntentActivities(Intent(AlarmClock.ACTION_SHOW_ALARMS), 0).forEach { s.add(it.activityInfo.packageName) }
        } catch (_: Exception) {}
        try {
            (ctx.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager).enabledInputMethodList.forEach { s.add(it.packageName) }
        } catch (_: Exception) {}
        cache = s
        at = System.currentTimeMillis()
        return s
    }
}
