import Foundation

// 1.7：会变的课表。目标是长肌肉。
// 排课、加重、挪日子全是这里的规则算的，不联网；AI 只管听懂用户说的话。
// 每条规则的出处写在项目文档「上杠-会变的课表-科学依据」里。

enum Place: String, Codable, CaseIterable, Hashable {
    case gym = "健身房", dumbbell = "有哑铃", body = "空手"
    func has(_ e: Exercise) -> Bool {
        switch self {
        case .gym: return true
        case .dumbbell: return e.gear == .dumbbell || (e.gear == .body && !Self.bar.contains(e.id))
        case .body: return e.gear == .body && !Self.bar.contains(e.id)
        }
    }
    static let bar: Set<String> = ["pullup", "chinup", "legraise", "invrow", "dips", "assistpull", "assistdip", "backext"]     // 要有单杠、双杠、罗马椅，空手做不了
}

struct Flow: Codable, Hashable {
    enum Kind: String, Codable { case full, upper, lower, push, pull, core }
    var days = 4, minutes = 45, level = 1
    var place = Place.gym
    var kinds: [Kind] = []             // 每节课练哪里，顺序和编号 flow-0、flow-1 一样
    var born = ""                      // 哪天开始用的
    var week = ""                      // 算到哪一周了（那周周一）
    var sets: [Int] = []               // 每一周排了几组，最后一个是这周
    var aim: [String: Int] = [:]       // 每个动作现在要做几次
    var slip: [String: Int] = [:]      // 连着退步几次
    var mine: [String] = []            // 这几天是课表自己挪的，不是用户改的
    var from: [String: String] = [:]   // 这周挪过的课：编号 → 原来在哪天
    var grew = 0                       // 这周比上周多几组
    var light = false                  // 这周轻一点
    var away = 0                       // 歇了几周刚回来
    var rest = ""                      // 用户说这天不练
    var lost: [String] = []            // 这周排不下、不补的课
    var bad: [String: String] = [:]    // 动作 → 哪天退步的
    var hold = ""                      // 哪一周点了「照原来的」
    var before: Before?                // 点「照原来的」以前的样子，好改回来
    var back: Back?                    // 最近一次练完以前的数字：说了「感觉怎么样」要重算
    struct Before: Codable, Hashable { var day: String, dates: [String: String], mine: [String], from: [String: String], next: [String: Double], note: [String: String], aim: [String: Int], lessons: [Template], lost: [String], over: [String: Over] }
    struct Back: Codable, Hashable { var id: UUID, next: [String: Double], note: [String: String], aim: [String: Int], slip: [String: Int], loose: Bool }
    init() {}
    // 以后加新的一项，老数据也读得出来
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self), z = Flow()
        days = try c.decodeIfPresent(Int.self, forKey: .days) ?? z.days
        minutes = try c.decodeIfPresent(Int.self, forKey: .minutes) ?? z.minutes
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? z.level
        place = try c.decodeIfPresent(Place.self, forKey: .place) ?? z.place
        kinds = try c.decodeIfPresent([Kind].self, forKey: .kinds) ?? []
        born = try c.decodeIfPresent(String.self, forKey: .born) ?? ""
        week = try c.decodeIfPresent(String.self, forKey: .week) ?? ""
        sets = try c.decodeIfPresent([Int].self, forKey: .sets) ?? []
        aim = try c.decodeIfPresent([String: Int].self, forKey: .aim) ?? [:]
        slip = try c.decodeIfPresent([String: Int].self, forKey: .slip) ?? [:]
        mine = try c.decodeIfPresent([String].self, forKey: .mine) ?? []
        from = try c.decodeIfPresent([String: String].self, forKey: .from) ?? [:]
        grew = try c.decodeIfPresent(Int.self, forKey: .grew) ?? 0
        light = try c.decodeIfPresent(Bool.self, forKey: .light) ?? false
        away = try c.decodeIfPresent(Int.self, forKey: .away) ?? 0
        rest = try c.decodeIfPresent(String.self, forKey: .rest) ?? ""
        lost = try c.decodeIfPresent([String].self, forKey: .lost) ?? []
        bad = try c.decodeIfPresent([String: String].self, forKey: .bad) ?? [:]
        hold = try c.decodeIfPresent(String.self, forKey: .hold) ?? ""
        before = try c.decodeIfPresent(Before.self, forKey: .before)
        back = try c.decodeIfPresent(Back.self, forKey: .back)
    }
    static let prefix = "flow-"
    static func isLesson(_ id: String?) -> Bool { id?.hasPrefix(prefix) ?? false }
}

// 只改这一次的：时间不够、哪里不舒服、今天很累。过了 until 那天就没了
struct Over: Codable, Hashable {
    struct Gone: Codable, Hashable { var ex: String, why: String }
    var until: String
    var items: [PlanItem]
    var was: [String: String] = [:]    // 新动作 → 换掉的那个
    var note: [String: String] = [:]   // 动作 → 为什么这样改
    var gone: [Gone] = []
    var said = ""
    var minutes: Int?
    var joint: Joint?
    var loose = false                  // 少做一两次也算完成
    var pair: String?                  // 跟着一起换了动作的那节课
}
// 用户想怎么改今天这次
struct Ask: Hashable {
    var minutes: Int?
    var joint: Joint?
    var place: Place?
    var tired = false
    var skip = false                   // 今天不练了
    var sick = false                   // 发烧、胸口疼这些：不该练
    var some: Bool { minutes != nil || joint != nil || place != nil || tired || skip || sick }
}

// MARK: 一周怎么排
extension Flow {
    struct Lesson { var name: String, kind: Kind, look: String, items: [(String, Int)] }
    static let slots: [Int: [Int]] = [3: [0, 2, 4], 4: [0, 1, 3, 5], 5: [0, 1, 2, 4, 5]]
    private static func up(_ x: [(String, Int)]) -> Lesson { Lesson(name: "上半身", kind: .upper, look: "push", items: x) }
    private static func low(_ x: [(String, Int)]) -> Lesson { Lesson(name: "下半身", kind: .lower, look: "legs", items: x) }
    private static func all(_ look: String, _ x: [(String, Int)]) -> Lesson { Lesson(name: "全身", kind: .full, look: look, items: x) }
    // 每块肉一周练到两次以上；大动作排前面
    static func plan(days: Int, place: Place, level: Int) -> [Lesson] {
        let easy = level == 0
        switch (place, days) {
        case (.gym, 3): return [
            all("legs", [("squat", 3), ("bench", 3), ("pulldown", 3), ("lateral", 2), ("hammer", 2), ("legraise", 2)].map { easy && $0.0 == "legraise" ? ("crunch", 2) : $0 }),
            all("pull", [("rdl", 3), ("dbpress", 3), ("row", 3), ("legext", 2), ("pushdown", 2), ("calf", 3)]),
            all("push", [("hipthrust", 3), ("dbbench", 3), ("dbrow", 2), (easy ? "legext" : "bulgarian", 2), ("fly", 2), ("crunch", 3)])]
        case (.gym, 5): return [
            up([("bench", 3), ("row", 3), ("dbpress", 2), ("pulldown", 2), ("hammer", 2), ("pushdown", 2)]),
            low([("squat", 3), ("rdl", 3), ("legext", 2), ("calf", 3), ("crunch", 3)]),
            Lesson(name: "胸肩三头", kind: .push, look: "shoulder", items: [("incline", 3), ("dbpress", 3), ("fly", 3), ("lateral", 3), ("overhead", 2)]),
            Lesson(name: "背和二头", kind: .pull, look: "pull", items: [(easy ? "closepull" : "pullup", 3), ("cablerow", 3), ("rearfly", 3), ("dbcurl", 3)]),
            Lesson(name: "臀腿", kind: .lower, look: "legs", items: [("hipthrust", 3), (easy ? "lunge" : "bulgarian", 3), ("legcurl", 3), ("calf", 2), ("legraise", 3)].map { easy && $0.0 == "legraise" ? ("liftleg", 3) : $0 })]
        case (.gym, _): return [
            up([("bench", 3), ("row", 3), ("dbpress", 3), ("pulldown", 2), ("hammer", 2), ("pushdown", 2)]),
            low([("squat", 3), ("rdl", 3), ("legext", 2), ("calf", 3), (easy ? "liftleg" : "legraise", 3)]),
            up([(easy ? "closepull" : "pullup", 3), ("dbbench", 3), ("dbrow", 2), ("lateral", 3), ("fly", 2), ("overhead", 2)]).look("pull"),
            low([("hipthrust", 3), (easy ? "lunge" : "bulgarian", 2), ("legcurl", 3), ("calf", 2), ("crunch", 3)])]
        case (.dumbbell, 3): return [
            all("arm", [("sumo", 3), ("dbbench", 3), ("dbrow", 3), ("lateral", 2), ("dbcurl", 2), ("crunch", 3)]),
            all("legs", [("lunge", 3), ("dbpress", 3), ("dbrow", 3), ("dbrdl", 3), ("overhead", 2), ("fly", 2)]),
            all("push", [(easy ? "airsquat" : "bulgarian", 3), ("pushup", 3), ("rearfly", 3), ("dbcalf", 3), ("hammer", 2), ("liftleg", 3)])]
        case (.dumbbell, 5): return [
            up([("dbbench", 3), ("dbrow", 3), ("dbpress", 2), ("rearfly", 2), ("dbcurl", 2), ("overhead", 2)]),
            low([("sumo", 3), (easy ? "airsquat" : "bulgarian", 3), ("dbrdl", 3), ("crunch", 3)]),
            Lesson(name: "胸肩三头", kind: .push, look: "shoulder", items: [("pushup", 3), ("dbpress", 3), ("fly", 3), ("lateral", 3), ("narrowpush", 2)]),
            Lesson(name: "背和二头", kind: .pull, look: "arm", items: [("dbrow", 4), ("pronepull", 3), ("rearfly", 3), ("hammer", 3)]),
            Lesson(name: "臀腿", kind: .lower, look: "legs", items: [("lunge", 3), ("airsquat", 3), ("bridge", 3), ("dbcalf", 3), ("liftleg", 3)].filter { !easy || $0.0 != "airsquat" })]
        case (.dumbbell, _): return [
            up([("dbbench", 3), ("dbrow", 3), ("dbpress", 3), ("rearfly", 2), ("hammer", 2), ("overhead", 2)]),
            low([("sumo", 3), (easy ? "airsquat" : "bulgarian", 3), ("dbrdl", 3), ("crunch", 3)]),
            up([("pushup", 3), ("dbrow", 3), ("lateral", 3), ("fly", 2), ("dbcurl", 2), ("narrowpush", 2)]).look("arm"),
            low([("lunge", 3), ("bridge", 3), ("dbcalf", 3), ("liftleg", 3)])]
        case (.body, 3): return [
            all("pushup", [("airsquat", 3), ("pushup", 3), ("pronepull", 3), ("bridge", 3), ("crunch", 3)]),
            all("stretch", [("bwlunge", 3), (easy ? "narrowpush" : "pike", 3), ("superman", 3), ("bridge", 3), ("plank", 3)]),
            all("pushup", [("airsquat", 3), ("pushup", 3), ("onecalf", 3), ("pronet", 3), ("liftleg", 3)])]
        case (.body, 5): return [
            up([("pushup", 4), ("pronepull", 3), (easy ? "narrowpush" : "pike", 3), ("plank", 3)]).look("pushup"),
            low([("airsquat", 4), ("bridge", 3), ("bwlunge", 3), ("crunch", 3)]).look("stretch"),
            Lesson(name: "肚子和腰", kind: .core, look: "pushup", items: [("liftleg", 3), ("sideplank", 2), ("superman", 3), ("climber", 3)]),
            up([("narrowpush", 3), ("pushup", 3), ("pronet", 3), ("sideplank", 2)]).look("pushup"),
            low([("bwlunge", 4), ("bridge", 4), ("onecalf", 3), ("liftleg", 3)]).look("stretch")]
        case (.body, _): return [
            up([("pushup", 4), ("pronepull", 3), (easy ? "narrowpush" : "pike", 3), ("plank", 3)]).look("pushup"),
            low([("airsquat", 4), ("bridge", 3), ("bwlunge", 3), ("crunch", 3)]).look("stretch"),
            up([("narrowpush", 3), ("pushup", 3), ("pronet", 3), ("sideplank", 2)]).look("pushup"),
            low([("bwlunge", 4), ("bridge", 4), ("onecalf", 3), ("liftleg", 3)]).look("stretch")]
        }
    }
    // 同一块地方隔两天再练
    static func clash(_ a: Kind, _ b: Kind) -> Bool {
        if a == .full || b == .full || a == b { return true }
        let up: Set<Kind> = [.upper, .push, .pull]
        return (a == .upper && up.contains(b)) || (b == .upper && up.contains(a))
    }
}
private extension Flow.Lesson { func look(_ s: String) -> Self { var x = self; x.look = s; return x } }

// MARK: 每块肉一周几组
extension Engine {
    // 给人看的十块：斜方肌、侧腰这些小的不单独算
    static let zones: [(name: String, flesh: [Flesh])] = [("胸", [.chest]), ("大腿前面", [.quad]), ("背", [.lat, .upback]), ("大腿后面", [.ham]), ("肩膀", [.shoulder]), ("屁股", [.glute]), ("二头", [.biceps]), ("小腿", [.calf]), ("三头", [.triceps]), ("肚子", [.abs])]
    // 顺带练到的算半组
    static func volume(_ xs: [(ex: String, sets: Int)], _ find: (String) -> Exercise?) -> [Flesh: Double] {
        var v: [Flesh: Double] = [:]
        for x in xs { guard let e = find(x.ex) else { continue }
            let f = Catalog.flesh(e)
            for m in f.main { v[m, default: 0] += Double(x.sets) }
            for m in f.also { v[m, default: 0] += Double(x.sets) * 0.5 } }
        return v
    }
    static func zone(_ i: Int, _ v: [Flesh: Double]) -> Double { zones[i].flesh.map { v[$0] ?? 0 }.max() ?? 0 }
    // 一周大概要到几组。刚开始的人少一点就够长，练得久的人多一点
    static func goal(_ i: Int, level: Int) -> Double {
        let base: [Double] = [12, 12, 12, 10, 10, 10, 8, 8, 8, 8]
        return base[i] + (level == 0 ? -3 : level == 2 ? 2 : 0)
    }

    // 每组做几次：大动作 8 到 12，小动作 10 到 15，不加重量的多做几次
    static func band(_ e: Exercise) -> ClosedRange<Int> {
        if e.seconds { return 25...60 }
        if Place.bar.contains(e.id) { return 5...12 }
        if e.gear == .body { return ["pushup", "narrowpush", "burpee", "pike"].contains(e.id) ? 6...20 : 12...25 }
        return isBig(e) ? 8...12 : 10...15
    }
    // 做到几次就加重。轻的哑铃加一格相当于重很多，要先多做几次才够力气
    static func peak(_ e: Exercise, kg: Double) -> Int {
        let b = band(e)
        guard e.step > 0, kg > 0, e.gear != .body else { return b.upperBound }
        let need = (kg + e.step) * (1 + Double(b.lowerBound) / 30)
        var n = b.upperBound
        while n < 20, kg * (1 + Double(n + 1) / 30) < need { n += 1 }
        return n
    }

    // 练完一次，下次怎么变
    struct Climb: Equatable {
        enum Kind: String { case up, rep, ok, same, short, down }
        var kg: Double, aim: Int, slip: Int, note: String, kind: Kind
    }
    // last：上次同样重量，平均每组几次。loose：没睡够或者说了累，少一两次也算。effort：1 轻松，4 竭尽全力
    static func climb(_ l: ExLog, _ e: Exercise, slip: Int, last: Double?, loose: Bool, effort: Int?, bar: Double) -> Climb? {
        guard !l.done.isEmpty else { return nil }
        let b = band(e), w = l.top, unit = e.seconds ? "秒" : "次", one = e.seconds ? 5 : 1
        let kgs = l.done.map(\.kg)
        if (kgs.max() ?? 0) - (kgs.min() ?? 0) > 0.1 { return Climb(kg: w, aim: l.reps, slip: 0, note: "上次从 \(num(kgs[0])) 做到最重 \(num(w)) 公斤", kind: .same) }
        let reps = l.done.map(\.reps), low = reps.min() ?? 0, avg = Double(reps.reduce(0, +)) / Double(reps.count), top = peak(e, kg: w), want = l.reps
        if l.done.count < l.sets { return Climb(kg: w, aim: max(b.lowerBound, min(want, low)), slip: slip, note: "上次少做了 \(l.sets - l.done.count) 组，这次一样", kind: .short) }
        let canLoad = e.step > 0 && (e.gear != .body || low >= top)
        if canLoad, low >= top { return Climb(kg: w + e.step, aim: b.lowerBound, slip: 0, note: w > 0 ? "上次全做满，加 \(num(e.step)) 公斤" : "上次全做满，挂 \(num(e.step)) 公斤", kind: .up) }
        // 最后一组说了「最多还能做几次」就听这个，比练完说的感觉准
        let spare = l.done.last?.spare, easy = spare.map { $0 >= 3 } ?? (effort == 1), hard = spare.map { $0 == 0 } ?? (effort == 4)
        if e.step > 0, e.gear != .body, easy, low >= want { return Climb(kg: w + e.step, aim: b.lowerBound, slip: 0, note: spare != nil ? "上次还能多做三次，加 \(num(e.step)) 公斤" : "上次说轻松，加 \(num(e.step)) 公斤", kind: .up) }
        if low >= want {
            if hard, spare != nil { return Climb(kg: w, aim: want, slip: 0, note: "上次一次都做不动了，先稳一稳", kind: .same) }
            if hard { return Climb(kg: w, aim: want, slip: 0, note: "上次很吃力，先稳一稳", kind: .same) }
            let n = min(top, low + one)
            if n <= want { return Climb(kg: w, aim: want, slip: 0, note: "已经做到 \(want) \(unit)，做慢一点", kind: .same) }
            return Climb(kg: w, aim: n, slip: 0, note: n == want + one ? "\(e.gear == .body && w == 0 ? "" : "重量不变，")每组多做 \(one) \(unit)" : "上次做到 \(low) \(unit)，这次 \(n) \(unit)", kind: .rep)
        }
        if loose, low >= want - (e.seconds ? 10 : 2) { return Climb(kg: w, aim: want, slip: slip, note: "上次没睡够，算完成，这次一样", kind: .ok) }
        // 不加重量的动作，做得到几次就从几次往上加
        if e.gear == .body, w == 0 { let n = max(e.seconds ? 10 : 1, min(top, low + one)); return Climb(kg: w, aim: n, slip: 0, note: n == want ? "上次差 \(want - low) \(unit)，再来一遍" : "上次最少一组 \(low) \(unit)，这次 \(n) \(unit)", kind: .same) }
        if last == nil || avg >= last! - 0.01 { return Climb(kg: w, aim: max(1, want), slip: 0, note: "上次差 \(want - low) \(unit)，再来一遍", kind: .same) }
        if slip + 1 >= 2 {
            let g = e.gear == .barbell ? 2.5 : max(1, e.step), floor = e.gear == .barbell ? bar : e.gear == .body ? 0 : e.step
            let kg = max(floor, (w * 0.9 / g).rounded(.down) * g)
            if kg < w { return Climb(kg: kg, aim: b.lowerBound, slip: 0, note: "连着两次退步，先退到 \(num(kg)) 公斤", kind: .down) }
        }
        return Climb(kg: w, aim: want, slip: slip + 1, note: "上次比再上次少，先用一样的", kind: .same)
    }
}

// MARK: 加组、砍组
extension Engine {
    // 练完一整周才加：离目标最远的先加，一块肉一周最多加 2 组，一共最多 4 组
    static func grow(_ ls: [Template], level: Int, limit: (Template) -> Bool, _ find: (String) -> Exercise?) -> (lessons: [Template], added: Int) {
        var ls = ls, added = 0, got = [Int](repeating: 0, count: zones.count)
        while added < 4 {
            let v = volume(ls.flatMap { $0.items.map { ($0.ex, $0.sets) } }, find)
            let order = zones.indices.filter { got[$0] < 2 && zone($0, v) < goal($0, level: level) }.sorted { zone($0, v) - goal($0, level: level) < zone($1, v) - goal($1, level: level) }
            var hit: (z: Int, l: Int, i: Int)?
            for z in order {
                var best: (Int, Int, Int, Int)?          // 小动作放后面、组数少的先加
                for (li, l) in ls.enumerated() { for (ii, i) in l.items.enumerated() {
                    guard let e = find(i.ex), let m = Catalog.flesh(e).main.first, zones[z].flesh.contains(m), i.sets < 4 else { continue }
                    var t = l; t.items[ii].sets += 1
                    guard limit(t) else { continue }
                    let k = (isBig(e) ? 0 : 1, i.sets, li, ii); if best == nil || k < best! { best = k }
                } }
                if let b = best { hit = (z, b.2, b.3); break }
            }
            guard let h = hit else { break }
            ls[h.l].items[h.i].sets += 1; got[h.z] += 1; added += 1
        }
        return (ls, added)
    }

    struct Later { var id: String, day: String, away: Int, items: [PlanItem] }      // 这周后面还有的课：day 是「周日」
    // 按用户说的改今天这一次。swap 是后面哪节课也要跟着换
    static func fit(_ items: [PlanItem], _ a: Ask, later: [Later], all: [Exercise], minutes: ([PlanItem]) -> Int, _ find: (String) -> Exercise?) -> (over: Over, swap: (id: String, items: [PlanItem])?) {
        var o = Over(until: "", items: items), swap: (id: String, items: [PlanItem])?
        o.minutes = a.minutes; o.joint = a.joint
        func used() -> Set<String> { Set(o.items.map(\.ex)).union(items.map(\.ex)) }
        func put(_ k: Int, _ e: Exercise, _ why: String) {
            let old = o.items[k], b = band(e), was = find(old.ex)
            o.items[k] = PlanItem(id: old.id, ex: e.id, sets: old.sets, reps: was.map { band($0) == b } ?? false ? old.reps : b.lowerBound, rest: old.rest)
            o.was[e.id] = o.was[old.ex] ?? old.ex; o.was[old.ex] = nil; o.note[old.ex] = nil; o.note[e.id] = why
        }
        // 没有器械：换成手边有的
        if let p = a.place {
            for k in o.items.indices.reversed() {
                guard let e = find(o.items[k].ex), !p.has(e) else { continue }
                let c = others(for: e, all: all.filter { p.has($0) && !$0.custom }, used: used(), avoid: a.joint, n: 1).first?.e
                if let c { put(k, c, c.gear == .body ? "空手就能做" : "用哑铃做") } else { o.gone.insert(.init(ex: e.id, why: "没有器械，这次不做"), at: 0); o.items.remove(at: k) }
            }
        }
        // 哪里不舒服：大动作换掉，小动作先不做
        if let j = a.joint {
            for k in o.items.indices.reversed() {
                guard let e = find(o.items[k].ex), e.stress.contains(j) else { continue }
                if isBig(e) || o.items.count <= 3 {
                    // 这周后面有练同一块肉、又不压这里的，两个换一下，一个都不少练
                    let main = Set(Catalog.flesh(e).main)
                    if isBig(e), a.place == nil, swap == nil, let l = later.first(where: { $0.away >= 2 && $0.items.contains { x in find(x.ex).map { isBig($0) && !$0.stress.contains(j) && !main.isDisjoint(with: Catalog.flesh($0).main) } ?? false } && !$0.items.contains { $0.ex == e.id } }),
                       let m = l.items.firstIndex(where: { x in !used().contains(x.ex) && (find(x.ex).map { isBig($0) && !$0.stress.contains(j) && !main.isDisjoint(with: Catalog.flesh($0).main) } ?? false) }), let n = find(l.items[m].ex) {
                        var xs = l.items; let mine = o.items[k], his = xs[m]
                        xs[m] = PlanItem(id: his.id, ex: mine.ex, sets: mine.sets, reps: mine.reps, rest: mine.rest); swap = (l.id, xs)
                        o.items[k] = PlanItem(id: mine.id, ex: his.ex, sets: his.sets, reps: his.reps, rest: his.rest)
                        o.was[n.id] = o.was[e.id] ?? e.id; o.was[e.id] = nil; o.note[n.id] = "\(e.name)挪到\(l.day)"
                        continue
                    }
                    if let c = others(for: e, all: all.filter { (a.place?.has($0) ?? true) && !$0.custom }, used: used(), avoid: j, n: 1).first?.e { put(k, c, "不压\(j.rawValue)"); continue }
                }
                o.gone.insert(.init(ex: e.id, why: "会压到\(j.rawValue)，这次不做"), at: 0); o.items.remove(at: k)
            }
        }
        // 差不多全被拿掉了：给几个空手就能做的，全身动一动
        if o.items.count < 2 {
            for id in ["pushup", "airsquat", "superman", "bridge", "crunch", "plank"] where o.items.count < 4 {
                guard let e = all.first(where: { $0.id == id }), !o.items.contains(where: { $0.ex == id }), !(a.joint.map { e.stress.contains($0) } ?? false) else { continue }
                o.items.append(PlanItem(ex: id, sets: 3, reps: band(e).lowerBound, rest: 60)); o.note[id] = "空手就能做"
            }
        }
        if a.tired {
            o.loose = true
            for k in o.items.indices where o.items[k].sets > 2 { o.items[k].sets -= 1 }
        }
        if let m = a.minutes { cut(&o, to: m, later: later, minutes: minutes, find) }
        o.items.indices.forEach { o.items[$0].link = nil }
        return (o, swap)
    }
    // 时间不够：先留大动作。后面还练得到的小动作先拿掉，再减组，最后才动大动作
    static func cut(_ o: inout Over, to m: Int, later: [Later], minutes: ([PlanItem]) -> Int, _ find: (String) -> Exercise?) {
        func big(_ i: PlanItem) -> Bool { find(i.ex).map { isBig($0) || Place.bar.contains($0.id) && $0.id != "legraise" || ["pushup", "airsquat", "bwlunge", "superman"].contains($0.id) } ?? false }
        func again(_ i: PlanItem) -> (String, Int)? { for l in later { if let x = l.items.first(where: { $0.ex == i.ex }) { return (l.day, x.sets) } }; return nil }
        func drop(_ k: Int, _ why: String) { o.gone.append(.init(ex: o.items[k].ex, why: why)); o.items.remove(at: k) }
        var guardN = 0
        while minutes(o.items) > m, guardN < 60 {
            guardN += 1
            let n = o.items.count
            if n > 2, let k = o.items.indices.last(where: { !big(o.items[$0]) && again(o.items[$0]) != nil }), let x = again(o.items[k]) { drop(k, "时间不够，\(x.0)还有 \(x.1) 组"); continue }
            if let k = o.items.indices.last(where: { !big(o.items[$0]) && o.items[$0].sets > 3 }) { o.items[k].sets -= 1; continue }
            if n > 2, let k = o.items.indices.last(where: { !big(o.items[$0]) }), o.items.filter({ !big($0) }).count > 1 || n > 4 { drop(k, "时间不够，这次不做"); continue }
            if let k = o.items.indices.last(where: { o.items[$0].sets > 3 }) { o.items[k].sets -= 1; continue }
            if n > 2, let k = o.items.indices.last(where: { !big(o.items[$0]) }) { drop(k, "时间不够，这次不做"); continue }
            if n > 3 { drop(n - 1, "时间不够，这次不做"); continue }
            if let k = o.items.indices.last(where: { o.items[$0].sets > 2 }) { o.items[k].sets -= 1; continue }
            if n > 2 { drop(n - 1, "时间不够，这次不做"); continue }
            break
        }
    }
}

// MARK: 听懂用户说的话
enum Listen {
    private static let digits: [Character: Int] = ["零": 0, "一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
    // 四十五 → 45
    static func number(_ s: String) -> Int? {
        if let n = Int(s) { return n }
        guard !s.isEmpty, s.allSatisfy({ digits[$0] != nil || $0 == "十" }) else { return nil }
        guard let t = s.firstIndex(of: "十") else { return s.count == 1 ? digits[s.first!] : nil }
        let a = s[..<t], b = s[s.index(after: t)...]
        return (a.isEmpty ? 1 : digits[a.first!] ?? 1) * 10 + (b.isEmpty ? 0 : digits[b.first!] ?? 0)
    }
    private static func grab(_ p: String, _ s: String) -> [String]? {
        guard let r = try? NSRegularExpression(pattern: p), let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" }
    }
    static func read(_ text: String) -> Ask {
        var a = Ask()
        var s = PlanText.clean(text).replacingOccurrences(of: " ", with: "")
        func any(_ xs: [String]) -> Bool { xs.contains { s.contains($0) } }
        let N = "([0-9]+|[零一二两三四五六七八九十]+)"
        // 「昨晚只睡了五小时」说的是睡觉，不是练多久
        if let m = grab("(?:只|才|就)?睡[^，。,]{0,4}?" + N + "(?:个|多)*(?:半)?(?:小时|钟头)[^，。,]*", s) { if (number(m[1]) ?? 9) < 7 { a.tired = true }; s = s.replacingOccurrences(of: m[0], with: "") }
        if let m = grab(N + "个?半小时", s), let h = number(m[1]) { a.minutes = h * 60 + 30 }
        else if let m = grab(N + "个?小时" + N + "分", s), let h = number(m[1]), let x = number(m[2]) { a.minutes = h * 60 + x }
        else if let m = grab(N + "个?(?:小时|钟头)", s), let h = number(m[1]) { a.minutes = h * 60 }
        else if any(["半小时", "半个小时", "半个钟"]) { a.minutes = 30 }
        else if any(["三刻钟"]) { a.minutes = 45 } else if any(["一刻钟"]) { a.minutes = 15 }
        else if let m = grab(N + "(?:分钟|分|min)", s), let x = number(m[1]) { a.minutes = x }
        else if any(["赶时间", "时间不够", "时间紧", "没时间", "没多少时间", "快一点", "时间不多"]) { a.minutes = 30 }
        if let m = a.minutes { a.minutes = min(120, max(10, m)) }
        let hurt = ["疼", "痛", "酸", "不舒服", "难受", "伤", "扭", "不行", "僵", "麻", "怪怪的", "别压", "避开", "不好"]
        for part in s.components(separatedBy: CharacterSet(charactersIn: "，。,.!！?？;；")) where hurt.contains(where: { part.contains($0) }) && !["不疼", "不痛", "不酸", "好了"].contains(where: { part.contains($0) }) {
            if part.contains("膝") { a.joint = .knee } else if part.contains("腰") || part.contains("下背") { a.joint = .waist } else if part.contains("肩") { a.joint = .shoulder }
        }
        if any(["累", "没力气", "没睡", "睡不好", "睡得不好", "没休息好", "困", "状态不好", "不在状态", "疲", "浑身酸", "全身酸", "身上酸", "熬夜", "通宵", "轻一点", "轻松一点"]), !any(["不累", "不困"]) { a.tired = true }
        if any(["只有哑铃", "只剩哑铃", "没有杠铃", "没杠铃"]) { a.place = .dumbbell }
        else if any(["宿舍", "在家", "家里", "没有器械", "没器械", "空手", "徒手", "不去健身房", "健身房关", "去不了健身房", "酒店", "出差"]) { a.place = .body }
        if any(["发烧", "感冒", "头晕", "胸口", "胸闷", "恶心", "喘不上", "生病", "呕", "拉肚子", "晕倒"]) { a.sick = true }
        if any(["没空", "不练了", "不想练", "来不了", "去不了", "请假", "今天休息", "歇一天", "改天"]), a.place == nil { a.skip = true }
        return a
    }
    // 连了 AI 就让它听，只要它回这几项，回得不对就用自己的
    static func prompt(_ text: String) -> String {
        """
        有个人马上要去做力量训练，他说：「\(text.prefix(200))」
        你只负责听懂，不要给建议。只回一个 JSON，不要别的字：
        {"minutes":null,"joint":null,"place":null,"tired":false,"skip":false,"sick":false}
        minutes：他今天能练几分钟，没说就 null。说的是睡觉的时间就不要填。
        joint：哪里不舒服，只能填「膝盖」「腰」「肩」，没说或者是别的地方就 null。
        place：没有器械填「空手」，只有哑铃填「有哑铃」，没说就 null。
        tired：他觉得累、困、没睡好，就 true。
        skip：他今天不练了，就 true。
        sick：他发烧、感冒、头晕、胸口疼、喘不上气、恶心，就 true。
        """
    }
    static func parse(_ t: String) -> Ask? {
        struct R: Decodable { var minutes: Double?, joint: String?, place: String?, tired: Bool?, skip: Bool?, sick: Bool? }
        guard let i = t.firstIndex(of: "{"), let j = t.lastIndex(of: "}"), i < j, let r = try? JSONDecoder().decode(R.self, from: Data(t[i...j].utf8)) else { return nil }
        var a = Ask(); a.minutes = r.minutes.map { min(120, max(10, Int($0))) }; a.joint = r.joint.flatMap(Joint.init); a.place = r.place.flatMap(Place.init); a.tired = r.tired ?? false; a.skip = r.skip ?? false; a.sick = r.sick ?? false
        return a
    }
    // 这几个地方还不会避开
    static func other(_ text: String) -> String? { ["手腕", "手肘", "肘", "脚踝", "脚腕", "脖子", "髋"].first { text.contains($0) && !text.contains("不疼") } }
}
