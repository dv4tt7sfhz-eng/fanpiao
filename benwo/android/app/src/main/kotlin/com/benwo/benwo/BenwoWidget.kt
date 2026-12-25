package com.benwo.benwo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Bundle
import android.widget.RemoteViews

/**
 * 桌面小组件：三条路各一个按钮。没等本我拦、自己点一下就走新路，记成「自己走的」。
 * 最适合现在这个时候的那条路，按钮是亮的。数据都在手机里，不联网。
 */
class BenwoWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, m: AppWidgetManager, ids: IntArray) = update(ctx, m, ids)

    /** 拉大拉小以后，画面按新的样子重新裁 */
    override fun onAppWidgetOptionsChanged(ctx: Context, m: AppWidgetManager, id: Int, o: Bundle) = update(ctx, m, intArrayOf(id))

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

        /** 这条路的画面：裁成小组件的形状，下面暗一点好看清字，四个角修圆 */
        private fun picture(ctx: Context, road: String, w: Int, h: Int): Bitmap? = try {
            val src = ctx.assets.open("flutter_assets/assets/scene/${road}_w.webp").use {
                BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = 2 })
            }!!
            val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val c = Canvas(out)
            val k = maxOf(w / src.width.toFloat(), h / src.height.toFloat())
            val p = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            p.shader = BitmapShader(src, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply { setScale(k, k); postTranslate((w - src.width * k) / 2, (h - src.height * k) * 0.42f) })
            }
            val box = RectF(0f, 0f, w.toFloat(), h.toFloat())
            val r = 26f * w / 320f
            c.drawRoundRect(box, r, r, p)
            p.shader = LinearGradient(0f, 0f, 0f, h.toFloat(), intArrayOf(0x260B0C0E, 0x660B0C0E, 0xD90B0C0E.toInt()), floatArrayOf(0f, 0.4f, 1f), Shader.TileMode.CLAMP)
            c.drawRoundRect(box, r, r, p)
            out
        } catch (_: Throwable) {
            null
        }

        fun update(ctx: Context, m: AppWidgetManager, ids: IntArray) {
            for (id in ids) one(ctx, m, id)
        }

        private fun one(ctx: Context, m: AppWidgetManager, wid: Int) {
            val now = System.currentTimeMillis()
            val sig = RoadStore.sig(GuardStore(ctx), now, GuardService.instance?.switches5() ?: 0)
            val v = RemoteViews(ctx.packageName, R.layout.benwo_widget)
            RoadStore.read(ctx) { s ->
                val best = Roads.recognise(s, sig, now).road
                val self = s.roads.values.sumOf { Roads.week(it, now).optInt(Roads.SELF) }
                v.setTextViewText(R.id.w_line, RoadStore.line(s, sig, Roads.recognise(s, sig, now), now))
                v.setTextViewText(R.id.w_week, if (self > 0) "这周你自己走了 $self 次" else "点一下就开始")
                val o = m.getAppWidgetOptions(wid)
                // 手机竖着拿：宽是 MIN_WIDTH，高是 MAX_HEIGHT
                val a = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
                val b = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
                val ratio = if (a > 0 && b > 0) (b.toFloat() / a).coerceIn(0.25f, 1.6f) else 0.45f
                picture(ctx, best, 720, (720 * ratio).toInt())?.let { v.setImageViewBitmap(R.id.w_pic, it) }
                for ((id, view, code) in listOf(Triple(Roads.TIRED, R.id.w_tired, 11), Triple(Roads.BORED, R.id.w_bored, 12), Triple(Roads.AVOID, R.id.w_avoid, 13))) {
                    val h = s.road(id).h()
                    v.setTextViewText(view, RoadStore.habitName(ctx, h))
                    v.setInt(view, "setBackgroundResource", if (id == best) R.drawable.widget_btn else R.drawable.widget_btn2)
                    v.setTextColor(view, android.graphics.Color.parseColor(if (id == best) "#0D0F11" else "#F1F3F5"))
                    v.setOnClickPendingIntent(view, PendingIntent.getActivity(ctx, code, RoadActivity.selfIntent(ctx, id), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
                }
            }
            v.setOnClickPendingIntent(R.id.w_root, open(ctx))
            m.updateAppWidget(wid, v)
        }
    }
}
