import CoreMotion
import Flutter
import MetalKit
import SwiftUI

// 会动的画面：和 Flutter 那边（lib/ui/kit/scene.dart）是同一份着色器、同一张参数表，由 tool/scene/ 生成。

/// 手机倾斜，-1 到 1。原生画面自己用，也通过 benwo/tilt 送给 Flutter
@MainActor
final class Tilt: NSObject, FlutterStreamHandler {
  static let me = Tilt()
  private let m = CMMotionManager()
  private var zero: (Double, Double)?
  private(set) var now = CGPoint.zero
  private var users = 0
  private var sink: FlutterEventSink?

  func use(_ on: Bool) {
    users = max(0, users + (on ? 1 : -1))
    if users > 0, !m.isDeviceMotionActive, m.isDeviceMotionAvailable, !UIAccessibility.isReduceMotionEnabled {
      m.deviceMotionUpdateInterval = 1 / 30
      m.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in
        guard let d else { return }
        MainActor.assumeIsolated { self?.take(d.attitude.roll, d.attitude.pitch) }
      }
    } else if users == 0 { m.stopDeviceMotionUpdates(); zero = nil }
  }

  /// 拿着的姿势慢慢当成「正」，所以怎么拿都行
  private func take(_ r: Double, _ p: Double) {
    var z = zero ?? (r, p)
    z.0 += (r - z.0) * 0.012; z.1 += (p - z.1) * 0.012
    zero = z
    now = CGPoint(x: max(-1, min(1, (r - z.0) * 2.4)), y: max(-1, min(1, (p - z.1) * 2.4)))
    sink?([Double(now.x), Double(now.y)])
  }

  nonisolated func onListen(withArguments a: Any?, eventSink e: @escaping FlutterEventSink) -> FlutterError? {
    MainActor.assumeIsolated { sink = e; use(true) }
    return nil
  }
  nonisolated func onCancel(withArguments a: Any?) -> FlutterError? {
    MainActor.assumeIsolated { sink = nil; use(false) }
    return nil
  }
}

/// 从外面控制一个画面：水面起涟漪、涟漪推开到下一个地方
@MainActor
final class SceneControl: ObservableObject {
  fileprivate var rings: [(CGPoint, Double, Float)] = []
  fileprivate var wipeAt: Double?
  fileprivate var done: (() -> Void)?
  var glow: Float = 1

  func ripple(_ at: CGPoint = CGPoint(x: 0.5, y: 0.47), _ power: Float = 1) {
    rings.insert((at, SceneClock.t, power), at: 0)
    if rings.count > 4 { rings.removeLast() }
  }
  func wipe(_ then: @escaping () -> Void) { wipeAt = SceneClock.t; done = then }
}

enum SceneClock {
  private static let t0 = CACurrentMediaTime()
  static var t: Double { 9 + CACurrentMediaTime() - t0 }
}

struct SceneView: UIViewRepresentable {
  let name: String
  var next: String?
  var control: SceneControl?
  /// 开始暗、全暗、多暗、右边从哪开始暗。不给就用表里的（整屏）
  var fade: [Float]?

  func makeUIView(context: Context) -> SceneCanvas { SceneCanvas() }
  func updateUIView(_ v: SceneCanvas, context: Context) { v.show(name, next: next, control: control, fade: fade) }
  static func dismantleUIView(_ v: SceneCanvas, coordinator: ()) { v.stop() }
}

/// 显卡这边：图读成贴图、着色器编好，都只做一次。可以在后台线程里做
enum Gpu {
  static let dev = MTLCreateSystemDefaultDevice()
  static let queue = dev?.makeCommandQueue()
  static let lib = dev?.makeDefaultLibrary()
  private static let lock = NSLock()
  private static var pipes: [String: MTLRenderPipelineState] = [:]
  private static let cache = NSCache<NSString, AnyObject>()

  static func picture(_ p: String) -> UIImage? { Asset.url("assets/scene/\(p).webp").flatMap { UIImage(contentsOfFile: $0.path) } }

  static func texture(_ p: String) -> MTLTexture? {
    if let t = cache.object(forKey: p as NSString) as? MTLTexture { return t }
    guard let g = dev, let c = picture(p)?.cgImage else { return nil }
    let w = c.width, h = c.height
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
    d.usage = .shaderRead
    guard let t = g.makeTexture(descriptor: d) else { return nil }
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ok = px.withUnsafeMutableBytes { b -> Bool in
      guard let x = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: c.colorSpace ?? CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
      x.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
      return true
    }
    guard ok else { return nil }
    px.withUnsafeBytes { t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: w * 4) }
    cache.setObject(t, forKey: p as NSString, cost: w * h * 4)
    return t
  }

  static func pipe(_ fx: String) -> MTLRenderPipelineState? {
    lock.lock(); defer { lock.unlock() }
    if let p = pipes[fx] { return p }
    guard let g = dev, let l = lib else { return nil }
    let d = MTLRenderPipelineDescriptor()
    d.vertexFunction = l.makeFunction(name: "scene_v")
    d.fragmentFunction = l.makeFunction(name: "scene_\(fx)")
    d.colorAttachments[0].pixelFormat = .bgra8Unorm
    let p = try? g.makeRenderPipelineState(descriptor: d)
    pipes[fx] = p
    return p
  }

}

final class SceneCanvas: UIView, MTKViewDelegate {
  private var mtk: MTKView?
  private let still = UIImageView()
  private var key = ""
  private var def: SceneDef?
  private var tex: [MTLTexture] = []
  private weak var control: SceneControl?
  private var fade: [Float] = []
  private var born = SceneClock.t
  private var tilt = CGPoint.zero
  private var live = false

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = UIColor(red: 0.043, green: 0.047, blue: 0.055, alpha: 1)
    isAccessibilityElement = false
    still.contentMode = .scaleAspectFill
    still.clipsToBounds = true
    still.frame = bounds
    still.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(still)
    guard let g = Gpu.dev, Gpu.queue != nil, Gpu.lib != nil else { return }
    let v = MTKView(frame: bounds, device: g)
    v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    v.colorPixelFormat = .bgra8Unorm
    v.framebufferOnly = true
    v.isOpaque = true
    // 「画面会动」关了、系统开了「减弱动态效果」、没有显卡的模拟器：慢慢动
    let quiet = UIAccessibility.isReduceMotionEnabled || UserDefaults.standard.bool(forKey: "flutter.sceneStill")
    v.preferredFramesPerSecond = quiet ? 1 : 60
    v.delegate = self
    v.isPaused = true
    addSubview(v)
    mtk = v
  }
  required init?(coder: NSCoder) { fatalError() }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    let on = window != nil
    if on != live { live = on; Tilt.me.use(on) }
    mtk?.isPaused = !on || tex.isEmpty
  }
  func stop() { mtk?.isPaused = true; if live { live = false; Tilt.me.use(false) } }

  func show(_ name: String, next: String?, control: SceneControl?, fade: [Float]?) {
    self.control = control
    guard let d = SceneTable.all[name] else { return }
    self.fade = fade ?? Array(d.v[2..<6])
    let k = "\(name)|\(next ?? "")"
    if k == key { return }
    key = k
    def = d
    born = SceneClock.t
    let two = d.fx == "water" ? (next.flatMap { SceneTable.all[$0]?.im } ?? d.im) : (d.im2.isEmpty ? d.im : (d.im2.hasSuffix("_blur") ? "m/" + d.im2 : d.im2))
    let names = [d.im, two, "m/" + d.map]
    guard mtk != nil else { still.image = Gpu.picture(d.im); return }
    DispatchQueue.global(qos: .userInitiated).async {
      let l = names.compactMap { Gpu.texture($0) }
      DispatchQueue.main.async { [weak self] in
        guard let self, self.key == k else { return }
        if l.count == 3, Gpu.pipe(d.fx) != nil {
          self.tex = l
          self.born = SceneClock.t
          self.mtk?.isPaused = self.window == nil
        } else {
          self.mtk?.isHidden = true
          self.still.image = Gpu.picture(d.im)
        }
      }
    }
  }

  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

  func draw(in view: MTKView) {
    guard tex.count == 3, let d = def, let p = Gpu.pipe(d.fx), let r = view.currentRenderPassDescriptor, let b = Gpu.queue?.makeCommandBuffer(),
          let e = b.makeRenderCommandEncoder(descriptor: r) else { return }
    let t = SceneClock.t, c = control
    let goal = Tilt.me.now
    tilt.x += (goal.x - tilt.x) * 0.06; tilt.y += (goal.y - tilt.y) * 0.06
    var mix: Float = 0
    if let w = c?.wipeAt {
      let k = min(1, (t - w) / 1.9)
      mix = Float(0.5 - 0.5 * cos(k * .pi))
      if k >= 1, let f = c?.done { c?.done = nil; DispatchQueue.main.async(execute: f) }
    }
    let s = view.drawableSize, open = Float(min(1, (t - born) / 0.8))
    var u: [Float] = [Float(s.width), Float(s.height), Float(t), mix, Float(tilt.x), Float(tilt.y), d.v[0], d.v[1], Float(tex[0].width), Float(tex[0].height), 1 - (1 - open) * (1 - open), c?.glow ?? 1]
    u += fade
    u += [0.043, 0.047, 0.055, 0.5 + 0.5 * sin(Float(t) * 0.21)]
    u += d.v[6..<18]
    if d.fx == "water" {
      for i in 0..<4 {
        if let g = c?.rings, i < g.count, t - g[i].1 < 9 { u += [Float(g[i].0.x), Float(g[i].0.y), Float(t - g[i].1), g[i].2] } else { u += [0, 0, -1, 0] }
      }
    } else { u += d.v[18..<26]; u += [0, 0, -1, 0, 0, 0, -1, 0] }
    e.setRenderPipelineState(p)
    e.setFragmentBytes(u, length: u.count * 4, index: 0)
    for i in 0..<3 { e.setFragmentTexture(tex[i], index: i) }
    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    e.endEncoding()
    if let w = view.currentDrawable { b.present(w) }
    b.commit()
  }
}

// ======================= 材质 =======================

enum Tex {
  static let titanium = Asset.url("assets/tex/titanium.webp").flatMap { UIImage(contentsOfFile: $0.path) }
  static let dark = Asset.url("assets/tex/dark.webp").flatMap { UIImage(contentsOfFile: $0.path) }
  static let paper = Asset.url("assets/tex/paper.webp").flatMap { UIImage(contentsOfFile: $0.path) }
}

/// 图铺满给它的那块地方，多出来的裁掉。直接 scaledToFill 会把外面撑大，盖住别的字
struct Fill: View {
  let image: UIImage?
  var body: some View {
    Color.clear.overlay { if let i = image { Image(uiImage: i).resizable().scaledToFill() } }.clipped().allowsHitTesting(false)
  }
}

/// 喷砂钛：真的贴图，上亮下暗，一道跟着倾斜走的反光
struct Titanium: View {
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: UIAccessibility.isReduceMotionEnabled)) { _ in
      let x = 0.5 + Tilt.me.now.x * 0.55 + sin(SceneClock.t * 0.23) * 0.42
      ZStack {
        LinearGradient(colors: [Color(red: 0.957, green: 0.965, blue: 0.973), Color(red: 0.75, green: 0.773, blue: 0.796)], startPoint: .top, endPoint: .bottom)
        Fill(image: Tex.titanium)
        LinearGradient(stops: [.init(color: .white.opacity(0.45), location: 0), .init(color: .white.opacity(0.12), location: 0.32), .init(color: .clear, location: 0.55), .init(color: Color(red: 0.04, green: 0.055, blue: 0.07).opacity(0.17), location: 1)], startPoint: .top, endPoint: .bottom)
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .white.opacity(0.42), location: 0.5), .init(color: .clear, location: 1)], startPoint: .init(x: x - 0.22, y: 0), endPoint: .init(x: x + 0.22, y: 1))
      }
    }
  }
}

/// 发黑的金属卡片
struct DarkMetal: View {
  var radius: CGFloat = 26
  var body: some View {
    let s = RoundedRectangle(cornerRadius: radius, style: .continuous)
    ZStack {
      Color(red: 0.075, green: 0.082, blue: 0.094).opacity(0.86)
      Fill(image: Tex.dark).opacity(0.5)
    }.clipShape(s).overlay(s.strokeBorder(LinearGradient(colors: [.white.opacity(0.25), .white.opacity(0.07)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
  }
}
