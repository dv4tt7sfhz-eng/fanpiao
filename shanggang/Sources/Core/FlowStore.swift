import Foundation

// 会变的课表：存的数据怎么跟着变
extension Store {
    var lessons: [Template] { data.templates.filter { Flow.isLesson($0.id) }.sorted { (Int($0.id.dropFirst(5)) ?? 0) < (Int($1.id.dropFirst(5)) ?? 0) } }
    var flow: Flow? { data.flow.flatMap { f in data.templates.contains { Flow.isLesson($0.id) } ? f : nil } }
    func kind(_ id: String) -> Flow.Kind { let k = Int(id.dropFirst(5)) ?? 0, ks = data.flow?.kinds ?? []; return ks.indices.contains(k) ? ks[k] : .full }
    static func monday(_ d: Date) -> Date { Engine.cal.date(byAdding: .day, value: -Engine.weekday(d), to: d) ?? d }

    // 一次多久，算上热身
    func mins(_ xs: [PlanItem]) -> Int {
        let logs = xs.map { ExLog(ex: $0.ex, sets: $0.sets, reps: $0.reps, rest: $0.rest, kg: kg($0.ex), doing: $0.reps) }
        var warm = 0.0
        for i in logs.indices { for w in warms(logs, i) ?? [] { warm += Double(w.reps) * 3 + 40 } }
        return max(5, Int(((Engine.seconds(xs, ex) + warm) / 300).rounded()) * 5)
    }

    // MARK: 排一份
    // 只算给人看，不存
    func draft(days: Int, minutes: Int, place: Place, level: Int) -> [Template] {
        let ls = Flow.plan(days: days, place: place, level: level)
        return ls.enumerated().map { k, l in
            var xs = l.items.compactMap { id, n -> PlanItem? in
                guard let e = ex(id) else { return nil }
                let big = Engine.isBig(e), b = Engine.band(e), have = data.flow?.aim[id].map { min(b.upperBound, max(b.lowerBound, $0)) }
                let sets = level == 0 && !big ? max(2, n - 1) : level == 2 && (big || place == .body) ? min(4, n + 1) : n
                return PlanItem(ex: id, sets: sets, reps: have ?? b.lowerBound, rest: big ? 90 : e.seconds ? 45 : 60)
            }
            // 时间长一点的多做几组，短的砍掉小动作
            if minutes >= 60 { for i in xs.indices where xs[i].sets < 4 && mins(xs) + 5 <= minutes - 5 { xs[i].sets += 1 } }
            var o = Over(until: "", items: xs); Engine.cut(&o, to: minutes, later: [], minutes: mins, ex)
            return Template(id: Flow.prefix + "\(k)", name: l.name, look: l.look, items: o.items)
        }
    }
    func begin(days: Int, minutes: Int, place: Place, level: Int) {
        let ls = draft(days: days, minutes: minutes, place: place, level: level), kinds = Flow.plan(days: days, place: place, level: level).map(\.kind), slots = Flow.slots[days] ?? [0, 1, 3, 5]
        let now = clock(), t = today, w = week(0)
        change { d in
            var f = Flow(); f.days = days; f.minutes = minutes; f.place = place; f.level = level; f.kinds = kinds
            f.aim = d.flow?.aim ?? [:]; f.born = Self.key(now); f.week = Self.key(Self.monday(now)); f.sets = [ls.reduce(0) { $0 + $1.items.reduce(0) { $0 + $1.sets } }]
            // 这周已经过去的几天照旧，不然看起来像没练
            for k in 0..<t { let key = Self.key(w[k]); if d.dates[key] == nil { d.dates[key] = d.week[k] ?? "rest" } }
            let gone = Set(d.templates.filter { Flow.isLesson($0.id) }.map(\.id)); for (k, v) in d.dates where gone.contains(v) { d.dates[k] = "rest" }
            d.dates = d.dates.filter { k, _ in Self.date(k).map { Engine.days(now, $0) < 0 } ?? false }
            d.templates.removeAll { Flow.isLesson($0.id) }; d.templates.insert(contentsOf: ls, at: 0)
            d.week = (0..<7).map { i in slots.firstIndex(of: i).map { ls[$0].id } }
            d.program = nil; d.over = [:]; d.flow = f; d.turn = nil; d.turnAt = 0
        }
        roll()
    }
    // 不用会变的课表了：课还留着，只是不再自己变
    func endFlow() {
        change { d in
            d.flow = nil; d.over = [:]
            var new: [String: String] = [:]
            for k in d.templates.indices where Flow.isLesson(d.templates[k].id) { let id = "my-\(UUID().uuidString.prefix(8))"; new[d.templates[k].id] = id; d.templates[k].id = id }
            d.week = d.week.map { $0.map { new[$0] ?? $0 } }; d.dates = d.dates.mapValues { new[$0] ?? $0 }
        }
    }

    // MARK: 每天看一遍：换周、没来的往后挪
    func roll() {
        guard data.flow != nil, data.active == nil, !lessons.isEmpty else { return }
        let key = Self.key(clock()), mon = Self.monday(clock())
        if data.flow!.week != Self.key(mon) { turn(mon) }
        if let b = data.flow!.before, b.day != key { change { $0.flow!.before = nil; $0.flow!.hold = "" } }       // 「照原来的」只管那一天，没来的那次也不再补
        if data.over.contains(where: { $0.value.until < key }) { change { d in d.over = d.over.filter { $0.value.until >= key } } }
        shift()
    }
    private func did(_ id: String, _ days: [Date]) -> Bool { data.sessions.contains { s in s.template == id && days.contains { Engine.cal.isDate(s.end, inSameDayAs: $0) } } }
    private func total(_ ls: [Template]) -> Int { ls.reduce(0) { $0 + $1.items.reduce(0) { $0 + $1.sets } } }
    // 新的一周
    private func turn(_ mon: Date) {
        guard var f = data.flow else { return }
        let now = clock(), mk = Self.key(mon), n = Self.date(f.week).map { Engine.days($0, mon) / 7 } ?? 0
        defer { change { $0.flow = f } }
        f.week = mk; f.mine = []; f.from = [:]; f.lost = []; f.hold = ""; f.before = nil; f.rest = ""; f.grew = 0; f.away = 0
        let was = f.light; f.light = false
        guard n > 0 else { return }            // 手机时间往回调过，不动
        var ls = lessons
        let old = (0..<7).compactMap { Engine.cal.date(byAdding: .day, value: $0 - 7 * n, to: mon) }
        let all = ls.allSatisfy { did($0.id, old) }
        let mine = data.sessions.filter { Flow.isLesson($0.template) }, gone = mine.last.map { Engine.days($0.end, now) } ?? 0
        let bad = f.bad.values.filter { k in Self.date(k).map { Engine.days($0, now) <= 10 } ?? false }.count
        let hard = mine.suffix(3).filter { $0.effort == 4 && Engine.days($0.end, now) <= 10 }.count == 3
        var over: [String: Over] = [:], next = data.next, note = data.note
        if gone >= 21 {
            // 歇了三周以上：先轻一成，回来得很快
            f.away = gone / 7
            for e in Set(ls.flatMap { $0.items.map(\.ex) }).compactMap(ex) where e.gear != .body {
                guard let k = next[e.id], k > 0 else { continue }
                let g = e.gear == .barbell ? 2.5 : max(1, e.step), low = e.gear == .barbell ? data.settings.bar : e.step
                next[e.id] = max(low, (k * 0.9 / g).rounded(.down) * g); f.aim[e.id] = Engine.band(e).lowerBound; note[e.id] = "歇了 \(f.away) 周，先轻一点"
            }
            for i in ls.indices { for k in ls[i].items.indices { if let a = f.aim[ls[i].items[k].ex] { ls[i].items[k].reps = a } } }
        } else if !was, bad >= 3 || hard {
            // 好几个动作一起退步，或者连着三次拼尽全力：这周轻一点
            f.light = true; f.bad = [:]
            let sun = Self.key(Engine.cal.date(byAdding: .day, value: 6, to: mon) ?? mon)
            for l in ls { var o = Over(until: sun, items: l.items); for k in o.items.indices where o.items[k].sets > 2 { o.items[k].sets -= 1 }; over[l.id] = o }
        } else if n == 1, all, !was {
            let r = Engine.grow(ls, level: f.level, limit: { t in self.mins(t.items) <= f.minutes + 2 && t.items.reduce(0) { $0 + $1.sets } <= 22 && Engine.volume(t.items.map { ($0.ex, $0.sets) }, self.ex).allSatisfy { $0.value <= 11 } }, ex)
            ls = r.lessons; f.grew = r.added
        }
        // 重量上去以后热身会变长：超过说好的时间就减几组
        for i in ls.indices where mins(ls[i].items) > f.minutes + 5 {
            var o = Over(until: "", items: ls[i].items); Engine.cut(&o, to: f.minutes + 5, later: [], minutes: mins, ex); f.grew = max(0, f.grew - ls[i].items.reduce(0) { $0 + $1.sets } + o.items.reduce(0) { $0 + $1.sets }); ls[i].items = o.items
        }
        let sum = f.light ? over.values.reduce(0) { $0 + $1.items.reduce(0) { $0 + $1.sets } } : total(ls)
        f.sets += Array(repeating: f.sets.last ?? sum, count: min(52, n - 1)) + [sum]
        change { d in
            for l in ls { if let k = d.templates.firstIndex(where: { $0.id == l.id }) { d.templates[k].items = l.items } }
            d.over = over; d.next = next; d.note = note
        }
    }
    // 没来的往后挪；提前练掉的，后面那天就空出来
    private func shift() {
        guard let f = data.flow, f.hold != f.week else { return }
        let w = week(0), t = today, now = clock(), ids = lessons.map(\.id), keys = w.map(Self.key)
        func lesson(_ k: Int) -> String? { plan(on: w[k]).flatMap { ids.contains($0.id) ? $0.id : nil } }
        var done: [String: Int] = [:], cur: [String: Int] = [:], was: [String: Int] = [:]
        for k in 0...t { for s in data.sessions where Engine.cal.isDate(s.end, inSameDayAs: w[k]) { if let i = s.template, ids.contains(i) { done[i] = k } } }
        for k in t..<7 { if let i = lesson(k), cur[i] == nil { cur[i] = k } }
        for k in 0..<t where keys[k] >= f.born { if let i = lesson(k), was[i] == nil { was[i] = k } }
        let left = ids.filter { done[$0] == nil && (cur[$0] != nil || was[$0] != nil) && !f.lost.contains($0) }.sorted { min(was[$0] ?? 9, cur[$0] ?? 9) < min(was[$1] ?? 9, cur[$1] ?? 9) }
        let busy = data.sessions.contains { $0.run == nil && Engine.cal.isDate($0.end, inSameDayAs: now) } || f.rest == keys[t]
        let taken = Set((t..<7).filter { k in data.dates[keys[k]].map { !f.mine.contains(keys[k]) && !ids.contains($0) } ?? false })      // 用户自己改过的日子不动
        let first = f.born > keys[0] && f.born <= keys[6] && f.sets.count == 1           // 第一周从半中间开始
        let need = left.contains { cur[$0] == nil } || done.keys.contains { i in cur[i].map { $0 > (done[i] ?? 0) } ?? false } || (busy && left.contains { cur[$0] == t }) || (first && f.mine.isEmpty && t > 0 && done.isEmpty && f.from.isEmpty)
        guard need else { return }
        let free = (t..<7).filter { !taken.contains($0) && !(busy && $0 == t) }
        let start = first && was.isEmpty && done.isEmpty
        let list = start ? ids : left
        let monday = data.week[0].flatMap { ids.contains($0) ? $0 : nil }, limit = f.days >= 5 ? 3 : 2
        var best: (cost: Int, days: [Int])?
        for n in stride(from: min(list.count, free.count), through: 0, by: -1) {
            for c in Self.choose(free, n) {
                let at = Array(zip(list.prefix(n), c)), all = at.map { ($0.0, $0.1) } + done.map { ($0.key, $0.value) }
                var ok = true, cost = 0
                for i in all.indices { for j in all.indices where j > i { if abs(all[i].1 - all[j].1) < 2, Flow.clash(kind(all[i].0), kind(all[j].0)) { ok = false } } }
                guard ok else { continue }
                for (i, d) in at { cost += start ? d - t : abs(d - max(t, cur[i] ?? t)); if let monday, d == 6, Flow.clash(kind(i), kind(monday)) { cost += 5 } }
                var run = 0; let days = Set(all.map(\.1)).union(monday == nil ? [] : [7]); for k in 0...7 { run = days.contains(k) ? run + 1 : 0; if run > limit { cost += 6 } }
                if best == nil || cost < best!.cost { best = (cost, c) }
            }
            if best != nil { break }
        }
        let c = best?.days ?? [], at = Dictionary(uniqueKeysWithValues: zip(list.prefix(c.count), c).map { ($0.1, $0.0) })
        change { d in
            guard var f = d.flow else { return }
            for k in t..<7 where !taken.contains(k) {
                let base = d.week[k], x = at[k], key = keys[k]
                if k == t, x == nil, done.values.contains(t) || busy { if f.rest != key { continue } }       // 今天练过了就不改今天
                if x == base || (x == nil && !(base.map(ids.contains) ?? false)) { if f.mine.contains(key) || d.dates[key].map(ids.contains) ?? false { d.dates[key] = nil }; f.mine.removeAll { $0 == key } }
                else { d.dates[key] = x ?? "rest"; if !f.mine.contains(key) { f.mine.append(key) } }
            }
            if !start {
                for (k, i) in at { let o = was[i] ?? cur[i] ?? k; if f.from[i] == nil, o != k { f.from[i] = keys[o] }; if f.from[i] == keys[k] { f.from[i] = nil } }
                for i in list.dropFirst(c.count) { f.lost.append(i); f.from[i] = nil }
            }
            d.flow = f
        }
    }
    private static func choose(_ xs: [Int], _ n: Int) -> [[Int]] {
        guard n > 0 else { return [[]] }; guard xs.count >= n else { return [] }
        return xs.indices.flatMap { i in choose(Array(xs[(i + 1)...]), n - 1).map { [xs[i]] + $0 } }
    }
    // 今天不练了：往后挪
    func skipToday() {
        if data.flow != nil, case .t(let t)? = todayPlan, Flow.isLesson(t.id) { let k = Self.key(clock()); change { $0.flow?.rest = k; $0.flow?.hold = ""; $0.over[t.id] = nil }; roll() } else { set(nil, on: clock()) }
    }

    // MARK: 练完
    // 没睡够，或者说过今天很累：少做一两次也算完成
    func short(_ d: Date) -> Double? { slept(on: d).flatMap { $0.hours > 0 && $0.hours < 6 ? $0.hours : nil } }
    var plain: Bool { data.flow?.before?.day == Self.key(clock()) }
    func loose(_ id: String?) -> Bool { !plain && (short(clock()) != nil || (id.flatMap { data.over[$0] }?.loose ?? false)) }
    static func settle(_ d: inout AppData, _ s: Session, loose: Bool, effort: Int?, _ find: (String) -> Exercise?) {
        guard var f = d.flow else { return }
        let old = d.sessions.filter { $0.id != s.id && $0.end <= s.end }
        for l in s.items {
            guard let e = find(l.ex) else { continue }
            let last = old.last { $0.items.contains { $0.ex == l.ex && !$0.done.isEmpty } }?.items.last { $0.ex == l.ex && !$0.done.isEmpty }
            let avg = last.flatMap { x in abs(x.top - l.top) < 0.01 ? Double(x.done.reduce(0) { $0 + $1.reps }) / Double(x.done.count) : nil }
            guard let c = Engine.climb(l, e, slip: f.slip[l.ex] ?? 0, last: avg, loose: loose, effort: effort, bar: d.settings.bar) else { continue }
            if c.kind == .down || c.slip > (f.slip[l.ex] ?? 0) { f.bad[l.ex] = key(s.end) } else if c.kind == .up || c.kind == .rep { f.bad[l.ex] = nil }
            let z = Engine.land(c.kg, from: l.top, d.weights(e)); d.next[l.ex] = z.kg; d.note[l.ex] = z.note ?? c.note; d.fails[l.ex] = 0; f.aim[l.ex] = c.aim; f.slip[l.ex] = c.slip
            for i in d.templates.indices where Flow.isLesson(d.templates[i].id) { for k in d.templates[i].items.indices where d.templates[i].items[k].ex == l.ex { d.templates[i].items[k].reps = c.aim } }
        }
        d.flow = f
    }
    // 说了感觉怎么样：从练完以前的数字重新算一遍
    func resettle(_ id: UUID, _ effort: Int?) {
        guard let b = data.flow?.back, b.id == id, let s = data.sessions.first(where: { $0.id == id }) else { return }
        change { d in
            for l in s.items { d.next[l.ex] = b.next[l.ex]; d.note[l.ex] = b.note[l.ex]; d.flow?.aim[l.ex] = b.aim[l.ex]; d.flow?.slip[l.ex] = b.slip[l.ex] }
            Self.settle(&d, s, loose: b.loose, effort: effort, self.ex)
        }
    }

    // MARK: 照原来的
    func keepOriginal() {
        guard let f = data.flow, f.before == nil else { return }
        let key = Self.key(clock())
        let b = Flow.Before(day: key, dates: data.dates, mine: f.mine, from: f.from, next: data.next, note: data.note, aim: f.aim, lessons: lessons, lost: f.lost, over: data.over)
        change { d in
            for k in f.mine where k >= key { d.dates[k] = nil }
            d.flow!.mine = []; d.flow!.from = [:]; d.flow!.hold = f.week; d.flow!.before = b; d.over = d.over.filter { $0.value.said.isEmpty && $0.value.was.isEmpty && f.light }
        }
        let gone = week(0).prefix(today).compactMap { d -> String? in guard Self.key(d) >= f.born, let i = plan(on: d)?.id, Flow.isLesson(i), !did(i, week(0)) else { return nil }; return i }
        change { d in for i in gone where !d.flow!.lost.contains(i) { d.flow!.lost.append(i) } }
        // 今天的数字和上次一样
        guard case .t(let t)? = todayPlan, Flow.isLesson(t.id) else { return }
        let old = Dictionary(t.items.map { ($0.ex, self.was($0, t.id)) }, uniquingKeysWith: { a, _ in a })
        change { d in
            guard let i = d.templates.firstIndex(where: { $0.id == t.id }) else { return }
            for k in d.templates[i].items.indices { let x = d.templates[i].items[k].ex; guard let w = old[x] ?? nil else { continue }
                d.next[x] = w.kg; d.note[x] = nil; d.templates[i].items[k].reps = w.reps; if let s = w.sets { d.templates[i].items[k].sets = s } }
        }
    }
    func undoOriginal() {
        guard let b = data.flow?.before else { return }
        change { d in
            d.dates = b.dates; d.next = b.next; d.note = b.note; d.over = b.over
            for l in b.lessons { if let i = d.templates.firstIndex(where: { $0.id == l.id }) { d.templates[i] = l } }
            d.flow!.mine = b.mine; d.flow!.from = b.from; d.flow!.lost = b.lost; d.flow!.aim = b.aim; d.flow!.hold = ""; d.flow!.before = nil
        }
        roll()
    }

    // MARK: 给人看改了什么
    // 上次做这个动作：多重、打算几次、这节课里几组
    func was(_ i: PlanItem, _ lesson: String) -> (kg: Double, reps: Int, sets: Int?)? {
        guard let l = last(i.ex) else { return nil }
        let same = data.sessions.last { $0.template == lesson && $0.items.contains { $0.ex == i.ex } }?.items.last { $0.ex == i.ex }
        return (l.top, l.reps, same?.sets)
    }
    struct Shift: Identifiable, Hashable { var id: String, why: String; var old: String? = nil; var new: String }
    // 这周哪几天没来
    var missed: [Date] {
        guard let f = flow else { return [] }
return week(0).prefix(today).filter { d in Self.key(d) >= f.born && Flow.isLesson(plan(on: d)?.id) && finished(on: d).map { $0.run != nil } ?? true }
    }
    // 从哪天挪到哪天，画箭头用：周几 → 周几
    var arcs: [(from: Int, to: Int)] {
        guard let f = flow else { return [] }
        let w = week(0), keys = w.map(Self.key)
        return f.from.compactMap { i, k -> (from: Int, to: Int)? in
            guard let a = keys.firstIndex(of: k) else { return nil }
            let b = w.indices.first { x in (x <= today && data.sessions.contains { $0.template == i && Engine.cal.isDate($0.end, inSameDayAs: w[x]) }) } ?? w.indices.first { $0 >= today && plan(on: w[$0])?.id == i }
            return b.flatMap { $0 == a ? nil : (a, $0) }
        }.sorted { $0.from < $1.from }
    }
    func dayName(_ d: Date) -> String { let n = Engine.days(clock(), d); return n == 0 ? "今天" : n == 1 ? "明天" : Engine.dayNames[Engine.weekday(d)] }
    var shifts: [Shift] {
        guard let f = flow, f.before == nil else { return [] }
        var out: [Shift] = []
        let m = missed, moving = arcs.filter { $0.to >= today }
        if !m.isEmpty, !moving.isEmpty || !f.lost.isEmpty {
            let why = m.map { Engine.dayNames[Engine.weekday($0)] }.joined(separator: "、") + "没来"
            let go = moving.count == 0 ? "不用补，接着往下练" : moving.count == 1 ? "挪到\(dayName(week(0)[moving[0].to]))" : "后面\(Engine.cn(moving.count))次都往后挪"
            out.append(.init(id: "miss", why: why, new: go + (moving.isEmpty || f.lost.isEmpty ? "" : "，少 \(f.lost.count) 次")))
        } else if f.rest >= f.week, !moving.isEmpty { out.append(.init(id: "rest", why: "\(Self.date(f.rest).map { dayName($0) } ?? "那天")说不练", new: "往后挪了")) }
        if f.away > 0 { out.append(.init(id: "away", why: "歇了\(Engine.cn(f.away))周", new: "先轻一点，很快就回来")) }
        if f.light { out.append(.init(id: "light", why: "上周练得太累", new: "这周每个动作少 1 组")) }
        guard todayDone == nil, case .t(let t)? = todayPlan, Flow.isLesson(t.id) else { return out }
        if let h = short(clock()) { out.append(.init(id: "sleep", why: "昨晚睡 \(Vital.hours(h))", new: "少做一两次也算完成")) }
        let xs = items(t)
        if let o = data.over[t.id], !o.said.isEmpty { out.append(.init(id: "said", why: o.said, new: "改成 \(xs.count) 个动作，\(mins(xs)) 分钟")) }
        var up: [(Exercise, Double, Double)] = [], down: [(Exercise, Double, Double)] = [], more = 0
        for i in xs { guard let e = ex(i.ex), let w = was(i, t.id) else { continue }; let k = kg(i.ex); if k > w.kg + 0.01 { up.append((e, w.kg, k)) } else if k < w.kg - 0.01 { down.append((e, w.kg, k)) } else if i.reps > w.reps { more += 1 } }
        if let u = up.first { out.append(up.count == 1 ? .init(id: "up", why: "\(u.0.name)上次全做满", old: u.1 > 0 ? Engine.num(u.1) : nil, new: "加到 \(Engine.num(u.2)) 公斤") : .init(id: "up", why: "\(up.count) 个动作上次全做满", new: "都加重，\(u.0.name) \(Engine.num(u.2)) 公斤")) }
        if f.away == 0, let u = down.first { out.append(.init(id: "down", why: "\(u.0.name)连着退步", old: Engine.num(u.1), new: "退到 \(Engine.num(u.2)) 公斤")) }
        if more > 0 { out.append(.init(id: "more", why: up.isEmpty ? "上次做得到" : "还没到加重的", new: "\(more) 个动作多做 1 次")) }
        if f.grew > 0, !lessons.contains(where: { did($0.id, Array(week(0).prefix(today + 1))) }) { out.append(.init(id: "grew", why: "上周全练完了", new: "这周一共多 \(f.grew) 组")) }
        return Array(out.prefix(3))
    }

    // MARK: 这周练够了没有
    // want：这周排了多少。没用会变的课表，就按一般建议的一周 8 到 12 组
    var weekly: [(name: String, done: Double, want: Double)] {
        let w = week(0), ss = data.sessions.filter { s in w.contains { Engine.cal.isDate(s.end, inSameDayAs: $0) } }
        let did = Engine.volume(ss.flatMap { $0.items.map { ($0.ex, $0.done.count) } }, ex), plan = flow == nil ? nil : Engine.volume(lessons.flatMap { l in (data.over[l.id].map { $0.said.isEmpty ? $0.items : l.items } ?? l.items).map { ($0.ex, $0.sets) } }, ex)
        // 这份课表练不到的（比如没有杠铃练不了小腿），也没练过，就不列出来
        return Engine.zones.indices.compactMap { i in let a = Engine.zone(i, did), b = plan.map { Engine.zone(i, $0) } ?? Engine.goal(i, level: 1); return a + b == 0 ? nil : (Engine.zones[i].name, a, max(1, b)) }
    }
    // 每一周：排了几组，做了几组。从用课表的第一周到这周
    var weeklySets: [(plan: Int, done: Int)] {
        guard let f = flow else { return [] }
        return f.sets.enumerated().map { i, n in
            let w = week(i - f.sets.count + 1); return (n, data.sessions.filter { s in s.run == nil && w.contains { Engine.cal.isDate(s.end, inSameDayAs: $0) } }.reduce(0) { $0 + $1.setCount })
        }
    }
    // 这周要练几天：没来的不算
    var weekCount: Int {
        guard flow != nil else { return trainingDays }
        return week(0).enumerated().filter { k, d in k < today ? finished(on: d) != nil : plan(on: d) != nil || finished(on: d) != nil }.count
    }

    // MARK: 改今天这一次
    // 改以前的样子：轻一周的、跟别的课换过动作的也算
    func base(_ t: Template) -> [PlanItem] { let o = data.over[t.id].flatMap { $0.said.isEmpty && $0.until >= Self.key(clock()) ? $0.items : nil }; return Engine.avoid((o ?? t.items).filter { ex($0.ex) != nil }, data.avoid, all: exercises) }
    func fit(_ t: Template, _ a: Ask) -> (over: Over, swap: (id: String, items: [PlanItem])?) {
        let w = week(0), base = base(t)
        let later: [Engine.Later] = (today + 1..<7).compactMap { k in guard case .t(let x)? = plan(on: w[k]), x.id != t.id else { return nil }; return .init(id: x.id, day: Engine.dayNames[k], away: k - today, items: items(x)) }
        var r = Engine.fit(base, a, later: later, all: exercises, minutes: mins, ex)
        r.over.until = Self.key(clock()); return r
    }
    func use(_ t: Template, _ o: Over, _ swap: (id: String, items: [PlanItem])?) {
        let sun = Self.key(week(0)[6])
        var o = o; o.pair = swap?.id; dropOver(t.id)
        change { d in d.over[t.id] = o; if let s = swap { var x = d.over[s.id] ?? Over(until: sun, items: s.items); x.items = s.items; x.until = sun; d.over[s.id] = x } }
    }
    // 不改了，照原来的。轻一周的那份不算
    func dropOver(_ id: String) {
        guard let o = data.over[id], !o.said.isEmpty else { return }
        change { d in d.over[id] = nil; if let p = o.pair { d.over[p] = nil } }
    }
    // 这套训练下一次在哪天
    func nextDate(_ id: String) -> Date? { (1...21).compactMap { Engine.cal.date(byAdding: .day, value: $0, to: clock()) }.first { plan(on: $0)?.id == id } }

    // MARK: 截图和测试用：一个人用会变的课表练了三周多，周二没来
    static func demoFlow(now: Date) -> Store {
        let s = Store.demo(now: now), c = Engine.cal
        s.change { $0.sessions = []; $0.next = [:]; $0.note = [:]; $0.fails = [:] }
        var t = c.date(bySettingHour: 8, minute: 0, second: 0, of: c.date(byAdding: .day, value: -(Engine.weekday(now) + 21), to: now)!)!
        s.clock = { t }
        let kg: [String: Double] = ["squat": 57.5, "rdl": 47.5, "hipthrust": 65, "legext": 30, "legcurl": 25, "bulgarian": 11, "calf": 40, "bench": 45, "dbbench": 20, "fly": 7, "pulldown": 40, "row": 40, "dbrow": 20, "dbpress": 13, "lateral": 5, "hammer": 9, "overhead": 11, "pushdown": 17.5]
        var one: [String: Double] = ["squat": 84.5, "rdl": 66, "hipthrust": 92, "legext": 44, "legcurl": 37, "bulgarian": 16.5, "calf": 61, "bench": 62, "dbbench": 27.4, "fly": 11, "pulldown": 56, "row": 56, "dbrow": 27.4, "dbpress": 17.8, "lateral": 8.4, "hammer": 13.6, "overhead": 17, "pushdown": 27.5]
        s.change { $0.next = kg }
        s.begin(days: 4, minutes: 45, place: .gym, level: 1)
        while Engine.days(t, now) > 0 {
            let ago = Engine.days(t, now)
            if ago > 2 { s.roll() }                 // 周二没来，周三也没打开
            if ago > 2, case .t(let x)? = s.todayPlan, Flow.isLesson(x.id) {
                let morning = t; t = c.date(bySettingHour: 19, minute: 5, second: 0, of: t)!
                s.start(x); s.edit { for i in $0.session.items.indices { $0.session.items[i].warm = nil } }
                for i in s.active!.session.items.indices {
                    s.go(i); let l = s.active!.session.items[i], e = s.ex(l.ex)!
                    let can = one[l.ex].map { 30 * ($0 / max(1, l.kg) - 1) - 1.5 } ?? Double(l.reps) + (l.ex == "legraise" ? 1 : 1.3)
                    if one[l.ex] != nil { one[l.ex]! *= 1.012 }
                    for k in 0..<l.sets { t += Double(l.rest + 34); let r = max(3, min(l.reps + (l.reps < Engine.peak(e, kg: l.kg) ? 1 : 0), Int(can - 0.35 * Double(k)))); s.edit { $0.session.items[i].doing = r }; s.logSet(work: true); s.endRest() }
                }
                if let x = s.finish() { s.setEffort(x.id, 2) }
                t = morning
            }
            t = c.date(byAdding: .day, value: 1, to: t)!
        }
        s.change { $0.health[Store.key(now)]?["sleep"] = 5 + 1 / 3.0; $0.health[Store.key(now)]?["bed"] = 90; $0.health[Store.key(now)]?["wake"] = 410 }
        s.clock = { now }; s.roll(); return s
    }
}
