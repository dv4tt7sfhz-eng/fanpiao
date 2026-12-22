package com.benwo.benwo

import android.content.Context
import org.json.JSONObject
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.TimeUnit

/**
 * 安卓上的本地大脑：管理 Gemma 4 的加载和卸载，所有调用都在一个专门的线程里排队。
 * 忙的时候，30 秒一次的判断直接跳过，不会越积越多。
 */
object Brain {
    private val exec = Executors.newSingleThreadExecutor { r -> Thread(r, "benwo-brain").apply { priority = Thread.NORM_PRIORITY - 1 } }
    @Volatile private var core: BrainCore? = null
    @Volatile private var coreKey = ""
    @Volatile var busy = false
        private set
    @Volatile var loading = false
        private set
    @Volatile var lastError = ""
    @Volatile var lastUse = 0L
    @Volatile var lastMs = 0L
    @Volatile var backend = ""

    fun settings(ctx: Context): JSONObject = GuardStore(ctx).brain()
    fun enabled(ctx: Context) = settings(ctx).optBoolean("enabled", false)
    fun modelId(ctx: Context): String = settings(ctx).optString("model", "").ifEmpty { ModelManager.recommended(ctx) }
    fun vision(ctx: Context) = settings(ctx).optBoolean("vision", false)
    fun ready(ctx: Context) = enabled(ctx) && ModelManager.isDownloaded(ctx, modelId(ctx)) && broken(ctx) != modelId(ctx)

    // ---------- 防崩溃：加载模型时如果整个 App 崩了，下次自动改用 CPU；CPU 也崩了就先停用这个模型 ----------
    private fun bsp(ctx: Context) = ctx.getSharedPreferences("benwo_brain", Context.MODE_PRIVATE)
    fun gpuBroken(ctx: Context) = bsp(ctx).getBoolean("gpuBroken", false)
    fun broken(ctx: Context): String = bsp(ctx).getString("broken", "") ?: ""
    fun reset(ctx: Context) = bsp(ctx).edit().clear().commit()

    private fun checkLastCrash(ctx: Context, inBrainThread: Boolean) {
        if (!inBrainThread && (loading || busy)) return // 正在加载，不是崩溃
        val p = bsp(ctx)
        val last = p.getString("loading", "") ?: ""
        if (last.isEmpty()) return
        // 上次加载到一半，App 就没了
        val e = p.edit().remove("loading")
        if (last.endsWith("|gpu")) e.putBoolean("gpuBroken", true) else e.putString("broken", last.substringBefore('|'))
        e.commit()
    }
    val loaded get() = core != null

    private fun threads(): Int {
        val n = Runtime.getRuntime().availableProcessors()
        return if (n >= 8) 4 else maxOf(2, n / 2)
    }

    /** 在大脑线程里调用：确保模型已加载（换了模型或开关了看图，就重新加载） */
    private fun ensure(ctx: Context): BrainCore {
        if (!loading) checkLastCrash(ctx, true)
        val s = settings(ctx)
        val id = modelId(ctx)
        if (broken(ctx) == id) throw IllegalStateException("这个模型上次加载时 App 崩溃了（可能是内存不够），已经先停用。可以换成 E2B，或者在本地大脑页点「重新尝试」")
        val vis = s.optBoolean("vision", false)
        val gpu = s.optBoolean("gpu", true) && !gpuBroken(ctx)
        val key = "$id|$vis|$gpu"
        core?.let { if (coreKey == key) return it }
        core?.close()
        core = null
        if (!ModelManager.isDownloaded(ctx, id)) throw IllegalStateException("模型还没下载好")
        loading = true
        try {
            val c = BrainCore(ModelManager.file(ctx, id).absolutePath, ctx.cacheDir.absolutePath, gpu, vis, threads())
            bsp(ctx).edit().putString("loading", "$id|${if (gpu) "gpu" else "cpu"}").commit()
            try { c.load() } finally { bsp(ctx).edit().remove("loading").commit() }
            core = c
            coreKey = key
            backend = c.backendName
            lastError = ""
            return c
        } catch (t: Throwable) {
            lastError = t.message ?: "加载失败"
            throw t
        } finally {
            loading = false
        }
    }

    private fun <T> run(ctx: Context, job: (BrainCore) -> T): T {
        busy = true
        try {
            val c = ensure(ctx)
            val r = job(c)
            lastMs = c.lastMs
            lastUse = System.currentTimeMillis()
            return r
        } catch (t: Throwable) {
            lastError = t.message ?: "出错了"
            throw t
        } finally {
            busy = false
        }
    }

    /** 30 秒一次的判断；大脑正忙就返回 false（这次跳过） */
    fun decideAsync(ctx: Context, prompt: String, image: ByteArray?, cb: (JSONObject?) -> Unit): Boolean {
        if (busy || loading || !ready(ctx)) return false
        busy = true
        exec.execute {
            val r = try { run(ctx) { it.decide(prompt, image) } } catch (_: Throwable) { null }
            cb(r)
        }
        return true
    }

    fun checkAdultAsync(ctx: Context, image: ByteArray, cb: (JSONObject?) -> Unit): Boolean {
        if (loading || !ready(ctx)) return false
        exec.execute {
            val r = try { run(ctx) { it.checkAdult(image) } } catch (_: Throwable) { null }
            cb(r)
        }
        return true
    }

    /** 通用 JSON（离线排计划、每小时分析）。要在后台线程里调用 */
    fun chatJson(ctx: Context, system: String, user: String, maxOut: Int = 2048, timeoutSec: Long = 420): JSONObject {
        if (!ModelManager.isDownloaded(ctx, modelId(ctx))) throw IllegalStateException("本地大脑的模型还没下载")
        val f: Future<JSONObject> = exec.submit<JSONObject> { run(ctx) { it.chatJson(system, user, maxOut) } }
        return f.get(timeoutSec, TimeUnit.SECONDS)
    }

    /** 试一试：加载模型，跑一个例子，返回结果和用时 */
    fun test(ctx: Context): JSONObject {
        val t0 = System.currentTimeMillis()
        val f: Future<JSONObject> = exec.submit<JSONObject> {
            run(ctx) {
                val load = System.currentTimeMillis() - t0
                val prompt = """时间：21:20
正在用：抖音（短视频）
屏幕文字：推荐 关注 笑死我了哈哈哈 这只猫成精了 #搞笑 点赞 12.3万 下一个
画面色情检测：没有截图
最近30分钟：抖音 12 分钟"""
                val d = it.decide(prompt, null)
                JSONObject().put("loadMs", load).put("decision", d).put("backend", it.backendName)
            }
        }
        return f.get(600, TimeUnit.SECONDS)
    }

    /** 屏幕关了一阵子就卸载模型，把内存还给手机 */
    fun unloadIfIdle(idleMs: Long) {
        if (core == null || busy || loading) return
        if (System.currentTimeMillis() - lastUse < idleMs) return
        exec.execute {
            core?.close()
            core = null
            coreKey = ""
        }
    }

    fun unload() {
        exec.execute {
            core?.close()
            core = null
            coreKey = ""
        }
    }

    fun status(ctx: Context): JSONObject = ModelManager.status(ctx).also { checkLastCrash(ctx, false) }
        .put("enabled", enabled(ctx))
        .put("model", modelId(ctx))
        .put("ready", ready(ctx))
        .put("loaded", loaded)
        .put("loading", loading)
        .put("busy", busy)
        .put("backend", backend)
        .put("lastMs", lastMs)
        .put("lastError", lastError.ifEmpty {
            when {
                broken(ctx).isNotEmpty() -> "模型 ${broken(ctx)} 上次加载时 App 崩溃了（可能是内存不够），已经先停用"
                gpuBroken(ctx) -> "用显卡加载时 App 崩溃过，已经自动改用 CPU"
                else -> ""
            }
        })
        .put("gpuBroken", gpuBroken(ctx))
        .put("broken", broken(ctx))
}
