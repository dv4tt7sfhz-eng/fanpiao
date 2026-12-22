package com.benwo.benwo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * 桌面小组件：三条路各一个按钮。没等本我拦、自己点一下就走新路，记成「自己走的」。
 * 最适合现在这个时候的那条路，按钮是亮的。数据都在手机里，不联网。
 */
class BenwoWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, m: AppWidgetManager, ids: IntArray) = update(ctx, m, ids)

    companion object {
        /** 走完一条路、App 里改了设置，或者守护服务每 5 分钟，调一下这个 */
        fun refresh(ctx: Context) {
            try {
                val m = AppWidgetManager.getInstance(ctx) ?: return
                val ids = m.getAppWidgetIds(ComponentName(ctx, BenwoWidget::class.java))
                if (ids.isNotEmpty()) update(ctx, m, ids)
            } catch (_: Throwable) {
            }
        }

        private fun open(ctx: Context): PendingIntent = PendingIntent.getActivity(
            ctx, 1,
            Intent(ctx, MainActivity::class.java).putExtra("route", "now")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        fun update(ctx: Context, m: AppWidgetManager, ids: IntArray) {
            val now = System.currentTimeMillis()
            val sig = RoadStore.sig(GuardStore(ctx), now, GuardService.instance?.switches5() ?: 0)
            val v = RemoteViews(ctx.packageName, R.layout.benwo_widget)
            RoadStore.read(ctx) { s ->
                val best = Roads.recognise(s, sig, now).road
                val self = s.roads.values.sumOf { Roads.week(it, now).optInt(Roads.SELF) }
                v.setTextViewText(R.id.w_line, RoadStore.line(s, sig, Roads.recognise(s, sig, now), now))
                v.setTextViewText(R.id.w_week, if (self > 0) "这周你自己走了 $self 次" else "点一下就开始")
                for ((id, view, code) in listOf(Triple(Roads.TIRED, R.id.w_tired, 11), Triple(Roads.BORED, R.id.w_bored, 12), Triple(Roads.AVOID, R.id.w_avoid, 13))) {
                    val h = s.road(id).h()
                    v.setTextViewText(view, RoadStore.habitName(ctx, h))
                    v.setInt(view, "setBackgroundResource", if (id == best) R.drawable.widget_btn else R.drawable.widget_btn2)
                    v.setTextColor(view, android.graphics.Color.parseColor(if (id == best) "#0D0F11" else "#F1F3F5"))
                    v.setOnClickPendingIntent(view, PendingIntent.getActivity(ctx, code, RoadActivity.selfIntent(ctx, id), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
                }
            }
            v.setOnClickPendingIntent(R.id.w_root, open(ctx))
            m.updateAppWidget(ids, v)
        }
    }
}
