import Foundation

// 每个动作的「…」：排序、同步、按时间记、递减、递增、超级组、公斤和磅、后面接有氧
struct Fall: Codable, Hashable { var cut = 20; var times = 1 }        // 最后一组做完，马上减百分之几、减几次
struct Tail: Codable, Hashable { var kind: CardioKind; var out = false; var name: String { out ? "户外" + kind.rawValue : kind == .run ? "跑步机" : kind.rawValue } }

extension Store {
    static let lb = 0.45359237
    func pound(_ id: String) -> Bool { data.settings.lb.contains(id) }
    func shown(_ kg: Double, _ id: String) -> String { pound(id) ? Engine.num((kg / Self.lb * 2).rounded() / 2) : Engine.num(kg) }
    func unit(_ id: String) -> String { pound(id) ? "磅" : "公斤" }
    func typed(_ v: Double, _ id: String) -> Double { pound(id) ? (v * Self.lb * 100).rounded() / 100 : v }
    func setPound(_ id: String, _ on: Bool) { change { if on { $0.settings.lb.insert(id) } else { $0.settings.lb.remove(id) } } }
    // 磅：一次 5 磅
    func nudgePound(_ kg: Double, up: Bool) -> Double { let v = kg / Self.lb, n = up ? ((v / 5 + 0.02).rounded(.down) + 1) * 5 : ((v / 5 - 0.02).rounded(.up) - 1) * 5; return min(500, (max(0, n) * Self.lb * 100).rounded() / 100) }

    // 这一次里的动作：改成按时间记的，就当成按秒算的动作
    func ex(_ l: ExLog) -> Exercise? { guard var e = ex(l.ex) else { return nil }; if l.timed == true { e.seconds = true }; return e }
    func lastTimed(_ id: String) -> ExLog? { data.sessions.lazy.reversed().compactMap { $0.items.last { $0.ex == id && $0.timed == true && !$0.done.isEmpty } }.first }
    func before(_ l: ExLog) -> ExLog? { l.timed == true ? lastTimed(l.ex) : last(l.ex) }

    private func alter(_ i: Int, _ f: @escaping (inout ExLog) -> Void) { edit { a in guard a.session.items.indices.contains(i) else { return }; f(&a.session.items[i]) } }
    // 凑成你那里有的重量
    func fit(_ kg: Double, _ e: Exercise) -> Double {
        if let ws = data.weights(e) { return ws.min { abs($0 - kg) < abs($1 - kg) } ?? kg }
        let g = e.gear == .barbell ? 2.5 : max(0.5, min(2.5, e.step)); return max(e.gear == .barbell ? data.settings.bar : g, (kg / g).rounded() * g)
    }
    // MARK: 排序。连着做的两个还挨着才算连着
    func reorder(_ f: (inout [ExLog]) -> Void) {
        edit { a in
            let old = a.session.items, now = old.indices.contains(a.index) ? old[a.index].id : nil
            let tied = Set(old.indices.dropLast().filter { old[$0].link == true }.map { [old[$0].id, old[$0 + 1].id] })
            var xs = old; f(&xs)
            for k in xs.indices { xs[k].link = k + 1 < xs.count && (tied.contains([xs[k].id, xs[k + 1].id]) || tied.contains([xs[k + 1].id, xs[k].id])) ? true : nil }
            a.session.items = xs; a.index = xs.firstIndex { $0.id == now } ?? min(a.index, max(0, xs.count - 1))
        }
    }
    func move(from: Int, to: Int) { reorder { xs in guard xs.indices.contains(from), to >= 0, to <= xs.count else { return }; let x = xs.remove(at: from); xs.insert(x, at: to > from ? to - 1 : to) } }
    // 去掉别的动作：现在做的这个不动，也不打断休息
    func cut(_ i: Int) {
        guard let a = active, a.session.items.count > 1, a.session.items.indices.contains(i) else { return }
        if i == a.index { removeFromActive(i) } else { reorder { $0.remove(at: i) } }
    }
    // MARK: 超级组：把 j 挪到 i 那一组后面，连着做
    func pair(_ i: Int, _ j: Int) {
        guard let a = active, i != j, a.session.items.indices.contains(i), a.session.items.indices.contains(j) else { return }
        let g = Self.group(a.session.items, i); if g.contains(j) { return }
        let end = a.session.items[g.upperBound].id, it = a.session.items[j].id
        reorder { xs in let x = xs.remove(at: j); if let k = xs.firstIndex(where: { $0.id == end }) { xs.insert(x, at: k + 1) } }
        edit { a in if let k = a.session.items.firstIndex(where: { $0.id == end }), k + 1 < a.session.items.count { a.session.items[k].link = true }; if let k = a.session.items.firstIndex(where: { $0.id == it }) { a.session.items[k].link = nil } }
    }
    func unpair(_ i: Int) { edit { a in for k in Self.group(a.session.items, i) { a.session.items[k].link = nil } } }

    // MARK: 同步
    func syncSets(_ i: Int, _ p: SetPlan) { alter(i) { $0.kg = p.kg; $0.doing = p.reps; $0.later = nil } }
    // 只同步次数：每个动作能举多重不一样。按秒的和按次的不互相套
    func syncAll(_ i: Int, reps: Int) {
        guard let a = active, a.session.items.indices.contains(i), let e = ex(a.session.items[i]) else { return }
        let ok = a.session.items.map { ex($0)?.seconds == e.seconds && !$0.full }
        edit { a in for k in a.session.items.indices where ok[k] { a.session.items[k].doing = reps; a.session.items[k].later = a.session.items[k].later?.mapValues { SetPlan(kg: $0.kg, reps: reps) } } }
    }
    // 沿用上次：组数、每组的重量和次数都照着
    func likeLast(_ i: Int) {
        guard let a = active, a.session.items.indices.contains(i), let o = before(a.session.items[i]) else { return }
        alter(i) { l in
            let n = l.done.count; l.sets = max(n, o.done.count); l.later = nil; guard n < o.done.count else { return }
            l.kg = o.done[n].kg; l.doing = o.done[n].reps
            let x = o.done.enumerated().dropFirst(n + 1).filter { $0.element.kg != l.kg || $0.element.reps != l.doing }.map { ($0.offset, SetPlan(kg: $0.element.kg, reps: $0.element.reps)) }; l.later = x.isEmpty ? nil : Dictionary(uniqueKeysWithValues: x)
        }
    }
    // MARK: 按时间记。做过的组还是按次的，所以一组都没做才能换
    func canTime(_ i: Int) -> Bool { active.map { a in a.session.items.indices.contains(i) && a.session.items[i].done.isEmpty && ex(a.session.items[i].ex)?.seconds == false } ?? false }
    func setTimed(_ i: Int, _ on: Bool) {
        guard canTime(i), let a = active else { return }; let id = a.session.items[i].ex, was = on ? lastTimed(id) : last(id)
        alter(i) { l in l.timed = on ? true : nil; l.reps = was?.reps ?? (on ? 30 : 10); l.doing = l.reps; l.later = nil; l.warm = nil; l.warmed = nil; if on { l.fall = nil } }
    }
    // MARK: 递增：现在这组不变，后面每组加
    func climb(_ i: Int, add: Double, percent: Bool = false) {
        guard let a = active, a.session.items.indices.contains(i), let e = ex(a.session.items[i].ex) else { return }
        alter(i) { l in
            var last = l.kg, m: [Int: SetPlan] = [:]; guard l.done.count + 1 < l.sets else { return }
            for k in (l.done.count + 1)..<l.sets { let n = Double(k - l.done.count), w = max(last, self.fit(percent ? l.kg * pow(1 + add / 100, n) : l.kg + add * n, e)); m[k] = SetPlan(kg: w, reps: l.plan(k).reps); last = w }
            l.later = m
        }
    }
    // MARK: 递减：先排好，最后一组做完自己开始
    func setFall(_ i: Int, _ f: Fall?) { alter(i) { $0.fall = f } }
    func fallNow(_ l: ExLog, _ e: Exercise) -> SetPlan? {
        guard let f = l.fall, l.full, l.timed != true, !e.seconds, let s = l.done.last, (s.drops?.count ?? 0) < f.times else { return nil }
        let w = s.drops?.last?.kg ?? s.kg, x = w * (1 - Double(f.cut) / 100), g = e.gear == .barbell ? 2.5 : max(0.5, min(2.5, e.step)); guard w > 0 else { return nil }
        let k = data.weights(e).map { Engine.fitDown(x, $0) } ?? max(e.gear == .barbell ? data.settings.bar : g, (x / g + 0.0001).rounded(.down) * g)
        return k < w - 0.01 ? SetPlan(kg: k, reps: max(3, (s.drops?.last?.reps ?? s.reps) * 3 / 4)) : nil
    }
    func setTail(_ t: Tail?) { edit { $0.tail = t } }
}
