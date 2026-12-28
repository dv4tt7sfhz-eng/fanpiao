import SwiftUI
import MetalKit
import simd

// 肌肉人：一层磨砂玻璃一样的皮，累的肌肉从里面透出红光，很久没练的透蓝光。
// 模型在 Resources/flesh.bin，改自 Ecorche / Z-Anatomy / BodyParts3D（CC BY-SA 4.0）
final class FleshModel {
    static let shared: FleshModel? = Bundle.main.url(forResource: "flesh", withExtension: "bin").flatMap { try? Data(contentsOf: $0) }.flatMap(FleshModel.init)
    let n: Int, m: Int
    let anchors: [(p: SIMD3<Float>, n: SIMD3<Float>)]      // 每块两个点：右边、左边
    let pos: [SIMD3<Float>], tri: [UInt32], top: [UInt8], part: [UInt8]
    let data: Data, posAt: Int, norAt: Int, aoAt: Int
    init?(_ d: Data) {
        guard d.count > 16, d.prefix(4) == Data("SGM1".utf8) else { return nil }
        func u(_ o: Int) -> Int { Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: UInt32.self) }) }
        let n = u(4), m = u(8), g = u(12); var o = 16
        guard g == Flesh.allCases.count, d.count == 16 + g * 48 + n * 22 + m * 12 else { return nil }
        func floats(_ at: Int, _ c: Int) -> [Float] { [Float](unsafeUninitializedCapacity: c) { b, k in _ = d.copyBytes(to: UnsafeMutableRawBufferPointer(b), from: at..<at + c * 4); k = c } }
        let a = floats(o, g * 12); o += g * 48
        anchors = (0..<g * 2).map { i in (SIMD3(a[i * 6], a[i * 6 + 1], a[i * 6 + 2]), simd_normalize(SIMD3(a[i * 6 + 3], a[i * 6 + 4], a[i * 6 + 5]))) }
        posAt = o; let p = floats(o, n * 3); pos = (0..<n).map { SIMD3(p[$0 * 3], p[$0 * 3 + 1], p[$0 * 3 + 2]) }; o += n * 12
        norAt = o; o += n * 3; aoAt = o; o += n
        top = [UInt8](d[o..<o + n * 3]); o += n * 3; part = [UInt8](d[o..<o + n * 3]); o += n * 3
        let at = o; tri = [UInt32](unsafeUninitializedCapacity: m * 3) { b, k in _ = d.copyBytes(to: UnsafeMutableRawBufferPointer(b), from: at..<at + m * 12); k = m * 3 }
        self.n = n; self.m = m; data = d
    }
}

// 页面和画面之间传的话
@MainActor @Observable final class FleshStage {
    var dot: CGPoint?                  // 点中的那块在屏幕上的位置，转到背面看不见就没有
    var back = false                   // 现在看到的是不是背面
    @ObservationIgnored fileprivate weak var eye: FleshEye?
    func turn(back b: Bool) { eye?.face(b ? .pi + 0.4 : -0.35) }
    func look(at f: Flesh) { eye?.look(f) }
}

struct FleshView: UIViewRepresentable {
    var tired: [Double]
    var cold: Set<Flesh> = []                      // 很久没练的
    var sel: Flesh?
    var top: CGFloat, bottom: CGFloat              // 人站在上下多少之间
    var stage: FleshStage
    var glow = false                               // 「这周练够了没有」：不是红蓝，练得越够越亮
    var back: Bool?                                // 一开始朝哪边，不写就自己转到最累的那边
    var pick: (Flesh?) -> Void
    func makeCoordinator() -> FleshEye { FleshEye() }
    func makeUIView(context: Context) -> MTKView {
        let e = context.coordinator, v = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        e.stage = stage; stage.eye = e; e.pick = pick; e.band = (top, bottom); e.glow = glow; e.start(v, tired, cold, back)
        return v
    }
    func updateUIView(_ v: MTKView, context: Context) {
        let e = context.coordinator; e.pick = pick
        if e.band.0 != top || e.band.1 != bottom { e.band = (top, bottom); e.wake() }
        e.show(tired, cold, sel)
    }
    static func dismantleUIView(_ v: MTKView, coordinator: FleshEye) { v.isPaused = true; v.delegate = nil }
}

@MainActor final class FleshEye: NSObject, MTKViewDelegate, UIGestureRecognizerDelegate {
    fileprivate struct Uni { var mvp: simd_float4x4, rot: simd_float4x4, eye: SIMD4<Float>, mode: SIMD4<Float> }
    weak var stage: FleshStage?
    var pick: (Flesh?) -> Void = { _ in }
    var band: (CGFloat, CGFloat) = (110, 600)
    var glow = false
    private weak var view: MTKView?
    private var queue: MTLCommandQueue?, pipe: MTLRenderPipelineState?, depth: MTLDepthStencilState?
    private var pos: MTLBuffer?, nor: MTLBuffer?, ao: MTLBuffer?, idx: MTLBuffer?, mark: MTLBuffer?
    private var tired: [Double] = [], cold: Set<Flesh> = [], sel: Flesh?, lit: Float = 0
    private var yaw: Float = -0.35, goal: Float?, spin: Float = 0, pitch: Float = 0, zoom: Float = 1, lift: Float = 0, held = false
    private var last = CACurrentMediaTime()
    private let far: Float = 5.2
    private var calm: Bool { UIAccessibility.isReduceMotionEnabled }

    func start(_ v: MTKView, _ t: [Double], _ c0: Set<Flesh>, _ side: Bool?) {
        view = v; v.colorPixelFormat = .bgra8Unorm; v.depthStencilPixelFormat = .depth32Float; v.sampleCount = 4; v.clearColor = MTLClearColor(red: 5 / 255, green: 6 / 255, blue: 7 / 255, alpha: 1)
        v.isMultipleTouchEnabled = true; v.isAccessibilityElement = true; v.accessibilityLabel = "肌肉人"; v.accessibilityHint = glow ? "左右拖能转，越亮练得越够" : "左右拖能转，点一块肉看恢复了多少"
        let a = UIPanGestureRecognizer(target: self, action: #selector(pan)), b = UIPinchGestureRecognizer(target: self, action: #selector(pinch)), c = UITapGestureRecognizer(target: self, action: #selector(tap))
        for g in [a, b, c] as [UIGestureRecognizer] { g.delegate = self; v.addGestureRecognizer(g) }
        guard let dev = v.device, let md = FleshModel.shared else { return }
        queue = dev.makeCommandQueue()
        md.data.withUnsafeBytes { r in
            pos = dev.makeBuffer(bytes: r.baseAddress! + md.posAt, length: md.n * 12); nor = dev.makeBuffer(bytes: r.baseAddress! + md.norAt, length: md.n * 3); ao = dev.makeBuffer(bytes: r.baseAddress! + md.aoAt, length: md.n)
        }
        idx = dev.makeBuffer(bytes: md.tri, length: md.tri.count * 4)
        let ds = MTLDepthStencilDescriptor(); ds.depthCompareFunction = .less; ds.isDepthWriteEnabled = true; depth = dev.makeDepthStencilState(descriptor: ds)
        do {
            let lib = try dev.makeLibrary(source: Self.shader, options: nil), p = MTLRenderPipelineDescriptor()
            p.vertexFunction = lib.makeFunction(name: "vs"); p.fragmentFunction = lib.makeFunction(name: "fs"); p.colorAttachments[0].pixelFormat = v.colorPixelFormat; p.depthAttachmentPixelFormat = v.depthStencilPixelFormat; p.rasterSampleCount = 4
            pipe = try dev.makeRenderPipelineState(descriptor: p)
        } catch { print("肌肉人画不出来：\(error)") }
        // 先转到最累的那一面，进来的时候转过去
        let worst = Flesh.allCases.max { t[$0.rawValue] < t[$1.rawValue] }, back = side ?? (worst.map { t[$0.rawValue] > 0.05 && $0.back } ?? false)
        face(back ? .pi + 0.4 : -0.35); if calm || side != nil { yaw = goal ?? yaw } else { yaw = (goal ?? 0) - 1.5 }
        show(t, c0, nil); v.delegate = self; v.preferredFramesPerSecond = 60; wake()
    }
    func wake() { last = CACurrentMediaTime(); view?.isPaused = false }
    func show(_ t: [Double], _ c: Set<Flesh>, _ s: Flesh?) {
        guard t != tired || c != cold || s != sel || mark == nil, let md = FleshModel.shared, let dev = view?.device else { return }
        if s != sel { lit = 0 }
        tired = t; cold = c; sel = s; var out = [Float](repeating: 0, count: md.n * 3); let f = t.map(Float.init), ice = Flesh.allCases.map { c.contains($0) ? Float(1) : 0 }, k = UInt8(s?.rawValue ?? 255)
        md.top.withUnsafeBufferPointer { a in md.part.withUnsafeBufferPointer { b in out.withUnsafeMutableBufferPointer { o in
            for i in 0..<md.n { var x: Float = 0, y: Float = 0, z: Float = 0; for j in i * 3..<i * 3 + 3 { let w = Float(b[j]) / 255, g = Int(a[j]); if g < f.count { x += w * f[g]; z += w * ice[g] }; if a[j] == k { y = w } }; o[i * 3] = x; o[i * 3 + 1] = y; o[i * 3 + 2] = z }
        } } }
        mark = dev.makeBuffer(bytes: out, length: md.n * 12); wake()
    }
    // 转到某个角度，走近的那一边
    func face(_ a: Float) { let two = Float.pi * 2; goal = a + ((yaw - a) / two).rounded() * two; spin = 0; zoom = 1; lift = 0; wake() }
    func look(_ f: Flesh) {
        guard let md = FleshModel.shared else { return }
        let n = md.anchors[f.rawValue * 2].n, a = atan2(n.x, n.z), s: Float = a < 0 ? -1 : 1
        let z = (zoom, lift); face(abs(a) < .pi / 2 ? -a * 0.62 : -(s * .pi - (s * .pi - a) * 0.62)); zoom = z.0; lift = z.1
    }

    // MARK: 手势
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { !(g is UIPanGestureRecognizer) || g.location(in: view).x > 26 }     // 左边留给「往右滑返回」
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { g.view === o.view }
    @objc private func pan(_ g: UIPanGestureRecognizer) {
        guard let v = view else { return }
        let d = g.translation(in: v); g.setTranslation(.zero, in: v)
        switch g.state {
        case .began: held = true; goal = nil; spin = 0
        case .changed:
            yaw += Float(d.x) * 0.0095
            if zoom > 1.05 { lift = min(0.8, max(-0.8, lift + Float(d.y) * scale(v).perPoint / zoom)) } else { pitch = min(0.3, max(-0.3, pitch + Float(d.y) * 0.003)) }
        default: held = false; spin = calm ? 0 : Float(g.velocity(in: v).x) * 0.0095
        }
        wake()
    }
    @objc private func pinch(_ g: UIPinchGestureRecognizer) {
        guard let v = view else { return }
        if g.state == .changed {
            let old = zoom; zoom = min(3.4, max(1, zoom * Float(g.scale))); g.scale = 1
            let y = Float(g.location(in: v).y - (band.0 + band.1) / 2) * scale(v).perPoint; lift -= y * (1 / old - 1 / zoom); if zoom < 1.02 { lift = 0 }; lift = min(0.8, max(-0.8, lift))
        }
        wake()
    }
    @objc private func tap(_ g: UITapGestureRecognizer) { if let v = view { pick(hit(g.location(in: v), v)) } }

    // MARK: 算位置
    private func scale(_ v: UIView) -> (perPoint: Float, tan: Float) {
        let h = Float(max(1, v.bounds.height)), w = Float(max(1, v.bounds.width)), room = Float(max(120, band.1 - band.0)), per = max(1.79 / room, 0.74 / w); return (per, per * h / 2 / far)
    }
    private func uni(_ v: UIView) -> Uni {
        let s = scale(v), w = Float(max(1, v.bounds.width)), h = Float(max(1, v.bounds.height)), fo = zoom / s.tan, near: Float = 1, end: Float = 9, sy = -(Float(band.0 + band.1) / h - 1)
        let pr = simd_float4x4(SIMD4(fo / (w / h), 0, 0, 0), SIMD4(0, fo, 0, 0), SIMD4(0, -sy, end / (near - end), -1), SIMD4(0, 0, near * end / (near - end), 0))
        var move = matrix_identity_float4x4; move.columns.3 = SIMD4(0, -lift, -far, 1)
        let c = cos(yaw), n = sin(yaw), a = cos(pitch), b = sin(pitch)
        let ry = simd_float4x4(SIMD4(c, 0, -n, 0), SIMD4(0, 1, 0, 0), SIMD4(n, 0, c, 0), SIMD4(0, 0, 0, 1)), rx = simd_float4x4(SIMD4(1, 0, 0, 0), SIMD4(0, a, b, 0), SIMD4(0, -b, a, 0), SIMD4(0, 0, 0, 1))
        return Uni(mvp: pr * move, rot: rx * ry, eye: SIMD4(0, lift, far, lit), mode: SIMD4(glow ? 1 : 0, 0, 0, 0))
    }
    private static let mid = SIMD3<Float>(0, 0.86, 0)
    private func place(_ p: SIMD3<Float>, _ u: Uni, _ v: UIView) -> (CGPoint, Float) {
        let r = u.rot * SIMD4(p - Self.mid, 1), q = u.mvp * r
        return (CGPoint(x: CGFloat(q.x / q.w + 1) / 2 * v.bounds.width, y: CGFloat(1 - q.y / q.w) / 2 * v.bounds.height), q.w)
    }
    private func hit(_ at: CGPoint, _ v: UIView) -> Flesh? {
        guard let md = FleshModel.shared else { return nil }
        let u = uni(v), all = u.mvp * u.rot, w = Float(v.bounds.width), h = Float(v.bounds.height), px = Float(at.x), py = Float(at.y)
        let s = md.pos.map { p -> SIMD3<Float> in let q = all * SIMD4(p - Self.mid, 1); return SIMD3((q.x / q.w + 1) / 2 * w - px, (1 - q.y / q.w) / 2 * h - py, q.w) }
        var best = Float.infinity, got: (Int, Int, Int, SIMD3<Float>)?
        for t in 0..<md.m {
            let i = Int(md.tri[t * 3]), j = Int(md.tri[t * 3 + 1]), k = Int(md.tri[t * 3 + 2]), a = s[i], b = s[j], c = s[k]
            let x = b.x * c.y - b.y * c.x, y = c.x * a.y - c.y * a.x, z = a.x * b.y - a.y * b.x, sum = x + y + z
            guard sum != 0, (x >= 0 && y >= 0 && z >= 0) || (x <= 0 && y <= 0 && z <= 0) else { continue }
            let l = SIMD3(x, y, z) / sum, d = l.x * a.z + l.y * b.z + l.z * c.z
            if d < best { best = d; got = (i, j, k, l) }
        }
        guard let g = got else { return nil }
        var sum = [Float](repeating: 0, count: Flesh.allCases.count)
        for (i, l) in [(g.0, g.3.x), (g.1, g.3.y), (g.2, g.3.z)] { for j in i * 3..<i * 3 + 3 { sum[Int(md.top[j])] += l * Float(md.part[j]) / 255 } }
        guard let m = sum.max(), m > 0.28, let i = sum.firstIndex(of: m) else { return nil }
        return Flesh(rawValue: i)
    }
    private func tell(_ v: UIView, _ u: Uni) {
        guard let stage else { return }
        var d: CGPoint?
        if let sel, let md = FleshModel.shared {
            let c = (0...1).map { md.anchors[sel.rawValue * 2 + $0] }.map { a -> (Float, CGPoint) in let n = u.rot * SIMD4(a.n, 0); return (n.z, place(a.p, u, v).0) }
            if let b = c.max(by: { $0.0 < $1.0 }), b.0 > 0.02 { d = b.1 }
        }
        let back = cos(yaw) < 0
        if stage.dot != d { stage.dot = d }; if stage.back != back { stage.back = back }
    }

    // MARK: 画
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { wake() }
    func draw(in v: MTKView) {
        let now = CACurrentMediaTime(), dt = Float(min(0.05, max(0.001, now - last))); last = now
        var busy = held
        if let g = goal { let d = g - yaw; if abs(d) < 0.002 || calm { yaw = g; goal = nil } else { yaw += d * (1 - exp(-dt * 6.5)); busy = true } }
        if !held, abs(spin) > 0.02 { yaw += spin * dt; spin *= exp(-dt * 3.2); busy = true } else if !held { spin = 0 }
        if !held, zoom < 1.05, abs(pitch) > 0.002 { pitch *= exp(-dt * 7); busy = true }
        if sel != nil, lit < 1 { lit = calm ? 1 : min(1, lit + dt * 4.5); busy = true }
        var u = uni(v); tell(v, u)
        defer { if !busy { v.isPaused = true } }
        guard let pipe, let idx, let md = FleshModel.shared, let rp = v.currentRenderPassDescriptor, let cb = queue?.makeCommandBuffer(), let e = cb.makeRenderCommandEncoder(descriptor: rp) else { busy = busy || (pipe != nil && v.bounds.width == 0); return }
        e.setRenderPipelineState(pipe); e.setDepthStencilState(depth); e.setFrontFacing(.counterClockwise); e.setCullMode(.back)
        for (i, b) in [pos, nor, ao, mark].enumerated() { e.setVertexBuffer(b, offset: 0, index: i) }
        e.setVertexBytes(&u, length: MemoryLayout<Uni>.stride, index: 4); e.setFragmentBytes(&u, length: MemoryLayout<Uni>.stride, index: 0)
        e.drawIndexedPrimitives(type: .triangle, indexCount: md.m * 3, indexType: .uint32, indexBuffer: idx, indexBufferOffset: 0); e.endEncoding()
        if let d = v.currentDrawable { cb.present(d) }; cb.commit()
    }

    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Uni { float4x4 mvp, rot; float4 eye, mode; };
    struct VO { float4 at [[position]]; float3 n, v, p; float4 a; };
    vertex VO vs(uint i [[vertex_id]], const device packed_float3 *pos [[buffer(0)]], const device packed_char3 *nor [[buffer(1)]], const device uchar *ao [[buffer(2)]], const device packed_float3 *mark [[buffer(3)]], constant Uni &u [[buffer(4)]]) {
        VO o; float3 q = (u.rot * float4(float3(pos[i]) - float3(0, 0.86, 0), 1)).xyz;
        o.n = (u.rot * float4(float3(char3(nor[i])) / 127.0, 0)).xyz; o.p = q; o.v = u.eye.xyz - q; o.a = float4(float3(mark[i]), float(ao[i]) / 255.0); o.at = u.mvp * float4(q, 1); return o;
    }
    static float wrap(float d, float w) { return saturate((d + w) / (1 + w)); }
    fragment float4 fs(VO i [[stage_in]], constant Uni &u [[buffer(0)]]) {
        float3 n = normalize(i.n), v = normalize(i.v); float nv = saturate(dot(n, v)), t = saturate(i.a.x), s = i.a.y, ao = mix(0.42, 1.0, smoothstep(0.25, 1.0, i.a.w)), ice = saturate(i.a.z), sel = u.eye.w;
        float3 k = normalize(float3(-0.55, 0.75, 0.75)), f = normalize(float3(0.75, 0.1, 0.6)), b = normalize(float3(0.8, 0.35, -0.75)), c = normalize(float3(-0.8, 0.25, -0.7));
        // 磨砂玻璃：中间暗一点，边上亮
        float3 body = mix(float3(0.125, 0.146, 0.150), float3(0.42, 0.475, 0.478), pow(1 - nv, 1.15));
        float kd = pow(wrap(dot(n, k), 0.35), 1.4), fd = wrap(dot(n, f), 0.5);
        float3 lit = 0.26 + float3(1.75, 1.74, 1.69) * kd + float3(0.30, 0.34, 0.36) * fd;
        float sp = pow(max(dot(n, normalize(k + v)), 0.0), 34.0) * 0.34 + pow(max(dot(n, normalize(f + v)), 0.0), 20.0) * 0.07;
        float3 rim = float3(0.80, 0.92, 0.95) * (pow(1 - nv, 3.2) * (0.22 + 0.95 * wrap(dot(n, b), 0.35) + 0.7 * wrap(dot(n, c), 0.35)));
        float3 col = body * lit * ao + sp * ao + rim * mix(1.0, ao, 0.6);
        // 累的地方：从里面透出来的红光
        float g = smoothstep(0.0, 1.0, t);
        float3 red = float3(0.93, 0.075, 0.055) * (0.58 + 0.40 * lit * ao) + float3(0.55, 0.10, 0.08) * nv * nv * g + sp * 0.7 + rim * float3(0.8, 0.42, 0.40), pink = col * float3(1.25, 0.80, 0.79) + float3(0.05, 0, 0);
        col = mix(mix(col, pink, smoothstep(0.0, 0.35, t)), red, smoothstep(0.18, 0.92, t));
        // 很久没练：透蓝光，比别处更透
        float3 blue = col * float3(0.42, 0.74, 1.18) + float3(0.012, 0.05, 0.115) * (0.5 + 0.5 * nv) + rim * float3(0.05, 0.16, 0.34);
        col = mix(col, blue, smoothstep(0.15, 0.85, ice) * 0.92);
        // 这周练得越够越亮：没练到的是暗玻璃，练够的从里面透白光
        if (u.mode.x > 0.5) {
            float3 raw = body * lit * ao + sp * ao + rim * mix(1.0, ao, 0.6);
            float3 dark = raw * float3(0.115, 0.122, 0.128) + rim * 0.16, shine = float3(0.90, 0.91, 0.885) * (0.12 + 0.66 * lit * ao * ao) * (0.45 + 0.55 * nv) + sp * 1.1 + rim * 0.35;
            col = mix(dark, shine, min(1.0, pow(t * 1.22, 1.9)));
        }
        // 点中的那块：亮一点，边上一圈细白线
        float w = fwidth(s) * 1.1 + 0.0005, e = (1 - smoothstep(w * 0.6, w * 1.6, abs(s - 0.5))) * 0.85;
        col += sel * smoothstep(0.35, 0.65, s) * (0.05 + 0.10 * nv) * float3(1.0, 0.98, 0.95); col = mix(col, float3(0.97, 0.97, 0.94), sel * e * 0.92);
        return float4(pow(saturate(col), 1.0 / 2.2), 1);
    }
    """
}

// 红到灰白：和身上的颜色一样
func heat(_ tired: Double) -> Color {
    let a: [(Double, SIMD3<Double>)] = [(0, .init(0.84, 0.88, 0.88)), (0.3, .init(0.80, 0.62, 0.61)), (0.6, .init(0.93, 0.45, 0.43)), (1, .init(1, 0.29, 0.26))]
    for (l, r) in zip(a, a.dropFirst()) where tired <= r.0 { let c = l.1 + (r.1 - l.1) * ((max(0, tired) - l.0) / (r.0 - l.0)); return Color(.sRGB, red: c.x, green: c.y, blue: c.z) }
    return Color(.sRGB, red: 1, green: 0.29, blue: 0.26)
}

let iceBlue = Color(.sRGB, red: 0.49, green: 0.69, blue: 0.90)       // 很久没练，和身上的蓝一样
// 肌肉恢复：点哪块肉，就看哪块
struct RecoveryPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var stage = FleshStage()
    @State private var sel: Flesh?
    var body: some View {
        let hs = store.heal, fit = store.fit, old = store.stale, cold = Set(old.map(\.flesh))
        GeometryReader { g in
            let safe = g.safeAreaInsets, w = g.size.width, h = g.size.height + safe.top + safe.bottom, foot = max(14, safe.bottom), card: CGFloat = 196
            ZStack(alignment: .topLeading) {
                FleshView(tired: hs.map(\.tired), cold: cold, sel: sel, top: safe.top + 60, bottom: h - foot - card - 40, stage: stage) { f in Feel.tick(store.data.settings); withAnimation(.snappy) { sel = f == sel ? nil : f } }
                LinearGradient(colors: [Color.ink.opacity(0), Color.ink], startPoint: .top, endPoint: .bottom).frame(width: w, height: 150).position(x: w / 2, y: h - foot - card - 5).allowsHitTesting(false)
                LinearGradient(stops: [stop(0.95, 0), stop(0.7, 0.55), stop(0, 1)], startPoint: .top, endPoint: .bottom).frame(width: w, height: safe.top + 84).allowsHitTesting(false)       // 放大的时候标题也看得清
                if let sel, let d = stage.dot { leash(hs[sel.rawValue], cold.contains(sel), d, w).allowsHitTesting(false) }
                VStack(spacing: 0) {
                    HStack(spacing: 13) {
                        BackButton().glass(Circle()); Text("肌肉恢复").font(.hei(25)); Spacer(minLength: 4)
                        HStack(spacing: 0) { side("正面", false); side("背面", true) }.padding(3).glass(Capsule())
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 10) { Text("还很累"); Capsule().fill(LinearGradient(colors: [heat(1), heat(0.6), heat(0.3), heat(0)], startPoint: .leading, endPoint: .trailing)).frame(height: 6); Text("歇好了"); if !old.isEmpty { Circle().fill(iceBlue).frame(width: 9, height: 9).padding(.leading, 6); Text("很久没练") } }.font(.system(size: 13)).foregroundStyle(Color.mute).padding(.bottom, 12).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Group { if let sel { one(hs[sel.rawValue], cold.contains(sel)) } else { summary(hs, fit, old) } }.frame(height: 90, alignment: .top).padding(.horizontal, 18)
                        chips(hs, old)
                    }.padding(.top, 16).frame(height: card, alignment: .top).glass(RoundedRectangle(cornerRadius: 26))
                }.padding(.horizontal, 18).padding(.top, safe.top + 4).padding(.bottom, foot).frame(width: w, height: h)
            }.frame(width: w, height: h).ignoresSafeArea()
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .onAppear { if arg("flesh") { sel = .lat; stage.look(at: .lat) }; if arg("cold"), let f = store.stale.first?.flesh { sel = f; stage.look(at: f) } }
    }
    private func side(_ t: String, _ b: Bool) -> some View {
        Button { Feel.tick(store.data.settings); stage.turn(back: b) } label: { Text(t).font(.system(size: 15, weight: .bold)).foregroundStyle(stage.back == b ? Color.ink : Color.chalk).padding(.horizontal, 14).frame(height: 38).background(stage.back == b ? Color.chalk : .clear, in: Capsule()).contentShape(Capsule()) }.buttonStyle(Press()).accessibilityAddTraits(stage.back == b ? .isSelected : [])
    }
    // 照片上牵出来的名字
    private func leash(_ x: Engine.Heal, _ old: Bool, _ d: CGPoint, _ w: CGFloat) -> some View {
        let left = d.x < w / 2, y = max(132, d.y - 46), edge: CGFloat = left ? 88 : w - 88
        return ZStack(alignment: .topLeading) {
            Path { p in p.move(to: .init(x: edge, y: y)); p.addLine(to: d) }.stroke(Color.chalk, lineWidth: 1.3)
            Circle().fill(Color.chalk).frame(width: 9, height: 9).position(d)
            VStack(alignment: left ? .leading : .trailing, spacing: -2) { Text(x.flesh.name).font(.system(size: 15, weight: .bold)); if old { Text(gap(x)).font(.system(size: 14, weight: .medium)).foregroundStyle(iceBlue).padding(.top, 5) } else { HStack(alignment: .firstTextBaseline, spacing: 1) { Text("\(x.percent)").font(.num(31)); Text("%").font(.num(17)) } } }
                .fixedSize().frame(width: 70, alignment: left ? .leading : .trailing).position(x: left ? 18 + 35 : w - 18 - 35, y: y)
        }.accessibilityHidden(true)
    }
    private func rest(_ x: Engine.Heal) -> String { x.percent >= 100 ? "歇好了" : x.days == 0 ? "今天就好" : "再歇 \(x.days) 天" }
    private func gap(_ x: Engine.Heal) -> String { x.last.map { "\($0) 天没练" } ?? "还没练过" }
    private func about(_ x: Engine.Heal, _ old: Bool) -> String {
        let head: String = x.flesh.about + "。"
        if old {
            let m: [String] = store.moves(for: x.flesh).prefix(3).map { $0.name }
            return m.isEmpty ? head + "动作库里还没有专门练它的动作。" : head + "想练它，可以做" + m.joined(separator: "、") + "。"
        }
        guard let d = x.last else { return head + "最近没练过" }
        let when: String = d == 0 ? "今天" : d == 1 ? "昨天" : "\(d) 天前"
        let by: [String] = x.by.prefix(3).map { store.ex($0)?.name ?? $0 }
        let own: String = x.pace < 1 ? "。看你的记录，这块好得比较快" : x.pace > 1 ? "。看你的记录，这块好得比较慢" : ""
        return head + when + "练过：" + by.joined(separator: "、") + own
    }
    private func state(_ x: Engine.Heal, _ old: Bool) -> String { old ? gap(x) : rest(x) }
    private func spoken(_ x: Engine.Heal, _ old: Bool) -> String { old ? gap(x) : "恢复了 \(x.percent)%，" + rest(x) }
    private func one(_ x: Engine.Heal, _ old: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(x.flesh.name).font(.hei(27)); Text(state(x, old)).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.soft); Spacer(minLength: 2)
                HStack(alignment: .firstTextBaseline, spacing: 1) { Text("\(x.percent)").font(.num(36)).contentTransition(.numericText()); Text("%").font(.num(20)) }
            }.lineLimit(1)
            Text(about(x, old)).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(2).minimumScaleFactor(0.85)
        }.accessibilityElement(children: .ignore).accessibilityLabel(x.flesh.name + "，" + x.flesh.about + "，" + spoken(x, old))
    }
    private func summary(_ hs: [Engine.Heal], _ fit: (t: Template?, tired: [Muscle]), _ old: [Engine.Heal]) -> some View {
        let low: [String] = hs.filter { $0.percent < 70 }.sorted { $0.percent < $1.percent }.prefix(3).map { $0.flesh.name }, gone: [String] = old.prefix(2).map { $0.flesh.name }
        let a: String = low.isEmpty ? "全身都歇得差不多了。" : low.joined(separator: "、") + "还累。"
        let b: String = gone.isEmpty ? "点一块肉看它，左右拖能转。" : gone.joined(separator: "、") + "很久没练了。"
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                Text(fit.t.map { "今天适合练\($0.name)" } ?? "今天适合歇着").font(.hei(24)).lineLimit(1).minimumScaleFactor(0.6)
                Text(a + b + "身上还酸就多歇一天。").font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(2).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
            if let t = fit.t { Button { nav.path.append(.template(t.id)) } label: { Text("看动作").font(.system(size: 15, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 15).frame(height: 40).background(Color.chalk, in: Capsule()) }.door(.template(t.id), 18).buttonStyle(Press()).accessibilityLabel("看\(t.name)的动作") }
        }
    }
    // 十六块，最累的排前面
    // 很久没练的排在累的后面
    private func order(_ hs: [Engine.Heal], _ old: [Engine.Heal]) -> [Engine.Heal] {
        let cold: Set<Flesh> = Set(old.map { $0.flesh })
        let tired = hs.filter { $0.percent < 100 }.sorted { a, b in a.percent != b.percent ? a.percent < b.percent : a.flesh.rawValue < b.flesh.rawValue }
        let fine = hs.filter { $0.percent >= 100 && !cold.contains($0.flesh) }
        return tired + old + fine
    }
    private func chips(_ hs: [Engine.Heal], _ old: [Engine.Heal]) -> some View {
        let cold: Set<Flesh> = Set(old.map { $0.flesh }), xs = order(hs, old)
        return ScrollViewReader { sc in
            ScrollView(.horizontal) {
                HStack(spacing: 6) { ForEach(xs, id: \.flesh) { x in chip(x, cold.contains(x.flesh)).id(x.flesh) } }.padding(.horizontal, 9)
            }.scrollIndicators(.hidden).onChange(of: sel) { _, s in if let s { withAnimation(.snappy) { sc.scrollTo(s, anchor: .center) } } }
        }
    }
    private func chip(_ x: Engine.Heal, _ ice: Bool) -> some View {
        let on = sel == x.flesh
        return Button { Feel.tick(store.data.settings); withAnimation(.snappy) { sel = x.flesh }; stage.look(at: x.flesh) } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(x.flesh.name).font(.system(size: 13)).foregroundStyle(on ? Color.chalk : Color.mute).fixedSize()
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    if !ice { Text("\(x.percent)").font(.num(24)); Text("%").font(.num(14)) }
                    else if let d = x.last { Text("\(d)").font(.num(24)); Text(" 天没练").font(.system(size: 12)) }
                    else { Text("没练过").font(.system(size: 14, weight: .medium)).frame(height: 28) }
                }
                bar(x, ice)
            }
            .frame(minWidth: 58, alignment: .leading).fixedSize(horizontal: true, vertical: false).padding(.horizontal, 9).padding(.vertical, 8)
            .background(Color.white.opacity(on ? 0.14 : 0), in: RoundedRectangle(cornerRadius: 14)).contentShape(Rectangle())
        }
        .buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel(x.flesh.name + "，" + spoken(x, ice)).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
    private func bar(_ x: Engine.Heal, _ ice: Bool) -> some View {
        let c: Color = ice ? iceBlue : heat(x.tired), k = CGFloat(x.percent) / 100
        return Capsule().fill(Color.white.opacity(0.15)).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(c).frame(width: g.size.width * k) } }.frame(height: 4)
    }
}
