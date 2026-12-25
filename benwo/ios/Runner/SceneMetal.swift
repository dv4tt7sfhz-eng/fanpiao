import CoreMotion
import Flutter
import ImageIO
import MetalKit
import SwiftUI

// 原生页面共用的东西：手机倾斜、显卡、照片做的金属和夜里的湖。

/// 手机倾斜，-1 到 1。原生画面自己用，也通过 benwo/tilt 送给 Flutter
@MainActor
final class Tilt: NSObject, FlutterStreamHandler {
  static let me = Tilt()
  private let m = CMMotionManager()
  private var zero: (Double, Double)?
  private(set) var now = CGPoint.zero
  private var users = 0
  private var away = false
  private var sink: FlutterEventSink?

  private override init() {
    super.init()
    // 听着雨锁屏时 App 还在跑，看不见的倾斜就不用算了，省电
    for (n, v) in [(UIApplication.didEnterBackgroundNotification, true), (UIApplication.willEnterForegroundNotification, false)] {
      NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.away = v; self?.sync() }
      }
    }
  }

  func use(_ on: Bool) {
    users = max(0, users + (on ? 1 : -1))
    sync()
  }

  private func sync() {
    let on = users > 0 && !away && !UIAccessibility.isReduceMotionEnabled
    if on, !m.isDeviceMotionActive, m.isDeviceMotionAvailable {
      m.deviceMotionUpdateInterval = 1 / 30
      m.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in
        guard let d else { return }
        MainActor.assumeIsolated { self?.take(d.attitude.roll, d.attitude.pitch) }
      }
    } else if !on, m.isDeviceMotionActive { m.stopDeviceMotionUpdates(); zero = nil }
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

/// 显卡这边：图读成贴图；着色器只编一次。可以在后台线程里做
enum Gpu {
  static let dev = MTLCreateSystemDefaultDevice()
  static let queue = dev?.makeCommandQueue()
  static let lib = dev?.makeDefaultLibrary()
  private static let lock = NSLock()
  private static var pipes: [String: MTLRenderPipelineState] = [:]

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

// ======================= 材质 =======================

/// 照片里的那块金属：两头（四角）按照片原样，中间拉长，和 metal.dart 的 Slab 一样。
/// steel 亮的拉丝，pill 暗的喷砂，plate 喷砂的卡片；宽高一样时前两种用圆的那张照片
struct Slab: View {
  enum Stuff { case steel, pill, plate }
  let stuff: Stuff
  /// 圆角，只有 plate 用
  var radius: CGFloat = 26

  private static func photo(_ n: String) -> CGImage? { Asset.url("assets/lamp/\(n).webp").flatMap { UIImage(contentsOfFile: $0.path) }?.cgImage }
  private static let steel = photo("steel")
  private static let pill = photo("pill")
  private static let plate = photo("plate")
  private static let coin = photo("coin")
  private static let ring = photo("ring")

  /// 用哪张、缩多少、四边各留多少不拉
  private func cut(_ s: CGSize) -> (CGImage, CGFloat, EdgeInsets)? {
    let w = max(1, s.width / 2 - 0.5), h = max(1, s.height / 2 - 0.5)
    if stuff == .plate {
      guard let g = Self.plate else { return nil }
      let k = 78 / radius, a = min(82 / k, min(w, h)) // 照片里的圆角是 78 点
      return (g, k, EdgeInsets(top: a, leading: a, bottom: a, trailing: a))
    }
    let bright = stuff == .steel
    if abs(s.width - s.height) < 1, let g = bright ? Self.coin : Self.ring {
      return (g, CGFloat(g.height) / s.height, EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
    }
    guard let g = bright ? Self.steel : Self.pill else { return nil }
    let k = CGFloat(g.height) / s.height, end: CGFloat = bright ? 101 : 80, a = min(end / k, w)
    return (g, k, EdgeInsets(top: 0, leading: a, bottom: 0, trailing: a))
  }

  var body: some View {
    let light: Double = stuff == .steel ? 1 : (stuff == .pill ? 0.62 : 0.66)
    GeometryReader { box in
      if box.size.height > 1, let c = cut(box.size) {
        Image(uiImage: UIImage(cgImage: c.0, scale: c.1, orientation: .up)).resizable(capInsets: c.2, resizingMode: .stretch).colorMultiply(Color(white: light))
      } else {
        RoundedRectangle(cornerRadius: stuff == .plate ? radius : box.size.height / 2, style: .continuous).fill(Color(white: stuff == .steel ? 0.72 : 0.16))
      }
    }.allowsHitTesting(false).accessibilityHidden(true)
  }
}

/// 夜里的湖，光球浮在上面：原生的说明页垫在最上面，跟着内容一起滚
struct Lake: View {
  let width: CGFloat
  /// 状态栏多高：光球放在它下面一点
  let top: CGFloat
  private static let far = Asset.url("assets/lamp/far.webp").flatMap { UIImage(contentsOfFile: $0.path) }
  private static let wide = Asset.url("assets/lamp/wide.webp").flatMap { UIImage(contentsOfFile: $0.path) }

  var body: some View {
    // 照片多大、光球在照片的哪（像素，和 lamp_in.glsl 里的一样）。平板用横的那张
    let pad = width > 500, k: CGFloat = pad ? 1 : width / 941
    let size = pad ? CGSize(width: 1536, height: 1024) : CGSize(width: 941, height: 1672)
    let ball = pad ? CGPoint(x: 768, y: 331) : CGPoint(x: 470, y: 351)
    Color.clear.frame(width: width, height: top + 300)
      .overlay(alignment: .topLeading) {
        if let i = pad ? Self.wide : Self.far {
          Image(uiImage: i).resizable().frame(width: size.width * k, height: size.height * k).offset(x: width / 2 - ball.x * k, y: top + 48 - ball.y * k)
        }
      }
      .overlay {
        LinearGradient(stops: [.init(color: Ink.night, location: 0), .init(color: Ink.night.opacity(0), location: 0.12), .init(color: Ink.night.opacity(0), location: 0.38), .init(color: Ink.night, location: 0.9)], startPoint: .top, endPoint: .bottom)
      }
      .clipped().allowsHitTesting(false).accessibilityHidden(true)
  }
}
