package com.benwo.benwo

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** 点光球说话（通道 benwo/voice）。只拿识别出来的字，声音不保存；全部在主线程上做 */
class Voice(private val act: Activity, messenger: BinaryMessenger) : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    private var rec: SpeechRecognizer? = null
    private var waiting: MethodChannel.Result? = null
    private var waitingOnline = false
    private var last = ""

    init {
        EventChannel(messenger, "benwo/voice/events").setStreamHandler(this)
        MethodChannel(messenger, "benwo/voice").setMethodCallHandler { call, result ->
            when (call.method) {
                "able" -> result.success(able())
                "start" -> start(call.argument<Boolean>("online") == true, result)
                "stop" -> { rec?.stopListening(); result.success(null) }
                "cancel" -> { cancel(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    override fun onListen(args: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(args: Any?) { sink = null }

    private fun onDevice() = !deviceBroken && Build.VERSION.SDK_INT >= 31 && SpeechRecognizer.isOnDeviceRecognitionAvailable(act)

    private fun able() = if (onDevice()) "device" else if (SpeechRecognizer.isRecognitionAvailable(act)) "online" else "none"

    private fun start(online: Boolean, result: MethodChannel.Result) {
        cancel()
        val how = able()
        if (how == "none" || (how == "online" && !online)) { result.success(how); return }
        if (act.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            result.success(begin(online))
            return
        }
        waiting = result
        waitingOnline = online
        act.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST)
    }

    /** 第一次用时系统问话筒权限，等到回答再开始 */
    fun onPermission(code: Int, grants: IntArray) {
        if (code != REQUEST) return
        val r = waiting ?: return
        waiting = null
        r.success(if (grants.firstOrNull() == PackageManager.PERMISSION_GRANTED) begin(waitingOnline) else "denied")
    }

    private fun begin(online: Boolean): String {
        val device = onDevice()
        if (!device && !online) return able()
        return try {
            val r = if (device && Build.VERSION.SDK_INT >= 31) SpeechRecognizer.createOnDeviceSpeechRecognizer(act)
            else SpeechRecognizer.createSpeechRecognizer(act)
            rec = r
            last = ""
            r.setRecognitionListener(listener(r, device))
            r.startListening(
                Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                    .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                    .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
                    .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    .putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                    .putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, act.packageName)
            )
            ""
        } catch (_: Exception) {
            release()
            "none"
        }
    }

    private fun listener(r: SpeechRecognizer, device: Boolean) = object : RecognitionListener {
        private fun words(b: Bundle?) = b?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""

        // 已经换了一轮的回话不要
        override fun onPartialResults(partialResults: Bundle?) {
            val t = words(partialResults)
            if (rec !== r || t.isEmpty()) return
            last = t
            sink?.success(mapOf("kind" to "text", "text" to t))
        }

        // 安静一会儿它自己就停了，结果到了就是说完了
        override fun onResults(results: Bundle?) {
            if (rec !== r) return
            val t = words(results).ifEmpty { last }
            release()
            sink?.success(mapOf("kind" to "end", "text" to t))
        }

        override fun onError(error: Int) {
            if (rec !== r) return
            // 12、13：手机自带的认不了中文，以后改走系统的（要先问用户）
            val noChinese = device && (error == 12 || error == 13)
            if (noChinese) deviceBroken = true
            release()
            sink?.success(mapOf("kind" to "error", "code" to if (noChinese) "online" else "$error"))
        }

        override fun onRmsChanged(rmsdB: Float) {
            // 大约 -2 到 10 分贝，换成 0 到 1
            if (rec === r) sink?.success(mapOf("kind" to "level", "level" to ((rmsdB + 2f) / 12f).coerceIn(0f, 1f).toDouble()))
        }

        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }

    private fun release() {
        val r = rec ?: return
        rec = null
        try { r.destroy() } catch (_: Exception) {}
    }

    private fun cancel() {
        waiting?.success("none")
        waiting = null
        try { rec?.cancel() } catch (_: Exception) {}
        release()
    }

    /** 切到别的 App 去了：不再听，已经说的照样认完 */
    fun pause() { try { rec?.stopListening() } catch (_: Exception) {} }

    fun destroy() {
        cancel()
        sink = null
    }

    companion object {
        private const val REQUEST = 44
        /** 只记到 App 关掉：用户装好中文语音包后，下次还能用手机自己认 */
        private var deviceBroken = false
    }
}
