import MetalKit
import SwiftUI

// 换路页的「一镜到底」：小屋、雨窗、书、台灯下的纸，中间是一段段镜头。着色器在 Trip.metal（tool/trip/ 生成），走哪一段在 TripPath.swift。

/// 镜头：在哪、要去哪、走到哪了。画面（TripCanvas）每画一帧让它走一步
@MainActor
final class RoadCamera {
  private(set) var at: TripPath.Spot
  private(set) var goal: TripPath.Spot
  private(set) var move: TripPath.Move?
  private(set) var close = 0.0
  private(set) var failed = false
  /// 开头走了多少：0 光球在湖上，1 已经在窗里（没有开头也是 1）
  private(set) var intro: Double
  /// 画面第一次出来是什么时候
  var lit: Double?
  /// 「画面会动」关了、系统开了「减弱动态效果」
  let still: Bool
  /// 不走路，直接到位（still，或者测试时的 RoadFlow.fast）
  let instant: Bool
  private var closeTo = 0.0
  private var extra: [TripPath.Spot] = []
  private var began = 0.0
  private var waiting: Double?
  private var toldNear = false
  private var toldLanded = false

  var ready: (([TripPath.Res]) -> Bool)?
  var poke: (() -> Void)?
  /// 差 0.4 秒就到了
  var near: ((TripPath.Spot) -> Void)?
  /// 到了，画面也备好了
  var landed: ((TripPath.Spot) -> Void)?

  init(at: TripPath.Spot, fast: Bool, lamp: Bool = false) {
    self.at = at
    goal = at
    still = UIAccessibility.isReduceMotionEnabled || UserDefaults.standard.bool(forKey: "flutter.sceneStill")
    instant = still || fast
    intro = lamp && !instant ? 0 : 1
  }

  /// 要去哪；close：到了以后走近；then：之后可能还要去哪（先备好）
  func head(_ to: TripPath.Spot, close on: Bool, then: [TripPath.Spot]) {
    closeTo = on ? 1 : 0
    extra = then
    if to != goal {
      goal = to
      toldNear = false
      toldLanded = false
      waiting = nil
    }
    poke?()
  }

  var moving: Bool { (intro > 0 && intro < 1) || move != nil || abs((at == goal ? closeTo : 0) - close) > 0.002 }

  /// 现在要备着的，按先后排好：眼前的、路上的、目的地的、做事要用的。不在里面的图可以放掉
  var wanted: [TripPath.Res] {
    var l = intro < 1 ? TripPath.lampNeeds : []
    l += TripPath.needs(at)
    if let m = move { l += TripPath.needs(m) }
    l += TripPath.needs(from: at, to: goal)
    var s = goal
    for e in extra {
      l += TripPath.needs(from: s, to: e)
      s = e
    }
    var seen = Set<TripPath.Res>()
    return l.filter { seen.insert($0).inserted }
  }

  /// 着色器、图用不了：以后只换静止的照片
  func fail() {
    if failed { return }
    failed = true
    intro = 1
    move = nil
    poke?()
  }

  /// 开头那段用不了：直接从小屋开始
  func skipLamp() {
    intro = 1
    poke?()
  }

  func step(_ t: Double, _ dt: Double) {
    if intro < 1 && !failed {
      // 先看清光球（亮起来以后），小屋也备好了，再动身
      let ok = (lit.map { t - $0 > 0.35 } ?? false) && has(TripPath.needs(at))
      if ok { waiting = nil } else { wait(t) }
      intro = TripPath.lamp(intro, dt, ready: ok)
      if intro < 1 { return }
      poke?()
    }
    if instant || failed {
      at = goal
      move = nil
      close = closeTo
      if failed || has(TripPath.needs(at)) { arrive() } else { wait(t) }
      return
    }
    if let m = move {
      let u = t - began, end = TripPath.end(m)
      let seconds: Double
      switch m {
      case let .ride(_, _, _, s): seconds = s
      case let .dip(y, s):
        seconds = s
        if u >= s / 2 && at != .place(y) { at = .place(y); close = 0 }
      }
      if end == goal && u >= seconds - 0.4 { tellNear() }
      if u >= seconds {
        at = end
        move = nil
        poke?()
      }
      return
    }
    let target = at == goal ? closeTo : 0
    close += (target - close) * (1 - exp(-dt * 1.9))
    if abs(target - close) < 0.0005 { close = target }
    if at != goal, let m = TripPath.next(at, goal) {
      // 走近着的时候先退回来，再走下一段
      if case .ride = m, close > 0.02 { return }
      // 那一段还没备好就等
      if has(TripPath.needs(m)) {
        move = m
        began = t
        waiting = nil
        poke?()
      } else {
        wait(t)
      }
    } else if has(TripPath.needs(at)) {
      waiting = nil
      arrive()
    } else {
      wait(t)
    }
  }

  private func has(_ l: [TripPath.Res]) -> Bool { ready?(l) ?? false }

  /// 等了太久：当它用不了
  private func wait(_ t: Double) {
    if ready == nil { return }
    if let w = waiting { if t - w > 12 { fail() } } else { waiting = t }
  }

  private func tellNear() {
    if toldNear { return }
    toldNear = true
    let g = goal
    DispatchQueue.main.async { [weak self] in self?.near?(g) }
  }

  private func arrive() {
    tellNear()
    if toldLanded { return }
    toldLanded = true
    let g = goal
    DispatchQueue.main.async { [weak self] in self?.landed?(g) }
  }

  /// 这一帧画什么
  func view(_ t: Double) -> (fx: String, p: Double, close: Double, expo: Double) {
    if case let .ride(shot, from, to, seconds)? = move {
      return (shot, from + (to - from) * TripPath.smooth((t - began) / seconds), 0, 1)
    }
    var expo = 1.0
    if case let .dip(_, seconds)? = move { expo = TripPath.dipExpo(t - began, seconds) }
    switch at {
    case let .place(x): return ("place_\(x)", 0, close, expo)
    case let .paper(s): return (TripPath.page, TripPath.paperP(s), 0, expo)
    }
  }
}

struct RoadScene: UIViewRepresentable {
  let cam: RoadCamera
  func makeUIView(context: Context) -> TripCanvas { TripCanvas(cam) }
  func updateUIView(_ v: TripCanvas, context: Context) {}
  static func dismantleUIView(_ v: TripCanvas, coordinator: ()) { v.stop() }
}

/// 图和着色器都在后台备；这一页关掉，图跟着放掉
final class TripCanvas: UIView, MTKViewDelegate {
  private let cam: RoadCamera
  private var mtk: MTKView?
  private let photo = UIImageView()
  private var tex: [String: MTLTexture] = [:]
  private var pipes: [String: MTLRenderPipelineState] = [:]
  private var asked = Set<TripPath.Res>()
  private let loader = DispatchQueue(label: "benwo.trip", qos: .userInitiated)
  /// 小屋用哪个钟点的照片
  private let sky: String
  private var born: Double?
  private var last = SceneClock.t
  private var tilt = CGPoint.zero
  private var quality = 1.0
  private var slow = 0, seen = 0, flying = 0, errors = 0
  private var live = false
  private var stopped = false

  init(_ cam: RoadCamera) {
    self.cam = cam
    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    sky = TripPath.sky(Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60)
    super.init(frame: .zero)
    backgroundColor = UIColor(red: 0.043, green: 0.047, blue: 0.055, alpha: 1)
    isAccessibilityElement = false
    photo.contentMode = .scaleAspectFill
    photo.clipsToBounds = true
    photo.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(photo)
    cam.ready = { [weak self] l in self?.has(l) ?? false }
    cam.poke = { [weak self] in DispatchQueue.main.async { self?.sync() } }
    if let g = Gpu.dev, Gpu.queue != nil, Gpu.lib != nil {
      let v = MTKView(frame: .zero, device: g)
      v.colorPixelFormat = .bgra8Unorm
      v.framebufferOnly = true
      v.isOpaque = true
      v.autoResizeDrawable = false // 画小一点，再拉满屏幕
      v.preferredFramesPerSecond = cam.still ? 1 : 30
      v.delegate = self
      v.isPaused = true
      addSubview(v)
      mtk = v
    }
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      if self.mtk == nil { self.cam.fail() }
      self.sync()
    }
  }
  required init?(coder: NSCoder) { fatalError() }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    let on = window != nil && !stopped
    if on != live { live = on; Tilt.me.use(on) }
    mtk?.isPaused = !on || cam.failed
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    photo.frame = bounds
    mtk?.frame = bounds
    resize()
  }

  func stop() {
    stopped = true
    mtk?.isPaused = true
    mtk?.delegate = nil
    cam.poke = nil
    cam.ready = nil
    tex = [:]
    pipes = [:]
    if live { live = false; Tilt.me.use(false) }
  }

  private func resize() {
    guard let v = mtk, bounds.width > 0, bounds.height > 0 else { return }
    let s = window?.screen.scale ?? UIScreen.main.scale
    let w = bounds.width * s, h = bounds.height * s
    let k = CGFloat(TripPath.scale(pixels: Double(w * h), quality: quality))
    let size = CGSize(width: (w * k).rounded(.down), height: (h * k).rounded(.down))
    if v.drawableSize != size { v.drawableSize = size }
  }

  // ---------------- 备图、备着色器 ----------------

  private func has(_ l: [TripPath.Res]) -> Bool {
    l.allSatisfy { r in
      switch r {
      case let .fx(f): return pipes[f] != nil
      case let .art(a): return tex[a] != nil
      }
    }
  }

  /// now → 这个钟点的照片
  private func file(_ a: String) -> URL? { a.contains("/") ? Asset.url("assets/\(a).webp") : Asset.url("assets/trip/\(a.hasPrefix("now") ? sky + String(a.dropFirst(3)) : a).webp") }

  private func sync() {
    if stopped { return }
    if !cam.failed && mtk != nil {
      let want = cam.wanted
      var arts = Set<String>()
      for r in want { if case let .art(a) = r { arts.insert(a) } }
      // 用不着的图放掉
      for k in Array(tex.keys) where !arts.contains(k) {
        tex[k] = nil
        asked.remove(.art(k))
      }
      for r in want where !asked.contains(r) {
        asked.insert(r)
        load(r)
      }
    }
    cam.step(SceneClock.t, 0)
    if cam.failed { fallback() } else {
      pace()
      if cam.still { mtk?.draw() } // 不动的时候一秒才画一次，变了马上补一张
    }
  }

  private func load(_ r: TripPath.Res) {
    switch r {
    case let .fx(f):
      loader.async { [weak self] in
        let p = Gpu.trip(f)
        DispatchQueue.main.async { self?.got(f, p) }
      }
    case let .art(a):
      let u = file(a)
      loader.async { [weak self] in
        let x = u.flatMap { Gpu.load($0) }
        DispatchQueue.main.async { self?.got(a, x) }
      }
    }
  }

  private func got(_ f: String, _ p: MTLRenderPipelineState?) {
    if stopped { return }
    if let p { pipes[f] = p } else if f == TripPath.lampFx { cam.skipLamp() } else { cam.fail() }
    sync()
  }

  private func got(_ a: String, _ x: MTLTexture?) {
    if stopped { return }
    if let x { tex[a] = x } else if a.contains("/") { cam.skipLamp() } else { cam.fail() }
    sync()
  }

  /// 画不了会动的：静止的照片；纸就是一张纸色
  private func fallback() {
    mtk?.isPaused = true
    mtk?.isHidden = true
    tex = [:]
    switch cam.at {
    case let .place(x):
      photo.backgroundColor = nil
      photo.image = file(x).flatMap { UIImage(contentsOfFile: $0.path) }
    case .paper:
      photo.image = nil
      photo.backgroundColor = UIColor(red: 0.79, green: 0.80, blue: 0.80, alpha: 1)
    }
  }

  // ---------------- 画 ----------------

  private func pace() {
    guard let v = mtk else { return }
    let intro = born.map { SceneClock.t - $0 < 0.8 } ?? true
    // 镜头在走：跟着屏幕刷新；站着：30 帧
    let fps = cam.still ? 1 : (cam.moving || intro ? (window?.screen.maximumFramesPerSecond ?? 60) : 30)
    if v.preferredFramesPerSecond != fps { v.preferredFramesPerSecond = fps }
  }

  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

  func draw(in view: MTKView) {
    if stopped { return }
    let t = SceneClock.t, dt = min(0.05, max(0, t - last))
    last = t
    cam.step(t, dt)
    if cam.failed { fallback(); return }
    pace()
    let f = cam.view(t), names = TripPath.art(f.fx), l = names.compactMap { tex[$0] }
    // 光球还在湖上、把小屋全盖住的时候，小屋不用画
    let base = l.count == names.count && (cam.intro >= 1 || cam.intro > 0.44) ? pipes[f.fx] : nil
    let lake = cam.intro < 1 ? TripPath.lake.compactMap { tex[$0] } : [], over = lake.count == 3 ? pipes[TripPath.lampFx] : nil
    guard flying < 2, cam.intro < 1 ? over != nil : base != nil, let r = view.currentRenderPassDescriptor, let d = view.currentDrawable,
          let b = Gpu.queue?.makeCommandBuffer(), let e = b.makeRenderCommandEncoder(descriptor: r) else { return }
    let goal = Tilt.me.now, k = CGFloat(1 - exp(-dt * 3.6))
    tilt.x += (goal.x - tilt.x) * k
    tilt.y += (goal.y - tilt.y) * k
    if born == nil { born = t; cam.lit = t }
    let open = cam.still ? 1 : min(1, (t - (born ?? t)) / 0.8) // 从黑里亮起来
    let expo = f.expo * (1 - (1 - open) * (1 - open))
    // uSize2 uTilt2 uTime uP uClose uGlow uExpo
    func pass(_ p: MTLRenderPipelineState, _ art: [MTLTexture], _ at: Double) {
      let u: [Float] = [Float(d.texture.width), Float(d.texture.height), Float(tilt.x * 0.8), Float(tilt.y * 0.8), Float(t), Float(at), Float(f.close), 1, Float(expo)]
      e.setRenderPipelineState(p)
      e.setFragmentBytes(u, length: u.count * 4, index: 0)
      for (i, x) in art.enumerated() { e.setFragmentTexture(x, index: i) }
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }
    if let base { pass(base, l, f.p) }
    if let over, cam.intro < 1 { pass(over, lake, cam.intro) }
    e.endEncoding()
    b.present(d)
    flying += 1
    Self.watch(b) { [weak self] gpu, bad in DispatchQueue.main.async { self?.took(gpu, bad) } }
    b.commit()
  }

  private nonisolated static func watch(_ b: MTLCommandBuffer, _ done: @escaping @Sendable (Double, Bool) -> Void) {
    b.addCompletedHandler { c in done(c.gpuEndTime - c.gpuStartTime, c.status == .error) }
  }

  /// 一帧画完：镜头在动时超过 18 毫秒的多了，就画小一点
  private func took(_ gpu: Double, _ bad: Bool) {
    flying -= 1
    if stopped { return }
    if bad {
      errors += 1
      if errors > 8 { cam.fail() }
      return
    }
    errors = 0
    var shrink = gpu > 0.2 // 慢得离谱，站着也要缩
    if cam.moving && !cam.still {
      seen += 1
      if gpu > 0.018 { slow += 1 }
      if seen >= 12 {
        if slow > 5 { shrink = true }
        seen = 0
        slow = 0
      }
    }
    if shrink && quality > 0.3 {
      quality *= 0.8
      resize()
    }
  }
}
