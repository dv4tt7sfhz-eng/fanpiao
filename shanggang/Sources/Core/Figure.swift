import Foundation

// 会动的 3D 人：身体、器械、103 套动作都在 Resources/fig.bin 里，教程的字和镜头在 lessons.json 里
// 身体改自 human-muscle-rig © 2026 Robin Neubauer（CC BY 4.0），原始数据 BodyParts3D © DBCLS（CC BY 4.0）
typealias V3 = SIMD3<Float>
typealias Q4 = SIMD4<Float>
@inline(__always) func cross3(_ a: V3, _ b: V3) -> V3 { V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
@inline(__always) func dot3(_ a: V3, _ b: V3) -> Float { a.x * b.x + a.y * b.y + a.z * b.z }
@inline(__always) func unit3(_ a: V3) -> V3 { let l = dot3(a, a).squareRoot(); return l > 1e-9 ? a / l : a }
@inline(__always) func turn3(_ q: Q4, _ v: V3) -> V3 { let u = V3(q.x, q.y, q.z), t = cross3(u, v) * 2; return v + t * q.w + cross3(u, t) }
@inline(__always) func qmul(_ a: Q4, _ b: Q4) -> Q4 {
    let x = a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, y = a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x
    let z = a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, w = a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z
    return Q4(x, y, z, w)
}
@inline(__always) func mix3(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
func soft(_ x: Float) -> Float { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }

struct FigCam: Equatable { var at: V3, dist: Float, yaw: Float, pitch: Float }      // 角度是度
struct FigPose { var q: [Q4], p: [V3] }                                             // 每个关节在世界里的朝向和位置

final class FigBook {
    struct Group { var name: String, idx: [UInt16], val: [UInt8] }
    struct Prop { var name: String, at: Int, n: Int, iAt: Int, m: Int }
    struct Run { var prop: Int, fixed: Bool, m: [Float] }                            // 每帧 12 个数：三根轴 + 位置
    struct Move {
        var id: String, n: Int, loop: Bool, fromTop: Bool, secs: Float, stride: Float, low: Float, cam: FigCam
        var main: [(g: Int, v: Float)], gain: [UInt8], root: [V3], q: [[Q4]], props: [Run]
        // 先往下放的动作（卧推、深蹲），还是先用力的动作（弯举、引体）
        var downFirst: Bool { fromTop || low > 0.5 }
        var period: Float { loop ? secs : 3.9 }
        // 过了 s 秒做到哪里：0…1。放下去 2 秒，用力 1.1 秒，两头停一下
        func at(_ s: Float) -> Float {
            if loop { let x = s / secs; return x - x.rounded(.down) }
            let k = s - (s / 3.9).rounded(.down) * 3.9, a: Float = fromTop ? 1 : 0, b = 1 - a
            let t = downFirst ? (k < 2 ? soft(k / 2) : k < 2.35 ? 1 : k < 3.45 ? 1 - soft((k - 2.35) / 1.1) : 0) : (k < 1.1 ? soft(k / 1.1) : k < 1.6 ? 1 : k < 3.6 ? 1 - soft((k - 1.6) / 2) : 0)
            return a + (b - a) * t
        }
        var start: Float { fromTop ? 1 : 0 }
        func slot(_ x: Float) -> (Int, Int, Float) { let f = min(max(x, 0), 1) * Float(n - 1), i = min(n - 1, Int(f)); return (i, min(n - 1, i + 1), f - Float(i)) }
        func gains(_ x: Float) -> (Float, Float) {
            let (i, j, t) = slot(x)
            func g(_ k: Int) -> Float { let a = Float(gain[i * 2 + k]), b = Float(gain[j * 2 + k]); return (a + (b - a) * t) / 255 }
            return (g(0), g(1))
        }
        func roots(_ x: Float) -> V3 { let (i, j, t) = slot(x); return mix3(root[i], root[j], t) }
        func place(_ r: Run, _ x: Float) -> (V3, V3, V3, V3) {
            let (i, j, t) = r.fixed ? (0, 0, 0) : slot(x)
            func c(_ k: Int) -> V3 { mix3(V3(r.m[i * 12 + k], r.m[i * 12 + k + 1], r.m[i * 12 + k + 2]), V3(r.m[j * 12 + k], r.m[j * 12 + k + 1], r.m[j * 12 + k + 2]), t) }
            return (c(0), c(3), c(6), c(9))
        }
    }
    let data: Data, nv: Int, ni: Int, nj: Int, vAt: Int, iAt: Int
    let par: [Int], pos: [V3], groups: [Group], props: [Prop], moves: [String: Move], order: [String]
    static let shared: FigBook? = Bundle.main.url(forResource: "fig", withExtension: "bin").flatMap { try? Data(contentsOf: $0) }.flatMap(FigBook.init)

    init?(_ d: Data) {
        guard d.count > 28, d.prefix(4) == Data("SGF2".utf8) else { return nil }
        var o = 4
        func room(_ n: Int) -> Bool { o + n <= d.count }
        func u32() -> Int { defer { o += 4 }; return Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: UInt32.self) }) }
        func i32() -> Int { defer { o += 4 }; return Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Int32.self) }) }
        func f32() -> Float { defer { o += 4 }; return d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Float.self) } }
        func u8() -> Int { defer { o += 1 }; return Int(d[o]) }
        func name() -> String { defer { o += 20 }; return String(decoding: d[o..<o + 20].prefix { $0 != 0 }, as: UTF8.self) }
        func arr<T>(_ n: Int, _ z: T) -> [T] { let b = n * MemoryLayout<T>.stride; defer { o += b }; return [T](unsafeUninitializedCapacity: n) { p, k in if n > 0 { _ = d.copyBytes(to: UnsafeMutableRawBufferPointer(p), from: o..<o + b) }; k = n } }
        func pad() { o = (o + 3) / 4 * 4 }
        nv = u32(); ni = u32(); nj = u32(); let ng = u32(), np = u32(), nm = u32()
        vAt = o; o += nv * 24; iAt = o; o += ni * 2; pad()
        guard nj < 200, ng < 100, np < 400, nm < 400, room(nj * 16) else { return nil }
        var pa: [Int] = [], ps: [V3] = []
        for _ in 0..<nj { pa.append(i32()); ps.append(V3(f32(), f32(), f32())) }
        par = pa; pos = ps
        var gs: [Group] = [], pr: [Prop] = [], ms: [String: Move] = [:], od: [String] = []
        for _ in 0..<ng { let a = name(), n = u32(); guard room(n * 3) else { return nil }; let i = arr(n, UInt16(0)); pad(); let v = arr(n, UInt8(0)); pad(); gs.append(Group(name: a, idx: i, val: v)) }
        for _ in 0..<np { let a = name(), n = u32(), m = u32(), va = o; o += n * 12; let ia = o; o += m * 2; pad(); guard room(0) else { return nil }; pr.append(Prop(name: a, at: va, n: n, iAt: ia, m: m)) }
        for _ in 0..<nm {
            guard room(60) else { return nil }
            let id = name(), n = u8(), lp = u8() == 1, ft = u8() == 1, k = u8(), secs = f32(), stride = f32(), low = f32()
            let cam = FigCam(at: V3(f32(), f32(), f32()), dist: f32(), yaw: f32(), pitch: f32()), hn = u32()
            var main: [(g: Int, v: Float)] = []; for _ in 0..<hn { let g = u8(); main.append((g, Float(u8()) / 255)) }; pad()
            let gain = arr(n * 2, UInt8(0)); pad(); let rf = arr(n * 3, Float(0)), fix = arr(nj, UInt8(0)); pad()
            var q: [[Q4]] = []
            for j in 0..<nj { let c = fix[j] == 1 ? 1 : n; guard room(c * 8) else { return nil }; let s = arr(c * 4, Int16(0)); q.append((0..<c).map { Q4(Float(s[$0 * 4]), Float(s[$0 * 4 + 1]), Float(s[$0 * 4 + 2]), Float(s[$0 * 4 + 3])) / 32767 }) }
            var run: [Run] = []
            for _ in 0..<k { let a = name(), st = u32() == 1; guard let i = pr.firstIndex(where: { $0.name == a }), room((st ? 1 : n) * 48) else { return nil }; run.append(Run(prop: i, fixed: st, m: arr((st ? 1 : n) * 12, Float(0)))) }
            ms[id] = Move(id: id, n: n, loop: lp, fromTop: ft, secs: secs, stride: stride, low: low, cam: cam, main: main, gain: gain, root: (0..<n).map { V3(rf[$0 * 3], rf[$0 * 3 + 1], rf[$0 * 3 + 2]) }, q: q, props: run); od.append(id)
        }
        guard o == d.count else { return nil }
        groups = gs; props = pr; moves = ms; order = od; data = d
    }
    func pose(_ m: Move, _ x: Float) -> FigPose {
        let (i, j, t) = m.slot(x); var w = [Q4](repeating: Q4(0, 0, 0, 1), count: nj), p = [V3](repeating: .zero, count: nj); let root = m.roots(x)
        for k in 0..<nj {
            let c = m.q[k]; var q = c[0]
            if c.count > 1 { q = c[i] + (c[j] - c[i]) * t; q /= (q * q).sum().squareRoot() }
            if par[k] < 0 { w[k] = q; p[k] = pos[k] + root } else { let a = par[k]; w[k] = qmul(w[a], q); p[k] = p[a] + turn3(w[a], pos[k] - pos[a]) }
        }
        return FigPose(q: w, p: p)
    }
    // 每个点有多红。几块肉叠在一起取最红的
    func heat(_ hot: [(g: Int, v: Float)]) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: nv)
        for h in hot where groups.indices.contains(h.g) { let g = groups[h.g]; for k in g.idx.indices { let v = UInt8(min(255, Float(g.val[k]) * h.v)), i = Int(g.idx[k]); if v > out[i] { out[i] = v } } }
        return out
    }
    func point(_ a: FigAnchor, _ s: FigPose) -> V3 { s.p[a.j] + turn3(s.q[a.j], a.at - pos[a.j]) }
}

// 教程
struct FigAnchor: Decodable { var j: Int, p: [Float], n: [Float]?; var at: V3 { V3(p[0], p[1], p[2]) }; var up: V3? { n.map { V3($0[0], $0[1], $0[2]) } } }
struct FigStep: Decodable {
    var k: String, title: String, line: String, t: Float
    var look: [Int], off: [Float], cam: [Float], hot: [[Float]], dur: Float
    var pose: String?
    var tags: [Tag]?, lines: [[Int]]?, falls: [Int]?, rings: [Int]?, arrows: [Arrow]?, fix: [[String]]?
    struct Tag: Decodable { var a: Int, s: String; init(from d: Decoder) throws { var c = try d.unkeyedContainer(); a = try c.decode(Int.self); s = try c.decode(String.self) } }
    struct Arrow: Decodable { var a: Int, v: V3; init(from d: Decoder) throws { var c = try d.unkeyedContainer(); a = try c.decode(Int.self); v = V3(try c.decode(Float.self), try c.decode(Float.self), try c.decode(Float.self)) } }
    var heat: [(g: Int, v: Float)] { hot.map { (Int($0[0]), $0[1]) } }
}
struct FigLesson: Decodable { var id: String, steps: [FigStep] }
struct FigWords: Decodable {
    var anchors: [FigAnchor], pair: [Int], groups: [String], names: [String], sides: [[Int]], lessons: [FigLesson]
    static let shared: FigWords? = Bundle.main.url(forResource: "lessons", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(FigWords.self, from: $0) }
    static let map: [String: FigLesson] = Dictionary(uniqueKeysWithValues: (shared?.lessons ?? []).map { ($0.id, $0) })
    func spot(_ i: Int, _ b: FigBook, _ s: FigPose) -> V3 { i < 0 ? (b.point(anchors[pair[0]], s) + b.point(anchors[pair[1]], s)) / 2 : b.point(anchors[min(i, anchors.count - 1)], s) }
}

// 教程放到第几秒，画面该是什么样。只看时间算，所以拖来拖去、放慢都不会乱
struct FigReel {
    let book: FigBook, words: FigWords, move: FigBook.Move, steps: [FigStep], begins: [Float], total: Float
    init?(_ id: String, book: FigBook? = .shared, words: FigWords? = .shared) {
        guard let book, let words, let m = book.moves[id], let l = words.lessons.first(where: { $0.id == id }), !l.steps.isEmpty else { return nil }
        self.book = book; self.words = words; move = m; var st = l.steps
        for i in st.indices { switch st[i].k { case "rep": st[i].dur = max(8, (m.loop ? 0 : 1) + (m.period * 2 > 8 ? m.period * (m.period > 5 ? 1.5 : 2) : 8)); case "cue": st[i].dur = max(6.6, 1 + (m.loop ? 5.4 : m.period * 1.5)); case "wrong": st[i].dur = max(6, Float(st[i].fix?.count ?? 1) * 4.6); default: st[i].dur = max(st[i].dur, 3.2 + Float(st[i].line.count) * 0.085) } }
        steps = st; var b: [Float] = [], s: Float = 0; for x in st { b.append(s); s += x.dur }; begins = b; total = s
    }
    func step(_ s: Float) -> Int { max(0, (begins.lastIndex { $0 <= s + 1e-4 }) ?? 0) }
    // 有的肉趴着看不到，第一步换成站着的人来指
    func who(_ i: Int) -> FigBook.Move { steps[i].pose.flatMap { book.moves[$0] } ?? move }
    private func cut(_ i: Int) -> Bool { i > 0 && steps[i].pose != steps[i - 1].pose }
    // 第 i 步过了 u 秒，动作做到哪里
    func x(_ i: Int, _ u: Float) -> Float {
        let s = steps[i], m = who(i)
        if m.id != move.id { return m.at(u) }
        let was: Float = i == 0 || cut(i) ? (s.t >= 0 ? s.t : move.start) : (steps[i - 1].t >= 0 ? steps[i - 1].t : x(i - 1, steps[i - 1].dur))
        if s.t >= 0 { return was + (s.t - was) * soft(u / 1.1) }
        if move.loop { let y = was + u / move.secs; return y - y.rounded(.down) }
        return u < 1 ? was + (move.start - was) * soft(u / 0.9) : move.at((u - 1) * 0.92)
    }
    func cam(_ i: Int, _ pose: FigPose) -> FigCam {
        let s = steps[i], off = V3(s.off[0], s.off[1], s.off[2])
        if s.look.isEmpty { return FigCam(at: move.cam.at, dist: s.cam[0], yaw: s.cam[1], pitch: s.cam[2]) }
        var c = V3.zero; for a in s.look { c += words.spot(a, book, pose) }
        return FigCam(at: c / Float(s.look.count) + off, dist: s.cam[0], yaw: s.cam[1], pitch: s.cam[2])
    }
    struct Frame { var i: Int, u: Float, x: Float, move: FigBook.Move, pose: FigPose, cam: FigCam, blend: Float, ink: Float, dim: Float, gain: (Float, Float) }
    func frame(_ s: Float) -> Frame {
        let i = step(s), u = max(0, s - begins[i]), left = steps[i].dur - u, m = who(i), x = x(i, u), pose = book.pose(m, x), b = cam(i, pose), sharp = cut(i)
        let a = sharp ? b : i == 0 ? m.cam : cam(i - 1, pose), k = soft(u / 1.25)
        var c = b      // 转得多的时候退后一点、抬高一点绕过去，不从杠铃片旁边擦过去
        if k < 1, !sharp { let d = b.yaw - a.yaw, w = d - (d / 360).rounded() * 360, over = sin(k * .pi) * min(1, abs(w) / 90); c = FigCam(at: mix3(a.at, b.at, k), dist: a.dist + (b.dist - a.dist) * k + 0.8 * over, yaw: b.yaw - w * (1 - k), pitch: min(56, a.pitch + (b.pitch - a.pitch) * k + 15 * over)) }
        if m.stride > 0, steps[i].look.isEmpty { c.at.z += (m.stride * x - 0.12) * k }
        var g = m.gains(x); if steps[i].k == "find" { let p = 0.86 + 0.14 * sin(u * 3.2); g = (p, move.id == "dbrow" || move.id == "onecalf" || move.id == "bulgarian" || move.id == "lunge" || move.id == "bwlunge" ? p * (m.id == "stand" ? 1 : 0.2) : p) }
        let next = i + 1 < steps.count && cut(i + 1), dim = (sharp ? soft(u / 0.35) : 1) * (next ? soft(left / 0.3) : 1)
        return Frame(i: i, u: u, x: x, move: m, pose: pose, cam: c, blend: sharp ? 1 : soft(u / 0.7), ink: soft((u - 0.75) / 0.45) * soft(left / 0.3), dim: dim, gain: g)
    }
}
