package com.benwo.benwo

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.random.Random

/**
 * 背景声：实时生成雨声、白噪音（沙沙声）、粉噪音、棕噪音（像远处的海浪），不用下载声音文件。
 * 研究结论不一：有的人听着更专心，有的人反而分心，所以默认关闭，自己试了有用再用。
 */
object Noise {
    @Volatile var type = "off"
        private set
    /** 每放一次一个：上一条线程停得慢时，不会被下一次重新叫醒 */
    private class Turn { @Volatile var on = true }
    private var turn: Turn? = null
    private var thread: Thread? = null

    fun start(t: String, volume: Float = 0.35f) {
        stop()
        if (t !in setOf("rain", "white", "pink", "brown")) return
        type = t
        val me = Turn().also { turn = it }
        thread = Thread({
            // 开不出声音通道、换耳机时断了：再试两次，还不行就安静，不能让整个 App 崩掉
            for (i in 0..2) if (me.on) try { if (i > 0) Thread.sleep(300); loop(t, volume.coerceIn(0.05f, 1f), me) } catch (_: Throwable) {}
            if (me.on) type = "off"
        }, "benwo-noise").apply { isDaemon = true; start() }
    }

    fun stop() {
        turn?.on = false
        thread?.join(500)
        thread = null
        type = "off"
    }

    private fun loop(t: String, volume: Float, me: Turn) {
        val rate = 44100
        val min = AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val track = AudioTrack.Builder()
            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            .setAudioFormat(AudioFormat.Builder().setSampleRate(rate).setEncoding(AudioFormat.ENCODING_PCM_16BIT).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
            .setBufferSizeInBytes(maxOf(min, rate)) // 大约半秒
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()
        val buf = ShortArray(2048)
        val rnd = Random(System.nanoTime())
        // 粉噪音的滤波器（Paul Kellet 的经济版），棕噪音是带泄漏的积分
        var b0 = 0.0; var b1 = 0.0; var b2 = 0.0
        var brown = 0.0
        var fade = 0.0
        val rain = if (t == "rain") Rain(rate, rnd) else null
        try {
            track.play()
            while (me.on) {
                for (i in buf.indices) {
                    val w = rnd.nextDouble() * 2 - 1
                    val v = when (t) {
                        "rain" -> rain!!.next(w)
                        "pink" -> {
                            b0 = 0.99765 * b0 + w * 0.0990460
                            b1 = 0.96300 * b1 + w * 0.2965164
                            b2 = 0.57000 * b2 + w * 1.0526913
                            (b0 + b1 + b2 + w * 0.1848) * 0.2
                        }
                        "brown" -> {
                            brown = (brown + w * 0.02) * 0.998
                            brown * 3.5
                        }
                        else -> w * 0.5
                    }
                    if (fade < 1.0) fade += 1.0 / (rate * 2) // 两秒慢慢变响，不吓人
                    buf[i] = (v.coerceIn(-1.0, 1.0) * volume * fade * Short.MAX_VALUE).toInt().toShort()
                }
                // 声音通道坏了：不空转，出去重开
                if (track.write(buf, 0, buf.size) < 0) break
            }
        } catch (_: Throwable) {
        } finally {
            try { track.stop() } catch (_: Throwable) {}
            track.release()
        }
    }
}

/** 雨声：远处一片沙沙的底，慢慢变大变小；近处一颗颗雨滴，高低、轻重都不一样 */
class Rain(private val rate: Int, private val rnd: Random) {
    private var b0 = 0.0
    private var b1 = 0.0
    private var b2 = 0.0
    private var low = 0.0
    private var gust = 0.8
    private var aim = 0.8
    private var left = 0

    private val n = 14
    private val amp = DoubleArray(n)
    private val dec = DoubleArray(n)
    private val ph = DoubleArray(n)
    private val step = DoubleArray(n)

    fun next(w: Double): Double {
        b0 = 0.99765 * b0 + w * 0.0990460
        b1 = 0.96300 * b1 + w * 0.2965164
        b2 = 0.57000 * b2 + w * 1.0526913
        val pink = (b0 + b1 + b2 + w * 0.1848) * 0.2
        // 去掉太低的轰隆声
        low += (pink - low) * 0.03
        if (--left <= 0) { left = rate * (3 + rnd.nextInt(5)); aim = 0.55 + rnd.nextDouble() * 0.45 }
        gust += (aim - gust) * (1.0 / (rate * 2.5))
        var v = (pink - low) * 0.85 * gust
        // 平均每秒 55 颗
        if (rnd.nextDouble() < 55.0 / rate) {
            val k = amp.indices.minByOrNull { amp[it] } ?: 0
            val r = rnd.nextDouble()
            amp[k] = 0.07 + 0.5 * r * r * r
            dec[k] = Math.exp(-1.0 / (rate * (0.0025 + 0.009 * rnd.nextDouble())))
            ph[k] = 0.0
            step[k] = 2 * Math.PI * (700 + 3800 * rnd.nextDouble()) / rate
        }
        for (k in 0 until n) if (amp[k] > 0.0005) {
            v += Math.sin(ph[k]) * amp[k] * gust
            ph[k] += step[k]
            amp[k] *= dec[k]
        }
        // 几颗大雨滴撞在一起时，轻轻压住，不破音
        return Math.tanh(v * 0.8)
    }
}
