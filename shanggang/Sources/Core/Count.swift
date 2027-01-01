import Foundation

// 1.8 手表数次数：手机这边的规矩。怎么数在 Shared/Reps.swift
struct RepNote: Codable, Hashable {     // 手表数的这一组
    var raw: Int                        // 手表数了几次（次数可能被改过，这个不变）
    var said: Int?                      // 当时手表上写的几次（记住你的习惯以后，会先补上）
    var each: [Double]                  // 每一次用了几秒；对不上就是空的
    var line: [Int]                     // 手的线，0 到 100
    var tops: [Int]                     // 每一次最高的地方在线上第几个
    var saw: String?                    // 手表当时觉得是哪个动作
    // 最后一次比开头两次慢多少：0.25 就是慢了两成半
    var slow: Double? { Counting.slow(each) }
}

enum Counting {
    enum Way: String, Codable { case whole, sides, steps, arm, no }     // 一起做、一边做完换一边、两腿轮流、换手（另一只手没有表）、数不了
    static let still: Set<String> = ["legext", "legcurl", "calf", "bridge", "liftleg", "legraise", "dbcalf", "onecalf", "legpress",
                                    "hipabd", "hipadd", "pronecurl", "kickbackm", "seatcalf", "standcalf", "cablekick", "cableabd", "backext", "rotarym"]      // 手不动的
    static let untried: Set<String> = ["pullup", "chinup", "pulldown", "closepull", "pushdown", "hipthrust", "invrow", "dips", "cablerow", "facepull", "pike", "pronepull", "pronet", "dbrdl", "incline",
                                      "hacksquat", "smithsquat", "hipthrustm", "pullthrough", "chestpress", "inclinepress", "pecdeck", "smithbench", "smithincline", "cablehigh", "cablemid", "cablelow", "assistdip", "assistpull", "isopulldown", "straightpull", "kneelpull", "machinerow", "tbarrow", "cablerow1", "shoulderpress", "smithpress", "latraisem", "cablelat", "cablefront", "reversepec", "cablerear", "curlmachine", "cablecurl", "ropehammer", "ropepush", "onepush", "cableover", "dipmachine", "crunchm", "cablecrunch", "cabletwist", "pallof"]     // 公开数据里没有，没法先测
    static func way(_ e: Exercise) -> Way {
        if e.seconds || still.contains(e.id) { return .no }
        switch e.id { case "lunge", "bwlunge": return .steps; case "dbrow": return .arm; default: return e.perSide ? .sides : .whole }
    }
    static func slow(_ x: [Double]) -> Double? { x.count >= 5 ? x[x.count - 1] / max(0.3, (x[0] + x[1]) / 2) - 1 : nil }
    static func words(_ s: Double) -> String {
        switch s { case ..<0.05: "快慢差不多"; case ..<0.15: "最后慢了一成"; case ..<0.225: "最后慢了两成"; case ..<0.275: "最后慢了两成半"; case ..<0.35: "最后慢了三成"; case ..<0.45: "最后慢了四成"; case ..<0.75: "最后慢了一半"; default: "最后慢了很多" }
    }
    private static func sets(_ ss: [Session], _ id: String? = nil) -> [(ex: String, set: SetLog, note: RepNote)] {
        ss.flatMap { s in s.items.filter { id == nil || $0.ex == id }.flatMap { l in l.done.compactMap { d in d.note.map { (l.ex, d, $0) } } } }
    }
    // 改过的记住：老是差一样多，以后就先补上；老是数成一半或者两倍，也记住
    struct Fix: Codable, Hashable { var mul = 1.0, add = 0; func of(_ n: Int) -> Int { max(1, Int((Double(n) * mul).rounded()) + add) } }
    static func fix(_ id: String, _ ss: [Session]) -> Fix {
        let x = sets(ss, id).suffix(6).map { (Double($0.note.raw), Double($0.set.reps)) }.filter { $0.0 > 0 }; guard x.count >= 2 else { return Fix() }
        for m in [0.5, 2.0] where x.suffix(3).allSatisfy({ abs($0.1 / $0.0 - m) <= 0.12 * m }) { return Fix(mul: m) }
        let d = x.suffix(5).map { Int($0.1 - $0.0) }, k = d.sorted()[d.count / 2]
        return d.count >= 3 && k != 0 && abs(k) <= 3 && d.filter({ $0 == k }).count * 2 > d.count ? Fix(add: k) : Fix()
    }
    // 你慢到什么程度就快做不动了：从你说的「最多还能做几次」里学。看不出规律就不提醒
    static func limit(_ ss: [Session]) -> Double? {
        let x = sets(ss).suffix(60).compactMap { r in r.note.slow.flatMap { s in r.set.spare.map { (s, $0) } } }
        let near = x.filter { $0.1 <= 1 }.map(\.0).sorted(), far = x.filter { $0.1 >= 2 }.map(\.0).sorted()
        guard near.count >= 4, far.count >= 4 else { return nil }
        let a = near[near.count / 2], b = far[far.count / 2]; guard a >= 0.12, a > b + 0.08 else { return nil }
        let t = (a + b) / 2; return Double(near.filter { $0 >= t }.count) / Double(near.count) >= 0.65 && Double(far.filter { $0 < t }.count) / Double(far.count) >= 0.65 ? t : nil
    }
    // 数得准吗：每个动作数了几组、几组没改过
    struct Mark: Hashable { var ex: String, sets: Int, same: Int }
    static func marks(_ ss: [Session]) -> [Mark] {
        Dictionary(grouping: sets(ss), by: \.ex).map { k, v in Mark(ex: k, sets: v.count, same: v.filter { ($0.note.said ?? $0.note.raw) == $0.set.reps }.count) }.sorted { ($0.sets, $1.ex) > ($1.sets, $0.ex) }
    }
    // 存之前压小：最多 120 个点
    static func small(_ y: [Float], _ tops: [Int]) -> (line: [Int], tops: [Int]) {
        guard y.count > 1 else { return ([], []) }
        let n = min(120, y.count), k = Double(y.count - 1) / Double(n - 1)
        var out = (0..<n).map { i -> Int in let p = Double(i) * k, a = Int(p), f = Float(p - Double(a)); return Int(((y[a] * (1 - f) + y[min(y.count - 1, a + 1)] * f) * 100).rounded()) }
        let t = tops.map { Int((Double($0) / k).rounded()) }; for (i, j) in zip(t, tops) where out.indices.contains(i) && y.indices.contains(j) { out[i] = max(out[i], Int((y[j] * 100).rounded())) }
        return (out, t)
    }
}

extension Store {
    // 手表记的一组：次数、每一次几秒都存下来
    func note(_ id: String, _ n: RepNote) { lastSet(id) { $0.note = n } }
    // 数错了，在手表上改
    func refix(_ id: String, _ reps: Int) { lastSet(id) { $0.reps = max(1, min(600, reps)) } }
    // 最多还能做几次：0、1、2，3 是三次以上
    func spare(_ id: String, _ n: Int?) { lastSet(id) { $0.spare = n.map { max(0, min(3, $0)) } } }
    private func lastSet(_ id: String, _ f: (inout SetLog) -> Void) {
        edit { a in guard let i = a.session.items.lastIndex(where: { $0.ex == id && !$0.done.isEmpty }) else { return }; let k = a.session.items[i].done.count - 1; f(&a.session.items[i].done[k]) }
    }
    // 刚记好的那一组：歇着的时候给人看
    var justDone: (ex: String, nth: Int, set: SetLog)? {
        guard let a = active, let (l, s) = a.session.items.compactMap({ l in l.done.last.map { (l, $0) } }).max(by: { $0.1.at < $1.1.at }) else { return nil }
        return (l.ex, l.done.count, s)
    }
}
