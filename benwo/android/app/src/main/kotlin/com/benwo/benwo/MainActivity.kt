package com.benwo.benwo

import android.content.Intent
import android.net.Uri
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

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.getStringExtra("route")?.let { route = it }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra("route")?.let { route = it }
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
                            "accessibility" to GuardService.enabled(this),
                            "running" to (GuardService.instance != null),
                            "overlay" to Settings.canDrawOverlays(this),
                            "battery" to pm.isIgnoringBatteryOptimizations(packageName),
                        )
                    )
                }
                "open" -> {
                    val i = when (call.arguments as? String) {
                        "accessibility" -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                        "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                        "battery" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        else -> Intent(Settings.ACTION_SETTINGS)
                    }
                    try { startActivity(i) } catch (_: Exception) { startActivity(Intent(Settings.ACTION_SETTINGS)) }
                    result.success(true)
                }
                "setConfig" -> {
                    (call.arguments as? String)?.let { st.setConfig(it) }
                    result.success(true)
                }
                "apps" -> Thread {
                    val pm = packageManager
                    val list = pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
                    val seen = HashSet<String>()
                    val out = JSONArray()
                    for (ri in list) {
                        val p = ri.activityInfo.packageName
                        if (p == packageName || !seen.add(p)) continue
                        out.put(JSONObject().put("pkg", p).put("label", ri.loadLabel(pm).toString()).put("cat", Classifier.categoryOf(p)))
                    }
                    main.post { result.success(out.toString()) }
                }.start()
                "data" -> result.success(st.dump())
                "analyzeNow" -> Analyzer.runAsync(applicationContext) { r -> main.post { result.success(r) } }
                "takeRoute" -> {
                    val r = route
                    route = null
                    result.success(r)
                }
                else -> result.notImplemented()
            }
        }
    }
}
