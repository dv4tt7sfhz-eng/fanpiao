import Foundation
setvbuf(stdout, nil, _IOLBF, 0)
// 用法: rep half(0/1/2=全部) [键=值 ...] [show]
var tune = RepCounter.Tune(), half = 0, show = false, maxses = 999
var file = "h0.bin"
for a in CommandLine.arguments.dropFirst() {
    if let h = Int(a) { half = h; continue }; if a == "show" { show = true; continue }; if a.hasSuffix(".bin") { file = a; continue }
    let p = a.split(separator: "="), v = Double(p[1])!
    switch p[0] { case "maxses": maxses = Int(v); case "on": tune.on = Float(v); case "off": tune.off = Float(v); case "rest": tune.rest = v; case "first": tune.first = v; case "least": tune.least = Int(v); case "early": tune.early = Float(v); case "pad": tune.pad = v; default: fatalError(a) }
}
let net = RepNet(try! Data(contentsOf: URL(fileURLWithPath: "/home/claude/sg/rep/" + file)))!
do { // 和教的时候算的一样吗
    let x = try! Data(contentsOf: URL(fileURLWithPath: "/home/claude/sg/rep/chk_x.bin")), y = try! Data(contentsOf: URL(fileURLWithPath: "/home/claude/sg/rep/chk_y.bin"))
    let X = x.withUnsafeBytes { p in (0..<900).map { i in SIMD8<Float>((0..<8).map { $0 < 6 ? p.loadUnaligned(fromByteOffset: (i * 6 + $0) * 4, as: Float.self) : 0 }) } }
    let Y = net.run(X); var e: Float = 0; y.withUnsafeBytes { p in for i in 0..<900 { for c in 0..<2 { e = max(e, abs(Y[i][c] - p.loadUnaligned(fromByteOffset: (i * 2 + c) * 4, as: Float.self))) } } }
    if show { print("和原来差最多", e); let t = Date(); for _ in 0..<20 { _ = net.run(Array(X[0..<246])) }; print("算一次", Date().timeIntervalSince(t) / 20 * 1000, "毫秒 speed") }
}
let data = try! Data(contentsOf: URL(fileURLWithPath: "/home/claude/sg/rep/all.bin"), options: .alwaysMapped)
let names = try! String(contentsOfFile: "/home/claude/sg/rep/names.txt", encoding: .utf8).components(separatedBy: "\n")
struct Lab { var a: Double, b: Double; var kind: Int, reps: Int, name: Int }
struct Ses { var off: Int, n: Int; var half: Int; var labs: [Lab] }
var ses: [Ses] = []; var o = 0
func i32() -> Int { defer { o += 4 }; return Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Int32.self) }) }
func f32() -> Double { defer { o += 4 }; return Double(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Float.self) }) }
let c = i32(); for _ in 0..<c { let h = i32(), n = i32(), l = i32(); let labs = (0..<l).map { _ in Lab(a: f32(), b: f32(), kind: i32(), reps: i32(), name: i32()) }; ses.append(.init(off: o, n: n, half: h, labs: labs)); o += n * 28 }
let use = Array(ses.filter { half == 2 || $0.half == half }.prefix(maxses))
struct Hit { var name: Int, truth: Int, got: Int, da: Double, db: Double, parts: Int, first: Double }
let lock = NSLock(); nonisolated(unsafe) var hits: [Hit] = [], fake = 0, fakeReps: [Int] = [], idle = 0.0
DispatchQueue.concurrentPerform(iterations: use.count) { q in
    let s = use[q]; var rc = RepCounter(net, tune); var sets: [RepCounter.Reps] = []; var firsts: [Double] = [], cur = -1.0
    data.withUnsafeBytes { p in
        let f = p.baseAddress!.advanced(by: s.off)
        let k = Float.pi / 180
        for i in 0..<s.n {
            func v(_ j: Int) -> Float { f.loadUnaligned(fromByteOffset: i * 28 + j * 4, as: Float.self) }
            let t = Double(v(0))
            switch rc.feed(t, SIMD3(v(1), v(2), v(3)), SIMD3(v(4), v(5), v(6)) * k) { case .none, .drop: break; case .count: if cur < 0 { cur = t }; case .done(let r): sets.append(r); firsts.append(cur); cur = -1 }
            if !rc.live { cur = -1 }
        }
    }
    if case .done(let r) = rc.finish() { sets.append(r); firsts.append(cur) }
    var mine: [Hit] = [], bad: [Int] = [], id = 0.0
    for l in s.labs { if l.kind == 0 { id += l.b - l.a }
        if l.kind == 2 { let m = sets.indices.filter { min(sets[$0].end, l.b) - max(sets[$0].start, l.a) > 0.4 * min(sets[$0].end - sets[$0].start, l.b - l.a) }
            if !m.isEmpty { mine.append(.init(name: l.name, truth: l.reps, got: m.reduce(0) { $0 + sets[$1].n }, da: sets[m.first!].start - l.a, db: sets[m.last!].end - l.b, parts: m.count, first: firsts[m.first!] - l.a)) } else { mine.append(.init(name: l.name, truth: l.reps, got: 0, da: 0, db: 0, parts: 0, first: 0)) } } }
    // 没在练的时候数出来的，算误报（和任何动作都不沾边）
    for r in sets where !s.labs.contains(where: { $0.kind != 0 && min(r.end, $0.b + 3) - max(r.start, $0.a - 3) > 0 }) { bad.append(r.n) }
    lock.lock(); hits += mine; fake += bad.count; fakeReps += bad; idle += id; lock.unlock()
}
let n = Double(hits.count), found = hits.filter { $0.got > 0 }
func rate(_ h: [Hit], _ d: Int) -> Double { Double(h.filter { $0.got > 0 && abs($0.got - $0.truth) <= d }.count) / Double(max(1, h.count)) }
print(String(format: "组%d 找到%.3f 全对%.3f 差1内%.3f 差2内%.3f 断成几段%.3f 误报%.2f/小时", hits.count, Double(found.count) / n, rate(hits, 0), rate(hits, 1), rate(hits, 2), Double(hits.filter { $0.parts > 1 }.count) / n, Double(fake) / (idle / 3600)))
if show {
    for i in names.indices where !names[i].isEmpty { let h = hits.filter { $0.name == i }; if h.isEmpty { continue }
        let e = h.filter { $0.got > 0 }.map { $0.got - $0.truth }.sorted()
        print(names[i], "n\(h.count)", String(format: "找到%.2f 全对%.2f 差1内%.2f", Double(e.count) / Double(h.count), rate(h, 0), rate(h, 1)), "差的中间值", e.isEmpty ? 0 : e[e.count / 2], "少\(e.filter { $0 < -1 }.count) 多\(e.filter { $0 > 1 }.count)") }
    for h in hits.filter({ abs($0.got - $0.truth) > 1 }).prefix(70) { print(names[h.name], "真\(h.truth) 数\(h.got) 段\(h.parts)", String(format: "头差%.1f 尾差%.1f", h.da, h.db)) }
    let f = found.map(\.first).sorted(); print("开始数的时间(离真开始) 中间", f[f.count / 2], "九成内", f[f.count * 9 / 10]); print("误报的次数", fakeReps.sorted())
}
