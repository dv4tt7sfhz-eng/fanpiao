package com.benwo.benwo

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import java.util.concurrent.CopyOnWriteArrayList

/** 手机倾斜，-1 到 1。拿着的姿势慢慢当成「正」 */
object Tilt : SensorEventListener {
    @Volatile var x = 0f
        private set
    @Volatile var y = 0f
        private set
    private var users = 0
    private var zx = Float.NaN
    private var zy = 0f
    val listeners = CopyOnWriteArrayList<(Float, Float) -> Unit>()

    @Synchronized fun use(ctx: Context, on: Boolean) {
        users = maxOf(0, users + if (on) 1 else -1)
        val sm = ctx.applicationContext.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        if (users == 1 && on) {
            zx = Float.NaN
            sm.getDefaultSensor(Sensor.TYPE_GRAVITY)?.let { sm.registerListener(this, it, SensorManager.SENSOR_DELAY_UI) }
        } else if (users == 0) sm.unregisterListener(this)
    }

    override fun onSensorChanged(e: SensorEvent) {
        val a = -e.values[0] / 9.8f
        val b = e.values[1] / 9.8f
        if (zx.isNaN()) { zx = a; zy = b }
        zx += (a - zx) * 0.012f
        zy += (b - zy) * 0.012f
        x = ((a - zx) * 2.4f).coerceIn(-1f, 1f)
        y = ((b - zy) * 2.4f).coerceIn(-1f, 1f)
        for (l in listeners) l(x, y)
    }

    override fun onAccuracyChanged(s: Sensor?, a: Int) {}
}
