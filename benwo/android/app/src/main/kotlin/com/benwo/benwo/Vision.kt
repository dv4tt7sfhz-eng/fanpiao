package com.benwo.benwo

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import org.tensorflow.lite.Interpreter
import java.io.ByteArrayOutputStream
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.channels.FileChannel

/**
 * 看画面：本地的色情图片识别小模型（Marqo/nsfw-image-detection-384，Apache-2.0，转成 TFLite，约 6MB）。
 * 截图只在内存里用，算完就丢，不保存、不上传。
 */
object Vision {
    private const val SIZE = 384
    private var interp: Interpreter? = null
    private var input: ByteBuffer? = null
    private val pixels = IntArray(SIZE * SIZE)
    private val lock = Any()

    private fun ensure(ctx: Context): Interpreter {
        interp?.let { return it }
        val fd = ctx.assets.openFd("nsfw.tflite")
        val buf = FileInputStream(fd.fileDescriptor).channel.map(FileChannel.MapMode.READ_ONLY, fd.startOffset, fd.declaredLength)
        val i = Interpreter(buf, Interpreter.Options().setNumThreads(2))
        interp = i
        input = ByteBuffer.allocateDirect(4 * SIZE * SIZE * 3).order(ByteOrder.nativeOrder())
        return i
    }

    /** 返回 0~1：画面是色情内容的可能性 */
    fun nsfwScore(ctx: Context, src: Bitmap): Float = synchronized(lock) {
        val i = ensure(ctx)
        val b = Bitmap.createScaledBitmap(src, SIZE, SIZE, true)
        b.getPixels(pixels, 0, SIZE, 0, 0, SIZE, SIZE)
        if (b !== src) b.recycle()
        val inp = input!!
        inp.rewind()
        for (p in pixels) {
            inp.putFloat(((p shr 16) and 0xFF) / 255f)
            inp.putFloat(((p shr 8) and 0xFF) / 255f)
            inp.putFloat((p and 0xFF) / 255f)
        }
        inp.rewind()
        val out = Array(1) { FloatArray(2) }
        i.run(inp, out)
        out[0][0] // [NSFW, SFW]
    }

    /** 缩小成 JPEG，给本地大脑看（长边不超过 maxSide） */
    /** 画面里有多少是纯黑的（0~1）。无痕窗口、受保护的页面截图时是一片黑 */
    fun darkRatio(src: Bitmap): Float {
        val w = 27
        val h = 48
        val b = Bitmap.createScaledBitmap(src, w, h, false)
        val px = IntArray(w * h)
        b.getPixels(px, 0, w, 0, 0, w, h)
        if (b != src) b.recycle()
        var dark = 0
        for (c in px) {
            val r = (c shr 16) and 0xFF
            val g = (c shr 8) and 0xFF
            val bl = c and 0xFF
            if (r < 10 && g < 10 && bl < 10) dark++
        }
        return dark.toFloat() / px.size
    }

    fun jpeg(src: Bitmap, maxSide: Int = 768, quality: Int = 70): ByteArray {
        val s = maxSide.toFloat() / maxOf(src.width, src.height)
        val w = (src.width * minOf(1f, s)).toInt().coerceAtLeast(1)
        val h = (src.height * minOf(1f, s)).toInt().coerceAtLeast(1)
        val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        Canvas(b).drawBitmap(src, Rect(0, 0, src.width, src.height), Rect(0, 0, w, h), Paint(Paint.FILTER_BITMAP_FLAG))
        val o = ByteArrayOutputStream()
        b.compress(Bitmap.CompressFormat.JPEG, quality, o)
        b.recycle()
        return o.toByteArray()
    }

    fun close() = synchronized(lock) {
        interp?.close()
        interp = null
    }
}
