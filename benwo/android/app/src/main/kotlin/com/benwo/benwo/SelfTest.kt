package com.benwo.benwo

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject

/**
 * 守护体检：一项一项查守护能不能正常工作——权限、服务在不在跑、截图、图片小模型（真跑一次）、
 * 规则书和 1000 条、本地大脑、最近一次识别和检查画面的时间。哪项不对，给出怎么修。
 * 结果可以复制下来发给帮你修的人。不联网、不读屏幕内容。
 */
object SelfTest {
    private fun item(id: String, name: String, ok: Boolean?, detail: String, fix: String = "") =
        JSONObject().put("id", id).put("name", name).put("ok", ok ?: JSONObject.NULL).put("detail", detail).put("fix", fix)

    /** 不同牌子的手机，让后台服务别被杀掉的设置在不同地方 */
    fun brandTip(brand: String): String {
        val b = brand.lowercase()
        return when {
            b.contains("xiaomi") || b.contains("redmi") || b.contains("poco") ->
                "小米 / 红米：设置 → 应用设置 → 应用管理 → 本我 → 省电策略选「无限制」，再打开「自启动」；然后在最近任务里把本我往下拉，锁住。"
            b.contains("huawei") || b.contains("honor") ->
                "华为 / 荣耀：设置 → 电池 → 启动管理（或应用启动管理）→ 本我 → 关掉「自动管理」，把三个开关都打开。"
            b.contains("oppo") || b.contains("realme") || b.contains("oneplus") ->
                "OPPO / 一加 / 真我：设置 → 电池 → 找到本我 → 允许后台运行、允许自动启动。"
            b.contains("vivo") || b.contains("iqoo") ->
                "vivo / iQOO：设置 → 电池 → 后台耗电管理 → 本我 → 允许后台高耗电。"
            b.contains("samsung") ->
                "三星：设置 → 电池 → 后台使用限制 → 把本我加进「永不休眠的应用」。"
            else -> "在手机的电池设置里，把本我设成「不限制」后台运行。"
        }
    }

    /** info：守护服务的 selfInfo()（要在主线程里拿好再传进来；服务没在跑就是 null） */
    fun run(ctx: Context, info: JSONObject?): JSONObject {
        val out = JSONArray()
        val now = System.currentTimeMillis()
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val acc = GuardService.enabled(ctx)
        val svc = GuardService.instance
        out.put(item("accessibility", "无障碍服务「本我守护」", acc && svc != null,
            when { !acc -> "没打开，拦截和识别都不会生效"; svc == null -> "打开了，但没在运行（可能被手机清理掉了）：关掉再打开一次"; else -> "在运行" },
            "accessibility"))
        out.put(item("overlay", "显示在其他应用上层", Settings.canDrawOverlays(ctx), if (Settings.canDrawOverlays(ctx)) "已允许" else "没允许，拦截页可能弹不出来", "overlay"))
        val bat = pm.isIgnoringBatteryOptimizations(ctx.packageName)
        out.put(item("battery", "不要省电清理", bat, if (bat) "已设为不限制" else "可能会被手机在后台杀掉。${brandTip(Build.BRAND)}", "battery"))
        out.put(item("usage", "使用情况访问", UsageReader.granted(ctx), if (UsageReader.granted(ctx)) "已允许" else "没允许，屏幕使用时间和拿起手机的次数统计不了", "usage"))
        out.put(item("notify", "通知", Notifier.allowed(ctx), if (Notifier.allowed(ctx)) "已允许" else "没允许，收不到复盘、番茄钟、专注结束的提醒", "notify"))
        out.put(item("screenshot", "截图识别画面", Build.VERSION.SDK_INT >= 30,
            if (Build.VERSION.SDK_INT >= 30) "安卓 ${Build.VERSION.RELEASE}，支持" else "安卓 ${Build.VERSION.RELEASE}，太旧了（要安卓 11 以上），只能看屏幕上的文字"))
        // 图片小模型：拿一张空白图真跑一次
        val nsfw = try {
            val bmp = Bitmap.createBitmap(384, 384, Bitmap.Config.ARGB_8888).apply { eraseColor(Color.WHITE) }
            val t0 = System.currentTimeMillis()
            val s = Vision.nsfwScore(ctx, bmp)
            val ms = System.currentTimeMillis() - t0
            bmp.recycle()
            item("nsfw", "色情图片识别小模型", s in 0f..0.5f, "跑一次用了 $ms 毫秒（空白图的分数 ${(s * 100).toInt()}%，越低越对）")
        } catch (t: Throwable) {
            item("nsfw", "色情图片识别小模型", false, "加载失败：${t.javaClass.simpleName} ${t.message ?: ""}".take(120))
        }
        out.put(nsfw)
        val rules = RuleBook.all(ctx)
        val tips = Tips.load(ctx)
        val linked = rules.values.sumOf { it.tips.size }
        out.put(item("rules", "脑科学锁机规则", rules.size >= 25 && tips.size == 1000 && linked == 1000,
            "${rules.size} 条规则，挂着 $linked 条知识（一共 ${tips.size} 条）"))
        val bs = Brain.status(ctx)
        val brainOn = bs.optBoolean("enabled")
        out.put(item("brain", "本地大脑", if (!brainOn) null else bs.optBoolean("ready"),
            when {
                !brainOn -> "没打开（可以不用；打开后判断更准）"
                bs.optBoolean("ready") -> "已就绪：${bs.optString("model")}，${bs.optString("backend").ifEmpty { "还没加载" }}" +
                    (if (bs.optLong("lastMs") > 0) "，上次判断用了 ${bs.optLong("lastMs") / 1000.0} 秒" else "")
                else -> "打开了但还不能用：${bs.optString("lastError").ifEmpty { "模型可能还没下载完" }}"
            }))
        if (svc != null && info != null) {
            val ls = info.optLong("lastSample")
            out.put(item("sample", "每 30 秒识别", ls > 0 && now - ls < 2 * 60_000L,
                if (ls == 0L) "还没识别过（服务刚启动，或者屏幕一直关着）" else "上次是 ${(now - ls) / 1000} 秒前"))
            val n = info.optInt("n1h")
            out.put(item("scan", "画面检查", if (!GuardStore(ctx).nsfwImage()) null else true,
                "最近一小时查了 $n 次画面" + (if (info.optBoolean("hot")) "；手机有点热，已经放慢" else "") +
                    (if (info.optBoolean("low")) "；电量低，已经放慢" else "")))
            val ld = info.optLong("lastDecide")
            if (brainOn) out.put(item("decide", "本地大脑最近一次判断", ld > 0 && now - ld < 30 * 60_000L,
                if (ld == 0L) "还没判断过" else "${(now - ld) / 60_000} 分钟前"))
        }
        val gs = GuardStore(ctx)
        out.put(item("protect", "设置保护", if (gs.protectGuard()) true else null,
            if (gs.protectGuard()) "打开了：去设置里关掉或卸载本我时，要等 60 秒" else "没打开（可选，在「守护」页打开）"))
        out.put(item("admin", "防冲动卸载", if (BenwoAdmin.active(ctx)) true else null,
            if (BenwoAdmin.active(ctx)) "打开了：卸载前要先在系统里关掉它" else "没打开（可选）"))
        val conf = gs.config()
        out.put(item("config", "App 的设置有没有传过来", conf.length() > 0,
            if (conf.length() == 0) "还没收到：打开一次本我就会传过来" else
                "守护名单 ${conf.optJSONArray("packages")?.length() ?: 0} 个，改过的规则 ${conf.optJSONObject("rules")?.length() ?: 0} 条"))
        val version = try { ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "" } catch (_: Exception) { "" }
        return JSONObject().put("items", out)
            .put("device", "${Build.BRAND} ${Build.MODEL}，安卓 ${Build.VERSION.RELEASE}（SDK ${Build.VERSION.SDK_INT}），运行内存约 ${ModelManager.ramGb(ctx)}GB")
            .put("app", version)
            .put("brandTip", brandTip(Build.BRAND))
    }
}
