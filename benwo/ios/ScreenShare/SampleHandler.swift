import Accelerate
import CoreVideo
import os
import ReplayKit
import UserNotifications
import Vision

/// 共享屏幕的扩展。你在系统弹出的框里点「开始直播」以后，系统把画面交到这里。
///
/// - 不录像、不存图、不联网：每隔一阵取一小张灰度图认字，认完就丢，只留「在哪个 App、哪一类、一句标题」。
/// - 开发者都说这种扩展内存上限约 50MB，所以：图先缩小，认字前先看剩多少内存，不够就跳过；
///   如果因为认字被系统关掉过一次，以后就只看底栏认 App、数「划了几下」。
class SampleHandler: RPBroadcastSampleHandler {
  private let q = DispatchQueue(label: "benwo.sense", qos: .utility)
  private var w: Watcher!
  private var flips = FlipCounter()
  private var lastGrid = 0.0
  private var lastRead = 0.0
  private var wantRead = 0.0        // 划完一下，等画面稳了再认字
  private var busy = false
  private var savedAt = 0.0
  private var server: Any?
  private var pulse: DispatchSourceTimer?
  private lazy var tabs = TabReader()
  private let d = UserDefaults.standard
  private let log = Logger(subsystem: "com.benwo.benwo", category: "share")

  private func now() -> Double { ProcessInfo.processInfo.systemUptime }

  // ---------------- 开始、结束 ----------------

  override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
    var out = Bridge.read("share.json", ShareSide.self) ?? ShareSide()
    out.on = true
    out.startedAt = Roads.nowMs()
    out.beat = out.startedAt
    out.frames = 0; out.reads = 0; out.lowMem = 0; out.endedBy = ""; out.firstApp = ""
    // 上次认字认到一半就没了：多半是内存超了被系统关掉
    if d.bool(forKey: "reading") { d.set(d.integer(forKey: "killed") + 1, forKey: "killed"); d.set(false, forKey: "reading") }
    let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    if d.string(forKey: "ver") != v { d.set(v, forKey: "ver"); d.set(0, forKey: "killed") }
    let side = Bridge.read("app.json", AppSide.self) ?? AppSide()
    // 你在「体检」里点了「再试一次识字」
    if side.retryRead > Int64(d.double(forKey: "retried")) { d.set(Double(side.retryRead), forKey: "retried"); d.set(0, forKey: "killed") }
    out.lite = d.integer(forKey: "killed") >= 1
    out.reading = false
    w = Watcher(app: side, out: out)
    w.apply(w.app)
    save(force: true)
    // 画面不动时没有新帧：另外每 30 秒写一次时间，App 才分得清「没动静」和「被系统杀了」
    let p = DispatchSource.makeTimerSource(queue: q)
    p.schedule(deadline: .now() + 30, repeating: 30)
    p.setEventHandler { [weak self] in self?.save(force: true) }
    p.resume()
    pulse = p
    Bridge.listen { [weak self] in self?.q.async { self?.reload() } }
    if Bridge.shared == nil {
      server = Loop.serve(on: q) { [weak self] data in
        guard let self else { return nil }
        if let a = try? JSONDecoder().decode(AppSide.self, from: data) { Bridge.write("app.json", a); self.w.apply(a) }
        return try? JSONEncoder().encode(self.w.out)
      }
    }
  }

  override func broadcastFinished() { finish("你停止了共享") }
  override func broadcastPaused() { q.async { self.save(force: true) } }

  private func finish(_ why: String) {
    q.sync {
      pulse?.cancel()
      w.out.on = false
      w.out.endedBy = why
      save(force: true)
    }
    Bridge.ring()
  }

  override func broadcastAnnotated(withApplicationInfo info: [AnyHashable: Any]) {
    guard let b = info[RPApplicationInfoBundleIdentifierKey] as? String else { return }
    q.async { self.w.out.firstApp = b }
  }

  private func reload() {
    guard Bridge.shared != nil, let a = Bridge.read("app.json", AppSide.self) else { return }
    w.apply(a)
    save(force: true)
  }

  private func save(force: Bool = false) {
    let t = now()
    if !force && t - savedAt < 10 { return }
    savedAt = t
    w.out.beat = Roads.nowMs()
    w.out.freeMB = Int(os_proc_available_memory() / 1_048_576)
    Bridge.write("share.json", w.out)
  }

  // ---------------- 画面 ----------------

  override func processSampleBuffer(_ sb: CMSampleBuffer, with type: RPSampleBufferType) {
    guard type == .video, let pb = CMSampleBufferGetImageBuffer(sb) else { return } // 声音一概不要
    let t = now()
    if t - lastGrid < 0.08 { return }                                                // 一秒最多看 12 次小格子
    lastGrid = t
    guard CVPixelBufferLockBaseAddress(pb, .readOnly) == kCVReturnSuccess else { return }
    defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
    guard let y = Luma(pb) else { return }
    let grid = y.grid(FlipCounter.cols, FlipCounter.rows)
    // 认字：平时 20 秒一次；刚划完一下，等 2.5 秒再认，两次之间至少隔 8 秒
    var small: Gray?
    // 头一次马上就认：内存要是不够，趁你还在本我里就知道
    let due = lastRead == 0 || t - lastRead >= 20 || (wantRead > 0 && t >= wantRead && t - lastRead >= 8)
    if due && !busy && !w.out.lite {
      if os_proc_available_memory() > 14 * 1_048_576 {
        let k = min(1, 720.0 / Double(min(y.w, y.h)))
        small = Gray(y.shrink(Int(Double(y.w) * k), Int(Double(y.h) * k)), Int(Double(y.w) * k), Int(Double(y.h) * k))
        busy = true
      } else { q.async { self.w.out.lowMem += 1 } }
      lastRead = t
      wantRead = 0
    }
    if due && w.out.lite { lastRead = t; wantRead = 0 }
    // 底下那一条单独取出来：先用省内存的办法认是哪个 App
    let bar = due && !busy || small != nil ? y.bottom(720) : nil
    let ms = Roads.nowMs()
    q.async { [weak self] in
      guard let self else { return }
      self.w.frame(ms)
      if self.flips.feed(grid, at: t) { self.w.flip(ms); self.wantRead = t + 2.5 }
      if let bar {
        let l = self.tabs.read(bar.px, bar.w, bar.h, top: bar.top)
        let quick = Reader.read(l)
        // 一看就是聊天：不用再认字，内容也就不会被读到
        if quick.cat == "chat" || small == nil { self.act(self.w.saw(quick.app.isEmpty ? self.liteSeen() : quick, ms)) } else { self.read(small!, l, ms) }
        self.busy = false
      }
      self.save()
    }
  }

  /// 不认字的时候：只知道共享开始后第一个打开的 App，其余靠划动判断
  private func liteSeen() -> Seen {
    var s = Seen()
    if w.out.segments.isEmpty || w.out.segments.last!.id < w.out.startedAt, let a = Catalog.byBundle(w.out.firstApp) { s.app = a.id; s.label = a.label; s.cat = a.cat }
    return s
  }

  private func read(_ g: Gray, _ tab: [TextLine], _ ms: Int64) {
    let t0 = now()
    d.set(true, forKey: "reading")
    if w.out.reads < 3 { w.out.reading = true; save(force: true) }
    var lines = [TextLine]()
    autoreleasepool {
      guard let img = g.image() else { return }
      let r = VNRecognizeTextRequest()
      r.recognitionLevel = .accurate          // 中文只有这一档能认
      r.recognitionLanguages = ["zh-Hans", "en-US"]
      r.usesLanguageCorrection = false        // 省内存，标题认个大概就够
      r.minimumTextHeight = 0.011
      do { try VNImageRequestHandler(cgImage: img, options: [:]).perform([r]) } catch { log.error("ocr \(error.localizedDescription)") }
      for o in r.results ?? [] {
        guard let s = o.topCandidates(1).first, s.confidence > 0.25 else { continue }
        let b = o.boundingBox
        lines.append(TextLine(s: s.string, x: b.minX, y: 1 - b.maxY, w: b.width, h: b.height))
      }
    }
    d.set(false, forKey: "reading")
    if w.out.reading { w.out.reading = false; save(force: true) }
    w.out.readMs = Int((now() - t0) * 1000)
    act(w.saw(Reader.read(lines + tab), ms))
    // 认完，文字也丢掉，只剩 Watcher 里那几个标签
  }

  // ---------------- 提醒 ----------------

  private func act(_ n: Nudge?) {
    guard let n else { return }
    let c = UNMutableNotificationContent()
    switch n {
    case let .road(road, app, label, unsure, title, body):
      c.title = title
      c.body = body
      c.categoryIdentifier = "road"
      c.userInfo = ["go": "gate", "road": road, "app": app, "label": label, "unsure": unsure, "floor": w.floor, "t": Roads.nowMs()]
    case let .worth(road, app, label):
      c.title = "刚才值吗？"
      c.body = "照实说，它只记账。按住这条，选一个。"
      c.categoryIdentifier = "worth"
      c.userInfo = ["go": "worth", "road": road, "app": app, "label": label]
    }
    c.sound = .default
    c.threadIdentifier = "road"
    let id = c.categoryIdentifier
    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [id])
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil)) { [log] e in if let e { log.error("notify \(e.localizedDescription)") } }
    save(force: true)
    Bridge.ring()
  }
}

/// 画面里的亮度那一层（灰度），不拷贝
private struct Luma {
  var buf: vImage_Buffer
  var w: Int, h: Int
  init?(_ pb: CVPixelBuffer) {
    let f = CVPixelBufferGetPixelFormatType(pb)
    guard f == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange || f == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
          let p = CVPixelBufferGetBaseAddressOfPlane(pb, 0) else { return nil }
    w = CVPixelBufferGetWidthOfPlane(pb, 0)
    h = CVPixelBufferGetHeightOfPlane(pb, 0)
    buf = vImage_Buffer(data: p, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: CVPixelBufferGetBytesPerRowOfPlane(pb, 0))
  }
  /// 小格子：每格里均匀取 36 个点求平均，很快
  func grid(_ nc: Int, _ nr: Int) -> [UInt8] {
    let p = buf.data.assumingMemoryBound(to: UInt8.self), row = buf.rowBytes
    var o = [UInt8](repeating: 0, count: nc * nr)
    for r in 0..<nr { for c in 0..<nc {
      var sum = 0
      for j in 0..<6 { for i in 0..<6 { sum += Int(p[((r * 6 + j) * h / (nr * 6)) * row + (c * 6 + i) * w / (nc * 6)]) } }
      o[r * nc + c] = UInt8(sum / 36)
    } }
    return o
  }
  /// 屏幕最下面 13%，缩到指定的宽
  func bottom(_ nw: Int) -> (px: [UInt8], w: Int, h: Int, top: Double) {
    var part = self
    let y0 = Int(Double(h) * 0.87), k = min(1, Double(nw) / Double(w))
    part.h = h - y0
    part.buf = vImage_Buffer(data: buf.data + y0 * buf.rowBytes, height: vImagePixelCount(part.h), width: buf.width, rowBytes: buf.rowBytes)
    let ow = Int(Double(w) * k), oh = Int(Double(part.h) * k)
    return (part.shrink(ow, oh), ow, oh, Double(y0) / Double(h))
  }
  func shrink(_ nw: Int, _ nh: Int) -> [UInt8] {
    var o = [UInt8](repeating: 0, count: nw * nh)
    o.withUnsafeMutableBytes { p in
      var s = buf
      var t = vImage_Buffer(data: p.baseAddress, height: vImagePixelCount(nh), width: vImagePixelCount(nw), rowBytes: nw)
      vImageScale_Planar8(&s, &t, nil, vImage_Flags(kvImageNoFlags))
    }
    return o
  }
}

/// 缩小以后的灰度图
private struct Gray {
  let px: [UInt8], w: Int, h: Int
  init(_ p: [UInt8], _ w: Int, _ h: Int) { px = p; self.w = w; self.h = h }
  func image() -> CGImage? {
    guard let p = CGDataProvider(data: Data(px) as CFData) else { return nil }
    return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
  }
}
