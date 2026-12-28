import SwiftUI
import MetalKit
import CoreMotion
import AVFoundation
import ImageIO

// 2.0 立体的照片：每张图拆成几层（人和手里的东西、架子、墙和地），每层都有远近。正着看和原来的照片一样，手指拖、手机歪，就能看到前后错开
// 文件在 Resources/Solid，怎么做出来的看 Tools/solid

// MARK: 读文件
struct SolidPaint: Equatable { var base: String, half: Int, marks: [(String, Double)]; var key: String { "\(half)" + marks.map { "\($0.0)\(Int($0.1 * 100))" }.joined() }; static func == (a: Self, b: Self) -> Bool { a.key == b.key } }
final class SolidPack: @unchecked Sendable {
    struct Layer { var color: MTLTexture, depth: MTLTexture, alpha: MTLTexture?, hide: MTLTexture?; var r: SIMD4<Float>; var lo: Float, hi: Float, hard: Bool, gw: Int, gh: Int }
    private struct Head: Decodable {
        struct L: Decodable { var c: [Int], d: [Int], a: [Int]?, s: [Int]?, lo: Float, hi: Float, g: [Int], r: [Float], hard: Int }
        var w: Float, h: Float, a: Float, b: Float, f: Float, p: Float, lim: [Float], dust: Bool, layers: [L], flow: Flow?
    }
    // 会动的图：每一格往哪边挪了多少（或者每一格有多远）
    struct Flow: Decodable { var b: [Int], w: Int, h: Int, n: Int, k: Float, depth: Bool }
    let w: Float, h: Float, a: Float, b_: Float, f: Float, p: Float, lo: Float, hi: Float, dust: Bool, layers: [Layer], flow: Flow?, field: MTLTexture?
    init?(_ data: Data, _ dev: MTLDevice, px: Int) {
        guard data.count > 8, data.prefix(4) == Data("S3D1".utf8) else { return nil }
        let n = Int(data[4]) | Int(data[5]) << 8 | Int(data[6]) << 16 | Int(data[7]) << 24, at = 8 + n
        guard data.count >= at, let q = try? JSONDecoder().decode(Head.self, from: data.subdata(in: 8..<at)), q.lim.count == 2 else { return nil }
        func cut(_ r: [Int]) -> Data? { guard r.count == 2, at + r[0] + r[1] <= data.count else { return nil }; return data.subdata(in: at + r[0]..<at + r[0] + r[1]) }
        let k = min(1, CGFloat(px) / CGFloat(max(q.w, q.h)))
        var ls: [Layer] = []
        for l in q.layers {
            guard l.r.count == 4, l.g.count == 2, let c = cut(l.c).flatMap({ Self.texture($0, dev, k, gray: false) }), let d = cut(l.d).flatMap({ Self.texture($0, dev, 1, gray: true) }) else { return nil }
            var m: MTLTexture?; if let a = l.a { guard let t = cut(a).flatMap({ Self.texture($0, dev, k, gray: true) }) else { return nil }; m = t }
            let e = l.s.flatMap(cut).flatMap { Self.texture($0, dev, 1, gray: true) }
            ls.append(Layer(color: c, depth: d, alpha: m, hide: e, r: SIMD4(l.r[0], l.r[1], l.r[2], l.r[3]), lo: l.lo, hi: l.hi, hard: l.hard == 1, gw: l.g[0], gh: l.g[1]))
        }
        guard !ls.isEmpty else { return nil }
        w = q.w; h = q.h; a = q.a; b_ = q.b; f = q.f; p = q.p; lo = q.lim[0]; hi = q.lim[1]; dust = q.dust; layers = ls
        if let x = q.flow, let z = cut(x.b), let raw = try? (z as NSData).decompressed(using: .zlib) as Data, raw.count == x.w * x.h * x.n * (x.depth ? 1 : 2) {
            let d = MTLTextureDescriptor(); d.textureType = .type2DArray; d.pixelFormat = x.depth ? .r8Unorm : .rg8Snorm; d.width = x.w; d.height = x.h; d.arrayLength = x.n; d.usage = .shaderRead; d.storageMode = .shared
            if let t = dev.makeTexture(descriptor: d) {
                let row = x.w * (x.depth ? 1 : 2), one = row * x.h
                raw.withUnsafeBytes { p in for i in 0..<x.n { t.replace(region: MTLRegionMake2D(0, 0, x.w, x.h), mipmapLevel: 0, slice: i, withBytes: p.baseAddress! + one * i, bytesPerRow: row, bytesPerImage: one) } }
                field = t; flow = x
            } else { field = nil; flow = nil }
        } else { field = nil; flow = nil }
    }
    // 身体图：把练到的肉涂红，再贴回立体的人身上
    init?(_ o: SolidPack, _ p: SolidPaint, _ dev: MTLDevice) {
        guard let base = UIImage(named: p.base)?.cgImage, var l = o.layers.last else { return nil }
        let w = base.width / 2, h = base.height; guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        c.setFillColor(red: 0.62, green: 0.65, blue: 0.68, alpha: 1); let box = CGRect(x: -w * p.half, y: 0, width: base.width, height: h)
        c.fill(CGRect(x: 0, y: 0, width: w, height: h)); c.draw(base, in: box); for m in p.marks { if let i = UIImage(named: m.0)?.cgImage { c.setAlpha(m.1); c.draw(i, in: box) } }
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false); t.usage = .shaderRead; t.storageMode = .shared
        guard let x = dev.makeTexture(descriptor: t), let b = c.data else { return nil }; x.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: b, bytesPerRow: w * 4)
        l.color = x; layers = [l]; self.w = o.w; self.h = o.h; a = o.a; b_ = o.b_; f = o.f; self.p = o.p; lo = o.lo; hi = o.hi; dust = false; flow = nil; field = nil
    }
    private static func texture(_ d: Data, _ dev: MTLDevice, _ k: CGFloat, gray: Bool) -> MTLTexture? {
        guard let s = CGImageSourceCreateWithData(d as CFData, [kCGImageSourceShouldCache: false] as CFDictionary), let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any], let pw = p[kCGImagePropertyPixelWidth] as? Int, let ph = p[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let im: CGImage? = k < 0.999 ? CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: max(8, Int(CGFloat(max(pw, ph)) * k))] as CFDictionary) : CGImageSourceCreateImageAtIndex(s, 0, nil)
        guard let im else { return nil }
        let w = im.width, h = im.height, row = gray ? w : w * 4
        let cs = gray ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!, info: UInt32 = gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        // 灰的是数字，不是颜色：照原样拿，不做颜色换算
        let raw = gray ? im.copy(colorSpace: cs) ?? im : im
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: row, space: cs, bitmapInfo: info) else { return nil }
        c.interpolationQuality = .none; c.draw(raw, in: CGRect(x: 0, y: 0, width: w, height: h))
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: gray ? .r8Unorm : .bgra8Unorm, width: w, height: h, mipmapped: false); t.usage = .shaderRead; t.storageMode = .shared
        guard let x = dev.makeTexture(descriptor: t), let b = c.data else { return nil }
        x.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: b, bytesPerRow: row); return x
    }
}
@MainActor enum SolidStore {
    private static let cache: NSCache<NSString, SolidPack> = { let c = NSCache<NSString, SolidPack>(); c.totalCostLimit = 170 << 20; return c }()
    private static let queue = DispatchQueue(label: "solid", qos: .userInitiated, attributes: .concurrent)
    private static var wait: [String: [(SolidPack?) -> Void]] = [:]
    static func url(_ n: String) -> URL? { Bundle.main.url(forResource: n, withExtension: "s3d", subdirectory: "Solid") ?? Bundle.main.url(forResource: n, withExtension: "s3d") }
    static func load(_ n: String, _ need: Int, _ paint: SolidPaint? = nil, _ done: @escaping (SolidPack?) -> Void) {
        if let paint {
            let k = "\(n)+\(paint.key)" as NSString; if let p = cache.object(forKey: k) { done(p); return }
            load(n, need) { o in guard let o, let g = SolidGPU.shared, let p = SolidPack(o, paint, g.dev) else { done(nil); return }; cache.setObject(p, forKey: k, cost: 200_000); done(p) }; return
        }
        let px = [260, 420, 680, 1050, 1600, 2400].first { $0 >= need } ?? 2400, k = "\(n)-\(px)"
        if let p = cache.object(forKey: k as NSString) { done(p); return }
        guard let g = SolidGPU.shared, let u = url(n) else { done(nil); return }
        if wait[k] != nil { wait[k]!.append(done); return }
        wait[k] = [done]; let dev = g.dev
        queue.async {
            let p = (try? Data(contentsOf: u, options: .mappedIfSafe)).flatMap { SolidPack($0, dev, px: px) }
            DispatchQueue.main.async {
                if let p { cache.setObject(p, forKey: k as NSString, cost: p.layers.reduce(0) { $0 + $1.color.width * $1.color.height * 4 + ($1.alpha.map { $0.width * $0.height } ?? 0) }) }
                (wait.removeValue(forKey: k) ?? []).forEach { $0(p) }
            }
        }
    }
}

// MARK: 显卡
@MainActor final class SolidGPU {
    static let shared = SolidGPU()
    let dev: MTLDevice, queue: MTLCommandQueue, pipe: MTLRenderPipelineState, dust: MTLRenderPipelineState, depth: MTLDepthStencilState, free: MTLDepthStencilState, none: MTLTexture, still: MTLTexture
    private var grids: [Int: (MTLBuffer, Int)] = [:]
    var videos: CVMetalTextureCache?
    private init?() {
        guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue() else { return nil }
        self.dev = dev; queue = q
        do {
            let lib = try dev.makeLibrary(source: Self.shader, options: nil)
            func make(_ v: String, _ f: String, add: Bool) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor(); d.vertexFunction = lib.makeFunction(name: v); d.fragmentFunction = lib.makeFunction(name: f); d.depthAttachmentPixelFormat = .depth32Float
                let c = d.colorAttachments[0]!; c.pixelFormat = .bgra8Unorm; c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .one; c.destinationRGBBlendFactor = add ? .one : .oneMinusSourceAlpha; c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .one
                return try dev.makeRenderPipelineState(descriptor: d)
            }
            pipe = try make("solidV", "solidF", add: false); dust = try make("dustV", "dustF", add: true)
        } catch { print("立体照片画不出来：\(error)"); return nil }
        let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = .less; d.isDepthWriteEnabled = true
        let e = MTLDepthStencilDescriptor(); e.depthCompareFunction = .less; e.isDepthWriteEnabled = false
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 1, height: 1, mipmapped: false); t.usage = .shaderRead; t.storageMode = .shared
        let y = MTLTextureDescriptor(); y.textureType = .type2DArray; y.pixelFormat = .rg8Snorm; y.width = 1; y.height = 1; y.arrayLength = 1; y.usage = .shaderRead; y.storageMode = .shared
        guard let a = dev.makeDepthStencilState(descriptor: d), let b = dev.makeDepthStencilState(descriptor: e), let n = dev.makeTexture(descriptor: t), let s = dev.makeTexture(descriptor: y) else { return nil }
        depth = a; free = b; none = n; still = s
        var z: UInt32 = 0; n.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &z, bytesPerRow: 4); var o: UInt16 = 0; s.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, slice: 0, withBytes: &o, bytesPerRow: 2, bytesPerImage: 2)
        CVMetalTextureCacheCreate(nil, nil, dev, nil, &videos)
    }
    // 一张网：格子越多，鼓起来的地方越细
    func grid(_ w: Int, _ h: Int) -> (MTLBuffer, Int)? {
        let k = w << 16 | h; if let g = grids[k] { return g }
        var x: [UInt32] = []; x.reserveCapacity(w * h * 6); let n = w + 1
        for j in 0..<h { for i in 0..<w { let a = UInt32(j * n + i), b = a + 1, c = a + UInt32(n), d = c + 1; x += [a, c, d, a, d, b] } }
        guard let b = dev.makeBuffer(bytes: x, length: x.count * 4) else { return nil }
        grids[k] = (b, x.count); return (b, x.count)
    }
    struct Uni { var rot = SIMD4<Float>.zero, m = SIMD4<Float>.zero, k = SIMD4<Float>.zero, l = SIMD4<Float>.zero, r = SIMD4<Float>.zero, v = SIMD4<Float>.zero, t = SIMD4<Float>.zero; var g = SIMD4<UInt32>.zero }
    static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    // rot: 转向的 cos sin；m: 远近的两个数、绕着哪里转、高宽比；k: 镜头、近、远、每个点几个贴图格；l: 最浅最深、硬不硬、是不是最后面；r: 在照片里哪一块；v: 亮一点、时间、有没有视频、放大一点；t: 第几格、挪多少、一共几格、是不是远近
    struct Uni { float4 rot, m, k, l, r, v, t; uint4 g; };
    struct VO { float4 at [[position]]; float2 uv; float2 q; };
    constexpr sampler lin(coord::normalized, filter::linear, address::clamp_to_edge);
    static float2 flow(texture2d_array<float> f, float2 q, constant Uni &u) { if (u.v.z < 0.5 || u.t.w > 0.5) return 0; uint n = uint(u.t.z), a = min(uint(u.t.x), n - 1), b = min(a + 1, n - 1); return mix(f.sample(lin, q, a, level(0)).rg, f.sample(lin, q, b, level(0)).rg, fract(u.t.x)) * u.t.y; }
    static float4 place(float2 q, float d, constant Uni &u, float2 out) {
        float z = 1 / (d * u.m.x + u.m.y); float3 P = float3((q.x - 0.5) * z / u.k.x, (q.y - 0.5) * u.m.w * z / u.k.x, z - u.m.z); P.xy *= out;
        float x1 = P.x * u.rot.x + P.z * u.rot.y, z1 = -P.x * u.rot.y + P.z * u.rot.x, y2 = P.y * u.rot.z - z1 * u.rot.w, z2 = P.y * u.rot.w + z1 * u.rot.z + u.m.z;
        return float4(2 * u.k.x * x1 * (1 + u.v.w), -2 * u.k.x / u.m.w * y2 * (1 + u.v.w), (z2 - u.k.y) * u.k.z / (u.k.z - u.k.y), z2);
    }
    vertex VO solidV(uint i [[vertex_id]], constant Uni &u [[buffer(0)]], texture2d<float> dep [[texture(0)]], texture2d_array<float> fl [[texture(1)]]) {
        uint n = u.g.x + 1, x = i % n, y = i / n; float2 g = float2(x, y) / float2(u.g.xy), q = mix(u.r.xy, u.r.zw, g); float d = dep.sample(lin, g, level(0)).r;
        if (u.t.w > 0.5 && u.v.z > 0.5) { uint m = uint(u.t.z), a = min(uint(u.t.x), m - 1), b = min(a + 1, m - 1); d = mix(fl.sample(lin, q, a, level(0)).r, fl.sample(lin, q, b, level(0)).r, fract(u.t.x)); }
        d = mix(u.l.x, u.l.y, d); VO o; o.uv = g; bool back = u.l.w > 0.5;
        float2 f = back || u.l.z > 0.5 ? float2(0) : flow(fl, q, u); o.q = q + f;      // 架子、墙不跟着人动
        float2 e = back ? float2(x == 0 || x == u.g.x ? 2.6 : 1, y == 0 || y == u.g.y ? 2.6 : 1) : float2(1);     // 最外面一圈往外拉，边上不会空
        o.at = place(o.q, d, u, e); return o;
    }
    fragment float4 solidF(VO i [[stage_in]], constant Uni &u [[buffer(0)]], texture2d<float> col [[texture(0)]], texture2d<float> al [[texture(1)]], texture2d<float> vid [[texture(2)]], texture2d<float> front [[texture(3)]], texture2d_array<float> fl [[texture(4)]]) {
        float3 c = col.sample(lin, i.uv).rgb; float a = 1; bool back = u.l.w > 0.5, film = u.v.z > 0.5;
        if (!back) {
            a = smoothstep(0.32, 0.72, al.sample(lin, i.uv).r);
            if (u.l.z > 0.5) { float2 s = float2(col.get_width(), col.get_height()); float k = min(length(dfdx(i.uv) * s), length(dfdy(i.uv) * s)) / max(u.k.w, 1e-4); a *= smoothstep(0.36, 0.56, k); }     // 硬的东西：拉得太长的地方不画
            if (a < 0.02) discard_fragment();
        }
        if (film) {
            // 视频里看得见的地方用视频；被人挡住的地方用补好的那张
            float seen = 1; float2 q = i.q;
            if (u.v.x > 0.5) seen = 1 - front.sample(lin, q - flow(fl, q, u)).r;
            float2 b = u.t.w > 0.5 ? float2(1) : smoothstep(float2(0), float2(0.02), q) * smoothstep(float2(0), float2(0.02), 1 - q); c = mix(c, vid.sample(lin, q).rgb, seen * b.x * b.y);
        }
        return float4(c * a, a);
    }
    // 光里飘的灰
    struct DO { float4 at [[position]]; float size [[point_size]]; float a; };
    static float rnd(uint n) { n = (n << 13) ^ n; n = n * (n * n * 15731u + 789221u) + 1376312589u; return float(n & 0x7fffffffu) / 2147483647.0; }
    vertex DO dustV(uint i [[vertex_id]], constant Uni &u [[buffer(0)]], texture2d<float> back [[texture(0)]]) {
        float a = rnd(i * 3 + 1), b = rnd(i * 5 + 7), c = rnd(i * 7 + 3), s = 0.4 + rnd(i * 11 + 5), t = u.v.y; float2 q = fract(float2(a + 0.012 * t * s + 0.02 * sin(t * 0.21 * s + a * 40), b - 0.006 * t * s + 0.015 * sin(t * 0.17 * s + b * 50))); float d = 0.12 + c * 0.75;
        DO o; o.at = place(q, d, u, float2(1)); float2 g = (q - u.r.xy) / (u.r.zw - u.r.xy); float3 e = back.sample(lin, g, level(0)).rgb; float lum = dot(e, float3(0.3, 0.6, 0.1)); float2 m = smoothstep(float2(0), float2(0.1), q) * smoothstep(float2(0), float2(0.1), 1 - q);
        o.size = max(1.2, u.k.w * (0.5 + 1.3 * c * c) * s); o.a = smoothstep(0.1, 0.5, lum) * m.x * m.y * (0.35 + 0.65 * abs(sin(t * 0.4 * s + c * 30))) * 0.5; return o;
    }
    fragment float4 dustF(DO i [[stage_in]], float2 p [[point_coord]]) { float r = length(p - 0.5) * 2, a = i.a * smoothstep(1.0, 0.1, r); return float4(float3(0.9, 0.95, 1) * a, 0); }
    """
}

// MARK: 转动：手指拖的、手机歪的
@MainActor final class Spin {
    fileprivate(set) var x: Double = 0, held = false
    var free = false                   // 能转一整圈的东西
    private var from: Double = 0, v: Double = 0, rest: Double = 0
    func move(_ dx: CGFloat, _ width: CGFloat) { if !held { held = true; from = x; SolidClock.shared.add(self) }; let k = Double(width) * 0.42; x = from - Double(dx) / max(60, k); if !free { x = max(-1.5, min(1.5, x)) } }
    func end(_ speed: CGFloat, _ width: CGFloat) { held = false; v = -Double(speed) / max(60, Double(width) * 0.42) * 0.35; rest = 0 }
    // 松手以后滑一下，停一会儿再慢慢转回来
    fileprivate func tick(_ dt: Double) -> Bool {
        guard !held else { return true }
        x += v * dt; v *= exp(-dt * 4.5); rest += dt; if abs(x) > 1.2, !free { v *= 0.6 }
        if rest > 0.9, free { let b = (x / 3.6).rounded() * 3.6; x = b + (x - b) * exp(-dt * min(2.4, (rest - 0.9) * 2)); if abs(x - b) < 0.002, abs(v) < 0.01 { x = 0; v = 0; return false }; return true }
        if rest > 0.9 { x *= exp(-dt * min(2.4, (rest - 0.9) * 2)) }
        if abs(x) < 0.002, abs(v) < 0.01 { x = 0; v = 0; return false }
        return true
    }
}
private struct SpinKey: EnvironmentKey { static let defaultValue: Spin? = nil }
extension EnvironmentValues { var spin: Spin? { get { self[SpinKey.self] } set { self[SpinKey.self] = newValue } } }
// 横着拖才算；上下滑留给页面，左边沿留给返回；里面有能横着滑的就让给它
struct TurnPan: UIGestureRecognizerRepresentable {
    var spin: Spin
    var limit: CGFloat = 0
    var moving: Binding<Bool>
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { let c = Coordinator(); c.limit = limit; return c }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let p = UIPanGestureRecognizer(); p.maximumNumberOfTouches = 1; p.delegate = context.coordinator; return p }
    func handleUIGestureRecognizerAction(_ p: UIPanGestureRecognizer, context: Context) {
        let w = p.view?.bounds.width ?? 390
        switch p.state {
        case .began: moving.wrappedValue = true
        case .changed: spin.move(p.translation(in: p.view).x, w)
        case .ended, .cancelled, .failed: spin.end(p.state == .ended ? p.velocity(in: p.view).x : 0, w); let m = moving; DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { m.wrappedValue = false }
        default: break }
    }
    func updateUIGestureRecognizer(_ p: UIPanGestureRecognizer, context: Context) { context.coordinator.limit = limit }
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var limit: CGFloat = 0
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { guard let p = g as? UIPanGestureRecognizer else { return true }; let v = p.velocity(in: p.view), o = p.location(in: nil); return abs(v.x) > abs(v.y) * 1.3 && o.x - p.translation(in: nil).x > 26 && (limit == 0 || o.y < limit) }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRequireFailureOf o: UIGestureRecognizer) -> Bool { if let s = o.view as? UIScrollView, o === s.panGestureRecognizer { return s.contentSize.width > s.bounds.width + 1 }; return false }
    }
}
private struct Turns: ViewModifier {
    var limit: CGFloat, free: Bool
    @State private var spin = Spin()
    @State private var moving = false
    // 正在拖着转的时候，下面的按钮先不算数：松手不会误点进去
    func body(content: Content) -> some View { spin.free = free; return content.environment(\.spin, spin).disabled(moving).gesture(TurnPan(spin: spin, limit: limit, moving: $moving)) }
}
extension View {
    // limit：从屏幕最上面往下多少以内开始拖才算（下面有别的能滑的东西）；不写就整块都算
    func turns(_ limit: CGFloat = 0, free: Bool = false) -> some View { modifier(Turns(limit: limit, free: free)) }
}

// 一个钟管所有的图：没有动的就不画，省电
@MainActor protocol SolidTicks: AnyObject { func tick(_ now: CFTimeInterval, _ tilt: SIMD2<Double>, _ calm: Bool) }
@MainActor final class SolidClock: NSObject {
    static let shared = SolidClock()
    private let views = NSHashTable<AnyObject>.weakObjects()
    private var spins: [Spin] = [], link: CADisplayLink?, last: CFTimeInterval = 0
    private let motion = CMMotionManager()
    private(set) var tilt = SIMD2<Double>.zero         // 手机歪了多少：左右、上下
    var covered = false                                 // 有一页被整个盖住了：看不见的不画
    private func hidden(_ v: AnyObject) -> Bool { var x = v as? UIView; while let y = x { if y.alpha < 0.01, y !== v { return true }; x = y.superview }; return false }
    private var calm: Bool { UIAccessibility.isReduceMotionEnabled }
    fileprivate func add(_ s: Spin) { if !spins.contains(where: { $0 === s }) { spins.append(s) } }
    func add(_ v: SolidTicks) { views.add(v); start() }
    private func start() {
        guard link == nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(tick)); let slow = ProcessInfo.processInfo.isLowPowerModeEnabled; l.preferredFrameRateRange = CAFrameRateRange(minimum: slow ? 20 : 30, maximum: slow ? 30 : 60, preferred: slow ? 30 : 60); l.add(to: .main, forMode: .common); link = l
        if motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive { motion.deviceMotionUpdateInterval = 1 / 50; motion.startDeviceMotionUpdates() }
    }
    private func stop() { link?.invalidate(); link = nil; last = 0; motion.stopDeviceMotionUpdates(); tilt = .zero }
    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp, dt = min(0.05, max(0.001, last == 0 ? 0.016 : now - last)); last = now
        if !calm, let m = motion.deviceMotion { tilt.x += m.rotationRate.y * dt * 1.5; tilt.y += m.rotationRate.x * dt * 1.5 }
        let k = exp(-dt / 1.9); tilt *= k; tilt.x = max(-1.1, min(1.1, tilt.x)); tilt.y = max(-1.1, min(1.1, tilt.y))
        spins.removeAll { !$0.tick(dt) }
        let all = views.allObjects; if all.isEmpty { stop(); return }
        for v in all where !covered || !hidden(v) { (v as? SolidTicks)?.tick(now, tilt, calm) }
    }
}

// MARK: 一张立体的图
final class SolidBox: UIView, SolidTicks {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metal: CAMetalLayer { layer as! CAMetalLayer }
    var name = "", live = false, clear = false, paint: SolidPaint?, spin: Spin?, film: Film?, ready: (() -> Void)?
    private var pack: SolidPack?, asked = "", zbuf: MTLTexture?, drawn = SIMD3<Double>(9, 9, 9), born = 0.0, shown = false
    override init(frame: CGRect) {
        super.init(frame: frame); isUserInteractionEnabled = false; isOpaque = false; backgroundColor = .clear; alpha = 0
        metal.device = SolidGPU.shared?.dev; metal.pixelFormat = .bgra8Unorm; metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB); metal.framebufferOnly = true; metal.maximumDrawableCount = 3; metal.isOpaque = true
    }
    required init?(coder: NSCoder) { nil }
    override func didMoveToWindow() { super.didMoveToWindow(); if window != nil { SolidClock.shared.add(self); film?.play() } else { film?.pause() } }
    override func layoutSubviews() {
        super.layoutSubviews(); guard bounds.width > 2, bounds.height > 2, let s = window?.screen.scale ?? Optional(UIScreen.main.scale) else { return }
        let k = min(s, 2600 / max(bounds.width, bounds.height)), z = CGSize(width: (bounds.width * k).rounded(), height: (bounds.height * k).rounded())
        if metal.drawableSize != z { metal.drawableSize = z; zbuf = nil; drawn.x = 9 }
        fetch(Int(max(z.width, z.height)))
    }
    func set(_ n: String, _ p: SolidPaint? = nil) { guard n != name || p != paint else { return }; name = n; paint = p; clear = p != nil; metal.isOpaque = !clear; pack = nil; asked = ""; alpha = 0; shown = false; setNeedsLayout() }
    private func fetch(_ need: Int) {
        let k = "\(name)-\(need)"; guard k != asked, !name.isEmpty else { return }; asked = k; let n = name
        let c = paint; SolidStore.load(n, need, c) { [weak self] p in guard let self, self.name == n, self.paint == c, let p else { return }; self.pack = p; self.drawn.x = 9 }
    }
    func tick(_ now: CFTimeInterval, _ tilt: SIMD2<Double>, _ calm: Bool) {
        guard let p = pack, let w = window, !isHidden, bounds.width > 2 else { return }
        let f = convert(bounds, to: w); guard f.maxY > -20, f.minY < w.bounds.height + 20, f.maxX > -20, f.minX < w.bounds.width + 20 else { return }
        if born == 0 { born = now }
        // 页面往下滑的时候，图也跟着轻轻转一点
        let sy = Double((f.midY / w.bounds.height - 0.5) * 0.5), t = now - born, sway = live && !calm ? sin(t * 0.42) * 0.22 + exp(-t * 0.6) * sin(t * 1.7) * 0.8 : 0     // 刚打开先自己转一下，一看就知道是立体的
       
        var x = (spin?.x ?? 0) + tilt.x * 0.8 + sway + Self.push, y = tilt.y * 0.8 + (live ? 0 : max(-0.5, min(0.5, sy)))
        x = x / pow(1 + abs(x * x * x), 1 / 3); y = y / pow(1 + abs(y * y * y), 1 / 3)
        let fresh = film?.step() ?? false, moving = live && p.dust && !calm
        guard fresh || moving || abs(x - drawn.x) > 0.0012 || abs(y - drawn.y) > 0.002 else { return }
        draw(p, x, y, t); drawn = SIMD3(x, y, t)
    }
    private static let still: Double = { let a = ProcessInfo.processInfo.arguments; return a.contains("-sgDemo") ? a.firstIndex(of: "-sgTurn").flatMap { $0 + 1 < a.count ? Double(a[$0 + 1]) : nil } ?? 0 : 0 }()     // 截图用
    private static let dance = ProcessInfo.processInfo.arguments.contains("-sgSpin")      // 录像用：自己来回转
    static var push: Double { dance ? sin(CACurrentMediaTime() * 1.25) * 0.95 : still }
    private func draw(_ p: SolidPack, _ x: Double, _ y: Double, _ t: Double) {
        guard let g = SolidGPU.shared, metal.drawableSize.width > 1, let cb = g.queue.makeCommandBuffer(), let d = metal.nextDrawable() else { return }
        let W = d.texture.width, H = d.texture.height
        if zbuf?.width != W || zbuf?.height != H { let q = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: W, height: H, mipmapped: false); q.usage = .renderTarget; q.storageMode = .memoryless; zbuf = g.dev.makeTexture(descriptor: q) }
        let r = MTLRenderPassDescriptor(); r.colorAttachments[0].texture = d.texture; r.colorAttachments[0].loadAction = .clear; r.colorAttachments[0].storeAction = .store; r.colorAttachments[0].clearColor = clear ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0) : MTLClearColor(red: 5 / 255, green: 6 / 255, blue: 7 / 255, alpha: 1)
        r.depthAttachment.texture = zbuf; r.depthAttachment.loadAction = .clear; r.depthAttachment.storeAction = .dontCare; r.depthAttachment.clearDepth = 1
        guard let e = cb.makeRenderCommandEncoder(descriptor: r) else { return }
        let ya = Float(x < 0 ? -x * Double(p.lo) : x * Double(p.hi)) * .pi / 180, pa = Float(y * 4.5) * .pi / 180
        var u = SolidGPU.Uni(); u.rot = SIMD4(cos(ya), sin(ya), cos(pa), sin(pa)); u.m = SIMD4(p.a, p.b_, p.p, p.h / p.w)
        let shot = film?.texture, on = shot != nil && (p.flow != nil || film?.flat == true); if let f = p.flow { u.t = SIMD4(Float(film?.frame ?? 0), f.k, Float(f.n), f.depth ? 1 : 0) }
        e.setRenderPipelineState(g.pipe); e.setDepthStencilState(g.depth); e.setVertexTexture(p.field ?? g.still, index: 1); e.setFragmentTexture(shot ?? g.none, index: 2); e.setFragmentTexture(p.field ?? g.still, index: 4)
        // 开场、练完、破纪录：整个画面都在动，一格一格都有自己的远近
        if on, let f = p.flow, f.depth, let shot, let q = g.grid(76, 136), let l = p.layers.first {
            let yb = ya * 0.42; u.rot = SIMD4(cos(yb), sin(yb), cos(pa), sin(pa)); u.k = SIMD4(p.f, 0.25, 60, 1); u.l = SIMD4(0, 1, 0, 1); u.r = SIMD4(0, 0, 1, 1); u.v = SIMD4(0, Float(t), 1, Float(min(1, abs(x))) * 0.1); u.g = SIMD4(76, 136, 0, 0)      // 转的时候放大一点，边上才不会露出来

            e.setVertexBytes(&u, length: MemoryLayout<SolidGPU.Uni>.stride, index: 0); e.setFragmentBytes(&u, length: MemoryLayout<SolidGPU.Uni>.stride, index: 0); e.setVertexTexture(l.depth, index: 0); e.setFragmentTexture(shot, index: 0); e.setFragmentTexture(g.none, index: 1); e.setFragmentTexture(g.none, index: 3)
            e.drawIndexedPrimitives(type: .triangle, indexCount: q.1, indexType: .uint32, indexBuffer: q.0, indexBufferOffset: 0)
            e.endEncoding(); cb.present(d); cb.commit(); show(); return
        }
        for l in p.layers {
            let back = l.alpha == nil, k = Float(l.color.width) / max(1, (l.r.z - l.r.x) * Float(W))
            u.k = SIMD4(p.f, 0.25, 60, k); u.l = SIMD4(l.lo, l.hi, l.hard ? 1 : 0, back ? 1 : 0); u.r = l.r; u.v = SIMD4(l.hide != nil ? 1 : 0, Float(t), on ? 1 : 0, 0)
            let small = max(W, H) < 700, gw = min(l.gw, small ? 90 : 220), gh = min(l.gh, small ? 120 : 330); u.g = SIMD4(UInt32(gw), UInt32(gh), 0, 0)
            guard let q = g.grid(gw, gh) else { continue }
            e.setVertexBytes(&u, length: MemoryLayout<SolidGPU.Uni>.stride, index: 0); e.setFragmentBytes(&u, length: MemoryLayout<SolidGPU.Uni>.stride, index: 0)
            e.setVertexTexture(l.depth, index: 0); e.setFragmentTexture(l.color, index: 0); e.setFragmentTexture(l.alpha ?? g.none, index: 1); e.setFragmentTexture(l.hide ?? g.none, index: 3)
            e.drawIndexedPrimitives(type: .triangle, indexCount: q.1, indexType: .uint32, indexBuffer: q.0, indexBufferOffset: 0)
        }
        if live, p.dust, let b = p.layers.first, !UIAccessibility.isReduceMotionEnabled {
            u.r = b.r; u.k.w = Float(W) / 390 * 1.5; e.setRenderPipelineState(g.dust); e.setDepthStencilState(g.free); e.setVertexBytes(&u, length: MemoryLayout<SolidGPU.Uni>.stride, index: 0); e.setVertexTexture(b.color, index: 0); e.drawPrimitives(type: .point, vertexStart: 0, vertexCount: 110)
        }
        e.endEncoding(); cb.present(d); cb.commit()
        show()
    }
    private func show() { if !shown { shown = true; UIView.animate(withDuration: 0.18, delay: 0.02) { self.alpha = 1 }; ready?() } }
}

// MARK: 会动的图：视频贴在立体的人身上
@MainActor final class Film {
    let loop: Bool, flat: Bool
    private(set) var texture: MTLTexture?, frame = 0.0
    private var keep: CVMetalTexture?, player = AVPlayer(), out: AVPlayerItemVideoOutput, span = 1.0, token: NSObjectProtocol?, awake: NSObjectProtocol?, on = false, over = false
    init(_ url: URL, loop: Bool, sound: Bool, flat: Bool, onEnd: (() -> Void)?) {
        self.loop = loop; self.flat = flat
        out = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferMetalCompatibilityKey as String: true])
        player.isMuted = !sound; player.preventsDisplaySleepDuringVideoPlayback = false; player.audiovisualBackgroundPlaybackPolicy = .pauses
        let asset = AVURLAsset(url: url)
        Task { [weak self] in
            guard let d = try? await asset.load(.duration) else { return }
            // 循环的：首尾接很多遍，接头就不会卡一下
            var a: AVAsset = asset; if loop { let c = AVMutableComposition(); for i in 0..<24 { try? await c.insertTimeRange(CMTimeRange(start: .zero, duration: d), of: asset, at: CMTimeMultiply(d, multiplier: Int32(i))) }; a = c }
            guard let self else { return }
            self.span = max(0.1, d.seconds); let item = AVPlayerItem(asset: a); item.add(self.out); self.player.replaceCurrentItem(with: item); if !loop { self.player.actionAtItemEnd = .pause }
            self.token = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in MainActor.assumeIsolated { guard let self else { return }; if loop { self.player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { _ in }; self.player.play() } else if !self.over { self.over = true; onEnd?() } } }
            self.awake = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { guard let self, self.on, loop else { return }; self.player.play() } }
            if self.on { self.player.play() }
        }
    }
    func play() { on = true; if !over { player.play() } }
    func pause() { on = false; player.pause() }
    func stop() { pause(); [token, awake].compactMap { $0 }.forEach { NotificationCenter.default.removeObserver($0) }; token = nil; awake = nil; player.replaceCurrentItem(with: nil) }
    // 有新的一帧就拿来
    func step() -> Bool {
        let t = out.itemTime(forHostTime: CACurrentMediaTime()); var at = CMTime.zero
        guard out.hasNewPixelBuffer(forItemTime: t), let b = out.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &at), let c = SolidGPU.shared?.videos else { return false }
        var m: CVMetalTexture?; CVMetalTextureCacheCreateTextureFromImage(nil, c, b, nil, .bgra8Unorm, CVPixelBufferGetWidth(b), CVPixelBufferGetHeight(b), 0, &m)
        guard let m, let x = CVMetalTextureGetTexture(m) else { return false }
        keep = m; texture = x; frame = (at.seconds.truncatingRemainder(dividingBy: span)) * 24; return true
    }
}

// MARK: 放进页面里。用法和 Image(名字).resizable() 一样
struct SolidHost: UIViewRepresentable {
    var name: String, live: Bool, video: String?, loop: Bool, sound: Bool, onEnd: (() -> Void)?
    @Environment(\.spin) private var spin
    func makeUIView(context: Context) -> SolidBox {
        let v = SolidBox(); v.live = live; v.spin = spin; v.set(name)
        if let video, !(loop && UIAccessibility.isReduceMotionEnabled), let u = Bundle.main.url(forResource: video, withExtension: "mp4") { v.film = Film(u, loop: loop, sound: sound, flat: false, onEnd: onEnd) }
        return v
    }
    func updateUIView(_ v: SolidBox, context: Context) { v.live = live; v.spin = spin; v.set(name) }
    static func dismantleUIView(_ v: SolidBox, coordinator: ()) { v.film?.stop(); v.film = nil }
}
// 小身体图的一个人
struct SolidBody: UIViewRepresentable {
    var name: String, paint: SolidPaint
    @Environment(\.spin) private var spin
    func makeUIView(context: Context) -> SolidBox { let v = SolidBox(); v.spin = spin; v.set(name, paint); return v }
    func updateUIView(_ v: SolidBox, context: Context) { v.spin = spin; v.set(name, paint) }
}
struct Pic: View {
    var name: String
    var live = false                   // 页面上最大的那张：自己轻轻晃，光里有灰
    var video: String?
    var loop = true
    var sound = false
    var onEnd: (() -> Void)?
    init(_ name: String, live: Bool = false, video: String? = nil, loop: Bool = true, sound: Bool = false, onEnd: (() -> Void)? = nil) { self.name = name; self.live = live; self.video = video; self.loop = loop; self.sound = sound; self.onEnd = onEnd }
    var body: some View {
        Image(name).resizable().overlay {
            if SolidStore.url(name) != nil, SolidGPU.shared != nil { SolidHost(name: name, live: live, video: video, loop: loop, sound: sound, onEnd: onEnd).id("\(name)-\(video ?? "")").allowsHitTesting(false).accessibilityHidden(true) }
            else if let video, let u = Bundle.main.url(forResource: video, withExtension: "mp4") { Clip(url: u, loop: loop, sound: sound, onEnd: onEnd).id(video) }
        }
    }
}
