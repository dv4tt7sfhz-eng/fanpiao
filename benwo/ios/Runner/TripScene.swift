import MetalKit
import SwiftUI

// 换路页的「一镜到底」：小屋、雨窗、书、台灯下的纸，中间是一段段镜头。着色器在 Trip.metal（tool/trip/ 生成），镜头走到哪在 TripPath.swift。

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
    cam.eye = self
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
    if cam.eye === self { cam.poke = nil; cam.ready = nil }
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
      photo.backgroundColor = UIColor(red: 0.894, green: 0.902, blue: 0.898, alpha: 1) // 和安卓的纸一样 #E4E6E5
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
    // 在后台画会被系统判成出错，攒够几次就再也不动了
    if stopped || UIApplication.shared.applicationState == .background { return }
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
