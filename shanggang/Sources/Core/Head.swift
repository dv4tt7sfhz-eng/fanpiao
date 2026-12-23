import Foundation

// AirPods 里的动作：连着点两下头 = 这组做完了，连着摇两下头 = 不算、撤回。
// 单独点一下不算，免得练的时候低头看一眼就记了一组。
struct HeadSense {
    enum Kind { case nod, shake }
    private struct Axis {
        var last = 0.0, ext = 0.0, extAt = 0.0, dir = 0, started = false
        var swings: [(at: Double, size: Double)] = []
        var least = 11.0
        // 找来回：掉头超过 7 度才算换方向；一下在 0.08 到 0.7 秒之间、幅度够大才算数
        mutating func feed(_ v: Double, _ t: Double) {
            guard started else { started = true; from = v; fromAt = t; return }
            if dir == 0 {
                if abs(v - from) > 7 { dir = v > from ? 1 : -1; ext = v; extAt = t } else { if abs(v - from) < 3 { fromAt = t }; from += (v - from) * 0.08 }
            } else if (v - ext) * Double(dir) > 0 { ext = v; extAt = t }
            else if (ext - v) * Double(dir) > 7 { count(); from = ext; fromAt = extAt; dir = -dir; ext = v; extAt = t }
            else if t - extAt > 0.28 { count(); from = ext; fromAt = t; dir = 0 }      // 停住了
            swings.removeAll { t - $0.at > 2.2 }
        }
        mutating func count() { let size = abs(ext - from), took = extAt - fromAt; if size >= least, took >= 0.08, took <= 0.7 { swings.append((extAt, size)) } else { swings.removeAll() } }
        var from = 0.0, fromAt = 0.0
        mutating func clear() { var s = Axis(); s.least = least; self = s }
        var power: Double { swings.reduce(0) { $0 + $1.size } }
    }
    private var pitch = Axis(), yaw = Axis(least: 18), quiet = -10.0, seen = false
    init() {}
    // 角度是度，时间是秒
    mutating func feed(pitch p: Double, yaw y: Double, at t: Double) -> Kind? {
        pitch.feed(p, t); yaw.feed(Self.near(y, seen ? yaw.last : y), t); yaw.last = Self.near(y, seen ? yaw.last : y); seen = true
        guard t >= quiet else { rest(); return nil }
        // 点一次是下、上两下；到第三下就是第二次了
        let k: Kind? = pitch.swings.count >= 3 && pitch.power > yaw.power * 1.8 ? .nod : yaw.swings.count >= 3 && yaw.power > pitch.power * 1.8 ? .shake : nil
        if k != nil { rest(); quiet = t + 1.6 }
        return k
    }
    private mutating func rest() { pitch.clear(); let l = yaw.last; yaw.clear(); yaw.last = l; yaw.started = false }
    // 转过 180 度的时候角度会跳，接起来
    static func near(_ v: Double, _ to: Double) -> Double { var x = v; while x - to > 180 { x -= 360 }; while to - x > 180 { x += 360 }; return x }
}

// 跑步的时候：从耳机里数步频、估上下晃多少
struct StepSense {
    private var buf: [(t: Double, a: Double)] = []
    // a：竖直方向的加速度（g）
    mutating func feed(_ a: Double, at t: Double) { buf.append((t, a)); while let f = buf.first, t - f.t > 8 { buf.removeFirst() } }
    mutating func clear() { buf = [] }
    // 用自相关找节奏：每分钟几步、每步上下几厘米。站着不动就是 nil
    var now: (rate: Double, bounce: Double)? {
        guard let a = buf.first?.t, let b = buf.last?.t, b - a >= 5, buf.count > 60 else { return nil }
        let hz = 25.0, n = Int((b - a) * hz); var x = [Double](repeating: 0, count: n), j = 0
        for i in 0..<n { let t = a + Double(i) / hz; while j + 1 < buf.count - 1, buf[j + 1].t < t { j += 1 }; let p = buf[j], q = buf[j + 1], w = q.t > p.t ? min(1, max(0, (t - p.t) / (q.t - p.t))) : 0; x[i] = p.a + (q.a - p.a) * w }
        let m = x.reduce(0, +) / Double(n); for i in 0..<n { x[i] -= m }
        let e = x.reduce(0) { $0 + $1 * $1 } / Double(n); guard e > 0.01 else { return nil }
        func cor(_ l: Int) -> Double { var s = 0.0; for i in 0..<(n - l) { s += x[i] * x[i + l] }; return s / Double(n - l) / e }
        // 每分钟 120 到 230 步，对应 6 到 13 格
        let c = (5...13).map { ($0, cor($0)) }; guard let k = c.dropFirst().dropLast().max(by: { $0.1 < $1.1 }), k.1 > 0.35 else { return nil }
        let l = c.first { $0.0 == k.0 - 1 }!.1, r = c.first { $0.0 == k.0 + 1 }!.1, d = 2 * k.1 - l - r, off = abs(d) > 1e-9 ? (r - l) / (2 * d) : 0
        let T = (Double(k.0) + min(0.5, max(-0.5, off))) / hz, w = 2 * Double.pi / T, amp = (2 * e).squareRoot() * 9.81
        return (60 / T, min(20, 2 * amp / (w * w) * 100))
    }
}
