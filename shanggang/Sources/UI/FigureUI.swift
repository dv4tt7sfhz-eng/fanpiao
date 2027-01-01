import SwiftUI
import MetalKit

// 显卡上的东西只建一次，所有画面一起用
@MainActor final class FigGPU {
    static let shared = FigGPU()
    let dev: MTLDevice, queue: MTLCommandQueue, book: FigBook
    let verts: MTLBuffer, index: MTLBuffer, props: [(v: MTLBuffer, i: MTLBuffer, n: Int)]
    let body: MTLRenderPipelineState, shoe: MTLRenderPipelineState, filmBody: MTLRenderPipelineState, prop: MTLRenderPipelineState, floor: MTLRenderPipelineState, back: MTLRenderPipelineState, bodyShade: MTLRenderPipelineState, propShade: MTLRenderPipelineState
    let depth: MTLDepthStencilState, flat: MTLDepthStencilState, cool: MTLBuffer
    let film: (body: FilmBody, smooth: MTLBuffer, bare: MTLBuffer, shoe: MTLBuffer, shoeIx: MTLBuffer)?       // 教程片子用的：抹平的肌肉、鞋袜
    private var maps: [Int: MTLTexture] = [:]
    private init?() {
        guard let dev = MTLCreateSystemDefaultDevice(), let queue = dev.makeCommandQueue(), let book = FigBook.shared else { return nil }
        self.dev = dev; self.queue = queue; self.book = book
        func buf(_ at: Int, _ n: Int) -> MTLBuffer? { book.data.withUnsafeBytes { dev.makeBuffer(bytes: $0.baseAddress! + at, length: n) } }
        guard let v = buf(book.vAt, book.nv * 24), let i = buf(book.iAt, book.ni * 2), let c = dev.makeBuffer(length: book.nv) else { return nil }
        verts = v; index = i; cool = c
        var ps: [(v: MTLBuffer, i: MTLBuffer, n: Int)] = []
        for p in book.props { guard let a = buf(p.at, p.n * 12), let b = buf(p.iAt, p.m * 2) else { return nil }; ps.append((a, b, p.m)) }
        props = ps
        if let f = FilmBody.open(), f.nv == book.nv {
            func b(_ at: Int, _ n: Int) -> MTLBuffer? { f.data.withUnsafeBytes { dev.makeBuffer(bytes: $0.baseAddress! + at, length: n) } }
            if let s = b(f.smooth, f.nv * 4), let e = b(f.bareAt, f.bare * 2), let o = b(f.shoe, f.ns * 24), let x = b(f.shoeAt, f.ni * 2) { film = (f, s, e, o, x) } else { film = nil }
        } else { film = nil }
        do {
            let lib = try dev.makeLibrary(source: Self.shader, options: nil)
            func pipe(_ a: String, _ b: String?) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor(); d.vertexFunction = lib.makeFunction(name: a); d.fragmentFunction = b.flatMap { lib.makeFunction(name: $0) }; d.depthAttachmentPixelFormat = .depth32Float
                if b != nil { d.colorAttachments[0].pixelFormat = .bgra8Unorm; d.rasterSampleCount = 4 }
                return try dev.makeRenderPipelineState(descriptor: d)
            }
            body = try pipe("vBody", "fSolid"); filmBody = try pipe("vFilm", "fSolid"); shoe = try pipe("vShoe", "fSolid"); prop = try pipe("vProp", "fSolid"); floor = try pipe("vFloor", "fFloor"); back = try pipe("vBack", "fBack"); bodyShade = try pipe("sBody", nil); propShade = try pipe("sProp", nil)
        } catch { NSLog("3D 人画不出来：%@", "\(error)"); return nil }
        let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = .less; d.isDepthWriteEnabled = true
        let e = MTLDepthStencilDescriptor(); e.depthCompareFunction = .always; e.isDepthWriteEnabled = false
        guard let a = dev.makeDepthStencilState(descriptor: d), let b = dev.makeDepthStencilState(descriptor: e) else { return nil }
        depth = a; flat = b
    }
    func map(_ n: Int) -> MTLTexture? {
        if let m = maps[n] { return m }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: n, height: n, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        maps[n] = dev.makeTexture(descriptor: d); return maps[n]
    }

    // 和电脑上画样子图的算法一样：影子、主光、补光、两道轮廓光，肌肉有顺着纤维的细纹
    static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Uni { float4x4 vp, sp; float4 eye, R, U, F, L, L1, L2, mid, heat, lit, fa, fb, fm; };      // fa、fb：灯照的一段和半径、多亮；fm：别处多暗、边光、红、是不是片子
    struct BV { short4 p; char4 n; uchar4 j; uchar4 w; char4 f; };
    struct PV { packed_short4 p; packed_char4 n; };
    struct VO { float4 at [[position]]; float3 w, n, rest, fib; float4 a; float hot; };   // a: 粗糙 金属 细节 暗部
    struct CO { float3 col [[flat]]; };
    struct SO { float4 at [[position]]; float3 w, n, rest, fib, col; float4 a; float hot; };
    struct ShO { float4 at [[position]]; };
    static float3 skin(float3 p, uint i, BV v, constant float4 *m) { float4 r0 = 0, r1 = 0, r2 = 0; for (int k = 0; k < 4; k++) { float w = float(v.w[k]) / 255.0; int j = v.j[k] * 3; r0 += m[j] * w; r1 += m[j + 1] * w; r2 += m[j + 2] * w; } float4 q = float4(p, 1); return float3(dot(r0, q), dot(r1, q), dot(r2, q)); }
    vertex SO vBody(uint i [[vertex_id]], const device BV *vs [[buffer(0)]], const device uchar *ha [[buffer(1)]], const device uchar *hb [[buffer(2)]], constant float4 *m [[buffer(3)]], constant Uni &u [[buffer(4)]]) {
        BV v = vs[i]; float3 p = float3(v.p.xyz) / 16384.0, n = float3(v.n.xyz) / 127.0; float4 r0 = 0, r1 = 0, r2 = 0;
        for (int k = 0; k < 4; k++) { float w = float(v.w[k]) / 255.0; int j = v.j[k] * 3; r0 += m[j] * w; r1 += m[j + 1] * w; r2 += m[j + 2] * w; }
        SO o; float4 q = float4(p, 1); o.w = float3(dot(r0, q), dot(r1, q), dot(r2, q)); o.n = normalize(float3(dot(r0.xyz, n), dot(r1.xyz, n), dot(r2.xyz, n))); o.at = u.vp * float4(o.w, 1); o.rest = p;
        o.fib = float3(v.f.xyz) / 127.0; float sh = float(v.p.w) / 32767.0; float gain = mix(u.heat.x, u.heat.y, smoothstep(-0.015, 0.015, p.x));
        o.hot = mix(float(ha[i]), float(hb[i]), u.heat.z) / 255.0 * gain;
        float3 c = v.n.w == 1 ? float3(0.285, 0.292, 0.297) : float3(0.200, 0.209, 0.218); c *= pow(0.32 + 0.68 * sh, 1.15);
        o.col = mix(c, float3(0.40, 0.0025, 0.0045) * (0.32 + 0.68 * sh), saturate(o.hot)); if (u.fm.w < -0.5) o.col = mix(c * 2.5, float3(0.66, 0.012, 0.012) * (0.35 + 0.65 * sh), pow(saturate(o.hot), 0.55)); o.a = float4(0.52 + 0.10 * saturate(o.hot), 0, 1, 0.45 + 0.55 * sh); return o;
    }
    // 片子里的人：表面抹平，颜色只留明暗
    vertex SO vFilm(uint i [[vertex_id]], const device BV *vs [[buffer(0)]], const device uchar *ha [[buffer(1)]], constant float4 *m [[buffer(3)]], constant Uni &u [[buffer(4)]], const device packed_char4 *sm [[buffer(5)]]) {
        BV v = vs[i]; char4 z = char4(sm[i]); float3 p = float3(v.p.xyz) / 16384.0, n0 = normalize(float3(v.n.xyz)), n1 = normalize(float3(z.xyz) + 1e-4), n = n1 * 0.62 + n0 * 0.38; float4 r0 = 0, r1 = 0, r2 = 0;
        for (int k = 0; k < 4; k++) { float w = float(v.w[k]) / 255.0; int j = v.j[k] * 3; r0 += m[j] * w; r1 += m[j + 1] * w; r2 += m[j + 2] * w; }
        SO o; float4 q = float4(p, 1); o.w = float3(dot(r0, q), dot(r1, q), dot(r2, q)); o.n = normalize(float3(dot(r0.xyz, n), dot(r1.xyz, n), dot(r2.xyz, n))); o.at = u.vp * float4(o.w, 1); o.rest = p; o.fib = float3(v.f.xyz) / 127.0;
        float s = 0.45 + 0.55 * (0.75 * float(z.w) / 127.0 + 0.25 * float(v.p.w) / 32767.0), gain = mix(u.heat.x, u.heat.y, smoothstep(-0.015, 0.015, p.x)); o.hot = saturate(float(ha[i]) / 255.0 * gain);
        o.col = mix((v.n.w == 1 ? 0.292 : 0.209) * s, 0.2, o.hot); o.a = float4(0.52, 0, 1, s); return o;
    }
    vertex SO vShoe(uint i [[vertex_id]], const device BV *vs [[buffer(0)]], constant float4 *m [[buffer(3)]], constant Uni &u [[buffer(4)]]) {
        BV v = vs[i]; float3 p = float3(v.p.xyz) / 16384.0, n = float3(v.n.xyz) / 127.0; float4 r0 = 0, r1 = 0, r2 = 0;
        for (int k = 0; k < 4; k++) { float w = float(v.w[k]) / 255.0; int j = v.j[k] * 3; r0 += m[j] * w; r1 += m[j + 1] * w; r2 += m[j + 2] * w; }
        SO o; float4 q = float4(p, 1); o.w = float3(dot(r0, q), dot(r1, q), dot(r2, q)); o.n = normalize(float3(dot(r0.xyz, n), dot(r1.xyz, n), dot(r2.xyz, n))); o.at = u.vp * float4(o.w, 1); o.rest = p; o.fib = 0; o.hot = 0;
        o.col = float3(as_type<uchar4>(v.f).xyz) / 510.0; o.a = float4(0.62, 0, 7, float(v.p.w) / 32767.0); return o;
    }
    constant float3 MC[13] = { float3(.62,.63,.65), float3(.72,.73,.75), float3(.55,.56,.58), float3(.018,.019,.021), float3(.030,.031,.034), float3(.032,.034,.038), float3(.060,.063,.069), float3(.020,.021,.024), float3(.11,.112,.118), float3(.036,.039,.043), float3(.16,.165,.17), float3(.55,.56,.57), float3(.045,.047,.052) };
    constant float3 MM[13] = { float3(.24,1,3), float3(.12,1,0), float3(.38,1,4), float3(.62,0,2), float3(.55,0,2), float3(.38,.55,0), float3(.42,.5,0), float3(.44,0,2), float3(.6,0,0), float3(.85,0,2), float3(.35,.7,0), float3(.5,0,0), float3(.45,.5,0) };
    vertex SO vProp(uint i [[vertex_id]], const device PV *vs [[buffer(0)]], constant float4x4 &t [[buffer(3)]], constant Uni &u [[buffer(4)]], constant float &pl [[buffer(5)]]) {
        float3 p = float3(short3(short4(vs[i].p).xyz)) / 12288.0; char4 nn = char4(vs[i].n); float3 n = float3(nn.xyz) / 127.0; int k = clamp(int(nn.w), 0, 12);
        SO o; o.w = (t * float4(p, 1)).xyz; o.n = normalize(t[0].xyz / dot(t[0].xyz, t[0].xyz) * n.x + t[1].xyz / dot(t[1].xyz, t[1].xyz) * n.y + t[2].xyz / dot(t[2].xyz, t[2].xyz) * n.z);
        o.at = u.vp * float4(o.w, 1); o.rest = p; o.fib = 0; o.col = MC[k]; if (pl > 0.5 && k == 3 && u.fa.w > 0.5) o.col = u.fa.xyz; o.a = float4(MM[k], 1); o.hot = 0; return o;
    }
    vertex ShO sBody(uint i [[vertex_id]], const device BV *vs [[buffer(0)]], constant float4 *m [[buffer(3)]], constant Uni &u [[buffer(4)]]) { BV v = vs[i]; ShO o; o.at = u.sp * float4(skin(float3(v.p.xyz) / 16384.0, i, v, m), 1); return o; }
    vertex ShO sProp(uint i [[vertex_id]], const device PV *vs [[buffer(0)]], constant float4x4 &t [[buffer(3)]], constant Uni &u [[buffer(4)]]) { ShO o; o.at = u.sp * (t * float4(float3(short3(short4(vs[i].p).xyz)) / 12288.0, 1)); return o; }
    static float h3(int3 p) { uint h = uint(p.x) * 374761393u + uint(p.y) * 668265263u + uint(p.z) * 2147483645u; h = (h ^ (h >> 13)) * 1274126177u; return float((h ^ (h >> 16)) & 0xffffffu) / 16777215.0; }
    static float vn(float3 p) { float3 f = floor(p), a = p - f; int3 i = int3(f); a = a * a * (3 - 2 * a);
        return mix(mix(mix(h3(i), h3(i + int3(1,0,0)), a.x), mix(h3(i + int3(0,1,0)), h3(i + int3(1,1,0)), a.x), a.y), mix(mix(h3(i + int3(0,0,1)), h3(i + int3(1,0,1)), a.x), mix(h3(i + int3(0,1,1)), h3(i + int3(1,1,1)), a.x), a.y), a.z); }
    static float sst(float a, float b, float x) { return smoothstep(a, b, x); }
    static float3 env(float3 r, float rough) { float s = 0.06 + 0.5 * rough; float top = sst(0.55 - s, 0.75 + s, r.y), left = sst(0.45 - s, 0.7 + s, -r.x) * sst(-0.5 - s, 0.1 + s, r.y), right = sst(0.5 - s, 0.8 + s, r.x) * sst(-0.2 - s, 0.3 + s, 0.3 - r.z);
        return float3(0.035, 0.038, 0.042) + float3(0.82, 0.88, 0.95) * top * 0.75 + float3(0.80, 0.87, 0.95) * left * 0.8 + 0.95 * right * 0.45; }
    static float3 lit(float3 N, float3 V, float3 L, float3 col, float met, float rough, float wrap) {
        float nl = dot(N, L), d = saturate((nl + wrap) / (1 + wrap)); float3 o = col * d * (1 - met); float s = saturate(nl);
        if (s > 0) { float3 h = normalize(L + V); float nh = saturate(dot(N, h)), vh = saturate(dot(V, h)), nv = saturate(dot(N, V)) + 1e-3, a = rough * rough, a2 = a * a, q = nh * nh * (a2 - 1) + 1, k = a * 0.5; float3 F0 = mix(float3(0.04), col, met), F = F0 + (1 - F0) * pow(1 - vh, 5.0);
            o += F * (a2 / (3.14159 * q * q + 1e-6)) * (0.25 / ((nv * (1 - k) + k) * (s * (1 - k) + k) + 1e-5)) * s * 3.14159; }
        return o; }
    static float shade(float3 P, float3 N, constant Uni &u, depth2d<float> map) {
        constexpr sampler sm(coord::normalized, filter::linear, address::clamp_to_edge, compare_func::less_equal);
        float4 q = u.sp * float4(P + N * 0.006, 1); float2 uv = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5); if (any(uv < 0) || any(uv > 1)) return 1; float s = 0, e = 1.7 / float(map.get_width());
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) s += map.sample_compare(sm, uv + float2(i, j) * e, q.z - 0.0012); return s / 9; }
    // 影子边上糊一点，白天的地面用
    static float wide(float3 P, constant Uni &u, depth2d<float> map) {
        constexpr sampler sm(coord::normalized, filter::linear, address::clamp_to_edge, compare_func::less_equal);
        float4 q = u.sp * float4(P + float3(0, 0.006, 0), 1); float2 uv = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5); if (any(uv < 0) || any(uv > 1)) return 1; float s = 0, e = 0.0032;
        for (int j = -3; j <= 3; j++) for (int i = -3; i <= 3; i++) s += map.sample_compare(sm, uv + float2(i, j) * e, q.z - 0.0012); return s / 49; }
    constant float3 PAPER = float3(228, 230, 231) / 255;
    static float3 tone(float3 x) { x = saturate((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)); return select(1.055 * pow(x, 1.0 / 2.4) - 0.055, x * 12.92, x <= 0.0031308); }
    static float3 paper(float2 p, constant Uni &u) { float2 q = float2((p.x - 0.5) / 0.75, (p.y - u.lit.w) / 0.5); float g = pow(saturate(1 - length(q)), 2.0) * (u.fm.w > 0.5 ? 0.019 : 0.0105); return g * float3(0.85, 0.95, 1.08); }
    static float4 done(float3 c) { float3 ink = float3(5, 6, 7) / 255; c = tone(c); return float4(ink + c * (1 - ink), 1); }
    fragment float4 fSolid(SO i [[stage_in]], constant Uni &u [[buffer(0)]], depth2d<float> map [[texture(0)]]) {
        float3 P = i.w, N = normalize(i.n), V = normalize(u.eye.xyz - P), col = i.col; float rough = i.a.x, met = i.a.y, det = i.a.z, ao = i.a.w, nd = dot(N, V);
        if (nd < 0) N = nd > -0.25 ? normalize(N + V * (0.02 - nd)) : -N;
        bool fine = u.lit.z > 0.5, film = u.fm.w > 0.5; float fibre = 1;
        if (det > 0.5 && det < 1.5) {
            float fm = length(i.fib);
            if (fm > 0.05 && fine) { float3 f = i.fib / fm, g1 = normalize(cross(abs(f.y) > 0.9 ? float3(1,0,0) : float3(0,1,0), f)), g2 = cross(f, g1), rp = i.rest; float e = 0.0006; float h[3];
                for (int k = 0; k < 3; k++) { float3 p = rp + (k == 1 ? g1 * e : k == 2 ? g2 * e : float3(0)); float3 q = float3(dot(p, g1) * 420, dot(p, g2) * 420, dot(p, f) * 22); float w = vn(p * 38); h[k] = 0.45 * vn(q) + 0.75 * vn(float3(q.x * 0.37 + w * 2.2, q.y * 0.37 + w * 1.7, q.z * 0.5)); }
                float3 gr = (g1 * (h[1] - h[0]) + g2 * (h[2] - h[0])) / e * (film ? 0.0003 : 0.00055) * saturate(fm * 1.4); N = normalize(N - (gr - N * dot(gr, N))); col *= 0.93 + 0.12 * h[0]; fibre = 0.62 + 0.62 * h[0]; }
        } else if (det > 1.5 && det < 2.5) { float a = vn(i.rest * 900) - 0.5, b = vn(i.rest * 260) - 0.5; if (fine) N = normalize(N + float3(a * 0.16 + b * 0.08, (vn(i.rest * 870) - 0.5) * 0.16, b * 0.1)); col *= 1 + 0.35 * a + 0.2 * b; }
        else if (det > 2.5 && det < 3.5) { float a = vn(float3(i.rest.x * 30, i.rest.y * 900, i.rest.z * 900)) - 0.5; rough = saturate(rough + a * 0.18); }
        else if (det > 6.5) { float a = sin(i.rest.y * 5200) * sin((i.rest.x + i.rest.z) * 3600); N = normalize(N + float3(a * 0.05, a * 0.05, (vn(i.rest * 700) - 0.5) * 0.10)); col *= 0.94 + 0.12 * vn(i.rest * 520); }
        else if (det > 3.5) { float a = sin((i.rest.x + i.rest.y + i.rest.z) * 2600), b = sin((i.rest.x - i.rest.y - i.rest.z) * 2600), k = fine ? 1 : 0.3; N = normalize(N + float3(a * 0.18, b * 0.18, a * b * 0.1) * k); col *= 1 - 0.2 * k + 0.2 * k * a * b; }
        float sh = shade(P, N, u, map), nv = saturate(dot(N, V)), up = N.y * 0.5 + 0.5; float3 L = u.L.xyz;
        if (u.fm.w < -0.5) {      // 白天：亮的棚，灰白的人，影子落在地上
            bool sk = det > 0.5 && det < 1.5; float3 k = lit(N, V, L, col, met, rough, sk ? 0.12 : 0.05) * 1.75 * (0.12 + 0.88 * sh);
            float3 am = col * mix(float3(0.34, 0.35, 0.37), float3(0.92, 0.94, 0.97), up) * 0.62 * (1 - met) * (0.25 + 0.75 * ao), rf = 2 * dot(N, V) * N - V, F0 = mix(float3(0.04), col, met);
            float3 ev = (env(float3(dot(rf, u.R.xyz), rf.y, -dot(rf, u.F.xyz)), rough) * 1.1 + float3(0.30, 0.31, 0.32)) * (F0 + pow(1 - nv, 5.0) * (1 - rough * 0.7) * 0.30) * ao;
            float3 c = (k + am + ev + lit(N, V, u.L1.xyz, col, met, rough, 0) * 0.55) * (0.45 + 0.55 * ao) * 0.86; return float4(mix(PAPER, tone(c), u.lit.y), 1);
        }
        float3 c = lit(N, V, L, col, met, rough, det > 0.5 && det < 1.5 ? 0.18 : 0.05) * u.L.w * sh;
        float3 amb = col * mix(float3(0.10, 0.105, 0.115), float3(0.36, 0.38, 0.41), up) * u.lit.x * (1 - met) * ao;
        float3 rf = 2 * dot(N, V) * N - V, F0 = mix(float3(0.04), col, met); float fr = pow(1 - nv, 5.0) * (1 - rough * 0.7); float3 ev = env(float3(dot(rf, u.R.xyz), rf.y, -dot(rf, u.F.xyz)), rough) * (F0 + fr * 0.35) * ao;
        float3 rim = (lit(N, V, u.L1.xyz, col, met, rough, 0) * u.L1.w + lit(N, V, u.L2.xyz, col, met, rough, 0) * u.L2.w) * (0.35 + 0.65 * ao);
        c = (c + amb + ev + rim) * (0.55 + 0.45 * ao); float h = saturate(i.hot);
        c += float3(1.0, 0.03, 0.02) * pow(h, 1.4) * 0.050 * (0.35 + 0.65 * nv) * (0.5 + 0.5 * ao);
        if (film) {
            float3 ab = u.fb.xyz - u.fa.xyz, ap = P - u.fa.xyz; float t = saturate(dot(ap, ab) / (dot(ab, ab) + 1e-6)), ds = length(ap - ab * t), w = u.fb.w * (1 - smoothstep(u.fa.w * 0.45, u.fa.w * 1.3, ds)); float3 cool = float3(0.62, 0.80, 0.90);
            if ((det > 0.5 && det < 1.5) || det > 6.5) {
                float g = dot(col, float3(0.299, 0.587, 0.114)), wrap = saturate((dot(N, L) + 0.35) / 1.35) * (0.35 + 0.65 * sh), body = (0.020 + 0.115 * wrap + 0.035 * up) * (0.45 + 0.55 * ao) * (g / 0.2) * mix(1.0, fibre, 0.35), edge = pow(1 - nv, 2.6), thin = pow(1 - nv, 1.3);
                c = float3(0.80, 0.88, 0.90) * body * mix(u.fm.x, 1.0, w) + cool * ((edge * 0.95 * (0.30 + 0.70 * up) + thin * 0.135 + 0.012) * w * u.fm.y + edge * 0.050 * (1 - w));
                if (h > 0.02) { float3 red = mix(float3(0.66, 0.010, 0.010), float3(1.0, 0.16, 0.12), edge); c = mix(c, red * (0.165 + 0.43 * wrap + 0.40 * thin) * mix(0.34, 1.0, w) * u.fm.z * mix(1.0, fibre, 0.75) * (0.6 + 0.4 * ao), h * 0.95); }
            } else c = c * mix(u.fm.x * 0.8, 0.85, w) + cool * pow(1 - nv, 3.0) * 0.05 * w;
        }
        return done(c * u.lit.y);
    }
    struct FO { float4 at [[position]]; float3 w; };
    vertex FO vFloor(uint i [[vertex_id]], constant Uni &u [[buffer(4)]]) { float2 q = float2(i & 1 ? 1 : -1, i & 2 ? 1 : -1) * 2.0; FO o; o.w = float3(u.mid.x + q.x, 0, u.mid.z + q.y); o.at = u.vp * float4(o.w, 1); return o; }
    fragment float4 fFloor(FO i [[stage_in]], constant Uni &u [[buffer(0)]], depth2d<float> map [[texture(0)]]) {
        if (u.fm.w < -0.5) { float k = 1 - 0.30 * (1 - wide(i.w, u, map)) * (1 - smoothstep(0.55, 1.7, length(i.w.xz - u.mid.xz))) * u.lit.y; return float4(PAPER * k, 1); }
        float3 V = normalize(u.eye.xyz - i.w); float r = length(i.w.xz - u.mid.xz), fa = 1 - smoothstep(0.25, 1.55, r), sh = shade(i.w, float3(0, 1, 0), u, map), gl = pow(saturate(normalize(u.L.xyz + V).y), 18.0) * 0.25;
        float3 c = float3(0.052, 0.056, 0.062) * (0.35 + 0.65 * sh) * (1 + gl * 3) * fa * (0.9 + 0.2 * vn(float3(i.w.x, 0, i.w.z - u.heat.w) * 240)) * u.L.w * 0.42; c *= smoothstep(-0.01, 0.06, V.y) * (u.fm.w > 0.5 ? 0.35 : 1.0);
        return done((c + paper(i.at.xy / u.mid.w / float2(u.eye.w, 1), u)) * u.lit.y);
    }
    vertex FO vBack(uint i [[vertex_id]]) { FO o; float2 q = float2(i & 1 ? 3 : -1, i & 2 ? 3 : -1); o.at = float4(q, 0.999, 1); o.w = 0; return o; }
    fragment float4 fBack(FO i [[stage_in]], constant Uni &u [[buffer(0)]]) { if (u.fm.w < -0.5) return float4(PAPER, 1); return done(paper(i.at.xy / u.mid.w / float2(u.eye.w, 1), u) * u.lit.y); }
    """
}

// 画面上的字和线
struct FigInk: Equatable {
    struct Tag: Equatable { var p: CGPoint, s: String, main: Bool }
    var tags: [Tag] = [], lines: [[CGPoint]] = [], rings: [CGPoint] = [], arrows: [[CGPoint]] = [], a: Double = 0
}

// 片子上面的光线和字
struct FilmInk: Equatable {
    struct Ray: Equatable { var a: CGPoint, b: CGPoint, w: CGFloat, o: Double }
    struct Name: Equatable { var p: CGPoint, s: String, o: Double }
    struct Tag: Equatable { var p: CGPoint, q: CGPoint, s: String, g: CGFloat, o: Double, t: Double }
    var i = 0, words = 0.0, sub = 0.0, up = 0.0
    var rays: [Ray] = [], names: [Name] = [], trail: [CGPoint] = [], trailO = 0.0, tag: Tag?
}

// 一个 3D 画面的状态：放动作，或者放教程
@MainActor @Observable final class FigStage {
    enum Look { case card, page, full, lesson, film, map }
    var id: String
    var look: Look
    var ink = FigInk()
    var step = 0                              // 教程放到第几步、第几秒
    var time: Float = 0
    var playing = true
    var speed: Float = 1
    var loop = true
    var auto = false
    var near = false
    private(set) var reel: FigReel?
    private(set) var film: FilmReel?          // 教程片子
    var strip = FilmInk()
    @ObservationIgnored var turn: Float = 0
    @ObservationIgnored var tilt: Float = 0
    @ObservationIgnored var zoom: Float = 1
    @ObservationIgnored var clock: Float = 0
    @ObservationIgnored var back: Float = 0
    @ObservationIgnored var held = false
    @ObservationIgnored fileprivate weak var view: MTKView?
    @ObservationIgnored fileprivate var move: FigBook.Move?
    @ObservationIgnored fileprivate var hot: [(g: Int, v: Float)] = []
    init(_ id: String, _ look: Look, hot: [(g: Int, v: Float)]? = nil) {
        self.id = id; self.look = look; move = FigBook.shared?.moves[id]; self.hot = hot ?? move?.main ?? []
        if look == .lesson { reel = FigReel(id) }; if look == .film { film = FilmReel(id) }
        if look == .card { zoom = Pose.flat.contains(id) ? 1.24 : 1.07 }
        if ProcessInfo.processInfo.arguments.contains("-sgStill") { playing = false; clock = 0.9 * (move?.period ?? 1) / 3 }
    }
    static func has(_ id: String) -> Bool { FigBook.shared?.moves[id] != nil }
    var total: Float { reel?.total ?? film?.total ?? 1 }
    func seek(_ t: Float) { time = min(max(0, t), total - 0.01); wake() }
    func go(_ i: Int) { guard let r = reel, r.steps.indices.contains(i) else { return }; turn = 0; tilt = 0; zoom = 1; time = r.begins[i] + (playing ? (i == 0 ? 0 : 0.001) : min(2.2, r.steps[i].dur - 0.5)); step = i; wake() }      // 停着的时候一步一步翻：直接看到画好线的样子
    func chapter(_ i: Int) { guard let f = film, f.begins.indices.contains(i) else { return }; turn = 0; tilt = 0; time = f.begins[i] + 0.001; step = i; wake() }
    func home() { near = false; auto = false; turn -= (turn / 360).rounded() * 360; withHome = true; wake() }
    @ObservationIgnored fileprivate var withHome = false
    func wake() { view?.isPaused = false }
    // 主要练的那块肉，走近看
    private static let single: Set<String> = ["dbrow", "bulgarian", "sideplank", "onecalf", "cablerow1", "kneelpull", "cablelat", "onepush", "cablekick", "cableabd", "kickbackm"]
    fileprivate var oneSide: Bool { move.map { Self.single.contains($0.id) } ?? false }      // 一次只练一边的
    fileprivate func target(_ pose: FigPose) -> FigCam? {
        guard let b = FigBook.shared, let w = FigWords.shared, let g = hot.max(by: { $0.v < $1.v })?.g, w.sides.indices.contains(g) else { return nil }
        let a = w.anchors[w.sides[g][0]], c = w.anchors[w.sides[g][1]], p = b.point(a, pose), q = b.point(c, pose); var n = V3.zero
        for x in [a, c] { if let u = x.up { n += turn3(pose.q[x.j], u) } }
        let one = oneSide; if one, let u = a.up { n = turn3(pose.q[a.j], u) }
        if dot3(n, n) < 0.05 { n = V3(0, 0, 1) }; n = unit3(n)
        return FigCam(at: one ? p : (p + q) / 2, dist: 1.9, yaw: atan2(n.x, n.z) * 180 / .pi, pitch: max(3, min(48, asin(max(-1, min(1, n.y))) * 180 / .pi)))
    }
}

struct FigView: UIViewRepresentable {
    var stage: FigStage
    var fps = 60
    var high: CGFloat = 0.5                       // 人的中间在画面多高的地方
    var day = false                               // 白天那套灯
    var plate: V3?                                // 杠铃片什么颜色
    var side: CGFloat = 0                         // 往右挪多少
    func makeCoordinator() -> FigEye { FigEye(stage) }
    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: FigGPU.shared?.dev); v.colorPixelFormat = .bgra8Unorm; v.depthStencilPixelFormat = .depth32Float; v.sampleCount = 4; v.clearColor = MTLClearColor(red: 5 / 255, green: 6 / 255, blue: 7 / 255, alpha: 1); v.backgroundColor = UIColor(Color.ink)
        v.preferredFramesPerSecond = fps; v.isUserInteractionEnabled = stage.look != .card && stage.look != .map; context.coordinator.high = Float(high); dress(v, context.coordinator); context.coordinator.start(v); return v
    }
    func updateUIView(_ v: MTKView, context: Context) { let e = context.coordinator; if e.stage !== stage { e.stage = stage; stage.view = v; e.fresh() }; e.high = Float(high); dress(v, e); v.preferredFramesPerSecond = fps; v.isPaused = false }
    private func dress(_ v: MTKView, _ e: FigEye) { e.day = day; e.plate = plate; e.side = Float(side); v.clearColor = day ? MTLClearColor(red: 228 / 255, green: 230 / 255, blue: 231 / 255, alpha: 1) : MTLClearColor(red: 5 / 255, green: 6 / 255, blue: 7 / 255, alpha: 1); v.backgroundColor = UIColor(Color.ink) }
    static func dismantleUIView(_ v: MTKView, coordinator: FigEye) { v.isPaused = true; v.delegate = nil }
}

@MainActor final class FigEye: NSObject, MTKViewDelegate, UIGestureRecognizerDelegate {
    fileprivate struct Uni { var vp = matrix_identity_float4x4, sp = matrix_identity_float4x4; var eye = SIMD4<Float>.zero, R = SIMD4<Float>.zero, U = SIMD4<Float>.zero, F = SIMD4<Float>.zero, L = SIMD4<Float>.zero, L1 = SIMD4<Float>.zero, L2 = SIMD4<Float>.zero, mid = SIMD4<Float>.zero, heat = SIMD4<Float>.zero, lit = SIMD4<Float>.zero, fa = SIMD4<Float>.zero, fb = SIMD4<Float>.zero, fm = SIMD4<Float>.zero }
    var stage: FigStage, high: Float = 0.5, day = false, plate: V3?, side: Float = 0
    private weak var view: MTKView?
    private var last = CACurrentMediaTime(), heatA: MTLBuffer?, heatB: MTLBuffer?, heatOf = -9, near: Float = 0, spin: Float = 0, shown: Float = 0
    init(_ s: FigStage) { stage = s }
    func fresh() { heatA = nil; heatB = nil; heatOf = -9 }
    func start(_ v: MTKView) {
        view = v; stage.view = v; v.delegate = self
        guard stage.look != .card, stage.look != .map else { return }
        v.isMultipleTouchEnabled = true; v.isAccessibilityElement = true; v.accessibilityLabel = stage.look == .film ? "教程片子" : "3D 动作示范"; v.accessibilityHint = "左右拖能转"
        let a = UIPanGestureRecognizer(target: self, action: #selector(pan)); a.delegate = self; v.addGestureRecognizer(a)
        if stage.look != .page { let b = UIPinchGestureRecognizer(target: self, action: #selector(pinch)); b.delegate = self; v.addGestureRecognizer(b) }
    }
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let p = g as? UIPanGestureRecognizer, let v = view else { return true }
        if p.location(in: v).x < 26 { return false }
        if stage.look == .page { let d = p.velocity(in: v); return abs(d.x) > abs(d.y) }        // 上下滑留给页面
        return true
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { g.view === o.view }
    @objc private func pan(_ g: UIPanGestureRecognizer) {
        guard let v = view else { return }
        let d = g.translation(in: v); g.setTranslation(.zero, in: v)
        switch g.state { case .began: stage.held = true; spin = 0; if stage.auto { stage.auto = false }
        case .changed: stage.turn -= Float(d.x) * 0.5; if stage.look != .page { stage.tilt = min(60, max(-30, stage.tilt + Float(d.y) * 0.3)) }
        default: stage.held = false; spin = UIAccessibility.isReduceMotionEnabled ? 0 : -Float(g.velocity(in: v).x) * 0.5 }
        stage.wake()
    }
    @objc private func pinch(_ g: UIPinchGestureRecognizer) { if g.state == .changed { stage.zoom = min(3.2, max(0.75, stage.zoom * Float(g.scale))); g.scale = 1 }; stage.wake() }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { view.isPaused = false }

    private func heat(_ gpu: FigGPU, _ h: [(g: Int, v: Float)]) -> MTLBuffer? { let a = gpu.book.heat(h); return gpu.dev.makeBuffer(bytes: a, length: a.count) }
    func draw(in v: MTKView) {
        let now = CACurrentMediaTime(), dt = Float(min(0.05, max(0.001, now - last))); last = now
        guard let gpu = FigGPU.shared, var move = stage.move, v.bounds.width > 4, v.bounds.height > 4 else { return }
        // 时间
        if !stage.held, abs(spin) > 1 { stage.turn += spin * dt; spin *= exp(-dt * 3.4) } else if !stage.held { spin = 0 }
        if stage.auto { stage.turn += 24 * dt }
        if stage.withHome { let k = exp(-dt * 7); stage.turn *= k; stage.tilt *= k; stage.zoom = 1 + (stage.zoom - 1) * k; if abs(stage.turn) < 0.3, abs(stage.tilt) < 0.3 { stage.withHome = false } }
        near += ((stage.near ? 1 : 0) - near) * (1 - exp(-dt * 5))
        var pose: FigPose, cam: FigCam, gain: (Float, Float), mix: Float = 1, ink: Float = 0, dim: Float = 1, x: Float, roll: Float = 0
        let reel = stage.reel; var shot: FilmReel.Frame?
        if let r = reel {
            if stage.playing { var t = stage.time + dt * stage.speed; if t >= r.total { if stage.loop { t = 0 } else { t = r.total - 0.01; stage.playing = false } }; stage.time = t }
            let f = r.frame(stage.time); pose = f.pose; cam = f.cam; gain = f.gain; mix = f.blend; ink = f.ink; dim = f.dim; x = f.x; move = f.move
            if stage.step != f.i { stage.step = f.i }
            if heatOf != f.i { heatA = f.i == 0 ? gpu.cool : heatOf == f.i - 1 ? heatB : heat(gpu, r.steps[f.i - 1].heat); heatB = heat(gpu, r.steps[f.i].heat); heatOf = f.i }
        } else if let f = stage.film {
            if stage.playing, !stage.held { var t = stage.time + dt * stage.speed; if t >= f.total { if stage.loop { t = 0 } else { t = f.total - 0.01; stage.playing = false } }; stage.time = t }
            let q = f.frame(stage.time); shot = q; pose = q.pose; cam = q.cam; dim = q.dim; x = q.x; let g = f.move.gains(x); gain = (g.0 * q.heat, g.1 * q.heat)
            if stage.step != q.i { stage.step = q.i }
            if !stage.held, abs(stage.turn) + abs(stage.tilt) > 0.2 { let k = exp(-dt * 2.2); stage.turn *= k; stage.tilt *= k; spin = 0 }        // 松手慢慢回到片子的镜头
            if heatOf != 0 { heatA = heat(gpu, f.move.main); heatB = heatA; heatOf = 0 }
        } else {
            if stage.playing { stage.clock += dt * stage.speed }
            x = move.at(stage.clock); pose = gpu.book.pose(move, x); cam = move.cam; gain = move.gains(x)
            if move.stride > 0 { let k = move.stride * x - 0.12; roll = k + (stage.clock / move.secs).rounded(.down) * move.stride; cam.at.z += k }
            if heatOf != 0 { heatA = gpu.cool; heatB = heat(gpu, stage.hot); heatOf = 0 }
            if near > 0.002, let t = stage.target(pose) { let d = t.yaw - cam.yaw, w = d - (d / 360).rounded() * 360; cam = FigCam(at: mix3(cam.at, t.at, near), dist: cam.dist + (t.dist - cam.dist) * near, yaw: cam.yaw + w * near, pitch: cam.pitch + (t.pitch - cam.pitch) * near) }
            ink = stage.look == .full ? 1 : 0
        }
        cam.yaw += stage.turn + stage.back; cam.pitch = min(80, max(-2, cam.pitch + stage.tilt)); cam.dist /= stage.zoom
        shown = min(1, shown + dt * 3.5)

        // 镜头：手机竖着的时候按宽度算，人才不会被切掉
        let w = Float(v.bounds.width), h = Float(v.bounds.height), fo = min(w * (shot == nil ? 2.69 : 3.317), h * 1.866), ya = cam.yaw * .pi / 180, pa = cam.pitch * .pi / 180
        let dir = V3(sin(ya) * cos(pa), sin(pa), cos(ya) * cos(pa)), eye = cam.at + dir * cam.dist, F = -dir, R = unit3(cross3(F, V3(0, 1, 0))), U = cross3(R, F), nz: Float = 0.08, fz: Float = 14
        let view4 = simd_float4x4(rows: [SIMD4(R, -dot3(R, eye)), SIMD4(U, -dot3(U, eye)), SIMD4(F, -dot3(F, eye)), SIMD4(0, 0, 0, 1)])
        let sy = 1 - 2 * high, proj = simd_float4x4(rows: [SIMD4(fo * 2 / w, 0, side * 2, 0), SIMD4(0, fo * 2 / h, sy, 0), SIMD4(0, 0, fz / (fz - nz), -nz * fz / (fz - nz)), SIMD4(0, 0, 1, 0)])
        var u = Uni(); u.vp = proj * view4
        let up = V3(0, 1, 0), B = dir, L = day ? unit3(R * -0.75 + up + B * 0.45) : unit3(R * -0.55 + up * 0.95 + B * 0.75), la = unit3(cross3(up, L)), lb = cross3(L, la), mid = V3(move.cam.at.x, 0.92, move.cam.at.z + (move.stride > 0 ? move.stride * x - 0.12 : 0)), br: Float = 1.6
        u.sp = simd_float4x4(rows: [SIMD4(la / br, -dot3(la, mid) / br), SIMD4(lb / br, -dot3(lb, mid) / br), SIMD4(-L / (br * 2.4), dot3(L, mid) / (br * 2.4) + 0.5), SIMD4(0, 0, 0, 1)])
        let s = Float(v.drawableSize.height), fine = stage.look != .card && stage.look != .map
        u.eye = SIMD4(eye, w / h); u.R = SIMD4(R, 0); u.U = SIMD4(U, 0); u.F = SIMD4(F, 0); u.L = SIMD4(L, 1.95); u.L1 = SIMD4(unit3(R * 0.75 + up * 0.35 - B * 0.75), 1.25); u.L2 = SIMD4(unit3(R * -0.95 + up * 0.15 - B * 0.55), 0.6)
        u.mid = SIMD4(mid.x, 0, mid.z, s); u.heat = SIMD4(gain.0, gain.1, mix, roll); u.lit = SIMD4(0.42, dim * soft(shown), fine ? 1 : 0, high - 0.04)
        if day { u.fm.w = -1; if let p = plate { u.fa = SIMD4(p, 1) } }
        if let q = shot { u.fa = SIMD4(q.a, q.r); u.fb = SIMD4(q.b, q.on); u.fm = SIMD4(0.26, 1 + 1.2 * q.flash, 1, gpu.film == nil ? 0 : 1) }

        // 骨头
        var bones = [SIMD4<Float>](repeating: .zero, count: gpu.book.nj * 3)
        for j in 0..<gpu.book.nj { let q = pose.q[j], a = turn3(q, V3(1, 0, 0)), b = turn3(q, V3(0, 1, 0)), c = turn3(q, V3(0, 0, 1)), o = gpu.book.pos[j], t = pose.p[j] - (a * o.x + b * o.y + c * o.z); bones[j * 3] = SIMD4(a.x, b.x, c.x, t.x); bones[j * 3 + 1] = SIMD4(a.y, b.y, c.y, t.y); bones[j * 3 + 2] = SIMD4(a.z, b.z, c.z, t.z) }
        let things = move.props.map { r -> (Int, simd_float4x4) in let c = move.place(r, x); return (r.prop, simd_float4x4(SIMD4(c.0, 0), SIMD4(c.1, 0), SIMD4(c.2, 0), SIMD4(c.3, 1))) }
        if let f = stage.film, let q = shot { show(f, q, u, w, h) } else { tell(u, w, h, pose, ink, reel, cam) }

        guard let cb = gpu.queue.makeCommandBuffer(), let map = gpu.map(fine ? 1536 : 640), let ha = heatA, let hb = heatB else { return }
        let sd = MTLRenderPassDescriptor(); sd.depthAttachment.texture = map; sd.depthAttachment.loadAction = .clear; sd.depthAttachment.storeAction = .store; sd.depthAttachment.clearDepth = 1
        if let e = cb.makeRenderCommandEncoder(descriptor: sd) { paint(e, gpu, &u, bones, things, nil, nil); e.endEncoding() }
        guard let rp = v.currentRenderPassDescriptor, let e = cb.makeRenderCommandEncoder(descriptor: rp) else { cb.commit(); return }
        e.setFragmentBytes(&u, length: MemoryLayout<Uni>.stride, index: 0); e.setFragmentTexture(map, index: 0)
        e.setDepthStencilState(gpu.flat); e.setRenderPipelineState(gpu.back); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        paint(e, gpu, &u, bones, things, ha, hb)
        if stage.look != .map { e.setRenderPipelineState(gpu.floor); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4) }
        e.endEncoding(); if let d = v.currentDrawable { cb.present(d) }; cb.commit()
        if !stage.playing, !stage.held, spin == 0, !stage.auto, !stage.withHome, abs(near - (stage.near ? 1 : 0)) < 0.002, shown >= 1 { v.isPaused = true }
    }
    private func paint(_ e: MTLRenderCommandEncoder, _ gpu: FigGPU, _ u: inout Uni, _ bones: [SIMD4<Float>], _ things: [(Int, simd_float4x4)], _ ha: MTLBuffer?, _ hb: MTLBuffer?) {
        let main = ha != nil
        e.setDepthStencilState(gpu.depth); e.setCullMode(.none); e.setVertexBytes(&u, length: MemoryLayout<Uni>.stride, index: 4)
        let film = u.fm.w > 0.5 ? gpu.film : nil
        e.setRenderPipelineState(main ? (film == nil ? gpu.body : gpu.filmBody) : gpu.bodyShade); e.setVertexBuffer(gpu.verts, offset: 0, index: 0); if main { e.setVertexBuffer(ha, offset: 0, index: 1); e.setVertexBuffer(hb, offset: 0, index: 2) }
        bones.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 3) }
        if let f = film {
            if main { e.setVertexBuffer(f.smooth, offset: 0, index: 5) }
            e.drawIndexedPrimitives(type: .triangle, indexCount: f.body.bare, indexType: .uint16, indexBuffer: f.bare, indexBufferOffset: 0)
            if main { e.setRenderPipelineState(gpu.shoe) }; e.setVertexBuffer(f.shoe, offset: 0, index: 0)
            e.drawIndexedPrimitives(type: .triangle, indexCount: f.body.ni, indexType: .uint16, indexBuffer: f.shoeIx, indexBufferOffset: 0)
        } else { e.drawIndexedPrimitives(type: .triangle, indexCount: gpu.book.ni, indexType: .uint16, indexBuffer: gpu.index, indexBufferOffset: 0) }
        guard !things.isEmpty else { return }
        e.setRenderPipelineState(main ? gpu.prop : gpu.propShade)
        for (i, m) in things { var t = m, pl: Float = gpu.book.props[i].name.hasPrefix("barbell") ? 1 : 0; let p = gpu.props[i]; e.setVertexBuffer(p.v, offset: 0, index: 0); e.setVertexBytes(&t, length: 64, index: 3); if main { e.setVertexBytes(&pl, length: 4, index: 5) }; e.drawIndexedPrimitives(type: .triangle, indexCount: p.n, indexType: .uint16, indexBuffer: p.i, indexBufferOffset: 0) }
    }
    // 片子里的光线和字
    private func show(_ f: FilmReel, _ q: FilmReel.Frame, _ u: Uni, _ w: Float, _ h: Float) {
        func at(_ p: V3) -> CGPoint { let z = u.vp * SIMD4(p, 1), k = max(0.05, z.w); return CGPoint(x: CGFloat((z.x / k + 1) / 2 * w), y: CGFloat((1 - z.y / k) / 2 * h)) }
        let shot = f.tape.shots[q.i]; var ink = FilmInk(i: q.i, words: Double(q.words), sub: Double(q.sub), up: Double(q.up)); let W = CGFloat(w)
        for m in shot.marks {
            let a = soft((q.u - m.u[0]) / 0.35) * soft((m.u[1] - q.u) / 0.3) * q.dim; guard a > 0.004 else { continue }
            let g = CGFloat(ease5((q.u - m.u[0]) / 0.55)), t = q.u - m.u[0], A = Double(a)
            for l in m.l {
                switch l.k {
                case "sole":
                    let p = at(f.spot(l.a, q.pose)), e = at(f.spot(l.b, q.pose)), c = CGPoint(x: (p.x + e.x) / 2, y: (p.y + e.y) / 2)
                    ink.rays.append(.init(a: CGPoint(x: c.x + (p.x - c.x) * g, y: c.y + (p.y - c.y) * g), b: CGPoint(x: c.x + (e.x - c.x) * g, y: c.y + (e.y - c.y) * g), w: W * 0.0058, o: A))
                case "trail":
                    let r = l.g ?? [0, 1], k = CGFloat(ease5((q.u - r[0]) / max(0.1, r[1] - r[0]))), pts = f.path(q.i, l), n = min(pts.count - 1, max(1, Int(k * CGFloat(pts.count - 1) + 0.5))); var line = pts.prefix(n).map(at); line.append(at(f.spot(l.a, q.pose))); if k > 0.03 { ink.trail = line; ink.trailO = A }
                default:
                    let p = at(f.spot(l.a, q.pose)), e = at(f.spot(l.b, q.pose)), d = CGPoint(x: e.x - p.x, y: e.y - p.y), L = max(1, hypot(d.x, d.y)), n = CGPoint(x: -d.y / L * CGFloat(l.o ?? 0.1) * W, y: d.x / L * CGFloat(l.o ?? 0.1) * W)
                    let p2 = CGPoint(x: p.x + n.x + d.x * 0.04, y: p.y + n.y + d.y * 0.04), e2 = CGPoint(x: e.x + n.x - d.x * 0.04, y: e.y + n.y - d.y * 0.04)
                    ink.rays.append(.init(a: p2, b: CGPoint(x: p2.x + (e2.x - p2.x) * g, y: p2.y + (e2.y - p2.y) * g), w: W * 0.0048, o: A))
                    let N = max(1, hypot(n.x, n.y)), s: CGFloat = 0.036 * W, flat = abs(d.x) > abs(d.y) * 1.2, v = flat ? CGPoint(x: n.x / N * s, y: n.y / N * s) : CGPoint(x: d.x / L * s, y: d.y / L * s)
                    if let x = l.s { ink.names.append(.init(p: CGPoint(x: p2.x + (flat ? v.x + d.x * 0.07 : -v.x), y: p2.y + (flat ? v.y + d.y * 0.07 : -v.y)), s: x, o: A * Double(soft((t - 0.1) / 0.3)))) }
                    if let x = l.t { ink.names.append(.init(p: CGPoint(x: e2.x + (flat ? v.x - d.x * 0.07 : v.x), y: e2.y + (flat ? v.y - d.y * 0.07 : v.y)), s: x, o: A * Double(soft((t - 0.4) / 0.3)))) }
                }
            }
            if let z = m.tag { var p = at(f.spot(z.a, q.pose)); if let b = z.b { let e = at(f.spot(b, q.pose)); p = CGPoint(x: (p.x + e.x) / 2, y: (p.y + e.y) / 2) }; ink.tag = .init(p: p, q: CGPoint(x: p.x + CGFloat(z.d[0]) * W, y: p.y + CGFloat(z.d[1]) * W * 16 / 9), s: z.s, g: g, o: A, t: Double(soft((t - 0.25) / 0.3))) }
        }
        if stage.strip != ink { stage.strip = ink }
    }
    // 把字和线的位置告诉页面
    private func tell(_ u: Uni, _ w: Float, _ h: Float, _ pose: FigPose, _ a: Float, _ reel: FigReel?, _ cam: FigCam) {
        guard let words = FigWords.shared, let book = FigBook.shared, stage.look == .full || stage.look == .lesson else { return }
        func at(_ p: V3) -> CGPoint { let q = u.vp * SIMD4(p, 1), z = max(0.05, q.w); return CGPoint(x: CGFloat((q.x / z + 1) / 2 * w), y: CGFloat((1 - q.y / z) / 2 * h)) }
        var ink = FigInk(); ink.a = Double(a * 50).rounded() / 50
        if a > 0.01 {
            if let r = reel {
                let s = r.steps[stage.step]; func p(_ i: Int) -> V3 { words.spot(i, book, pose) }
                ink.tags = (s.tags ?? []).map { .init(p: at(p($0.a)), s: $0.s, main: true) }
                ink.lines = (s.lines ?? []).map { [at(p($0[0])), at(p($0[1]))] } + (s.falls ?? []).map { let q = p($0); return [at(q), at(V3(q.x, 0, q.z))] }
                ink.rings = (s.rings ?? []).map { at(p($0)) }; ink.arrows = (s.arrows ?? []).map { [at(p($0.a)), at(p($0.a) + $0.v)] }
            } else {
                let eye = V3(u.eye.x, u.eye.y, u.eye.z), one = stage.oneSide
                for x in stage.hot.sorted(by: { $0.v > $1.v }).prefix(4) where words.sides.indices.contains(x.g) {
                    // 两边里选朝着我们的那一边；都背着就不写
                    let c = words.sides[x.g].prefix(one ? 1 : 2).map { i -> (Float, V3) in let k = words.anchors[i], q = book.point(k, pose), n = k.up.map { turn3(pose.q[k.j], $0) } ?? .zero; return (dot3(n, unit3(eye - q)), q) }
                    if let b = c.max(by: { $0.0 < $1.0 }), b.0 > 0.28 { ink.tags.append(.init(p: at(b.1), s: words.names[x.g], main: x.v > 0.75)) }
                }
            }
        }
        if stage.ink != ink { stage.ink = ink }
    }
}

// 两头尖、中间亮的光，和一根细线牵着的字
struct FilmNotes: View {
    var stage: FigStage
    var body: some View {
        let ink = stage.strip
        Canvas { c, size in
            let W = size.width
            func lens(_ r: FilmInk.Ray, _ k: CGFloat) -> Path {
                let dx = r.b.x - r.a.x, dy = r.b.y - r.a.y, l = max(1, hypot(dx, dy)), n = CGPoint(x: -dy / l, y: dx / l); var up: [CGPoint] = [], dn: [CGPoint] = []
                for i in 0...20 { let t = CGFloat(i) / 20, h = r.w * k * pow(max(0, sin(.pi * t)), 0.7) + 0.35, x = r.a.x + dx * t, y = r.a.y + dy * t; up.append(CGPoint(x: x + n.x * h, y: y + n.y * h)); dn.append(CGPoint(x: x - n.x * h, y: y - n.y * h)) }
                var p = Path(); p.addLines(up + dn.reversed()); p.closeSubpath(); return p
            }
            // 光晕：一层比一层宽、一层比一层淡，不用模糊，老机器也画得出来
            for r in ink.rays { for (k, o) in [(7.0, 0.05), (4.4, 0.09), (2.6, 0.20)] { c.fill(lens(r, k), with: .color(Color(red: 0.82, green: 0.93, blue: 1).opacity(o * r.o))) }; c.fill(lens(r, 1), with: .color(.white.opacity(r.o))) }
            let n = ink.trail.count
            if n > 1 { for j in 1..<n { let z = Double(j) / Double(n - 1), o = (0.10 + 0.90 * pow(z, 1.6)) * ink.trailO; var p = Path(); p.move(to: ink.trail[j - 1]); p.addLine(to: ink.trail[j]); c.stroke(p, with: .color(Color(red: 0.82, green: 0.93, blue: 1).opacity(o * 0.16)), style: StrokeStyle(lineWidth: W * (0.006 + 0.016 * z), lineCap: .round)); c.stroke(p, with: .color(.white.opacity(o)), style: StrokeStyle(lineWidth: W * (0.0015 + 0.004 * z), lineCap: .round)) } }
            for x in ink.names { c.draw(Text(x.s).font(.system(size: W * 0.036, weight: .medium)).foregroundStyle(.white.opacity(x.o)), at: x.p) }
            if let t = ink.tag {
                let e = CGPoint(x: t.p.x + (t.q.x - t.p.x) * t.g, y: t.p.y + (t.q.y - t.p.y) * t.g), r = W * 0.0075 * min(1, t.g * 2); var p = Path(); p.move(to: t.p); p.addLine(to: e)
                c.stroke(p, with: .color(.white.opacity(0.14 * t.o)), lineWidth: 4.5); c.stroke(p, with: .color(.white.opacity(0.95 * t.o)), lineWidth: 1.2)
                for (k, o) in [(3.4, 0.10), (2.1, 0.22), (1.0, 1.0)] { c.fill(Path(ellipseIn: CGRect(x: t.p.x - r * k, y: t.p.y - r * k, width: r * k * 2, height: r * k * 2)), with: .color(.white.opacity(o * t.o))) }
                let x = c.resolve(Text(t.s).font(.system(size: W * 0.038, weight: .medium)).foregroundStyle(.white.opacity(t.o * t.t))), s = x.measure(in: size), dn = t.q.y > t.p.y
                let cx = t.q.x + (t.q.x > t.p.x ? 1 : -1) * s.width * 0.275; c.draw(x, at: CGPoint(x: min(max(s.width / 2 + 12, cx), W - s.width / 2 - 12), y: t.q.y + (dn ? 1 : -1) * W * 0.03))
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

// 牵出来的字、线、箭头
struct FigNotes: View {
    var stage: FigStage
    var bottom: CGFloat = 0
    var body: some View {
        let ink = stage.ink
        Canvas { c, size in
            c.opacity = ink.a
            let line = Color.chalk
            for l in ink.lines where l.count > 1 { var p = Path(); p.move(to: l[0]); p.addLine(to: l[1]); c.stroke(p, with: .color(line.opacity(0.95)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [7, 6])); for q in l { c.fill(Path(ellipseIn: CGRect(x: q.x - 4, y: q.y - 4, width: 8, height: 8)), with: .color(line)) } }
            for q in ink.rings { c.stroke(Path(ellipseIn: CGRect(x: q.x - 17, y: q.y - 17, width: 34, height: 34)), with: .color(line), lineWidth: 2.2) }
            // 左右两个箭头挨得太近（两只手抓在一起），就画成一个
            var ar = ink.arrows.filter { $0.count > 1 }
            if ar.count == 2, hypot(ar[0][0].x - ar[1][0].x, ar[0][0].y - ar[1][0].y) < 36, hypot(ar[0][1].x - ar[1][1].x, ar[0][1].y - ar[1][1].y) < 36 { ar = [(0..<2).map { CGPoint(x: (ar[0][$0].x + ar[1][$0].x) / 2, y: (ar[0][$0].y + ar[1][$0].y) / 2) }] }
            for l in ar { arrow(c, l[0], l[1]) }
            // 字不压在一起：一个一个往下排
            var used: [CGRect] = []
            for t in ink.tags {
                let left = t.p.x < size.width * 0.5, text = c.resolve(Text(t.s).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.chalk)), ts = text.measure(in: CGSize(width: 200, height: 40)), bw = ts.width + 22, bh: CGFloat = 32
                // 四个角挨个试，不压住别的字，也不盖住别的圆点
                func put(_ l: Bool, _ up: Bool) -> CGRect { CGRect(x: min(max(12, l ? t.p.x - bw - 34 : t.p.x + 34), size.width - bw - 12), y: min(max(70, up ? t.p.y - 50 : t.p.y + 18), size.height - bottom - bh - 8), width: bw, height: bh) }
                func clear(_ r: CGRect) -> Bool { !used.contains { $0.insetBy(dx: -4, dy: -5).intersects(r) } && !ink.tags.contains { r.insetBy(dx: -12, dy: -12).contains($0.p) } }
                var r = put(left, true); if let ok = [r, put(left, false), put(!left, true), put(!left, false)].first(where: clear) { r = ok } else { if r.insetBy(dx: -6, dy: -4).contains(t.p) { r.origin.y = max(70, t.p.y - 62) }; for o in used where o.insetBy(dx: -4, dy: -5).intersects(r) { r.origin.y = o.maxY + 7 } }
                used.append(r)
                var p = Path(); p.move(to: t.p); p.addLine(to: CGPoint(x: min(max(r.minX, t.p.x), r.maxX), y: t.p.y < r.midY ? r.minY : r.maxY)); c.stroke(p, with: .color(line.opacity(0.9)), lineWidth: 1.4)
                c.fill(Path(ellipseIn: CGRect(x: t.p.x - 5, y: t.p.y - 5, width: 10, height: 10)), with: .color(line)); c.stroke(Path(ellipseIn: CGRect(x: t.p.x - 9, y: t.p.y - 9, width: 18, height: 18)), with: .color(line.opacity(0.45)), lineWidth: 1.4)
                c.fill(Path(roundedRect: r, cornerRadius: 16), with: .color(Color(hex: 0x16191C).opacity(0.86))); c.stroke(Path(roundedRect: r, cornerRadius: 16), with: .color(.white.opacity(0.16)), lineWidth: 0.8)
                c.draw(text, at: CGPoint(x: r.midX, y: r.midY))
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
    private func arrow(_ c: GraphicsContext, _ a: CGPoint, _ b: CGPoint) {
        let dx = b.x - a.x, dy = b.y - a.y, l = max(1, hypot(dx, dy)), u = CGPoint(x: dx / l, y: dy / l), n = CGPoint(x: -u.y, y: u.x), h: CGFloat = 15, e = CGPoint(x: b.x - u.x * h * 0.8, y: b.y - u.y * h * 0.8)
        guard l > 8 else { return }
        var p = Path(); p.move(to: a); p.addLine(to: e); c.stroke(p, with: .color(Color.ink.opacity(0.55)), style: StrokeStyle(lineWidth: 9, lineCap: .round)); c.stroke(p, with: .color(Color.chalk), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        var t = Path(); t.move(to: CGPoint(x: b.x + u.x * 4, y: b.y + u.y * 4)); t.addLine(to: CGPoint(x: e.x + n.x * h * 0.75, y: e.y + n.y * h * 0.75)); t.addLine(to: CGPoint(x: e.x - n.x * h * 0.75, y: e.y - n.y * h * 0.75)); t.closeSubpath(); c.fill(t, with: .color(Color.chalk))
    }
}
