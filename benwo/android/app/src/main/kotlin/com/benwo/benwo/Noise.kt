package com.benwo.benwo

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.random.Random

/**
 * 专注时的背景声：实时生成白噪音（沙沙声）、粉噪音（像下雨）、棕噪音（像远处的海浪），不用下载声音文件。
 * 研究结论不一：有的人听着更专心，有的人反而分心，所以默认关闭，自己试了有用再用。
 */
object Noise {
    @Volatile var type = "off"
        private set
    @Volatile private var running = false
    private var thread: Thread? = null

    fun start(t: String, volume: Float = 0.35f) {
        stop()
        if (t !in setOf("white", "pink", "brown")) return
        type = t
        running = true
        thread = Thread({ loop(t, volume.coerceIn(0.05f, 1f)) }, "benwo-noise").apply { isDaemon = true; start() }
    }

    fun stop() {
        running = false
        thread?.join(500)
        thread = null
        type = "off"
    }

    private fun loop(t: String, volume: Float) {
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
        try {
            track.play()
            while (running) {
                for (i in buf.indices) {
                    val w = rnd.nextDouble() * 2 - 1
                    val v = when (t) {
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
                track.write(buf, 0, buf.size)
            }
        } catch (_: Throwable) {
        } finally {
            try { track.stop() } catch (_: Throwable) {}
            track.release()
        }
    }
}
