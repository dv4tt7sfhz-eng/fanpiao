import Foundation

// 1.6：热身、换动作、没练完的、忘了结束、很久没练。都是自己算的，不用联网。

// 忘了点结束，自己收工以后留一份，一天之内能接着练
struct Forgot: Codable, Hashable {
    var id: UUID               // 存下来的那次训练
    var at: Date               // 什么时候自己结束的
    var active: Active
    var next: [String: Double], fails: [String: Int], note: [String: String]     // 结束以前的，接着练要还回去
}

extension ExLog {
    var warmDone: Int { warmed?.count ?? 0 }
    // 还没做的那一组热身
    var warmNow: SetPlan? { warm.flatMap { $0.indices.contains(warmDone) ? $0[warmDone] : nil } }
}
extension Active {
    // 最后一次有动静是什么时候
    var touched: Date {
        let marks = session.items.compactMap { $0.done.last?.at } + session.items.compactMap { $0.warmed?.last }
        return (marks + [session.start, awake, pausedAt, restUntil].compactMap { $0 }).max() ?? session.start
    }
}

// MARK: 热身
extension Engine {
    // 一次练好几块肉的大动作
    static let big: Set<String> = ["squat", "frontsquat", "rdl", "deadlift", "hipthrust", "bulgarian", "lunge", "sumo", "bench", "closebench", "dbbench", "pulldown", "closepull", "row", "dbrow", "dbpress", "ohp", "dbrdl", "legpress", "incline", "cablerow",
                                  "hacksquat", "smithsquat", "hipthrustm", "smithbench", "chestpress", "smithincline", "inclinepress", "machinerow", "tbarrow", "isopulldown", "shoulderpress", "smithpress"]
    static func isBig(_ e: Exercise) -> Bool { e.gear != .body && (big.contains(e.id) || (e.custom && e.part != .arm && e.part != .core)) }
    // 正式做 kg 公斤以前，先做哪几组轻的。hot：前面的动作已经练到这块肉了
    static func warm(_ e: Exercise, kg: Double, bar: Double, hot: Bool) -> [SetPlan] {
        guard e.gear != .body, !e.seconds, kg > 0 else { return [] }
        let rod = e.gear == .barbell && e.id != "deadlift" ? bar : 0         // 硬拉从地上拉，空杆太低，不用空杆
        let plan: [(Double, Int)]                                            // 正式重量的几成、几次；0 是空杆
        if hot { plan = isBig(e) && kg >= 40 ? [(0.6, 5)] : [] }
        else if !isBig(e) { plan = kg >= 10 ? [(0.5, 10)] : [] }
        else if e.gear == .barbell { plan = kg >= 60 ? [(rod > 0 ? 0 : 0.5, rod > 0 ? 10 : 6), (rod > 0 ? 0.5 : 0.6, 5), (0.7, 3), (0.85, 1)] : kg >= 30 ? [(rod > 0 ? 0 : 0.5, rod > 0 ? 10 : 6), (0.7, 4)] : [(0, 10)] }
        else { plan = kg >= 60 ? [(0.4, 10), (0.6, 5), (0.8, 2)] : kg >= 20 ? [(0.5, 10), (0.75, 4)] : kg >= 8 ? [(0.5, 10)] : [] }
        var out: [SetPlan] = []
        for (share, reps) in plan {
            var w = kg * share
            if e.gear == .barbell { w = max(bar, (w / 2.5 + 0.0001).rounded(.down) * 2.5) }
            else { let g = max(0.5, e.step); w = kg - ((kg - w) / g - 0.0001).rounded(.up) * g }       // 往轻的凑，凑到这台机器有的重量
            guard w > 0, w <= kg * 0.86, w > (out.last?.kg ?? 0) else { continue }
            out.append(SetPlan(kg: w, reps: reps))
        }
        return out
    }
}
extension Store {
    // 第 i 个动作要不要热身：看它前面排了什么
    func warms(_ xs: [ExLog], _ i: Int) -> [SetPlan]? {
        // 第一次做这个动作本来就从很轻的开始，不用热身
        guard data.settings.warm, xs.indices.contains(i), xs[i].done.isEmpty, let e = ex(xs[i].ex), xs[i].kg >= 40 || last(e.id) != nil else { return nil }
        let mine = Set(Catalog.flesh(e).main), hot = xs[..<i].contains { l in ex(l.ex).map { !mine.isDisjoint(with: Catalog.flesh($0).main) } ?? false }
        let w = Engine.warm(e, kg: xs[i].kg, bar: data.settings.bar, hot: hot)
        return w.isEmpty ? nil : w
    }
    // 正式重量改了，还没做的热身跟着变
    func rewarm(_ xs: [ExLog], _ i: Int) -> [SetPlan]? {
        let l = xs[i], k = min(l.warmDone, l.warm?.count ?? 0), old = Array((l.warm ?? []).prefix(k))
        let new = old + (warms(xs, i) ?? []).filter { $0.kg > (old.last?.kg ?? 0) }
        return new.isEmpty ? nil : new
    }
    func skipWarm() { edit { a in var l = a.session.items[a.index]; l.warm = l.warmDone > 0 ? Array((l.warm ?? []).prefix(l.warmDone)) : nil; a.session.items[a.index] = l } }
}

// MARK: 器械被占了，换一个
extension Engine {
    struct Other: Identifiable, Hashable { var e: Exercise; var why: String; var id: String { e.id } }
    // 练同一块肉的：越像排得越前，不用同一种器材的优先（同一种多半也被占着）
    static func others(for e: Exercise, all: [Exercise], used: Set<String>, avoid: Joint?, n: Int = 3) -> [Other] {
        func vec(_ x: Exercise) -> [Flesh: Double] { let f = Catalog.flesh(x); var v: [Flesh: Double] = [:]; for m in f.also { v[m] = 0.4 }; for m in f.main { v[m] = 1 }; return v }
        func len(_ v: [Flesh: Double]) -> Double { v.values.reduce(0) { $0 + $1 * $1 }.squareRoot() }
        let bar = Place.bar
        func why(_ x: Exercise) -> String { x.shelf != x.gear ? "用\(x.tool)" : bar.contains(x.id) ? (x.id == "dips" ? "用双杠做" : x.id == "invrow" ? "用低单杠做" : "用单杠做") : x.gear == .body ? "徒手就能做" : e.gear == .body ? "用\(x.gear.name)做" : x.gear == e.gear ? "也用\(x.gear.name)，换个地方做" : "用\(x.gear.name)，不用等\(e.gear.name)" }
        let a = vec(e), main = Set(Catalog.flesh(e).main)
        var pool = all.filter { x in x.id != e.id && !used.contains(x.id) && x.seconds == e.seconds && !main.isDisjoint(with: Catalog.flesh(x).main) && !(avoid.map { x.stress.contains($0) } ?? false) }.map { x -> (Exercise, Double) in
            let b = vec(x), dot = a.reduce(0) { $0 + $1.value * (b[$1.key] ?? 0) }
            return (x, dot / max(0.01, len(a) * len(b)) + (x.gear != e.gear ? 0.12 : 0) + (isBig(x) == isBig(e) ? 0.1 : 0) - (x.gear == .body && !bar.contains(x.id) && e.gear != .body ? 0.2 : 0))
        }
        var out: [Other] = [], seen: [Gear: Int] = [:]
        while out.count < n, let b = pool.indices.max(by: { l, r in
            let x = pool[l].1 - 0.1 * Double(seen[pool[l].0.gear] ?? 0), y = pool[r].1 - 0.1 * Double(seen[pool[r].0.gear] ?? 0); return x != y ? x < y : pool[l].0.id > pool[r].0.id }) {
            let x = pool.remove(at: b).0; seen[x.gear, default: 0] += 1
            out.append(Other(e: x, why: why(x)))
        }
        return out
    }
}
extension Store {
    func others(_ i: Int) -> [Engine.Other] {
        guard let a = data.active, a.session.items.indices.contains(i), let e = ex(a.session.items[i].ex) else { return [] }
        return Engine.others(for: e, all: exercises, used: Set(a.session.items.map(\.ex)), avoid: data.avoid)
    }
    // 换动作：一组都没做就整个换掉；做过几组的，做过的留着，剩下的用新动作做
    func replace(_ i: Int, _ id: String) {
        guard let a = data.active, a.session.items.indices.contains(i), let e = ex(id) else { return }
        let o = a.session.items[i], left = o.sets - o.done.count
        if o.done.isEmpty { swap(i, id); return }
        guard left > 0 else { return }
        edit { a in
            a.session.items[i].sets = o.done.count; a.session.items[i].link = nil; a.session.items[i].later = nil
            a.session.items.insert(self.fresh(id, sets: left, reps: e.seconds ? 30 : (self.ex(o.ex)?.seconds == true ? 10 : o.reps), rest: o.rest, link: o.link), at: i + 1)
            if i > 0, a.session.items[i - 1].link == true { a.session.items[i - 1].link = nil }
            a.index = i + 1; a.restUntil = nil
        }
    }
}

// MARK: 上次没练到的
extension Store {
    private var lastLift: Session? { data.sessions.last { $0.run == nil && $0.from == nil } }
    // 一周之内的那次，还没问过的；今天这套里已经有的不算。最多三个，不然今天练不完
    func left(for t: Template) -> [PlanItem] {
        guard !Flow.isLesson(t.id), let s = lastLift, let l = s.left, data.leftSeen != s.id, (0...7).contains(Engine.days(s.end, clock())) else { return [] }
        let have = Set(items(t).map(\.ex))
        return Array(l.filter { i in !have.contains(i.ex) && (ex(i.ex).map { e in !(data.avoid.map { e.stress.contains($0) } ?? false) } ?? false) }.prefix(3))
    }
    var leftFrom: Session? { lastLift }
    func leftAsked() { if let s = lastLift { change { $0.leftSeen = s.id } } }
}

// MARK: 忘了点结束
extension Store {
    enum Idle: Equatable { case no, ask(Date), over }      // ask：几点会自己结束
    static let grace = 300.0
    var idle: Idle {
        guard let a = data.active, data.settings.forget > 0 else { return .no }
        let end = a.touched.addingTimeInterval(Double(data.settings.forget) * 60), n = clock()
        return n < end ? .no : n < end.addingTimeInterval(Self.grace) ? .ask(end.addingTimeInterval(Self.grace)) : .over
    }
    // 过了多少分钟没动静
    var quiet: Int { data.active.map { max(0, Int(clock().timeIntervalSince($0.touched) / 60)) } ?? 0 }
    func stay() { let n = clock(); edit { $0.awake = n } }
    // 自己收工：时间算到最后一组。一组都没做就当没练
    @discardableResult func autoEnd() -> Session? {
        guard let a = data.active else { return nil }
        guard a.session.setCount > 0 else { cancel(); return nil }
        let old = data
        guard let s = finish() else { return nil }
        let n = clock(); change { $0.forgot = Forgot(id: s.id, at: n, active: a, next: old.next, fails: old.fails, note: old.note) }
        return s
    }
    // 还能不能接着练：一天之内，后来也没再练过别的
    var canReopen: Bool { data.forgot.map { f in data.active == nil && data.cardio == nil && data.sessions.last?.id == f.id && clock().timeIntervalSince(f.at) < 86400 } ?? false }
    @discardableResult func reopen() -> Bool {
        guard canReopen, let f = data.forgot else { return false }
        let n = clock()
        change { d in
            d.sessions.removeAll { $0.id == f.id }
            for l in f.active.session.items { d.next[l.ex] = f.next[l.ex]; d.fails[l.ex] = f.fails[l.ex]; d.note[l.ex] = f.note[l.ex] }
            if let b = d.flow?.back, b.id == f.id {         // 会变的课表也还回去
                for l in f.active.session.items { d.flow!.aim[l.ex] = b.aim[l.ex]; d.flow!.slip[l.ex] = b.slip[l.ex]; for i in d.templates.indices where Flow.isLesson(d.templates[i].id) { for k in d.templates[i].items.indices where d.templates[i].items[k].ex == l.ex { d.templates[i].items[k].reps = b.aim[l.ex] ?? l.reps } } }
            }
            var a = f.active
            a.session.paused = (a.session.paused ?? 0) + max(0, n.timeIntervalSince(a.pausedAt ?? min(a.touched, n)))      // 没练的那段不算时间
            a.pausedAt = nil; a.restUntil = nil; a.awake = n; d.active = a; d.forgot = nil
        }
        return true
    }
    func forgotSeen() { change { $0.forgot = nil } }
}

// MARK: 很久没练
extension Engine {
    static let staleDays = 7
    // 刚开始用的时候不说：三十天里练过三次以上才算
    static func stale(_ hs: [Heal], _ sessions: [Session], now: Date) -> [Heal] {
        guard sessions.filter({ $0.run == nil && $0.end <= now && days($0.end, now) <= 30 }).count >= 3 else { return [] }
        return hs.filter { $0.percent == 100 && ($0.last ?? 999) >= staleDays }.sorted { ($0.last ?? 999, $0.flesh.rawValue) > ($1.last ?? 999, $1.flesh.rawValue) }
    }
}
extension Store {
    // 能练到这块肉的动作，练过的排前面
    func moves(for f: Flesh) -> [Exercise] {
        let did = Set(data.sessions.suffix(30).flatMap(\.items).map(\.ex))
        let xs = exercises.filter { e in Catalog.flesh(e).main.contains(f) && !(data.avoid.map { e.stress.contains($0) } ?? false) }
        return xs.filter { did.contains($0.id) } + xs.filter { !did.contains($0.id) }
    }
}
