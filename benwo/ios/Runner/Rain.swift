import AVFoundation

/// 雨声：手机现场算出来的，不用下载。照安卓的 Noise.kt：远处一片沙沙的底，近处一颗颗雨滴。
final class Rain {
  static let me = Rain()
  private var engine: AVAudioEngine?
  private(set) var on = false
  /// 是你自己按了「开声音」，不是因为戴着耳机。中间停过再接着放时照这个来
  private var asked = false
  /// 正在被电话、闹钟占着
  private var cut = false

  private init() {
    let c = NotificationCenter.default
    // 来电话、闹钟响会把声音停掉，完了接着放
    c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
      guard let self, let v = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt else { return }
      self.cut = v == AVAudioSession.InterruptionType.began.rawValue
      if self.on && !self.cut { self.resume() }
    }
    // 插拔耳机时引擎会自己停。拔了耳机就跟着静音开关走，不会突然外放。
    // 要等通知发完再换引擎：苹果说在通知里面拆引擎会卡死
    c.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { [weak self] _ in
      DispatchQueue.main.async {
        guard let self, self.on, !self.cut, let e = self.engine, !e.isRunning else { return }
        self.resume()
      }
    }
  }

  /// 接着放，响不响照原来的
  func resume() { start(loud: asked || Self.ears) }

  /// 插着或连着耳机
  static var ears: Bool {
    AVAudioSession.sharedInstance().currentRoute.outputs.contains { [.headphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio].contains($0.portType) }
  }

  /// loud：你自己按了「开声音」，或者戴着耳机，才不管静音开关；否则跟着手机的静音开关走
  func start(loud: Bool) {
    stop(keep: true)
    Voice.me.giveUp() // 雨声和话筒抢同一个声音开关，只能开一样
    asked = loud && !Self.ears
    let s = AVAudioSession.sharedInstance()
    try? s.setCategory(loud ? .playback : .soloAmbient)
    try? s.setActive(true)
    let e = AVAudioEngine()
    let rate = e.outputNode.outputFormat(forBus: 0).sampleRate
    guard rate > 0, let f = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
    let g = Drops(rate)
    let n = AVAudioSourceNode(format: f) { _, _, count, list in
      let l = UnsafeMutableAudioBufferListPointer(list)
      for i in 0..<Int(count) {
        let v = Float(g.next()) * 0.55
        for b in l { b.mData!.assumingMemoryBound(to: Float.self)[i] = v }
      }
      return noErr
    }
    e.attach(n)
    e.connect(n, to: e.mainMixerNode, format: f)
    do { try e.start(); engine = e; on = true } catch { on = false }
  }

  func stop(keep: Bool = false) {
    engine?.stop()
    engine = nil
    on = false
    if !keep { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
  }

  /// 刚出现时轻轻抢一下声音，正在放的视频多半会自己停
  static func hush() {
    if me.on { return } // 正听着雨：视频早就停了，再抢会把雨声改成锁屏就断的那种
    let s = AVAudioSession.sharedInstance()
    try? s.setCategory(.soloAmbient)
    try? s.setActive(true)
  }
}

private final class Drops {
  private let rate: Double
  private var b0 = 0.0, b1 = 0.0, b2 = 0.0, low = 0.0, gust = 0.8, aim = 0.8, fade = 0.0
  private var left = 0
  private var amp = [Double](repeating: 0, count: 14), dec = [Double](repeating: 0, count: 14), ph = [Double](repeating: 0, count: 14), step = [Double](repeating: 0, count: 14)
  private var seed: UInt64 = UInt64.random(in: 1...UInt64.max)
  init(_ r: Double) { rate = r }

  /// 很快的随机数，声音线程里不能慢
  private func rnd() -> Double {
    seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
    return Double(seed >> 11) / 9_007_199_254_740_992
  }

  func next() -> Double {
    let w = rnd() * 2 - 1
    b0 = 0.99765 * b0 + w * 0.0990460
    b1 = 0.96300 * b1 + w * 0.2965164
    b2 = 0.57000 * b2 + w * 1.0526913
    let pink = (b0 + b1 + b2 + w * 0.1848) * 0.2
    low += (pink - low) * 0.03
    left -= 1
    if left <= 0 { left = Int(rate) * (3 + Int(rnd() * 5)); aim = 0.55 + rnd() * 0.45 }
    gust += (aim - gust) / (rate * 2.5)
    var v = (pink - low) * 0.85 * gust
    if rnd() < 55 / rate {
      var k = 0
      for i in 1..<14 where amp[i] < amp[k] { k = i }
      let r = rnd()
      amp[k] = 0.07 + 0.5 * r * r * r
      dec[k] = exp(-1 / (rate * (0.0025 + 0.009 * rnd())))
      ph[k] = 0
      step[k] = 2 * .pi * (700 + 3800 * rnd()) / rate
    }
    for k in 0..<14 where amp[k] > 0.0005 {
      v += sin(ph[k]) * amp[k] * gust
      ph[k] += step[k]
      amp[k] *= dec[k]
    }
    if fade < 1 { fade += 1 / (rate * 2) }
    return tanh(v * 0.8) * fade
  }
}
