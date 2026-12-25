import Foundation

// 手表数次数：拿起来自己开始，放下自己记好。
// 一个很小的模型看手的动作（加速度连重力 + 转动），每 0.08 秒说两件事：是不是在练、这一格做了几分之几次。
// 把「几分之几次」加起来就是次数。方向怎么戴、左手右手都行。
// 模型是用微软公开的 RecoFit 数据教的：94 个人、78 小时。
struct RepNet: Sendable {
    static let reach = 82                          // 前后各看 82 格，6.5 秒
    private static let e = 16, c = 32, near = [1, 2, 4], far = [8, 12, 8, 4, 1]
    // 从 12 个方向看同一只手（正二十面体的 12 个角），再合起来：表怎么戴都一样
    private static let eyes: [SIMD3<Float>] = {
        let g = Float((1 + 5.0.squareRoot()) / 2), l = (1 + g * g).squareRoot(); var o: [SIMD3<Float>] = []
        for a: Float in [1, -1] { for b: Float in [1, -1] { o.append(SIMD3(0, a, b * g) / l) } }
        for a: Float in [1, -1] { for b: Float in [1, -1] { o.append(SIMD3(a, b * g, 0) / l) } }
        for a: Float in [1, -1] { for b: Float in [1, -1] { o.append(SIMD3(b * g, 0, a) / l) } }
        return o
    }()
    private static let total = 5 * 4 * e + e + near.count * (5 * e * e + e) + (2 * e * c + c) + far.count * (5 * c * c + c) + 2 * c + 2
    private let f: [Float]
    init?(_ d: Data?) {
        guard let d, d.count == 4 * Self.total else { return nil }
        f = d.withUnsafeBytes { p in (0..<(d.count / 4)).map { p.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self) } }
    }
    // 一层：每格往前往后各看 half 个，隔 gap 格
    @inline(__always) private static func layer(_ x: UnsafePointer<Float>, _ y: UnsafeMutablePointer<Float>, _ n: Int, _ into: Int, _ c: Int, _ half: Int, _ gap: Int, _ w: UnsafePointer<Float>, _ add: Bool) {
        let taps = 2 * half + 1, bias = w + taps * into * c
        withUnsafeTemporaryAllocation(of: Float.self, capacity: c) { b in
            let s = b.baseAddress!
            for t in 0..<n {
                for o in 0..<c { s[o] = bias[o] }
                for k in 0..<taps {
                    let u = t &+ (k &- half) &* gap; if u < 0 || u >= n { continue }
                    let z = x + u &* into, r = w + k &* into &* c
                    for i in 0..<into { let v = z[i]; if v == 0 { continue }; let q = r + i &* c; for o in 0..<c { s[o] += q[o] * v } }
                }
                let g = y + t &* c
                if add { let h = x + t &* c; for o in 0..<c { g[o] = h[o] + max(0, s[o]) } } else { for o in 0..<c { g[o] = max(0, s[o]) } }
            }
        }
    }
    // x：一格一格的 3 个加速度、3 个转动。返回每格做了几分之几次、在练的把握
    func run(_ x: [SIMD8<Float>]) -> [SIMD2<Float>] {
        let n = x.count, e = Self.e, c = Self.c; guard n > 0 else { return [] }
        var a = [Float](repeating: 0, count: n * 4), h = [Float](repeating: 0, count: n * e), g = h
        var sum = [Float](repeating: 0, count: n * 2 * e); for t in 0..<n { for k in e..<(2 * e) { sum[t * 2 * e + k] = -.infinity } }
        var p = [Float](repeating: 0, count: n * c), q = p, out = [SIMD2<Float>](repeating: .zero, count: n)
        f.withUnsafeBufferPointer { fp in
            let w0 = fp.baseAddress!, w1 = w0 + 5 * 4 * e + e, one = 5 * e * e + e
            for d in Self.eyes {
                for t in 0..<n { let v = x[t], u = SIMD3(v[0], v[1], v[2]), r = SIMD3(v[3], v[4], v[5]); a[t * 4] = (u * d).sum(); a[t * 4 + 1] = (r * d).sum() * 0.4; a[t * 4 + 2] = (u * u).sum().squareRoot(); a[t * 4 + 3] = (r * r).sum().squareRoot() * 0.4 }
                a.withUnsafeBufferPointer { i in h.withUnsafeMutableBufferPointer { o in Self.layer(i.baseAddress!, o.baseAddress!, n, 4, 16, 2, 1, w0, false) } }
                for (k, gap) in Self.near.enumerated() { h.withUnsafeBufferPointer { i in g.withUnsafeMutableBufferPointer { o in Self.layer(i.baseAddress!, o.baseAddress!, n, 16, 16, 2, gap, w1 + k * one, true) } }; swap(&h, &g) }
                sum.withUnsafeMutableBufferPointer { s in h.withUnsafeBufferPointer { h in for t in 0..<n { let r = s.baseAddress! + t * 2 * e, z = h.baseAddress! + t * e; for k in 0..<16 { r[k] += z[k] / 12; r[16 + k] = max(r[16 + k], z[k]) } } } }
            }
            var w = w1 + Self.near.count * one
            sum.withUnsafeBufferPointer { i in p.withUnsafeMutableBufferPointer { o in Self.layer(i.baseAddress!, o.baseAddress!, n, 32, 32, 0, 1, w, false) } }; w += 2 * e * c + c
            for gap in Self.far { p.withUnsafeBufferPointer { i in q.withUnsafeMutableBufferPointer { o in Self.layer(i.baseAddress!, o.baseAddress!, n, 32, 32, 2, gap, w, true) } }; w += 5 * c * c + c; swap(&p, &q) }
            for t in 0..<n { var u = w[2 * c], v = w[2 * c + 1]; for k in 0..<c { u += p[t * c + k] * w[k]; v += p[t * c + k] * w[c + k] }; out[t] = SIMD2(log(1 + exp(min(u, 30))), 1 / (1 + exp(-v))) }
        }
        return out
    }
}

struct RepCounter {
    struct Tune { var on: Float = 0.7, off: Float = 0.7; var rest = 3.6, first = 1.6, least = 3, early: Float = 0.3, pad = 0.2; init() {} }
    struct Reps: Equatable { var n: Int; var start: Double, end: Double; var each: [Double]; var wave: [Float]; var tops: [Int]; var rows: [SIMD8<Float>] = [] }      // rows：这一组手怎么动的，拿去认动作
    enum News: Equatable { case none, count(Int), done(Reps), drop }    // drop：太少，不算一组
    static let dt = 0.08
    let net: RepNet
    var k = Tune()
    private var rows: [SIMD8<Float>] = [], den: [Float] = [], sure: [Float] = []
    private var t0 = -1.0, slot = 0, sum = SIMD8<Float>.zero, got: Float = 0, base = 0
    private var from = 0, floor = 0
    private(set) var live = false
    private(set) var shown = 0
    init(_ n: RepNet, _ t: Tune = Tune()) { net = n; k = t }
    mutating func clear() { rows = []; den = []; sure = []; t0 = -1; slot = 0; sum = .zero; got = 0; base = 0; from = 0; floor = 0; live = false; shown = 0 }

    // t 秒；a 加速度连重力（g）；g 转动（弧度/秒）
    mutating func feed(_ t: Double, _ a: SIMD3<Float>, _ g: SIMD3<Float>) -> News {
        if t0 < 0 { t0 = t }
        let s = Int((t - t0) / Self.dt); var out = News.none
        while slot < s {
            rows.append(got > 0 ? sum / got : (rows.last ?? .zero)); den.append(0); sure.append(0); sum = .zero; got = 0; slot += 1
            if slot % 6 == 0 { let n = step(); if n != .none { out = n } }
        }
        sum += SIMD8(a.x, a.y, a.z, g.x, g.y, g.z, 0, 0); got += 1
        return out
    }
    mutating func finish() -> News { live ? close() : .none }

    private mutating func step() -> News {
        if !live, rows.count > 1500 { let c = rows.count - 1000; rows.removeFirst(c); den.removeFirst(c); sure.removeFirst(c); base += c }
        // 只重算最近那一段：再早的已经定了
        let n = rows.count, R = RepNet.reach, a = max(0, n - 2 * R), y = net.run(Array(rows[a...]) + [SIMD8<Float>](repeating: .zero, count: R))
        for i in max(0, n - R)..<n { den[i] = y[i - a][0]; sure[i] = y[i - a][1] }
        let now = base + n, sec = { (x: Double) in Int(x / Self.dt) }
        if !live {
            // 最近一秒半都像在练，往前找到从哪开始的
            guard n > sec(2), sure[(n - sec(1.5))...].reduce(0, +) / Float(sec(1.5)) > k.on else { return .none }
            var i = n - 1, miss = 0; while i > 0, i + base > floor { miss = sure[i] < k.off ? miss + 1 : 0; if miss > sec(1.2) { break }; i -= 1 }
            i += miss
            guard den[max(0, i)...].reduce(0, +) >= Float(k.first) else { return .none }
            live = true; from = max(floor, base + i - sec(k.pad)); shown = 0
        }
        let c = Int(den[(from - base)...].reduce(0, +) + k.early)
        var i = n - 1; while i > from - base, sure[i] < k.off { i -= 1 }
        if now - (i + base) > sec(k.rest) { return close() }
        if c > shown { shown = c; if c >= 1 { return .count(c) } }
        return .none
    }
    private mutating func close() -> News {
        let shown = shown; defer { live = false; self.shown = 0 }
        var i = rows.count - 1; while i > from - base, sure[i] < k.off { i -= 1 }
        let a = from - base, b = min(rows.count, i + Int(k.pad / Self.dt)), n = Int((den[a..<b].reduce(0, +)).rounded()); floor = base + b
        guard n >= k.least else { return shown > 0 ? .drop : .none }
        let w = trace(a, b, n)
        return .done(.init(n: n, start: t0 + Double(from) * Self.dt, end: t0 + Double(base + b) * Self.dt, each: w.each, wave: w.y, tops: w.tops, rows: Array(rows[a..<b])))
    }
    // 正在做的这一组，到现在为止手怎么动的
    var recent: [SIMD8<Float>] { live ? Array(rows[max(0, from - base)...]) : [] }
    // 正在做的这一组：线、做完的每一次几秒
    var now: (line: [Float], each: [Double]) { guard live, shown > 1 else { return ([], []) }; let t = trace(from - base, rows.count, shown); return (t.y, t.each) }

    // 把手的动作压成一条线，找出每一次最高的地方
    private func trace(_ a: Int, _ b: Int, _ n: Int) -> (y: [Float], tops: [Int], each: [Double]) {
        let m = b - a; guard m > 12 else { return ([], [], []) }
        // 每一次大概在哪：加起来过半的地方
        var mid: [Int] = [], c: Float = 0; for i in a..<b { let was = c; c += den[i]; if Int(c + 0.5) > Int(was + 0.5) { mid.append(i - a) } }
        let p = max(6, mid.count > 1 ? (mid.last! - mid[0]) / (mid.count - 1) : m / max(1, n))
        var best: (y: [Float], tops: [Int], score: Float)?
        for gy in [false, true] {
            var x = (a..<b).map { i -> SIMD3<Float> in let r = rows[i]; return gy ? SIMD3(r[3], r[4], r[5]) : SIMD3(r[0], r[1], r[2]) }
            x = Self.soft(x, max(1, p / 12))
            var cum = [SIMD3<Float>](repeating: .zero, count: m + 1); for i in 0..<m { cum[i + 1] = cum[i] + x[i] }
            for i in 0..<m { let u = max(0, i - p), v = min(m, i + p + 1); x[i] -= (cum[v] - cum[u]) / Float(v - u) }
            let lo = max(0, (mid.first ?? 0) - p / 2), hi = min(m, (mid.last ?? m) + p / 2)
            var q = [Float](repeating: 0, count: 6); for i in lo..<max(lo + 1, hi) { let v = x[i]; q[0] += v.x * v.x; q[1] += v.x * v.y; q[2] += v.x * v.z; q[3] += v.y * v.y; q[4] += v.y * v.z; q[5] += v.z * v.z }
            var d = q[0] > q[3] && q[0] > q[5] ? SIMD3<Float>(1, 0.1, 0.1) : q[3] > q[5] ? SIMD3<Float>(0.1, 1, 0.1) : SIMD3<Float>(0.1, 0.1, 1)
            for _ in 0..<12 { d = SIMD3(q[0] * d.x + q[1] * d.y + q[2] * d.z, q[1] * d.x + q[3] * d.y + q[4] * d.z, q[2] * d.x + q[4] * d.y + q[5] * d.z); let z = (d * d).sum().squareRoot(); if z < 1e-9 { break }; d /= z }
            for s: Float in [1, -1] {
                let y = x.map { ($0 * d).sum() * s }; var t: [Int] = []
                for i in 1..<(m - 1) where y[i] > y[i - 1] && y[i] >= y[i + 1] && y[i] > 0 && i >= lo && i <= hi { if let l = t.last, i - l < p * 55 / 100 { if y[i] > y[l] { t[t.count - 1] = i } } else { t.append(i) } }
                if t.count > n { let keep = Set(t.sorted { y[$0] > y[$1] }.prefix(n)); t = t.filter(keep.contains) }
                guard t.count >= 2 else { continue }
                let g = zip(t.dropFirst(), t).map { Float($0 - $1) }, gm = g.reduce(0, +) / Float(g.count), sd = (g.map { ($0 - gm) * ($0 - gm) }.reduce(0, +) / Float(g.count)).squareRoot()
                let v = -sd / gm - Float(n - t.count) * 0.4 + (gy ? 0 : 0.05) + (s > 0 ? 0.01 : 0)
                if best == nil || v > best!.score { best = (y, t, v) }
            }
        }
        guard let r = best else { return ([], [], []) }
        // 画的线：0 到 1，头尾拿放的大动作压掉
        let top = r.tops.map { r.y[$0] }.sorted()[r.tops.count / 2], low = r.y.sorted()[m / 20], y = r.y.map { min(1, max(0, ($0 - low) / max(1e-6, top - low) * 0.92)) }
        let u = max(0, r.tops[0] - p * 6 / 10), v = min(m, r.tops.last! + p * 6 / 10)
        guard r.tops.count == n else { return (Array(y[u..<v]), r.tops.map { $0 - u }, []) }     // 对不上就不硬说每一次几秒
        var e = zip(r.tops.dropFirst(), r.tops).map { Double($0 - $1) * Self.dt }
        // 第一次没有「上一次」：用这条线从低处升起来的时间补
        var i = r.tops[0]; let foot = r.y[r.tops[0]] * 0.1; while i > 0, r.y[i] > foot { i -= 1 }
        let half = Double(r.tops[0] - i) * Self.dt; e.insert(min(max(half * 2, e[0] * 0.8), e[0] * 1.15), at: 0)
        return (Array(y[u..<v]), r.tops.map { $0 - u }, e)
    }
    private static func soft(_ x: [SIMD3<Float>], _ r: Int) -> [SIMD3<Float>] {
        var y = x; let n = x.count
        for _ in 0..<2 { var c = [SIMD3<Float>](repeating: .zero, count: n + 1); for i in 0..<n { c[i + 1] = c[i] + y[i] }; for i in 0..<n { let u = max(0, i - r), v = min(n, i + r + 1); y[i] = (c[v] - c[u]) / Float(v - u) } }
        return y
    }
}
