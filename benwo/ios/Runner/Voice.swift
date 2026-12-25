import AVFoundation
import Flutter
import Speech
import UIKit

/// 点光球说话（通道 benwo/voice）。只拿识别出来的字，声音不保存；状态只在主线程上改。
final class Voice: NSObject, FlutterPlugin, FlutterStreamHandler {
  static let me = Voice()
  private var sink: FlutterEventSink?
  private var engine: AVAudioEngine?
  private var ear: SFSpeechRecognizer?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var quiet: Timer?, cap: Timer?, last: Timer?
  /// 每换一轮加一，旧一轮晚到的回话靠它丢掉
  private var turn = 0
  /// 这一轮里话筒重开过几次
  private var again = 0
  private var active = false, stopping = false, rained = false
  /// done：停顿以前的几句；held：刚说完、还不知道系统会不会从头再记的那一句
  private var text = "", done = "", held = ""

  private override init() {
    super.init()
    let c = NotificationCenter.default
    // 切走、锁屏、来电话：话筒马上关，听到的字照样给出去
    c.addObserver(forName: MainActor.assumeIsolated { UIApplication.didEnterBackgroundNotification }, object: nil, queue: .main) { [weak self] _ in self?.stop() }
    c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
      if n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue { self?.stop() }
    }
    // 插拔耳机时引擎会自己停，不管的话会对着一个关了的话筒干等一分钟。先等通知发完再换引擎（见 Rain）
    c.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { [weak self] _ in
      DispatchQueue.main.async {
        guard let me = self, !me.stopping, let e = me.engine, !e.isRunning, let q = me.request else { return }
        me.stopMic()
        me.again += 1
        if me.again > 3 || !me.openMic(q) { me.stop() }
      }
    }
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "benwo/voice", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(me, channel: ch)
    FlutterEventChannel(name: "benwo/voice/events", binaryMessenger: registrar.messenger()).setStreamHandler(me)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? { sink = events; return nil }
  func onCancel(withArguments arguments: Any?) -> FlutterError? { sink = nil; return nil }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "able": result(Self.able(Self.chinese()))
    case "start": start((call.arguments as? [String: Any])?["online"] as? Bool ?? false, result)
    case "stop": stop(); result(nil)
    case "cancel": cancel(); result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private static func chinese() -> SFSpeechRecognizer? { SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")) }

  private static func able(_ r: SFSpeechRecognizer?) -> String {
    guard let r = r else { return "none" }
    return r.supportsOnDeviceRecognition ? "device" : "online"
  }

  private func start(_ online: Bool, _ result: @escaping FlutterResult) {
    cancel()
    let how = Self.able(Self.chinese())
    if how == "none" || (how == "online" && !online) { result(how); return }
    let my = turn
    // 两个权限都要：识别、话筒
    SFSpeechRecognizer.requestAuthorization { status in
      DispatchQueue.main.async {
        if my != self.turn { result("none"); return }
        if status != .authorized { result("denied"); return }
        self.askMic { ok in
          DispatchQueue.main.async {
            if my != self.turn { result("none"); return }
            result(ok ? self.begin(online) : "denied")
          }
        }
      }
    }
  }

  private func askMic(_ answer: @escaping (Bool) -> Void) {
    if #available(iOS 17.0, *) {
      AVAudioApplication.requestRecordPermission(completionHandler: answer)
    } else {
      AVAudioSession.sharedInstance().requestRecordPermission(answer)
    }
  }

  private func begin(_ online: Bool) -> String {
    guard let r = Self.chinese(), r.isAvailable else { return "none" }
    let device = r.supportsOnDeviceRecognition
    if !device && !online { return "online" }
    // 雨声先停，不然会被一起听进去，听完再接着放
    if Rain.me.on { rained = true; Rain.me.stop() }
    let s = AVAudioSession.sharedInstance()
    do {
      try s.setCategory(.record, mode: .measurement, options: .duckOthers)
      try s.setActive(true, options: .notifyOthersOnDeactivation)
      active = true
    } catch { close(); return "none" }
    let q = SFSpeechAudioBufferRecognitionRequest()
    q.shouldReportPartialResults = true
    q.requiresOnDeviceRecognition = device
    q.addsPunctuation = true
    request = q
    if !openMic(q) { close(); return "none" }
    let my = turn
    ear = r // 不留着的话，它一放掉就不回话了
    task = r.recognitionTask(with: q) { [weak self] res, err in
      DispatchQueue.main.async {
        guard let me = self, me.turn == my else { return }
        if let res = res {
          me.hear(res)
          if res.isFinal { me.finish(["kind": "end", "text": me.text]); return }
        }
        if let err = err { me.finish(["kind": "error", "code": "\((err as NSError).code)"]) }
      }
    }
    // 最长听一分钟
    cap = Timer.scheduledTimer(withTimeInterval: 60, repeats: false) { [weak self] _ in self?.stop() }
    return ""
  }

  /// 开话筒，声音一边来一边交给识别
  private func openMic(_ q: SFSpeechAudioBufferRecognitionRequest) -> Bool {
    let e = AVAudioEngine()
    let input = e.inputNode
    let f = input.outputFormat(forBus: 0)
    guard f.sampleRate > 0, f.channelCount > 0 else { return false }
    let my = turn
    input.installTap(onBus: 0, bufferSize: 1024, format: f) { [weak self] buffer, _ in
      q.append(buffer)
      let v = Voice.level(buffer)
      DispatchQueue.main.async {
        guard let me = self, me.turn == my else { return }
        me.sink?(["kind": "level", "level": v])
      }
    }
    engine = e
    e.prepare()
    do { try e.start() } catch { stopMic(); return false }
    return true
  }

  private func hear(_ res: SFSpeechRecognitionResult) {
    let now = res.bestTranscription.formattedString
    if now.isEmpty { return }
    // 有的系统版本停顿一下就从头记，前面那句要自己接上
    if !held.isEmpty && !now.hasPrefix(String(held.prefix(2))) { done += held }
    held = res.speechRecognitionMetadata != nil ? now : ""
    let all = done + now
    if all == text { return }
    text = all
    sink?(["kind": "text", "text": all])
    if stopping { return }
    // 听到过字以后，2 秒没有新的就算说完了
    quiet?.invalidate()
    quiet = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in self?.stop() }
  }

  private static func level(_ b: AVAudioPCMBuffer) -> Double {
    guard let d = b.floatChannelData?[0], b.frameLength > 0 else { return 0 }
    var sum: Float = 0
    for i in 0..<Int(b.frameLength) { sum += d[i] * d[i] }
    let db = 20 * log10(max(Double((sum / Float(b.frameLength)).squareRoot()), 1e-6))
    return min(max((db + 50) / 40, 0), 1)
  }

  private func stopMic() {
    guard let e = engine else { return }
    e.inputNode.removeTap(onBus: 0)
    e.stop()
    engine = nil
  }

  /// 话筒先关掉，再等系统把最后几个字给出来
  private func stop() {
    if task == nil || stopping { return }
    stopping = true
    quiet?.invalidate()
    stopMic()
    request?.endAudio()
    last = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
      guard let me = self else { return }
      me.finish(["kind": "end", "text": me.text])
    }
  }

  private func finish(_ event: [String: Any]) {
    close()
    sink?(event)
  }

  private func cancel() { close() }

  /// 换路页来了、雨声要响了：把话筒让出来，听到的字照样给出去
  func giveUp() {
    if !active { turn += 1; return } // 还在问权限：问完也不开了
    rained = false
    finish(["kind": "end", "text": text])
  }

  private func close() {
    turn += 1
    quiet?.invalidate(); cap?.invalidate(); last?.invalidate()
    quiet = nil; cap = nil; last = nil
    stopMic()
    task?.cancel()
    task = nil
    request = nil
    ear = nil
    again = 0
    stopping = false
    text = ""; done = ""; held = ""
    // 只收自己开过的声音会话，别把正在放的雨声关掉
    if active {
      active = false
      let s = AVAudioSession.sharedInstance()
      try? s.setActive(false, options: .notifyOthersOnDeactivation)
      try? s.setCategory(.soloAmbient, mode: .default)
    }
    if rained { rained = false; Rain.me.resume() }
  }
}
