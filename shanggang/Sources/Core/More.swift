import Foundation

// 1.11 和上次比、左右分开、递减、歇过头
extension Engine {
    // 这一组比上次的同一组：1 多、0 一样、-1 少。先看重量，再看次数
    static func versus(_ a: SetLog, _ b: SetLog) -> Int { let d = a.kg - b.kg; return abs(d) > 0.01 ? (d > 0 ? 1 : -1) : (a.reps - b.reps).signum() }

    // 估算最多能举多重：重量 ×（1 + 次数 ÷ 30）。10 次以上就不准，不算；说过「最多还能做几次」就一起算上
    static func most(_ s: SetLog) -> Double? {
        let r = s.reps + min(2, s.spare ?? 0); guard s.kg > 0, s.reps >= 1, r <= 10 else { return nil }
        return r == 1 ? s.kg : s.kg * (1 + Double(r) / 30)
    }
    static func most(_ l: ExLog) -> Double? { l.done.compactMap(most).max() }
    // 每次练的估算，一次一个点
    static func mosts(_ e: Exercise, _ ss: [Session]) -> [Point] {
        guard e.gear != .body, !e.seconds else { return [] }
        return ss.sorted { $0.end < $1.end }.compactMap { s in s.items.filter { $0.ex == e.id }.compactMap(most).max().map { Point(date: s.end, v: $0) } }
    }
}

// 力量水平：和参加力量举比赛的人比。没有药检问题、不用装备的比赛，18 到 35 岁，最多举起的重量是体重的几倍
// 数据：van den Hoek 等 2024，809,986 条比赛成绩，CC BY 4.0，doi.org/10.1016/j.jsams.2024.07.005
enum Strong {
    // 从最轻的一成到最重的一成：第 10、20 … 90 个百分位
    static let men: [String: [Double]] = ["squat": [1.75, 1.93, 2.06, 2.17, 2.28, 2.38, 2.50, 2.63, 2.83], "bench": [1.19, 1.31, 1.40, 1.48, 1.56, 1.63, 1.71, 1.81, 1.96], "deadlift": [2.03, 2.24, 2.40, 2.51, 2.63, 2.75, 2.87, 3.03, 3.25]]
    static let women: [String: [Double]] = ["squat": [1.23, 1.40, 1.52, 1.62, 1.72, 1.82, 1.93, 2.07, 2.26], "bench": [0.67, 0.77, 0.84, 0.90, 0.96, 1.03, 1.10, 1.20, 1.35], "deadlift": [1.49, 1.68, 1.82, 1.94, 2.06, 2.17, 2.30, 2.45, 2.66]]
    struct Spot: Equatable { var ratio: Double; var beat: Int; var next: Double?; var share: Double }     // 体重的几倍、10 个人里能比过几个、下一格要举多重、画在哪（0 到 1）
    static func spot(_ ex: String, most kg: Double, body: Double, male: Bool) -> Spot? {
        guard let cut = (male ? men : women)[ex], body > 20, kg > 0 else { return nil }
        let r = kg / body, n = cut.filter { r >= $0 }.count
        // 比最轻的一成还轻的，占前面三成的地方；后面的一格一格往右
        let share = n == 0 ? 0.3 * r / cut[0] : n == 9 ? 1 : 0.3 + 0.7 * (Double(n - 1) + (r - cut[n - 1]) / (cut[n] - cut[n - 1])) / 8
        return Spot(ratio: r, beat: n, next: n < 9 ? cut[n] * body : nil, share: min(1, max(0, share)))
    }
}

// 不加重量的动作做得太轻松了，换更难的
extension Catalog {
    static let harder: [String: String] = ["assistpull": "pullup", "assistdip": "dips", "pushup": "narrowpush", "narrowpush": "pike", "airsquat": "bwlunge", "crunch": "liftleg", "liftleg": "legraise", "bridge": "hipthrust", "pronepull": "invrow", "invrow": "pullup", "chinup": "pullup", "plank": "sideplank", "superman": "pronepull"]
}

extension Store {
    // MARK: 左右分开
    // 下一组右边打算做几次。没单独改过就和左边一样
    func setRight(_ n: Int?) { edit { $0.right = n.map { max(0, min(600, $0)) } } }
    // 改做完的那一组：side 0 左、1 右
    func setSide(_ i: Int, _ side: Int, _ n: Int) {
        edit { a in
            guard a.session.items[a.index].done.indices.contains(i) else { return }
            var d = a.session.items[a.index].done[i], s = d.sides ?? [d.reps, d.reps]; s[side] = max(0, min(600, n)); d.reps = max(1, s.min() ?? d.reps); d.sides = s[0] == s[1] ? nil : s; a.session.items[a.index].done[i] = d
        }
    }
    // 哪边弱：最近 4 次里分开记过的，平均差 1 次以上才说
    func weak(_ id: String) -> (side: Int, gap: Double)? {
        let xs = data.sessions.sorted { $0.end > $1.end }.flatMap { s in s.items.filter { $0.ex == id && !$0.done.isEmpty } }.prefix(4).flatMap(\.done)
        guard xs.filter({ $0.sides != nil }).count >= 2 else { return nil }
        let gap = xs.reduce(0.0) { $0 + ($1.sides.map { Double($0[0] - $0[1]) } ?? 0) } / Double(xs.count)
        return abs(gap) >= 1 ? (gap > 0 ? 1 : 0, abs(gap)) : nil
    }

    // MARK: 递减：做完马上减重量接着做，算在刚做完的那一组里
    var canDrop: Bool {
        guard let a = active, a.restUntil != nil, a.drop == nil, a.restAfter > 0, a.session.items.indices.contains(a.index), let l = a.session.items[a.index].done.last, l.kg > 0, (l.drops?.count ?? 0) < 4, let e = ex(a.session.items[a.index].ex) else { return false }
        return !e.seconds && dropKg(l, e) != nil
    }
    private func dropKg(_ s: SetLog, _ e: Exercise) -> Double? {
        let w = s.drops?.last?.kg ?? s.kg, ws = data.weights(e), g = e.gear == .barbell ? 2.5 : max(0.5, min(2.5, e.step))
        let k = ws != nil ? Engine.fitDown(w * 0.8, ws) : max(e.gear == .barbell ? data.settings.bar : g, (w * 0.8 / g + 0.0001).rounded(.down) * g)
        return k < w - 0.01 ? k : nil
    }
    func startDrop() {
        guard canDrop, let a = active, let e = ex(a.session.items[a.index].ex), let s = a.session.items[a.index].done.last, let k = dropKg(s, e) else { return }
        edit { $0.drop = SetPlan(kg: k, reps: max(3, (s.drops?.last?.reps ?? s.reps) * 3 / 4)); $0.restUntil = nil; $0.over = nil }
    }
    func editDrop(_ f: (inout SetPlan) -> Void) { edit { if $0.drop != nil { f(&$0.drop!); $0.drop!.reps = max(1, min(600, $0.drop!.reps)); $0.drop!.kg = max(0, $0.drop!.kg) } } }
    // 这一段做完了：接着歇
    func logDrop() {
        let now = clock()
        edit { a in
            guard let p = a.drop, a.session.items.indices.contains(a.index), !a.session.items[a.index].done.isEmpty else { a.drop = nil; return }
            let k = a.session.items[a.index].done.count - 1; a.session.items[a.index].done[k].drops = (a.session.items[a.index].done[k].drops ?? []) + [p]
            a.drop = nil; a.session.end = now
            let l = a.session.items[a.index]; if let e = self.ex(l.ex), let n = self.fallNow(l, e) { a.drop = n; return }
            if a.session.items.allSatisfy(\.full), a.loose != true { a.restUntil = nil } else { a.restTotal = Double(max(15, a.session.items[a.index].rest)); a.restUntil = now.addingTimeInterval(a.restTotal) }
        }
    }
    func noDrop() { let n = clock(); edit { a in a.drop = nil; a.restTotal = Double(max(15, a.session.items[a.index].rest)); a.restUntil = n.addingTimeInterval(a.restTotal) } }

    // MARK: 一组一组地改
    // 删掉第 i 组：做完的从记录里去掉，没做的少排一组
    func removeSet(_ i: Int) {
        edit { a in
            var l = a.session.items[a.index]
            if l.done.indices.contains(i) { l.done.remove(at: i); l.sets = max(1, l.sets - 1) } else if l.sets > max(1, l.done.count) { l.sets -= 1 } else { return }
            if let x = l.later { l.later = Dictionary(uniqueKeysWithValues: x.compactMap { k, v in k == i ? nil : (k > i ? k - 1 : k, v) }) }
            a.session.items[a.index] = l
        }
    }
    // 照着第 i 组再来一组
    func againSet(_ i: Int) {
        edit { a in
            var l = a.session.items[a.index]; let p = l.done.indices.contains(i) ? SetPlan(kg: l.done[i].kg, reps: l.done[i].reps) : l.plan(i), n = max(l.sets, l.done.count)
            l.sets = n + 1; if n == l.done.count { l.kg = p.kg; l.doing = p.reps } else { l.later = (l.later ?? [:]).merging([n: p]) { $1 } }
            a.session.items[a.index] = l
        }
    }
    // 直接选还要歇多久
    func rest(for s: Double) { let n = clock(); edit { if $0.restUntil != nil { $0.restTotal = s; $0.restUntil = n.addingTimeInterval(s) } } }

    // 太轻松：上次每组都 20 次以上（平板撑 60 秒以上），换更难的
    func harder(_ l: ExLog) -> Exercise? {
        guard l.done.isEmpty, let e = ex(l.ex), e.gear == .body, l.kg == 0, let x = last(l.ex), x.top == 0, x.full, x.done.allSatisfy({ $0.reps >= (e.seconds ? 60 : 20) }), let h = Catalog.harder[e.id].flatMap(ex) else { return nil }
        if let a = data.avoid, h.stress.contains(a) { return nil }
        if h.gear != .body || Place.bar.contains(h.id), !(data.flow?.place ?? .gym).has(h) { return nil }
        return h
    }

    // MARK: 体重
    // 和上次差 15% 以上，多半是写错了
    func odd(_ kg: Double, on d: Date) -> Double? { data.weighs.filter { !Engine.cal.isDate($0.at, inSameDayAs: d) }.min { abs($0.at.timeIntervalSince(d)) < abs($1.at.timeIntervalSince(d)) }.flatMap { abs(kg - $0.kg) / $0.kg > 0.15 ? $0.kg : nil } }
    // 目标不能低过健康的范围：身高的平方 × 18.5
    var leanest: Double? { data.body.map { b in ((18.5 * b.cm * b.cm / 10000) * 2).rounded(.up) / 2 } }
    func aim(_ kg: Double?) { change { $0.goalKg = kg.map { max(self.leanest ?? 30, min(250, $0)) } } }
    // 最近四周，平均一周变多少公斤。称过 3 次、隔 7 天以上才算
    var pace: Double? {
        let n = clock(), xs = data.weighs.filter { Engine.days($0.at, n) <= 28 }.map { ($0.at.timeIntervalSince(n) / 604800, $0.kg) }
        guard xs.count >= 3, let a = xs.first, let b = xs.last, b.0 - a.0 >= 1 else { return nil }
        let mx = xs.reduce(0) { $0 + $1.0 } / Double(xs.count), my = xs.reduce(0) { $0 + $1.1 } / Double(xs.count), up = xs.reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) }, dn = xs.reduce(0) { $0 + ($1.0 - mx) * ($1.0 - mx) }
        return dn > 0 ? up / dn : nil
    }
    var goalWords: String? {
        guard let g = data.goalKg, let w = data.weighs.last?.kg else { return nil }
        let left = ((g - w) * 10).rounded() / 10
        if abs(left) < 0.3 { return "到目标了，保持就好" }
        let head = "离 \(Engine.num(g)) 公斤还差 \(Engine.num(abs(left)))"
        guard let p = pace else { return head + "。再称几次，就能算出一周变多少" }
        let v = "，最近一周\(abs(p) < 0.05 ? "没怎么变" : "\(p > 0 ? "多" : "少") \(Engine.num((abs(p) * 100).rounded() / 100))")"
        if abs(p) / w > 0.01 { return head + v + (p < 0 ? "。掉得有点快，多吃一点" : "。长得有点快，慢慢来") }
        guard abs(p) >= 0.05, (p > 0) == (left > 0) else { return head + v }
        let k = Int((left / p).rounded(.up)); return head + v + (k <= 52 ? "，照这样大约还要 \(k) 周" : "")
    }

    // MARK: 按周算，歇一天不算断
    var moved: Int { let w = week(0); return w.filter { d in data.sessions.contains { Engine.cal.isDate($0.end, inSameDayAs: d) } }.count }

    // MARK: 写过的话都放一起
    struct Said: Identifiable, Hashable { var id: UUID; var at: Date; var text: String; var from: String?; var session: UUID? }
    var said: [Said] {
        let a = data.memos.map { Said(id: $0.id, at: $0.at, text: $0.text) }
        let b = data.sessions.flatMap { s in s.items.compactMap { l in l.memo.map { Said(id: l.id, at: s.end, text: $0, from: self.ex(l.ex)?.name ?? s.name, session: s.id) } } }
        return (a + b).sorted { $0.at > $1.at }
    }
}

// 一套训练练到哪些肉：主要练的一组算一组，顺带练到的算四成。0 到 1，8 组以上就是最深
extension Engine {
    static func hits(_ xs: [(ex: String, sets: Int)], _ find: (String) -> Exercise?) -> [Flesh: Double] {
        var c: [Flesh: Double] = [:]
        for x in xs { guard let e = find(x.ex) else { continue }; let f = Catalog.flesh(e); for m in f.main { c[m, default: 0] += Double(x.sets) }; for m in f.also { c[m, default: 0] += Double(x.sets) * 0.4 } }
        return c.filter { $0.value >= 1 }.mapValues { min(1, 0.3 + 0.7 * $0 / 8) }
    }
}
extension Store {
    func hits(_ t: Template) -> [Flesh: Double] { Engine.hits(t.items.map { ($0.ex, $0.sets) }, ex) }
    func hits(_ s: Session) -> [Flesh: Double] { if let r = s.run { return Dictionary(uniqueKeysWithValues: Catalog.flesh(r.type).map { ($0, 0.6) }) }; return Engine.hits(s.items.map { ($0.ex, $0.done.count) }, ex) }
}
