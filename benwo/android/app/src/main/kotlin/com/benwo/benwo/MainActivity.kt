package com.benwo.benwo

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/** Flutter 界面 + 和原生守护功能通话的桥（通道名 benwo/guard） */
class MainActivity : FlutterActivity() {
    private var route: String? = null
    private val main = Handler(Looper.getMainLooper())
    private var pickResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.getStringExtra("route")?.let { route = it }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra("route")?.let { route = it }
    }

    /** 在后台线程做事，做完回到主线程把结果交给 Flutter */
    private fun bg(result: MethodChannel.Result, job: () -> Any?) {
        Thread {
            try {
                val r = job()
                main.post { result.success(r) }
            } catch (t: Throwable) {
                main.post { result.error("fail", t.message ?: "出错了", null) }
            }
        }.start()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "benwo/guard").setMethodCallHandler { call, result ->
            val st = GuardStore(this)
            when (call.method) {
                "status" -> {
                    val pm = getSystemService(POWER_SERVICE) as PowerManager
                    result.success(
                        mapOf(
                            "platform" to "android",
                            "sdk" to Build.VERSION.SDK_INT,
                            "accessibility" to GuardService.enabled(this),
                            "running" to (GuardService.instance != null),
                            "overlay" to Settings.canDrawOverlays(this),
                            "battery" to pm.isIgnoringBatteryOptimizations(packageName),
                            "usage" to UsageReader.granted(this),
                            "notify" to Notifier.allowed(this),
                            "screenshot" to (Build.VERSION.SDK_INT >= 30),
                            "brand" to Build.BRAND,
                            "model" to Build.MODEL,
                            "admin" to BenwoAdmin.active(this),
                            "scan" to (GuardService.instance?.scanInfo() ?: emptyMap<String, Any>()),
                        )
                    )
                }
                "open" -> {
                    when (call.arguments as? String) {
                        "notify" -> if (Build.VERSION.SDK_INT >= 33) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 7)
                        } else openSettings(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        "accessibility" -> openSettings(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        "overlay" -> openSettings(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
                        "battery" -> openSettings(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        "usage" -> openSettings(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        "app" -> openSettings(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                        else -> openSettings(Intent(Settings.ACTION_SETTINGS))
                    }
                    result.success(true)
                }
                "setConfig" -> {
                    (call.arguments as? String)?.let { st.setConfig(it) }
                    GuardService.instance?.invalidate()
                    BenwoWidget.refresh(this)
                    result.success(true)
                }
                "apps" -> bg(result) {
                    val pm = packageManager
                    val list = pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
                    val seen = HashSet<String>()
                    val out = JSONArray()
                    for (ri in list) {
                        val p = ri.activityInfo.packageName
                        if (p == packageName || !seen.add(p)) continue
                        out.put(JSONObject().put("pkg", p).put("label", ri.loadLabel(pm).toString()).put("cat", Classifier.categoryOf(p)))
                    }
                    out.toString()
                }
                "data" -> result.success(st.dump())
                "analyzeNow" -> Analyzer.runAsync(applicationContext) { r -> main.post { result.success(r) } }
                "takeRoute" -> {
                    val r = route
                    route = null
                    result.success(r)
                }
                // ---------- 本地大脑 ----------
                "brainStatus" -> result.success(Brain.status(this).toString())
                "adminRequest" -> result.success(tryStart(BenwoAdmin.request(this)))
                "selfTest" -> {
                    // 守护服务的数据只在主线程里读
                    val info = GuardService.instance?.selfInfo()
                    bg(result) { SelfTest.run(this, info).toString() }
                }
                "modelDownload" -> {
                    val a = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    result.success(ModelManager.download(this, "${a["id"]}", "${a["src"] ?: "ms"}", a["cellular"] == true))
                }
                "modelCancel" -> { ModelManager.cancel(this, "${call.arguments}"); result.success(true) }
                "modelDelete" -> {
                    Brain.unload()
                    ModelManager.delete(this, "${call.arguments}")
                    result.success(true)
                }
                "brainTest" -> bg(result) { Brain.test(applicationContext).toString() }
                "brainChat" -> {
                    val a = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    bg(result) {
                        Brain.chatJson(applicationContext, "${a["system"]}", "${a["user"]}", (a["maxOut"] as? Int) ?: 2048).toString()
                    }
                }
                "brainUnload" -> { Brain.unload(); result.success(true) }
                "brainReset" -> { Brain.reset(this); Brain.lastError = ""; result.success(true) }
                // ---------- 屏幕使用时间 ----------
                "usageDaily" -> bg(result) { UsageReader.daily(applicationContext, (call.arguments as? Int) ?: 7).toString() }
                // ---------- 打开别的 App、打电话、发短信 ----------
                "launch" -> {
                    val i = packageManager.getLaunchIntentForPackage("${call.arguments}")
                    if (i != null) startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(i != null)
                }
                "dial" -> {
                    result.success(tryStart(Intent(Intent.ACTION_DIAL, Uri.parse("tel:${call.arguments}"))))
                }
                "sms" -> {
                    result.success(tryStart(Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:${call.arguments}"))))
                }
                // ---------- 备份和恢复 ----------
                "backupSave" -> {
                    val a = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    bg(result) { saveBackup("${a["name"]}", "${a["json"]}") }
                }
                "backupPick" -> {
                    pickResult?.success(null)
                    pickResult = result
                    try {
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), 42)
                    } catch (_: Exception) {
                        pickResult = null
                        result.success(null)
                    }
                }
                // ---------- 专注分享卡 ----------
                "shareImage" -> {
                    val a = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val bytes = a["png"] as? ByteArray
                    val name = "${a["name"] ?: "本我.png"}"
                    if (bytes == null) result.success(null) else bg(result) {
                        val (where, uri) = saveImage(name, bytes)
                        if (uri != null) main.post {
                            tryStart(Intent.createChooser(
                                Intent(Intent.ACTION_SEND).setType("image/png").putExtra(Intent.EXTRA_STREAM, uri)
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION), "分享到"))
                        }
                        where
                    }
                }
                // ---------- 白噪音 ----------
                "noise" -> {
                    val t = "${call.arguments}"
                    if (t == "off") Noise.stop() else Noise.start(t)
                    result.success(Noise.type)
                }
                "noiseType" -> result.success(Noise.type)
                else -> result.notImplemented()
            }
        }
    }

    /** 分享卡存到相册的「本我」文件夹（安卓 10 以上不用存储权限）。返回（给人看的位置，能分享的地址） */
    private fun saveImage(name: String, png: ByteArray): Pair<String, Uri?> {
        if (Build.VERSION.SDK_INT >= 29) {
            val cv = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, "image/png")
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/本我")
            }
            val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv) ?: throw RuntimeException("没能在相册里新建图片")
            contentResolver.openOutputStream(uri)?.use { it.write(png) } ?: throw RuntimeException("没能写入图片")
            return "相册/本我/$name" to uri
        }
        val dir = java.io.File(getExternalFilesDir(null) ?: filesDir, "share").apply { mkdirs() }
        val f = java.io.File(dir, name)
        f.writeBytes(png)
        return f.absolutePath to null
    }

    /** 备份文件存到手机的「下载/本我」文件夹（安卓 10 以上不用存储权限），返回给人看的位置 */
    private fun saveBackup(name: String, json: String): String {
        val bytes = json.toByteArray(Charsets.UTF_8)
        if (Build.VERSION.SDK_INT >= 29) {
            val cv = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, "application/json")
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/本我")
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, cv) ?: throw RuntimeException("没能在「下载」文件夹里新建文件")
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) } ?: throw RuntimeException("没能写入备份文件")
            return "下载/本我/$name"
        }
        val dir = java.io.File(getExternalFilesDir(null) ?: filesDir, "backup").apply { mkdirs() }
        val f = java.io.File(dir, name)
        f.writeBytes(bytes)
        return f.absolutePath
    }

    @Deprecated("系统选文件的结果")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 42) return
        val r = pickResult ?: return
        pickResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            r.success(null)
            return
        }
        Thread {
            val text = try {
                contentResolver.openInputStream(uri)?.use { it.readBytes().toString(Charsets.UTF_8) }
            } catch (_: Exception) {
                null
            }
            main.post { r.success(text) }
        }.start()
    }

    private fun tryStart(i: Intent): Boolean = try { startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); true } catch (_: Exception) { false }

    private fun openSettings(i: Intent) {
        try { startActivity(i) } catch (_: Exception) {
            try { startActivity(Intent(Settings.ACTION_SETTINGS)) } catch (_: Exception) {}
        }
    }
}
