package com.benwo.benwo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 桌面小组件（「不做手机控」也有）：一眼看到今天完成几个任务、下一个任务、最近的倒数日。
 * 点「专注」直接开始专注下一个任务，点「留白1分钟」去练无聊耐受，点别处打开本我。
 * 数据来自 App 推给守护服务的设置（goal、countdown），不联网。
 * 脑科学：看得见就更会做——把目标放在每天都会看到的地方。
 */
class BenwoWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, m: AppWidgetManager, ids: IntArray) = update(ctx, m, ids)

    companion object {
        /** App 里改了计划、打了卡，或者守护服务每 5 分钟，调一下这个 */
        fun refresh(ctx: Context) {
            try {
                val m = AppWidgetManager.getInstance(ctx) ?: return
                val ids = m.getAppWidgetIds(ComponentName(ctx, BenwoWidget::class.java))
                if (ids.isNotEmpty()) update(ctx, m, ids)
            } catch (_: Throwable) {
            }
        }

        /** 最近的倒数日：「离「四级考试」还有 180 天」 */
        fun countdownText(conf: JSONObject, today: String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())): String {
            val a = conf.optJSONArray("countdowns") ?: return ""
            val f = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            val now = f.parse(today)?.time ?: return ""
            var best: Pair<String, Long>? = null
            for (i in 0 until a.length()) {
                val o = a.optJSONObject(i) ?: continue
                val d = try { f.parse(o.optString("date"))?.time } catch (_: Exception) { null } ?: continue
                // 用向下取整：昨天的日子算 -1 天，不会被当成「今天」
                val days = Math.floorDiv(d - now + 3_600_000L, 86_400_000L)
                if (days < 0) continue
                if (best == null || days < best.second) best = o.optString("title") to days
            }
            val b = best ?: return ""
            return if (b.second == 0L) "今天就是「${b.first}」" else "离「${b.first}」还有 ${b.second} 天"
        }

        private fun open(ctx: Context, route: String, code: Int): PendingIntent = PendingIntent.getActivity(
            ctx, code,
            Intent(ctx, MainActivity::class.java).putExtra("route", route)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        fun update(ctx: Context, m: AppWidgetManager, ids: IntArray) {
            val st = GuardStore(ctx)
            val g = st.goal()
            val total = g.optInt("todayTotal")
            val done = g.optInt("todayDone")
            val next = g.optString("nextTask")
            val v = RemoteViews(ctx.packageName, R.layout.benwo_widget)
            v.setTextViewText(R.id.w_progress, if (total == 0) "" else "今天 $done/$total")
            v.setTextViewText(R.id.w_next, when {
                g.optString("title").isEmpty() -> "还没有目标。打开本我，定一个目标吧。"
                total == 0 -> "今天没有安排任务。"
                next.isEmpty() -> "今天的任务都做完了，休息一下。"
                g.optBoolean("behind") -> "过了时间还没做：$next"
                else -> "下一个：$next"
            })
            v.setTextViewText(R.id.w_count, countdownText(st.config()))
            v.setOnClickPendingIntent(R.id.w_root, open(ctx, "today", 1))
            v.setOnClickPendingIntent(R.id.w_focus, open(ctx, "focusNew", 2))
            v.setOnClickPendingIntent(R.id.w_blank, open(ctx, "blank", 3))
            m.updateAppWidget(ids, v)
        }
    }
}
