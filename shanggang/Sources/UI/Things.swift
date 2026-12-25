import SwiftUI
import MetalKit

// 2.0 真的建出来的东西：杠铃片、月亮，能转一整圈。贴的还是原来那几张照片
@MainActor final class ThingGPU {
    static let shared = ThingGPU()
    struct V { var p: SIMD4<Float>, n: SIMD4<Float> }          // p.w：0 橡胶 1 铁圈 2 侧面 3 月亮
    struct Uni { var rot = SIMD4<Float>.zero, light = SIMD4<Float>.zero, k = SIMD4<Float>.zero }      // rot: 左右、上下的 cos sin；light: 光从哪来、最暗多少；k: 高宽比、镜头、远近、哪一种
    let g: SolidGPU, pipe: MTLRenderPipelineState, plate: (MTLBuffer, Int), moon: (MTLBuffer, Int)
    private var pics: [String: MTLTexture] = [:]
    private init?() {
        guard let g = SolidGPU.shared else { return nil }; self.g = g
        do {
            let lib = try g.dev.makeLibrary(source: Self.shader, options: nil), d = MTLRenderPipelineDescriptor(); d.vertexFunction = lib.makeFunction(name: "thingV"); d.fragmentFunction = lib.makeFunction(name: "thingF"); d.depthAttachmentPixelFormat = .depth32Float; d.rasterSampleCount = 4; d.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipe = try g.dev.makeRenderPipelineState(descriptor: d)
        } catch { print("建出来的东西画不出来：\(error)"); return nil }
        // 杠铃片：把截面绕一圈。截面照着照片里的几道台阶来（半径按片的半径算）
        let side: [(Float, Float, Float)] = [(0.150, 0.075, 1), (0.165, 0.105, 1), (0.205, 0.105, 1), (0.216, 0.080, 1), (0.216, 0.080, 0), (0.385, 0.080, 0), (0.402, 0.060, 0), (0.722, 0.060, 0), (0.742, 0.110, 0), (0.948, 0.110, 0), (0.985, 0.088, 0), (0.997, 0.070, 2)]
        let line = side + side.reversed().map { ($0.0, -$0.1, $0.2) } + [side[0]]
        var v: [V] = []; let n = 120
        for i in 0..<line.count - 1 {
            let a = line[i], b = line[i + 1], d = SIMD2(b.0 - a.0, b.1 - a.1), l = (d * d).sum().squareRoot(); guard l > 1e-5 else { continue }
            let m = SIMD2(-d.y, d.x) / l, w = i + 1 == line.count - 1 ? 1 : max(a.2, b.2) == 2 && abs(d.y) > abs(d.x) ? 2 : a.2          // 外面那一侧
            for j in 0..<n { let t = Float(j) / Float(n) * 2 * .pi, u = Float(j + 1) / Float(n) * 2 * .pi
                func at(_ q: (Float, Float, Float), _ t: Float) -> V { V(p: SIMD4(q.0 * cos(t), q.0 * sin(t), q.1, Float(w)), n: SIMD4(m.x * cos(t), m.x * sin(t), m.y, 0)) }
                v += [at(a, t), at(b, t), at(b, u), at(a, t), at(b, u), at(a, u)] }
        }
        var s: [V] = []; let r = 44, c = 72
        for i in 0..<r { for j in 0..<c {
            func at(_ i: Int, _ j: Int) -> V { let a = Float(i) / Float(r) * .pi, b = Float(j) / Float(c) * 2 * .pi, p = SIMD3(sin(a) * cos(b), cos(a), sin(a) * sin(b)); return V(p: SIMD4(p, 3), n: SIMD4(p, 0)) }
            s += [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j), at(i + 1, j + 1), at(i, j + 1)] } }
        guard let x = g.dev.makeBuffer(bytes: v, length: v.count * MemoryLayout<V>.stride), let y = g.dev.makeBuffer(bytes: s, length: s.count * MemoryLayout<V>.stride) else { return nil }
        plate = (x, v.count); moon = (y, s.count)
    }
    func pic(_ n: String) -> MTLTexture? {
        if let t = pics[n] { return t }
        guard let im = UIImage(named: n)?.cgImage, let c = CGContext(data: nil, width: im.width, height: im.height, bitsPerComponent: 8, bytesPerRow: im.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        c.draw(im, in: CGRect(x: 0, y: 0, width: im.width, height: im.height))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: im.width, height: im.height, mipmapped: true); d.usage = .shaderRead; d.storageMode = .shared
        guard let t = g.dev.makeTexture(descriptor: d), let b = c.data else { return nil }; t.replace(region: MTLRegionMake2D(0, 0, im.width, im.height), mipmapLevel: 0, withBytes: b, bytesPerRow: im.width * 4)
        if let q = g.queue.makeCommandBuffer(), let e = q.makeBlitCommandEncoder() { e.generateMipmaps(for: t); e.endEncoding(); q.commit() }
        pics[n] = t; return t
    }
    static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct V { float4 p, n; };
    struct Uni { float4 rot, light, k; };
    struct VO { float4 at [[position]]; float3 w, n, o; float kind; };
    static float3 turn(float3 p, float4 r) { float3 a = float3(p.x * r.x + p.z * r.y, p.y, -p.x * r.y + p.z * r.x); return float3(a.x, a.y * r.z - a.z * r.w, a.y * r.w + a.z * r.z); }
    vertex VO thingV(uint i [[vertex_id]], const device V *vs [[buffer(0)]], constant Uni &u [[buffer(1)]]) {
        V v = vs[i]; VO o; o.o = v.p.xyz; o.kind = v.p.w; o.w = turn(v.p.xyz, u.rot); o.n = turn(v.n.xyz, u.rot); float z = u.k.z - o.w.z; o.at = float4(o.w.x * u.k.y, o.w.y * u.k.y * u.k.x, (z - 0.1) * 0.5, z); return o; }
    fragment float4 thingF(VO i [[stage_in]], constant Uni &u [[buffer(1)]], texture2d<float> pic [[texture(0)]]) {
        constexpr sampler s(coord::normalized, filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(4));
        float3 N = normalize(i.n), V = normalize(float3(0, 0, u.k.z) - i.w), L = normalize(u.light.xyz); float2 q = i.o.xy;
        if (i.kind > 2.5) {          // 月亮：正面是照片，背面是照片反过来
            float3 c = pic.sample(s, float2(0.5 + q.x * 0.496, 0.5 - q.y * 0.496)).rgb; float2 e = float2(0.004, 0); float h = c.g, hx = pic.sample(s, float2(0.5 + (q.x + e.x) * 0.496, 0.5 - q.y * 0.496)).g, hy = pic.sample(s, float2(0.5 + q.x * 0.496, 0.5 - (q.y + e.x) * 0.496)).g;
            float3 B = normalize(N + turn(float3((h - hx), (h - hy), 0), u.rot) * 1.1); float d = smoothstep(-0.03, 0.22, dot(N, L)) * mix(1.0, 0.72 + 0.5 * saturate(dot(B, L)), 0.75), rim = 1 - pow(1 - saturate(dot(N, V)), 5.0) * 0.35;
            return float4(c * (u.light.w + (1 - u.light.w) * d) * rim, 1);
        }
        float r = length(q); float2 t = q; if (i.kind > 1.5) t = q / max(r, 1e-3) * 0.955;
        float3 c = pic.sample(s, float2(0.5 + t.x * 0.4865, 0.5 - t.y * 0.4865)).rgb; bool iron = i.kind > 0.5 && i.kind < 1.5; if (iron) c = max(c, float3(0.16));
        float nl = saturate(dot(N, L)), nh = saturate(dot(N, normalize(L + V))), nv = saturate(dot(N, V)), rough = iron ? 60.0 : 18.0; float3 L2 = normalize(float3(0.9, 0.25, -0.35));
        float3 o = c * (0.42 + 0.78 * nl) + (iron ? c * 1.6 : float3(0.16)) * pow(nh, rough) + float3(0.55, 0.6, 0.66) * (pow(1 - nv, 4.0) * 0.22 + saturate(dot(N, L2)) * 0.22) * (0.4 + c);
        return float4(o, 1);
    }
    """
}
final class ThingBox: UIView, SolidTicks {
    enum Kind: Equatable { case plate(Int), moon(Double) }
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metal: CAMetalLayer { layer as! CAMetalLayer }
    var kind = Kind.plate(1) { didSet { if kind != oldValue { drawn.x = 99 } } }
    var spin: Spin?
    private var born = 0.0, drawn = SIMD2<Double>(99, 0), zbuf: MTLTexture?, ms: MTLTexture?
    override init(frame: CGRect) { super.init(frame: frame); isUserInteractionEnabled = false; isOpaque = false; backgroundColor = .clear; metal.device = ThingGPU.shared?.g.dev; metal.pixelFormat = .bgra8Unorm; metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB); metal.isOpaque = false; metal.framebufferOnly = true }
    required init?(coder: NSCoder) { nil }
    override func didMoveToWindow() { super.didMoveToWindow(); if window != nil { SolidClock.shared.add(self) } }
    override func layoutSubviews() { super.layoutSubviews(); let k = window?.screen.scale ?? 3; metal.contentsScale = k; let z = CGSize(width: (bounds.width * k).rounded(), height: (bounds.height * k).rounded()); if z.width > 1, metal.drawableSize != z { metal.drawableSize = z; zbuf = nil; drawn.x = 99 } }
    func tick(_ now: CFTimeInterval, _ tilt: SIMD2<Double>, _ calm: Bool) {
        guard let w = window, bounds.width > 2, let u = ThingGPU.shared else { return }
        let f = convert(bounds, to: w); guard f.maxY > 0, f.minY < w.bounds.height, f.maxX > 0, f.minX < w.bounds.width else { return }
        if born == 0 { born = now }; let t = now - born; var a = (spin?.x ?? 0) * 100 + tilt.x * 26 + SolidBox.push * 40, b = tilt.y * 14
        if case .plate = kind, !calm { let k = max(0, 1 - t / 0.62); a += 200 * k * k * k }          // 倒数的片转着进来
        if case .moon = kind, !calm { a += sin(t * 0.3) * 9; b += 4 }
        guard abs(a - drawn.x) > 0.08 || abs(b - drawn.y) > 0.08 else { return }; drawn = SIMD2(a, b); draw(u, a, b)
    }
    private func draw(_ u: ThingGPU, _ a: Double, _ b: Double) {
        let name: String; if case .plate(let k) = kind { name = "plate-\(k)" } else { name = "moon" }
        guard let pic = u.pic(name), metal.drawableSize.width > 1, let cb = u.g.queue.makeCommandBuffer(), let d = metal.nextDrawable() else { return }
        let W = d.texture.width, H = d.texture.height
        if zbuf?.width != W || zbuf?.height != H { for color in [true, false] { let q = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: color ? .bgra8Unorm : .depth32Float, width: W, height: H, mipmapped: false); q.textureType = .type2DMultisample; q.sampleCount = 4; q.usage = .renderTarget; q.storageMode = .memoryless; if color { ms = u.g.dev.makeTexture(descriptor: q) } else { zbuf = u.g.dev.makeTexture(descriptor: q) } } }
        let r = MTLRenderPassDescriptor(); r.colorAttachments[0].texture = ms; r.colorAttachments[0].resolveTexture = d.texture; r.colorAttachments[0].loadAction = .clear; r.colorAttachments[0].storeAction = .multisampleResolve; r.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); r.depthAttachment.texture = zbuf; r.depthAttachment.loadAction = .clear; r.depthAttachment.storeAction = .dontCare; r.depthAttachment.clearDepth = 1
        guard let e = cb.makeRenderCommandEncoder(descriptor: r) else { return }
        let ya = Float(a) * .pi / 180, pa = Float(b) * .pi / 180; var q = ThingGPU.Uni(); q.rot = SIMD4(cos(ya), sin(ya), cos(pa), sin(pa)); let far: Float = 5.2
        let mesh: (MTLBuffer, Int)
        if case .moon(let lit) = kind { let l = Float(max(0.02, min(1, lit))), c = 2 * l - 1; mesh = u.moon; q.light = SIMD4(max(0, 1 - c * c).squareRoot(), 0, c, 0.045); q.k = SIMD4(Float(W) / Float(H), (far * far - 1).squareRoot(), far, 1) }
        else { mesh = u.plate; q.light = SIMD4(-0.45, 0.62, 0.72, 0); q.k = SIMD4(Float(W) / Float(H), far * 0.955, far, 0) }
        e.setRenderPipelineState(u.pipe); e.setDepthStencilState(u.g.depth); e.setVertexBuffer(mesh.0, offset: 0, index: 0); e.setVertexBytes(&q, length: MemoryLayout<ThingGPU.Uni>.stride, index: 1); e.setFragmentBytes(&q, length: MemoryLayout<ThingGPU.Uni>.stride, index: 1); e.setFragmentTexture(pic, index: 0)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: mesh.1); e.endEncoding(); cb.present(d); cb.commit()
    }
}
struct Thing: UIViewRepresentable {
    var kind: ThingBox.Kind
    @Environment(\.spin) private var spin
    func makeUIView(context: Context) -> ThingBox { let v = ThingBox(); v.kind = kind; v.spin = spin; return v }
    func updateUIView(_ v: ThingBox, context: Context) { v.kind = kind; v.spin = spin }
}

// 纸、便签、钢尺：本来就是薄薄一片，整片在空间里转，影子和反光跟着动
@MainActor @Observable final class Lean: SolidTicks {
    private(set) var x = 0.0
    private(set) var y = 0.0
    @ObservationIgnored var spin: Spin?
    @ObservationIgnored var on = false
    func tick(_ now: CFTimeInterval, _ tilt: SIMD2<Double>, _ calm: Bool) {
        guard on else { return }; var a = (spin?.x ?? 0) + tilt.x * 0.8 + SolidBox.push, b = tilt.y * 0.8; a = a / pow(1 + abs(a * a * a), 1 / 3); b = b / pow(1 + abs(b * b * b), 1 / 3)
        if abs(a - x) > 0.004 || abs(b - y) > 0.004 { x = a; y = b }
    }
}
private struct Slabbed: ViewModifier {
    var far: Double
    @State private var lean = Lean()
    @Environment(\.spin) private var spin
    func body(content: Content) -> some View {
        content.overlay { LinearGradient(colors: [.white.opacity(0), .white.opacity(0.17 * min(1, abs(lean.x) * 1.4)), .white.opacity(0)], startPoint: UnitPoint(x: -0.4 - lean.x * 0.9, y: 0), endPoint: UnitPoint(x: 0.8 - lean.x * 0.9, y: 1)).allowsHitTesting(false).blendMode(.plusLighter) }
            .rotation3DEffect(.degrees(-lean.x * far), axis: (x: 0, y: 1, z: 0), perspective: 0.7).rotation3DEffect(.degrees(lean.y * far * 0.5), axis: (x: 1, y: 0, z: 0), perspective: 0.7)
            .shadow(color: .black.opacity(0.45), radius: 7, x: CGFloat(lean.x) * 13, y: 5)
            .onAppear { lean.spin = spin; lean.on = true; SolidClock.shared.add(lean) }.onDisappear { lean.on = false }
    }
}
extension View { func slab(_ far: Double = 24) -> some View { modifier(Slabbed(far: far)) } }
