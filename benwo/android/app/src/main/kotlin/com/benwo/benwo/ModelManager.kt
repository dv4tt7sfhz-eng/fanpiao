package com.benwo.benwo

import android.app.ActivityManager
import android.app.DownloadManager
import android.content.Context
import android.net.Uri
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.math.roundToInt

/**
 * 本地大脑的模型：Gemma 4 E4B（最强）和 E2B（更快）。
 * 用系统的下载管理器下载到 App 自己的文件夹（断网能续传、通知栏有进度），默认只用 Wi-Fi。
 * 国内默认走魔搭社区（ModelScope），也可以换成 HF 镜像站或 Hugging Face。
 */
object ModelManager {
    class Model(
        val id: String, val name: String, val file: String, val repo: String,
        val sizes: Map<String, Long>, val minRamGb: Int, val goodRamGb: Int, val desc: String,
    )

    val models = listOf(
        Model(
            "e4b", "Gemma 4 E4B（最强）", "gemma-4-E4B-it.litertlm", "litert-community/gemma-4-E4B-it-litert-lm",
            mapOf("ms" to 3659530240L, "hf" to 3486040064L), 8, 12,
            "谷歌 2026 年的手机端模型，能看截图，判断最准。建议 12GB 以上运行内存的手机。",
        ),
        Model(
            "e2b", "Gemma 4 E2B（更快）", "gemma-4-E2B-it.litertlm", "litert-community/gemma-4-E2B-it-litert-lm",
            mapOf("ms" to 2588147712L, "hf" to 2481831936L), 6, 8,
            "同一家的小号，速度大约快 3 倍，8GB 运行内存的手机也能跑。",
        ),
    )

    val sources = linkedMapOf("ms" to "魔搭社区（国内，推荐）", "hfm" to "HF 镜像站（国内）", "hf" to "Hugging Face（要能上外网）")

    fun model(id: String) = models.firstOrNull { it.id == id }

    fun url(m: Model, src: String) = when (src) {
        "hfm" -> "https://hf-mirror.com/${m.repo}/resolve/main/${m.file}"
        "hf" -> "https://huggingface.co/${m.repo}/resolve/main/${m.file}"
        else -> "https://www.modelscope.cn/models/${m.repo}/resolve/master/${m.file}"
    }

    fun dir(ctx: Context): File = File(ctx.getExternalFilesDir(null) ?: ctx.filesDir, "models").apply { mkdirs() }
    fun file(ctx: Context, id: String): File = File(dir(ctx), model(id)?.file ?: "$id.litertlm")
    private fun part(ctx: Context, id: String): File = File(dir(ctx), (model(id)?.file ?: id) + ".download")

    /** 手机运行内存（GB），比如 8GB 的手机会显示 8 */
    fun ramGb(ctx: Context): Int {
        val mi = ActivityManager.MemoryInfo()
        (ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).getMemoryInfo(mi)
        val g = mi.totalMem / 1_000_000_000.0
        val steps = intArrayOf(2, 3, 4, 6, 8, 12, 16, 18, 24, 32)
        return steps.firstOrNull { g <= it + 0.3 } ?: g.roundToInt()
    }

    fun recommended(ctx: Context): String {
        val r = ramGb(ctx)
        return when {
            r >= 12 -> "e4b"
            r >= 6 -> "e2b"
            else -> "none"
        }
    }

    fun isDownloaded(ctx: Context, id: String): Boolean {
        val m = model(id) ?: return false
        val f = file(ctx, id)
        return f.exists() && f.length() in m.sizes.values
    }

    private fun sp(ctx: Context) = ctx.getSharedPreferences("benwo_models", Context.MODE_PRIVATE)
    private fun dm(ctx: Context) = ctx.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager

    fun download(ctx: Context, id: String, src: String, cellular: Boolean): String {
        val m = model(id) ?: return "没有这个模型"
        if (isDownloaded(ctx, id)) return "已经下载好了"
        cancel(ctx, id)
        part(ctx, id).delete()
        val req = DownloadManager.Request(Uri.parse(url(m, src)))
            .setTitle("本我 · 下载本地大脑 ${m.name}")
            .setDescription("大约 ${"%.1f".format((m.sizes[if (src == "ms") "ms" else "hf"] ?: 0L) / 1e9)} GB")
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
            .setDestinationInExternalFilesDir(ctx, "models", part(ctx, id).name)
            .setAllowedOverMetered(cellular)
            .setAllowedOverRoaming(false)
        val dlId = dm(ctx).enqueue(req)
        sp(ctx).edit().putLong("dl_$id", dlId).putString("src_$id", src).apply()
        return "开始下载"
    }

    fun cancel(ctx: Context, id: String) {
        val dlId = sp(ctx).getLong("dl_$id", -1L)
        if (dlId >= 0) try { dm(ctx).remove(dlId) } catch (_: Exception) {}
        sp(ctx).edit().remove("dl_$id").apply()
        part(ctx, id).delete()
    }

    fun delete(ctx: Context, id: String) {
        cancel(ctx, id)
        file(ctx, id).delete()
    }

    /** 查下载进度；下载完成时把临时文件改成正式文件名并检查大小 */
    fun status(ctx: Context): JSONObject {
        val out = JSONArray()
        for (m in models) {
            val o = JSONObject().put("id", m.id).put("name", m.name).put("desc", m.desc)
                .put("size", m.sizes["ms"]).put("minRam", m.minRamGb).put("goodRam", m.goodRamGb)
            val dlId = sp(ctx).getLong("dl_${m.id}", -1L)
            if (dlId >= 0) {
                dm(ctx).query(DownloadManager.Query().setFilterById(dlId))?.use { c ->
                    if (c.moveToFirst()) {
                        val st = c.getInt(c.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
                        val got = c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR))
                        val total = c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES))
                        val reason = c.getInt(c.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON))
                        o.put("bytes", got).put("total", total)
                        when (st) {
                            DownloadManager.STATUS_SUCCESSFUL -> {
                                val p = part(ctx, m.id)
                                val f = file(ctx, m.id)
                                if (p.exists()) { f.delete(); p.renameTo(f) }
                                sp(ctx).edit().remove("dl_${m.id}").apply()
                                if (!(f.exists() && f.length() in m.sizes.values)) {
                                    o.put("error", "下载的文件大小不对（${f.length()} 字节），请删掉重新下载")
                                }
                            }
                            DownloadManager.STATUS_FAILED -> {
                                o.put("error", "下载失败（代码 $reason），可以换一条下载线路再试")
                                sp(ctx).edit().remove("dl_${m.id}").apply()
                            }
                            DownloadManager.STATUS_PAUSED -> o.put("downloading", true).put("paused", when (reason) {
                                DownloadManager.PAUSED_QUEUED_FOR_WIFI -> "等待连上 Wi-Fi"
                                DownloadManager.PAUSED_WAITING_FOR_NETWORK -> "等待网络"
                                DownloadManager.PAUSED_WAITING_TO_RETRY -> "网络不稳，稍后自动重试"
                                else -> "已暂停"
                            })
                            else -> o.put("downloading", true)
                        }
                    } else sp(ctx).edit().remove("dl_${m.id}").apply()
                }
            }
            val f = file(ctx, m.id)
            o.put("downloaded", f.exists() && f.length() in m.sizes.values)
            if (f.exists() && !o.optBoolean("downloaded") && !o.has("error") && !o.optBoolean("downloading")) {
                o.put("error", "文件不完整，请删掉重新下载")
            }
            out.put(o)
        }
        return JSONObject()
            .put("ram", ramGb(ctx))
            .put("recommended", recommended(ctx))
            .put("dir", dir(ctx).absolutePath)
            .put("models", out)
            .put("sources", JSONObject(sources as Map<*, *>))
    }
}
