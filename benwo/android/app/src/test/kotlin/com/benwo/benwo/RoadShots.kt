package com.benwo.benwo

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import org.junit.Assume
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.shadows.ShadowLooper
import java.io.File
import java.time.Duration

/** 把换路页每一屏画成图片，给人看样子用（平时不跑：设了环境变量 ROAD_SHOTS 才跑） */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w400dp-h860dp-xhdpi")
class RoadShots {
    private val dir = System.getenv("ROAD_SHOTS") ?: ""

    private fun views(v: View): List<View> = listOf(v) + if (v is ViewGroup) (0 until v.childCount).flatMap { views(v.getChildAt(it)) } else emptyList()

    @Test
    fun shots() {
        Assume.assumeTrue(dir.isNotEmpty())
        File(dir).mkdirs()
        val ctx: Context = RuntimeEnvironment.getApplication()
        // 测试环境里没有打包好的图，直接从项目里读
        val f = RoadActivity::class.java.getDeclaredField("art").apply { isAccessible = true }
        @Suppress("UNCHECKED_CAST") val art = f.get(null) as HashMap<String, Bitmap?>
        // 只解这一屏要的那张，缩一半，省内存
        fun pictures(road: String, wide: Boolean) {
            val n = road + if (wide) "_w" else ""
            art["trip/$n"] = BitmapFactory.decodeFile("../../assets/trip/$n.webp", BitmapFactory.Options().apply { inSampleSize = 2 })
        }
        RoadActivity.fast = true
        fun set(stage: Int) = RoadStore.edit(ctx) { s ->
            val now = System.currentTimeMillis()
            s.started = now - 20 * Roads.DAY; s.buildAt = now - 17 * Roads.DAY; s.checked = true; s.tightenAt = now
            s.roads.values.forEach { it.stage = stage; it.stageAt = now - 2 * Roads.DAY; it.amount = 1 }
            s.road(Roads.BORED).hits.clear()
            repeat(3) { i -> s.road(Roads.BORED).hits.add(Roads.Hit(now - (9 - i) * Roads.HOUR, Roads.OLD, "x", if (i < 2) 0 else 2)) }
        }
        fun shot(name: String, mode: String, road: String, stage: Int = Roads.BUILD, unsure: Boolean = false, wait: Long = 0, slow: Boolean = false, tap: List<String> = emptyList(), land: Boolean = false) {
            set(stage)
            RuntimeEnvironment.setQualifiers(if (land) "w1280dp-h800dp-land-mdpi" else "w400dp-h860dp-port-xhdpi")
            val (w, hh) = if (land) 1280 to 800 else 800 to 1720
            pictures(road, land)
            RoadActivity.fast = !slow
            org.robolectric.shadows.ShadowChoreographer.setPaused(slow)
            val c = Robolectric.buildActivity(RoadActivity::class.java, Intent(ctx, RoadActivity::class.java).putExtra("mode", mode).putExtra("road", road)
                .putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("unsure", unsure)).setup()
            if (!slow) ShadowLooper.shadowMainLooper().idle()
            val a = c.get()
            for (t in tap) {
                views(a.window.decorView).first { it.isClickable && (it.contentDescription == t || (it as? TextView)?.text?.toString()?.startsWith(t) == true) }.performClick()
                ShadowLooper.shadowMainLooper().idle()
            }
            if (wait > 0) ShadowLooper.shadowMainLooper().idleFor(Duration.ofMillis(wait))
            // 测试里没有显卡：垫上静止的图看排版
            val st = RoadActivity::class.java.getDeclaredField("stage").apply { isAccessible = true }.get(a)
            if (st != null) RoadActivity::class.java.declaredMethods.first { it.name == "still" }.apply { isAccessible = true }.invoke(a, st)
            val d = a.window.decorView
            val b = Bitmap.createBitmap(w, hh, Bitmap.Config.ARGB_8888)
            d.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(hh, View.MeasureSpec.EXACTLY))
            d.layout(0, 0, w, hh)
            d.draw(Canvas(b))
            File(dir, "$name.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
            if (!a.isDestroyed) c.pause().stop().destroy()
        }
        // 小组件（手机 4×2、平板宽的、拉到最矮）和锁机页
        fun save(name: String, v: View, w: Int, hh: Int) {
            v.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(hh, View.MeasureSpec.EXACTLY))
            v.layout(0, 0, w, hh)
            val b = Bitmap.createBitmap(w, hh, Bitmap.Config.ARGB_8888)
            v.draw(Canvas(b).apply { drawColor(0xFF3A4652.toInt()) })
            File(dir, "$name.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
        set(Roads.BUILD)
        android.provider.Settings.Secure.putString(ctx.contentResolver, android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES, "com.benwo.benwo/.GuardService")
        val wm = android.appwidget.AppWidgetManager.getInstance(ctx)
        val id = org.robolectric.Shadows.shadowOf(wm).createWidget(BenwoWidget::class.java, R.layout.benwo_widget)
        for ((n, w, hh) in listOf(Triple("w_phone", 340, 160), Triple("w_wide", 560, 200), Triple("w_low", 250, 110))) {
            wm.updateAppWidgetOptions(id, android.os.Bundle().apply { putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, hh) })
            BenwoWidget.refresh(ctx)
            save(n, org.robolectric.Shadows.shadowOf(wm).getViewFor(id), w * 2, hh * 2)
        }
        for (t in listOf("steel", "pill")) art["lamp/$t"] = BitmapFactory.decodeFile("../../assets/lamp/$t.webp")
        val lock = org.json.JSONObject().put("id", "a").put("kind", "focus").put("title", "背单词").put("until", System.currentTimeMillis() + 1_500_000L)
        for ((n, k) in listOf("x_lock" to "lock", "x_adult" to "adult")) for (land in listOf(false, true)) {
            RuntimeEnvironment.setQualifiers(if (land) "w1280dp-h800dp-land-mdpi" else "w400dp-h860dp-port-xhdpi")
            val c = Robolectric.buildActivity(InterceptActivity::class.java, Intent(ctx, InterceptActivity::class.java).putExtra("pkg", "com.ss.android.ugc.aweme").putExtra("kind", k).putExtra("lock", lock.toString())).setup()
            save(n + if (land) "_land" else "", c.get().window.decorView, if (land) 1280 else 800, if (land) 800 else 1720)
            c.pause().stop().destroy()
        }

        shot("1_breathe", "gate", Roads.BORED, slow = true, wait = 900)
        shot("2_tired", "gate", Roads.TIRED)
        shot("3_bored", "gate", Roads.BORED)
        shot("4_avoid", "gate", Roads.AVOID)
        shot("5_firm", "gate", Roads.BORED, Roads.FIRM)
        shot("6_hold", "gate", Roads.TIRED, Roads.HOLD)
        shot("7_which", "gate", Roads.AVOID, unsure = true)
        shot("8_rain", "self", Roads.TIRED, wait = 3000)
        shot("9_read", "self", Roads.BORED)
        shot("a_start", "self", Roads.AVOID, wait = 3000)
        shot("b_after", "gate", Roads.BORED, tap = listOf("开始", "下一页", "就读到这里"))
        shot("c_worth", "worth", Roads.BORED)
        shot("d_why", "gate", Roads.BORED, tap = listOf("为什么"))
        shot("e_land_breathe", "gate", Roads.BORED, slow = true, wait = 900, land = true)
        shot("f_land_ask", "gate", Roads.BORED, land = true)
        shot("g_land_rain", "self", Roads.TIRED, wait = 3000, land = true)
        shot("h_land_read", "self", Roads.BORED, land = true)
        shot("i_land_start", "self", Roads.AVOID, wait = 3000, land = true)
        RoadActivity.fast = false
    }
}
