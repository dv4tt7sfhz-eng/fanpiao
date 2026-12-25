import CoreMotion
import Flutter
import ImageIO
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

enum SceneClock {
  private static let t0 = CACurrentMediaTime()
  static var t: Double { 9 + CACurrentMediaTime() - t0 }
}

struct SceneView: UIViewRepresentable {
  let name: String
  /// 开始暗、全暗、多暗、右边从哪开始暗。不给就用表里的（整屏）
  var fade: [Float]?

  func makeUIView(context: Context) -> SceneCanvas { SceneCanvas() }
  func updateUIView(_ v: SceneCanvas, context: Context) { v.show(name, fade: fade) }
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
    guard let c = picture(p)?.cgImage, let t = upload(c) else { return nil }
    cache.setObject(t, forKey: p as NSString, cost: c.width * c.height * 4)
    return t
  }

  /// 读一张图原样传给显卡，不进缓存（换路页自己管，关掉就放掉）
  static func load(_ url: URL) -> MTLTexture? {
    guard let s = CGImageSourceCreateWithURL(url as CFURL, nil), let c = CGImageSourceCreateImageAtIndex(s, 0, nil) else { return nil }
    return upload(c)
  }

  /// 按图自己的色彩空间画进内存，字节不做任何颜色换算（说明图里存的是数）
  private static func upload(_ c: CGImage) -> MTLTexture? {
    guard let g = dev else { return nil }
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
    return t
  }

  static func pipe(_ fx: String) -> MTLRenderPipelineState? { make("scene_v", "scene_\(fx)") }
  /// 换路页的镜头（Trip.metal）
  static func trip(_ fx: String) -> MTLRenderPipelineState? { make("trip_v", "f_\(fx)") }

  /// 编的时候不占着锁：后台编大的着色器时，主线程拿别的不用等
  private static func make(_ vertex: String, _ fragment: String) -> MTLRenderPipelineState? {
    lock.lock()
    let old = pipes[fragment]
    lock.unlock()
    if let old { return old }
    guard let g = dev, let l = lib else { return nil }
    let d = MTLRenderPipelineDescriptor()
    d.vertexFunction = l.makeFunction(name: vertex)
    d.fragmentFunction = l.makeFunction(name: fragment)
    d.colorAttachments[0].pixelFormat = .bgra8Unorm
    if fragment == "f_lamp_in" { // 盖在小屋上面的那一层，透的地方露出小屋
      d.colorAttachments[0].isBlendingEnabled = true
      d.colorAttachments[0].sourceRGBBlendFactor = .one
      d.colorAttachments[0].sourceAlphaBlendFactor = .one
      d.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
      d.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
    }
    guard d.vertexFunction != nil, d.fragmentFunction != nil, let p = try? g.makeRenderPipelineState(descriptor: d) else { return nil }
    lock.lock()
    pipes[fragment] = p
    lock.unlock()
    return p
  }

}

final class SceneCanvas: UIView, MTKViewDelegate {
  private var mtk: MTKView?
  private let still = UIImageView()
  private var key = ""
  private var def: SceneDef?
  private var tex: [MTLTexture] = []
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

  func show(_ name: String, fade: [Float]?) {
    guard let d = SceneTable.all[name] else { return }
    self.fade = fade ?? Array(d.v[2..<6])
    let k = name
    if k == key { return }
    key = k
    def = d
    born = SceneClock.t
    let two = d.im2.isEmpty ? d.im : (d.im2.hasSuffix("_blur") ? "m/" + d.im2 : d.im2)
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
    let t = SceneClock.t
    let goal = Tilt.me.now
    tilt.x += (goal.x - tilt.x) * 0.06; tilt.y += (goal.y - tilt.y) * 0.06
    let s = view.drawableSize, open = Float(min(1, (t - born) / 0.8))
    var u: [Float] = [Float(s.width), Float(s.height), Float(t), 0, Float(tilt.x), Float(tilt.y), d.v[0], d.v[1], Float(tex[0].width), Float(tex[0].height), 1 - (1 - open) * (1 - open), 1]
    u += fade
    u += [0.043, 0.047, 0.055, 0.5 + 0.5 * sin(Float(t) * 0.21)]
    u += d.v[6..<18]
    u += d.v[18..<26]; u += [0, 0, -1, 0, 0, 0, -1, 0]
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
  static let dark = Asset.url("assets/tex/dark.webp").flatMap { UIImage(contentsOfFile: $0.path) }
}

/// 照片里的那块金属：两头按照片原样，中间拉长（和 metal.dart 的 Slab 一样）。steel 亮的拉丝，pill 暗的喷砂
struct Slab: View {
  enum Stuff { case steel, pill }
  let stuff: Stuff
  private static let steel = Asset.url("assets/lamp/steel.webp").flatMap { UIImage(contentsOfFile: $0.path) }?.cgImage
  private static let pill = Asset.url("assets/lamp/pill.webp").flatMap { UIImage(contentsOfFile: $0.path) }?.cgImage
  var body: some View {
    let bright = stuff == .steel, g = bright ? Self.steel : Self.pill
    GeometryReader { box in
      if let g, box.size.height > 1 {
        let k = CGFloat(g.height) / box.size.height, l: CGFloat = bright ? 101 : 80, r = CGFloat(g.width) - (bright ? 361 : 380), half = max(1, box.size.width / 2 - 0.5)
        Image(uiImage: UIImage(cgImage: g, scale: k, orientation: .up))
          .resizable(capInsets: EdgeInsets(top: 0, leading: min(l / k, half), bottom: 0, trailing: min(r / k, half)), resizingMode: .stretch)
          .colorMultiply(bright ? .white : Color(white: 0.62))
      } else {
        Capsule().fill(Color(white: bright ? 0.72 : 0.16)).overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 1))
      }
    }.allowsHitTesting(false)
  }
}

/// 图铺满给它的那块地方，多出来的裁掉。直接 scaledToFill 会把外面撑大，盖住别的字
struct Fill: View {
  let image: UIImage?
  var body: some View {
    Color.clear.overlay { if let i = image { Image(uiImage: i).resizable().scaledToFill() } }.clipped().allowsHitTesting(false)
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
