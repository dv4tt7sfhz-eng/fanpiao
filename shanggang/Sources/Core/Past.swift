import Foundation

// 1.11 以前的训练：改、补，练完把改动存进计划；不看星期几，按顺序轮着练
extension Engine {
    // 从头算一遍每次破了哪些纪录
    static func records(_ ss: [Session], _ find: (String) -> Exercise?) -> [UUID: [String]] {
        var kg: [String: Double] = [:], reps: [String: Int] = [:], out: [UUID: [String]] = [:]
        for s in ss.sorted(by: { $0.end < $1.end }) where s.run == nil {
            var hit: [String] = []
            for l in s.items where !l.done.isEmpty && l.timed != true {
                guard let e = find(l.ex), let b = kg[l.ex] else { continue }
                if e.gear == .body && l.top == 0 ? (b == 0 && l.topReps > reps[l.ex] ?? 0) : l.top > b + 0.001, !hit.contains(l.ex) { hit.append(l.ex) }
            }
            for l in s.items where !l.done.isEmpty && l.timed != true { kg[l.ex] = max(kg[l.ex] ?? 0, l.top); reps[l.ex] = max(reps[l.ex] ?? 0, l.topReps) }
            out[s.id] = hit
        }
        return out
    }
}
extension Store {
    // MARK: 改以前的、补忘了记的
    // 存一次训练：有就换掉，没有就按时间插进去。纪录全部重新算；要是某个动作最近一次就是它，下次的重量也重新算
    func keep(_ x: Session) {
        var s = x; s.items = s.items.filter { !$0.done.isEmpty }.map { var l = $0; l.later = nil; l.warm = nil; l.warmed = nil; return l }
        guard !s.items.isEmpty else { return }
        let old = data.sessions.first { $0.id == s.id }, lesson = old != nil && data.flow?.back?.id == s.id
        change { d in
            d.sessions.removeAll { $0.id == s.id }; let k = d.sessions.firstIndex { $0.end > s.end } ?? d.sessions.count; d.sessions.insert(s, at: k)
            let r = Engine.records(d.sessions, self.ex); for i in d.sessions.indices where d.sessions[i].run == nil { d.sessions[i].records = r[d.sessions[i].id] ?? [] }
        }
        if lesson { resettle(s.id, s.effort); return }
        let flow = data.flow != nil && Flow.isLesson(s.template)
        change { d in
            // 改以前碰过、改完没有了的动作，也要重新算
            for id in Set(s.items.map(\.ex) + (old?.items.map(\.ex) ?? [])) where !flow {
                guard let e = self.ex(id) else { continue }
                guard let l = d.sessions.last(where: { $0.items.contains { $0.ex == id && !$0.done.isEmpty } })?.items.last(where: { $0.ex == id && !$0.done.isEmpty }) else { d.next[id] = nil; d.note[id] = nil; d.fails[id] = nil; continue }
                let mine = s.items.contains { $0.id == l.id }, was = old?.items.contains { $0.ex == id } ?? false
                guard mine || was else { continue }
                let f = d.fails[id] ?? 0; guard let p = Engine.progress(l, e, fails: old == nil ? f : max(0, f - 1), bar: d.settings.bar, d.weights(e)) else { continue }
                let z = Engine.land(p.kg, from: l.top, d.weights(e)); d.next[id] = z.kg; d.fails[id] = p.fails; d.note[id] = z.note ?? p.note
            }
        }
    }
    // 补一次：按那天以前的重量填好，改完再存
    func blank(_ t: Template?, on d: Date) -> Session {
        let n = clock(), noon = Engine.cal.date(bySettingHour: 18, minute: 0, second: 0, of: d) ?? d, end = min(noon.addingTimeInterval(50 * 60), n)
        let before = data.sessions.filter { $0.end < end }.sorted { $0.end < $1.end }
        let its = (t.map { $0.items } ?? []).compactMap { i -> ExLog? in
            guard let e = ex(i.ex) else { return nil }
            let l = before.last { $0.items.contains { $0.ex == i.ex && !$0.done.isEmpty } }?.items.last { $0.ex == i.ex && !$0.done.isEmpty }, kg = l?.top ?? (before.isEmpty ? self.kg(i.ex) : Engine.fitDown(e.start, data.weights(e)))
            return ExLog(ex: i.ex, sets: i.sets, reps: i.reps, rest: i.rest, kg: kg, doing: i.reps, done: (0..<i.sets).map { _ in SetLog(kg: kg, reps: i.reps, at: end) })
        }
        let long = Double(max(20, Engine.minutes(t?.items ?? [], ex))) * 60, start = end.addingTimeInterval(-long)
        var s = Session(name: t?.name ?? "随便练", look: t?.look ?? "arm", template: t?.id, start: start, end: end, items: its)
        var k = 0; let all = max(1, s.setCount)
        for i in s.items.indices { for j in s.items[i].done.indices { k += 1; s.items[i].done[j].at = start.addingTimeInterval(long * Double(k) / Double(all)) } }
        return s
    }

    // MARK: 练完改计划
    struct Drift: Equatable { var id: String, name: String; var lines: [String]; var items: [PlanItem] }
    func drift(_ s: Session) -> Drift? {
        guard let i = s.template, !Flow.isLesson(i), data.avoid == nil, data.over[i] == nil, let t = template(i) else { return nil }
        let mine = s.items.filter { $0.lead != true && !$0.done.isEmpty }; guard !mine.isEmpty else { return nil }
        let left = Set((s.left ?? []).map(\.ex)), base = t.items.filter { ex($0.ex) != nil }
        var out: [PlanItem] = [], more: [String] = [], gone: [String] = [], sets: [String] = []
        for b in base {
            if let l = mine.first(where: { $0.ex == b.ex }) {
                var n = b; if l.full, l.sets != b.sets, l.sets == l.done.count { n.sets = l.sets; sets.append("\(ex(b.ex)!.name) \(b.sets) 组变 \(l.sets) 组") }; out.append(n)
            } else if left.contains(b.ex) { out.append(b) } else { gone.append(ex(b.ex)!.name) }
        }
        for (k, l) in mine.enumerated() where !base.contains(where: { $0.ex == l.ex }) {
            guard let e = ex(l.ex) else { continue }
            let n = PlanItem(ex: l.ex, sets: l.done.count, reps: l.reps, rest: l.rest), at = k > 0 ? out.firstIndex { $0.ex == mine[k - 1].ex }.map { $0 + 1 } : 0
            out.insert(n, at: min(at ?? out.count, out.count)); more.append(e.name)
        }
        var lines: [String] = []
        if !gone.isEmpty, gone.count == more.count { lines.append("\(gone.joined(separator: "、"))换成了\(more.joined(separator: "、"))") } else { if !more.isEmpty { lines.append("多了\(more.joined(separator: "、"))") }; if !gone.isEmpty { lines.append("没做\(gone.joined(separator: "、"))") } }
        lines += sets
        return lines.isEmpty || out.isEmpty ? nil : Drift(id: i, name: t.name, lines: lines, items: out)
    }
    func keep(_ x: Drift) { change { d in if let k = d.templates.firstIndex(where: { $0.id == x.id }) { d.templates[k].items = x.items } } }

    // MARK: 轮着练
    var turning: Bool { !(data.turn ?? []).isEmpty }
    // 现在轮到第几个
    var turnNow: Int { let n = data.turn?.count ?? 0; return n == 0 ? 0 : ((data.turnAt % n) + n) % n }
    func turnNext(_ k: Int = 0) -> Template? { guard let t = data.turn, !t.isEmpty else { return nil }; return template(t[(turnNow + k) % t.count]) }
    // 换成轮着练：每周的安排、会变的课表、多周计划都停掉，训练都还在
    func startTurn(_ ids: [String]) {
        let xs = ids.filter { template($0) != nil }; guard !xs.isEmpty else { return }
        if data.flow != nil { let old = data.templates.map(\.id); endFlow(); let map = Dictionary(zip(old, data.templates.map(\.id)), uniquingKeysWith: { a, _ in a }); return turnTo(xs.map { map[$0] ?? $0 }) }
        turnTo(xs)
    }
    private func turnTo(_ xs: [String]) {
        change { d in
            d.turn = xs; d.turnAt = 0; d.program = nil; d.over = [:]
            d.dates = d.dates.filter { k, _ in Self.date(k).map { Engine.days(self.clock(), $0) < 0 } ?? false }
        }
    }
    func stopTurn() { change { $0.turn = nil; $0.turnAt = 0 } }
    func skipTurn() { change { $0.turnAt = (self.turnNow + 1) % max(1, $0.turn?.count ?? 1) } }
}
