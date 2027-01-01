import Foundation

// 1.10 手表认动作：做完三次就看一眼像哪个动作，做完一组再看一遍整组。
// 两样东西一起认：
// ① 一个很小的模型。14 种动作是用真人教的（微软公开的 RecoFit），别的是用我们自己的 3D 动作做出来的数据教的，所以没那么准；
// ② 你自己做过的：每做完一组就记下这个动作「长什么样」，下次拿来比。练过一次以后主要靠它。
struct MoveNet: Sendable {
    static let window = 96                          // 一次看 96 格，7.7 秒
    private static let turns = 8, e = 20, c = 40
    let ids: [String]                               // 最后一类是「别的」，不在这里面
    let real: Set<String>                           // 用真人教过的
    private let f: [Float]
    // 文件：SGM1、几个动作、每个动作 16 个字的名字（有真人数据的前面有个 *），后面全是小数
    init?(_ d: Data?) {
        guard let d, d.count > 8, d.prefix(4) == Data("SGM1".utf8) else { return nil }
        let n = Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self) }); guard n > 0, n < 200, d.count > 8 + n * 16 else { return nil }
        var a: [String] = [], r = Set<String>()
        for i in 0..<n { var s = String(decoding: d[(d.startIndex + 8 + i * 16)..<(d.startIndex + 24 + i * 16)].prefix { $0 != 0 }, as: UTF8.self); if s.hasPrefix("*") { s.removeFirst(); r.insert(s) }; a.append(s) }
        let o = 8 + n * 16, e = Self.e, c = Self.c, want = 5 * 6 * e + e + 5 * e * e + e + 2 * e * c + c + 3 * (5 * c * c + c) + 2 * c * (n + 1) + n + 1
        guard d.count - o == want * 4 else { return nil }
        ids = a; real = r; f = d.withUnsafeBytes { p in (0..<want).map { p.loadUnaligned(fromByteOffset: o + $0 * 4, as: Float.self) } }
    }
    // 一层：每格前后各看 2 个，隔 gap 格，跳着走 step
    private static func layer(_ x: [Float], _ n: Int, _ into: Int, _ c: Int, _ taps: Int, _ gap: Int, _ step: Int, _ w: UnsafePointer<Float>, add: Bool) -> [Float] {
        let m = (n + step - 1) / step, bias = w + taps * into * c; var y = [Float](repeating: 0, count: m * c)
        x.withUnsafeBufferPointer { xp in y.withUnsafeMutableBufferPointer { yp in
            for t in 0..<m {
                let g = yp.baseAddress! + t * c; for o in 0..<c { g[o] = bias[o] }
                for k in 0..<taps {
                    let u = t * step + (k - taps / 2) * gap; if u < 0 || u >= n { continue }
                    let z = xp.baseAddress! + u * into, r = w + k * into * c
                    for i in 0..<into { let v = z[i]; if v == 0 { continue }; let q = r + i * c; for o in 0..<c { g[o] += q[o] * v } }
                }
                if add { let h = xp.baseAddress! + t * into; for o in 0..<c { g[o] = h[o] + max(0, g[o]) } } else { for o in 0..<c { g[o] = max(0, g[o]) } }
            }
        } }
        return y
    }
    // 一段 96 格：80 个数的「长相」，和每一类的把握（取过对数）
    func run(_ x: ArraySlice<SIMD8<Float>>) -> (look: [Float], logp: [Float]) {
        let n = x.count, e = Self.e, c = Self.c, K = Self.turns, s = x.startIndex, N = ids.count + 1
        return f.withUnsafeBufferPointer { fp in
            let w0 = fp.baseAddress!, w1 = w0 + 5 * 6 * e + e, w2 = w1 + 5 * e * e + e, w3 = w2 + 2 * e * c + c, one = 5 * c * c + c, w4 = w3 + 3 * one
            var sum = [Float](repeating: 0, count: n * 2 * e); for t in 0..<n { for k in e..<(2 * e) { sum[t * 2 * e + k] = -.infinity } }
            // 绕着小臂转 8 个角度看，再合起来：表带转了、手心朝哪都不怕
            for r in 0..<K {
                let a = Float(r) * 2 * .pi / Float(K), co = cos(a), si = sin(a); var i = [Float](repeating: 0, count: n * 6)
                for t in 0..<n { let v = x[s + t], p = t * 6; i[p] = v[0]; i[p + 1] = co * v[1] + si * v[2]; i[p + 2] = co * v[2] - si * v[1]; i[p + 3] = v[3] * 0.4; i[p + 4] = (co * v[4] + si * v[5]) * 0.4; i[p + 5] = (co * v[5] - si * v[4]) * 0.4 }
                var h = Self.layer(i, n, 6, e, 5, 1, 1, w0, add: false); h = Self.layer(h, n, e, e, 5, 2, 1, w1, add: true)
                for t in 0..<n { for k in 0..<e { let v = h[t * e + k], p = t * 2 * e + k; sum[p] += v / Float(K); sum[p + e] = max(sum[p + e], v) } }
            }
            var h = Self.layer(sum, n, 2 * e, c, 1, 1, 1, w2, add: false), m = n
            for k in 0..<3 { h = Self.layer(h, m, c, c, 5, 1, 2, w3 + k * one, add: false); m = (m + 1) / 2 }
            var look = [Float](repeating: 0, count: 2 * c); for t in 0..<m { for k in 0..<c { let v = h[t * c + k]; look[k] += v / Float(m); look[c + k] = max(look[c + k], v) } }
            var y = (0..<N).map { o in w4[2 * c * N + o] }; for k in 0..<(2 * c) { let v = look[k]; for o in 0..<N { y[o] += v * w4[k * N + o] } }
            let top = y.max() ?? 0, z = log(y.reduce(Float(0)) { $0 + exp($1 - top) }) + top; return (look, y.map { $0 - z })
        }
    }
    // 整组：一段一段看，取平均。太短就接着自己再放一遍
    func look(_ rows: [SIMD8<Float>]) -> (look: [Float], logp: [Float])? {
        guard rows.count >= 30 else { return nil }
        var x = rows; while x.count < Self.window { x += rows }
        let at = Array(stride(from: 0, through: x.count - Self.window, by: 24)), r = at.map { run(x[$0..<($0 + Self.window)]) }, k = Float(r.count)
        return (r.dropFirst().reduce(r[0].look) { zip($0, $1.look).map(+) }.map { $0 / k }, r.dropFirst().reduce(r[0].logp) { zip($0, $1.logp).map(+) }.map { $0 / k })
    }
}

// 手表在哪只手、表冠朝哪边：换成「第一根轴朝着手指」的样子，左手再翻成右手
struct WristWay: Codable, Equatable, Sendable {
    var left = true, crownRight = true
    func turn(_ v: SIMD8<Float>) -> SIMD8<Float> {
        var r = v; if left != crownRight { r[0] = -v[0]; r[1] = -v[1]; r[3] = -v[3]; r[4] = -v[4] }
        if left { r[1] = -r[1]; r[3] = -r[3]; r[5] = -r[5] }
        return r
    }
}

// 认出来是哪个
struct Knower: Codable, Equatable {
    static let keep = 5
    var mine: [String: [[Float]]] = [:]             // 你自己做过的，每个动作留最近 5 组
    struct Guess: Equatable { var id: String, p: Double }
    enum Say: Equatable { case same, to(String), ask([String]) }     // 就是现在这个；换过去；问一下

    static func near(_ a: [Float], _ b: [Float]) -> Float { var d: Float = 0, x: Float = 0, y: Float = 0; for i in a.indices where i < b.count { d += a[i] * b[i]; x += a[i] * a[i]; y += b[i] * b[i] }; return d / max(1e-6, (x * y).squareRoot()) }
    mutating func learn(_ id: String, _ look: [Float]) { var a = mine[id] ?? []; a.append(look.map { ($0 * 1000).rounded() / 1000 }); mine[id] = Array(a.suffix(Self.keep)) }
    mutating func forget(_ id: String) { if var a = mine[id], !a.isEmpty { a.removeLast(); mine[id] = a.isEmpty ? nil : a } }

    // 在 among 里挑，把握从高到低。有你自己的记录就主要看记录
    func rank(_ x: (look: [Float], logp: [Float]), _ net: MoveNet, among: [String]) -> [Guess] {
        guard !among.isEmpty else { return [] }
        let s = among.map { id -> Double in
            let m = net.ids.firstIndex(of: id).map { Double(max(-9, x.logp[$0])) } ?? -5
            guard let a = mine[id], !a.isEmpty else { return m * Self.trust(net.real.contains(id)) }
            let near = Double(a.map { Self.near($0, x.look) }.max() ?? 0); return m * 0.35 + (near - Self.par) * Self.pull
        }
        let top = s.max()!, z = s.reduce(0) { $0 + exp($1 - top) }
        return zip(among, s).map { Guess(id: $0, p: exp($1 - top) / z) }.sorted { $0.p > $1.p }
    }
    static func trust(_ real: Bool) -> Double { real ? 1 : 0.6 }
    static let par = 0.93, pull = 60.0
    // 真的像这个动作吗：不光是「比别的像」。只剩一个动作能选的时候，随便动动也会选中它，靠这个挡住
    func solid(_ x: (look: [Float], logp: [Float]), _ id: String, _ net: MoveNet) -> Bool { (net.ids.firstIndex(of: id).map { x.logp[$0] > -1.6 } ?? false) || (mine[id] ?? []).contains { Self.near($0, x.look) >= 0.88 } }
    // 不问你，直接当成这个
    func plain(_ x: (look: [Float], logp: [Float]), _ net: MoveNet, among: [String], over: Double) -> String? { rank(x, net, among: among).first.flatMap { $0.p >= over && sure($0.id, net) && solid(x, $0.id, net) ? $0.id : nil } }
    func sure(_ id: String, _ net: MoveNet) -> Bool { net.real.contains(id) || !(mine[id] ?? []).isEmpty }

    // now：手表以为你在做的。others：今天还没做完的别的动作
    func decide(_ x: (look: [Float], logp: [Float]), _ net: MoveNet, now: String, others: [String]) -> Say {
        // 2.6 新加的动作没教过它，你也还没练过：认不出来，就信计划，不自己换
        func known(_ id: String) -> Bool { net.ids.contains(id) || !(self.mine[id] ?? []).isEmpty }
        guard known(now) else { return .same }
        let r = rank(x, net, among: [now] + others.filter { $0 != now && known($0) }); guard let a = r.first, a.id != now else { return .same }
        let mine = r.first { $0.id == now }?.p ?? 0
        // 两个动作你都练过，而且长得差不多：不直接换，问一句
        if let m = self.mine[now], let o = self.mine[a.id], a.p >= 0.9, mine <= 0.05, (o.map { Self.near($0, x.look) }.max() ?? 0) - (m.map { Self.near($0, x.look) }.max() ?? 0) < 0.1 { return .ask([a.id]) }
        if a.p >= 0.9, mine <= 0.05, sure(a.id, net), solid(x, a.id, net) { return .to(a.id) }
        return mine <= 0.25 ? .ask(Array(([a.id] + (r.count > 1 && r[1].id != now ? [r[1].id] : [])).prefix(2))) : .same
    }
}
