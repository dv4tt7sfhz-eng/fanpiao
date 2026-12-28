import Foundation
import Observation

// 安排在某一天的：一套训练，或者一节有氧课
enum Planned: Hashable {
    case t(Template), c(Course)
    var id: String { switch self { case .t(let t): t.id; case .c(let c): c.id } }
    var name: String { switch self { case .t(let t): t.name; case .c(let c): c.name } }
    var look: String { switch self { case .t(let t): t.look; case .c(let c): c.photo } }
}

// 上杠：所有数据都存在手机里的一个文件，改了就存。
@Observable final class Store {
    static var shared: Store?                      // Siri 和快捷指令用
    private(set) var data: AppData
    @ObservationIgnored private let file: URL?
    @ObservationIgnored var clock: () -> Date = { Date() }
    @ObservationIgnored private(set) var broken = false
    @ObservationIgnored var changed: (() -> Void)?       // 改了数据：小组件和手表也要跟着变

    init(file: URL?) {
        self.file = file
        guard let file, let d = try? Data(contentsOf: file) else { data = AppData(); return }
        if let v = try? Self.decoder.decode(AppData.self, from: d) { data = v; return }
        // 读不出来：先把坏文件留一份，不直接盖掉
        broken = true
        try? FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent().appendingPathComponent("读不出来-\(Int(Date().timeIntervalSince1970)).json"))
        data = AppData()
    }
    static let decoder: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970; return d }()
    static let encoder: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970; e.outputFormatting = [.sortedKeys]; return e }()

    // 先改副本再放回去：改的时候还要读别的数据，直接改会闪退
    private(set) var rev = 0              // 改过几次：撤回以前看看有没有再改别的
    func change(_ f: (inout AppData) -> Void) { var d = data; f(&d); data = d; rev += 1; save() }
    func save() {
        changed?()
        guard let file, let d = try? Self.encoder.encode(data) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? d.write(to: file, options: .atomic)
    }
    func export() -> Data { (try? Self.encoder.encode(data)) ?? Data() }
    func restore(_ d: Data) -> Bool {
        guard let v = try? Self.decoder.decode(AppData.self, from: d), v.week.count == 7 else { return false }
        data = v; save(); return true
    }
    func wipe() { data = AppData(); data.entered = true; save() }

    // MARK: 动作和训练
    var exercises: [Exercise] { Catalog.all + data.custom }
    func ex(_ id: String) -> Exercise? { Catalog.map[id] ?? data.custom.first { $0.id == id } }
    func template(_ id: String?) -> Template? { id.flatMap { i in data.templates.first { $0.id == i } } }
    func items(_ t: Template) -> [PlanItem] {
        // 只改了这一次的先用改过的
        let mine = data.over[t.id].flatMap { $0.until >= Self.key(clock()) ? $0.items : nil } ?? t.items
        let x = Engine.avoid(mine.filter { ex($0.ex) != nil }, data.avoid, all: exercises)
        return x.map(\.id) == mine.map(\.id) ? x : x.map { var i = $0; i.link = nil; return i }      // 换掉过动作，超级组就拆开
    }
    func minutes(_ t: Template) -> Int { mins(items(t)) }       // 算上热身
    func kg(_ id: String) -> Double { let k = data.next[id] ?? ex(id)?.start ?? 0; return ex(id).map { Engine.fitDown(k, data.weights($0)) } ?? k }
    func setKg(_ id: String, _ v: Double) { change { $0.next[id] = max(0, v); $0.note[id] = nil } }

    var today: Int { Engine.weekday(clock()) }
    // MARK: 哪天做什么：先看这一天有没有单独改过，再看每周的安排
    static func key(_ d: Date) -> String { let c = Engine.cal.dateComponents([.year, .month, .day], from: d); return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0) }
    func planned(_ id: String?) -> Planned? {
        guard let id else { return nil }
        if let t = template(id) { return .t(t) }
        if let c = Cardio.map[id] { return .c(c) }
        return Market.map[id].map { .t(Template(id: $0.id, name: $0.name, look: $0.photo, items: $0.items)) }
    }
    func plan(on d: Date) -> Planned? {
        if let x = data.dates[Self.key(d)] { return planned(x) }
        // 轮着练：只有今天说得准，以后哪天来都是练下一个
        if turning { guard Engine.days(clock(), d) == 0 else { return nil }; if let s = data.sessions.last(where: { $0.run == nil && Engine.cal.isDate($0.end, inSameDayAs: d) && data.turn!.contains($0.template ?? "") }), let t = template(s.template) { return .t(t) }; return turnNext().map { .t($0) } }
        return planned(data.week[Engine.weekday(d)])
    }
    func changed(on d: Date) -> Bool { data.dates[Self.key(d)] != nil }
    func set(_ id: String?, on d: Date) { let k = Self.key(d); change { $0.dates[k] = id ?? "rest"; $0.flow?.mine.removeAll { $0 == k } } }
    func set(_ id: String?, every wd: Int) {
        change { x in x.week[wd] = id
            // 每周都改了，这周以后单独改过的同一天就跟着走
            x.dates = x.dates.filter { k, _ in guard let d = Self.date(k) else { return false }; return !(Engine.weekday(d) == wd && Engine.days(self.clock(), d) >= 0) } }
    }
    func unset(on d: Date) { let k = Self.key(d); change { $0.dates[k] = nil; $0.flow?.mine.removeAll { $0 == k } } }
    static func date(_ k: String) -> Date? { let p = k.split(separator: "-").compactMap { Int($0) }; return p.count == 3 ? Engine.cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) : nil }
    // 第几周的七天（0 是这周）
    func week(_ off: Int) -> [Date] { (0..<7).map { Engine.cal.date(byAdding: .day, value: $0 - today + off * 7, to: clock()) ?? clock() } }

    var todayPlan: Planned? { plan(on: clock()) }
    var trainingDays: Int { turning ? max(1, moved) : week(0).filter { plan(on: $0) != nil }.count }
    // 这一天练完了什么：先看力量，没有再看有氧
    func finished(on d: Date) -> Session? {
        let s = data.sessions.filter { Engine.cal.isDate($0.end, inSameDayAs: d) }
        return s.filter { $0.run == nil }.max { $0.end < $1.end } ?? s.max { $0.end < $1.end }
    }
    // 今天该做的做完没有：安排的是力量，光跑步不算
    var todayDone: Session? {
        guard let s = finished(on: clock()) else { return nil }
        if case .t = todayPlan, s.run != nil { return nil }
        return s
    }
    // 今天以后的几个训练日
    func upcoming(_ n: Int) -> [(date: Date, p: Planned)] {
        if turning { let k = todayDone == nil ? 1 : 0; return (0..<min(n, data.turn!.count)).compactMap { i in Engine.cal.date(byAdding: .day, value: i + 1, to: clock()).flatMap { d in turnNext(k + i).map { (d, .t($0)) } } } }
        return (1...10).compactMap { k in Engine.cal.date(byAdding: .day, value: k, to: clock()).flatMap { d in plan(on: d).map { (d, $0) } } }.prefix(n).map { ($0.0, $0.1) }
    }
    func dateOf(weekday d: Int) -> Date { Engine.cal.date(byAdding: .day, value: d - today, to: clock()) ?? clock() }

    // MARK: 训练中
    var active: Active? { data.active }
    // 上一次练这个动作的记录
    func last(_ id: String) -> ExLog? { data.sessions.last { $0.items.contains { $0.ex == id && $0.timed != true && !$0.done.isEmpty } }?.items.last { $0.ex == id && $0.timed != true && !$0.done.isEmpty } }
    func fresh(_ id: String, sets: Int, reps: Int, rest: Int, link: Bool? = nil) -> ExLog {
        var l = ExLog(ex: id, sets: sets, reps: reps, rest: rest, kg: kg(id), doing: reps, link: link)
        // 撑时间的动作：上次都撑满了，这次多 5 秒（会变的课表自己会加，不用管）
        if data.flow == nil, ex(id)?.seconds == true, let o = last(id), o.full, let low = o.done.map(\.reps).min(), low >= reps, low < 180 { l.doing = low / 5 * 5 + 5 }
        if data.flow == nil, let e = ex(id), let n = Engine.more(last(id), e, kg: l.kg, data.weights(e), reps: reps) { l.doing = n }       // 哑铃：先加次数，再加重
        if let e = ex(id), let w = Engine.wave(last(id), e, sets: sets, reps: reps) { l.kg = w[0].kg; l.doing = w[0].reps; l.later = Dictionary(uniqueKeysWithValues: w.enumerated().dropFirst().map { ($0.offset, $0.element) }) }
        return l
    }
    // lead：上次没练到、今天先补上的
    func start(_ t: Template, lead: [PlanItem] = []) {
        let now = clock()
        var logs = (lead + items(t)).map { fresh($0.ex, sets: $0.sets, reps: $0.reps, rest: $0.rest, link: $0.link) }
        for i in logs.indices { logs[i].warm = warms(logs, i); if i < lead.count { logs[i].lead = true } }
        change { $0.active = Active(session: Session(name: t.name, look: t.look, template: t.id, start: now, end: now, items: logs)) }
    }
    func edit(_ f: (inout Active) -> Void) { change { if $0.active != nil { f(&$0.active!) } } }
    func addToActive(_ ids: [String]) {
        let new = ids.compactMap { id in ex(id).map { fresh(id, sets: 3, reps: $0.seconds ? 30 : 10, rest: 60) } }
        // 插在现在这个动作后面；正好在超级组中间的话，插到这一组后面
        edit { a in let end = Self.group(a.session.items, a.index).upperBound; a.session.items.insert(contentsOf: new, at: min(end + 1, a.session.items.count)); if a.loose == true { a.index = min(end + 1, a.session.items.count - 1); a.restUntil = nil }; for i in a.session.items.indices where new.contains(where: { $0.id == a.session.items[i].id }) { a.session.items[i].warm = self.warms(a.session.items, i) } }
    }
    // 换成别的动作：组数、休息跟着原来的，做过的组留着就不能换
    func swap(_ i: Int, _ id: String) {
        guard let a = data.active, a.session.items.indices.contains(i), a.session.items[i].done.isEmpty, let e = ex(id) else { return }
        let o = a.session.items[i], x = fresh(id, sets: o.sets, reps: e.seconds ? 30 : (ex(o.ex)?.seconds == true ? 10 : o.reps), rest: o.rest, link: o.link)
        edit { $0.session.items[i] = x; $0.session.items[i].warm = self.warms($0.session.items, i); $0.restUntil = nil }
    }
    func removeFromActive(_ i: Int) {
        edit { a in
            guard a.session.items.count > 1, a.session.items.indices.contains(i) else { return }
            if i > 0, a.session.items[i].link != true { a.session.items[i - 1].link = nil }
            a.session.items.remove(at: i); a.restUntil = nil
            if a.index > i || a.index >= a.session.items.count { a.index = max(0, a.index - 1) }
        }
    }
    // 删错了，放回去
    func putBack(_ l: ExLog, at i: Int) { edit { a in if let k = a.session.items.firstIndex(where: { $0.id == l.id }) { a.session.items[k] = l; a.index = k } else { let k = min(i, a.session.items.count); a.session.items.insert(l, at: k); a.index = k } } }
    // MARK: 超级组：连着的几个动作，一轮做完再歇
    static func group(_ xs: [ExLog], _ i: Int) -> ClosedRange<Int> {
        guard xs.indices.contains(i) else { return i...i }
        var a = i, b = i
        while a > 0, xs[a - 1].link == true { a -= 1 }
        while b < xs.count - 1, xs[b].link == true { b += 1 }
        return a...b
    }
    func toggleLink(_ i: Int) { edit { a in guard i < a.session.items.count - 1 else { return }; a.session.items[i].link = a.session.items[i].link == true ? nil : true } }

    // 第 i 组改成多重、几次：做完的改记录，现在这组改数字，后面的单独记着
    func setPlan(_ i: Int, _ f: (inout SetPlan) -> Void) {
        edit { a in
            var l = a.session.items[a.index]
            if i < l.done.count { var p = SetPlan(kg: l.done[i].kg, reps: l.done[i].reps); f(&p); l.done[i].kg = max(0, p.kg); l.done[i].reps = max(1, p.reps) }
            else if i == l.done.count { var p = SetPlan(kg: l.kg, reps: l.doing); f(&p); let was = l.kg; l.kg = max(0, p.kg); l.doing = max(1, p.reps); l.later?[i] = nil; if i == 0, l.kg != was { var xs = a.session.items; xs[a.index] = l; l.warm = self.rewarm(xs, a.index) } }
            else { var p = l.plan(i); f(&p); l.later = (l.later ?? [:]).merging([i: SetPlan(kg: max(0, p.kg), reps: max(1, p.reps))]) { $1 } }
            a.session.items[a.index] = l
        }
    }
    // 记一组。返回 true 表示要歇。热身还没做完，就先记热身；work 是跳过热身，直接记正式的（手表上记的都是正式的）
    @discardableResult func logSet(work: Bool = false) -> Bool {
        guard let a = data.active, a.session.items.indices.contains(a.index) else { return false }
        let now = clock()
        if !work, a.session.items[a.index].warmNow != nil {
            edit { a in
                var l = a.session.items[a.index]; l.warmed = (l.warmed ?? []) + [now]
                a.session.items[a.index] = l; a.session.end = now; a.restAfter = 0
                a.restTotal = Double(max(15, min(l.rest, l.warmNow == nil ? 60 : 40))); a.restUntil = now.addingTimeInterval(a.restTotal)
            }
            return true
        }
        if a.session.items[a.index].warmNow != nil { skipWarm() }
        if a.drop != nil { logDrop(); return true }
        keepOpen(); var rest = false
        edit { a in
            let i = a.index
            var l = a.session.items[i]
            var one = SetLog(kg: l.kg, reps: l.doing, at: now)
            if let r = a.right, r != l.doing, self.ex(l.ex)?.perSide == true { one.sides = [l.doing, r]; one.reps = max(1, min(l.doing, r)) }
            l.done.append(one); a.right = nil; a.over = nil
            // 下一组单独改过，就换成那组的数
            if let n = l.later?[l.done.count] { l.kg = n.kg; l.doing = n.reps; l.later?[l.done.count] = nil }
            a.session.items[i] = l
            a.session.end = now
            a.restAfter = l.done.count
            let g = Self.group(a.session.items, i)
            if a.session.items.allSatisfy(\.full) { a.restUntil = nil }                       // 整场最后一组做完就不用歇了
            else if let n = g.first(where: { $0 > i && !a.session.items[$0].full && a.session.items[$0].done.count < l.done.count }) { a.index = n; a.restUntil = nil }   // 超级组：马上做下一个
            else { a.restTotal = Double(max(15, l.rest)); a.restUntil = now.addingTimeInterval(a.restTotal); rest = true }
            if let e = self.ex(l.ex), let p = self.fallNow(l, e) { a.index = i; a.drop = p; a.restUntil = nil; rest = false }       // 排好了递减：不歇，马上减重量
        }
        return rest
    }
    // 歇完：超级组回到这一轮最少的那个；这个动作做满了就去下一个
    func afterRest() {
        if let u = data.active?.restUntil, clock() >= u { edit { $0.over = u } }
        endRest()
        guard let a = data.active, a.session.items.indices.contains(a.index) else { return }
        let g = Self.group(a.session.items, a.index), left = g.filter { !a.session.items[$0].full }
        if g.count > 1, let n = left.min(by: { a.session.items[$0].done.count < a.session.items[$1].done.count }) { if n != a.index { go(n) } }
        else if a.session.items[a.index].full, let n = nextIndex { go(n) }
    }
    func pause() { let n = clock(); edit { if $0.pausedAt == nil { $0.pausedAt = n } } }
    func unpause() {
        let n = clock()
        edit { a in guard let p = a.pausedAt else { return }; let d = n.timeIntervalSince(p); a.session.paused = (a.session.paused ?? 0) + d; a.restUntil = a.restUntil?.addingTimeInterval(d); a.pausedAt = nil }
    }
    // 刚记的那组不算，撤回来
    @discardableResult func undoSet() -> Bool {
        func at(_ l: ExLog) -> Date? { [l.done.last?.at, l.warmed?.last].compactMap { $0 }.max() }
        if data.active?.drop != nil { noDrop(); return true }
        guard let a = data.active, let i = a.session.items.indices.filter({ at(a.session.items[$0]) != nil }).max(by: { at(a.session.items[$0])! < at(a.session.items[$1])! }) else { return false }
        if a.session.items[i].done.isEmpty { edit { a in var w = a.session.items[i].warmed ?? []; w.removeLast(); a.session.items[i].warmed = w.isEmpty ? nil : w; a.index = i; a.restUntil = nil }; return true }
        edit { a in
            var l = a.session.items[i]; let r = l.done.removeLast()
            if l.kg != r.kg || l.doing != r.reps { l.later = (l.later ?? [:]).merging([l.done.count + 1: SetPlan(kg: l.kg, reps: l.doing)]) { x, _ in x } }
            l.kg = r.kg; l.doing = r.reps; a.session.items[i] = l; a.index = i; a.restUntil = nil
        }
        return true
    }
    func moreRest(_ s: Double) { let n = clock(); edit { a in if let u = a.restUntil { let v = max(n.addingTimeInterval(1), u.addingTimeInterval(s)); a.restUntil = v; a.restTotal = max(a.restTotal, v.timeIntervalSince(n)) } } }
    func endRest() { edit { $0.restUntil = nil } }
    func go(_ i: Int) { edit { a in if a.session.items.indices.contains(i) { a.index = i; a.restUntil = nil } } }
    // 下一个还没做满的动作：先往后找，再从头找
    var nextIndex: Int? {
        guard let a = data.active else { return nil }
        let n = a.session.items.count
        return (1...max(1, n)).map { (a.index + $0) % max(1, n) }.first { $0 != a.index && !a.session.items[$0].full }
    }
    func cancel() { change { $0.active = nil } }

    // 练完：存下来，算纪录，算下次用多重
    @discardableResult func finish(hr: Double? = nil) -> Session? {
        guard let a = data.active else { return nil }       // 暂停着就收工：这段暂停在最后一组后面，本来就不算
        var s = a.session; s.hr = hr
        for k in s.items.indices { s.items[k].later = nil; s.items[k].warm = nil; s.items[k].warmed = nil }
        let left = s.items.filter { $0.done.isEmpty }.map { PlanItem(ex: $0.ex, sets: $0.sets, reps: $0.reps, rest: $0.rest) }; s.left = left.isEmpty || a.loose == true ? nil : left
        s.items = s.items.filter { !$0.done.isEmpty }
        guard !s.items.isEmpty else { cancel(); return nil }
        s.end = s.items.flatMap(\.done).map(\.at).max() ?? clock()
        if a.loose == true { let n = looseName(s); s.name = n.name; s.look = n.look; for k in s.items.indices { s.items[k].sets = s.items[k].done.count } }
        s.records = s.items.filter { l in ex(l.ex).map { Engine.isRecord(l, $0, before: data.sessions) } ?? false }.map(\.ex)
        let lesson = data.flow != nil && Flow.isLesson(s.template), free = loose(s.template)
        change { d in
            if lesson {
                d.flow!.back = Flow.Back(id: s.id, next: d.next, note: d.note, aim: d.flow!.aim, slip: d.flow!.slip, loose: free)
                var t = s; t.items = s.items.filter { $0.timed != true }; Self.settle(&d, t, loose: free, effort: nil, self.ex); d.flow!.before = nil
            }
            if let t = s.template { d.over[t] = nil }
            for l in s.items where !lesson && l.timed != true {
                guard let e = self.ex(l.ex), let p = Engine.progress(l, e, fails: d.fails[l.ex] ?? 0, bar: d.settings.bar, d.weights(e)) else { continue }
                let z = Engine.land(p.kg, from: l.top, d.weights(e)); d.next[l.ex] = z.kg; d.fails[l.ex] = p.fails; d.note[l.ex] = z.note ?? p.note
            }
            if let t = d.turn, !t.isEmpty, t[self.turnNow] == s.template { d.turnAt = (self.turnNow + 1) % t.count }
            d.sessions.append(s); d.active = nil; d.forgot = nil
        }
        if lesson { roll() }
        return s
    }
    func addRun(km: Double, minutes: Double, on d: Date, kind: CardioKind = .run) {
        let look: [CardioKind: String] = [.run: "run", .walk: "longroad", .bike: "bike", .rope: "rope", .stairs: "stairs", .other: "morning"]
        change { x in let r = Session(name: kind.rawValue + (km > 0 ? " \(Engine.num(km)) 公里" : ""), look: look[kind] ?? "run", start: d.addingTimeInterval(-minutes * 60), end: d, run: RunLog(km: km, minutes: minutes, kind: kind)); x.sessions.insert(r, at: x.sessions.firstIndex { $0.end > r.end } ?? x.sessions.count) }
    }
    func removeSession(_ id: UUID) { change { x in if x.sessions.contains(where: { $0.id == id && $0.from != nil }) { x.gone.append(id) }; x.sessions.removeAll { $0.id == id }; let r = Engine.records(x.sessions, self.ex); for i in x.sessions.indices where x.sessions[i].run == nil { x.sessions[i].records = r[x.sessions[i].id] ?? [] } } }

    // MARK: 恢复
    var recovery: [Muscle: Engine.Rest] { Engine.recovery(heal) }
    // 今天适合练哪套
    var fit: (t: Template?, tired: [Muscle]) {
        let r = recovery
        let tired = Muscle.allCases.filter { (r[$0]?.days ?? 0) > 0 }
        let sore = Set(heal.filter { $0.days > 0 }.map(\.flesh))
        func ok(_ t: Template) -> Bool {
            var c: [Flesh: Int] = [:]
            for i in items(t) { for m in ex(i.ex).map({ Catalog.flesh($0).main }) ?? [] { c[m, default: 0] += i.sets } }
            let top = c.values.max() ?? 0
            return !c.contains { $0.value * 2 >= top && sore.contains($0.key) }
        }
        if case .t(let t)? = todayPlan, ok(t) { return (t, tired) }
        return (upcoming(6).compactMap { if case .t(let t) = $0.p { return t }; return nil }.first(where: ok) ?? data.templates.first(where: ok), tired)
    }

    // MARK: 排一周
    func apply(_ d: WeekDraft, avoid: Joint?) {
        change { x in
            if d.byAI { x.templates.removeAll { $0.id.hasPrefix("ai-") }; x.templates += d.made }
            // 现成的三套被删过的话，按规则排的时候补回来
            for id in Set(d.week.compactMap { $0 }) where !x.templates.contains(where: { $0.id == id }) {
                if let t = Catalog.templates.first(where: { $0.id == id }) { x.templates.append(t) }
            }
            x.week = d.week; x.avoid = avoid; x.turn = nil; x.turnAt = 0
            x.flow = nil; x.over = [:]; x.templates.removeAll { Flow.isLesson($0.id) }        // 换了别的排法，会变的课表就停了
            // 重新排了一周，以后单独改过的日子和正在跟的计划都不要了
            x.dates = x.dates.filter { k, _ in Self.date(k).map { Engine.days(self.clock(), $0) < 0 } ?? false }; x.program = nil
        }
    }

    // MARK: 自己的训练：新建、从市场加进来、导入
    @discardableResult func add(_ t: Template, custom: [Exercise] = []) -> String {
        var t = t; if t.id.isEmpty || data.templates.contains(where: { $0.id == t.id }) { t.id = "my-\(UUID().uuidString.prefix(8))" }
        for k in t.items.indices { t.items[k].id = UUID() }
        change { d in d.templates.append(t); for e in custom where !d.custom.contains(where: { $0.id == e.id }) && Catalog.map[e.id] == nil { d.custom.append(e) } }
        return t.id
    }
    func mine(_ s: Single) -> Template { Template(id: s.id, name: String(s.name.prefix(12)), look: s.photo, items: s.items) }
    func liked(_ id: String) -> Bool { data.liked.contains(id) }
    func like(_ id: String) { change { d in if let i = d.liked.firstIndex(of: id) { d.liked.remove(at: i) } else { d.liked.append(id) } } }

    // 多周计划：把每一天写进日历
    func follow(_ g: Program, from start: Date) {
        change { d in
            d.dates = d.dates.filter { k, _ in Self.date(k).map { Engine.days(self.clock(), $0) < 0 } ?? false }
            for (w, days) in g.weeks.enumerated() { for (i, id) in days.enumerated() {
                guard let day = Engine.cal.date(byAdding: .day, value: w * 7 + i, to: start) else { continue }
                d.dates[Self.key(day)] = id ?? "rest"
                // 用到的训练也加进「我的训练」，可以自己改
                if let id, let s = Market.map[id], !d.templates.contains(where: { $0.id == id }) { d.templates.append(self.mine(s)) }
                if let id, let t = Catalog.templates.first(where: { $0.id == id }), !d.templates.contains(where: { $0.id == id }) { d.templates.append(t) }
            } }
            d.program = Joined(id: g.id, start: Engine.cal.startOfDay(for: start)); d.turn = nil; d.turnAt = 0
            d.flow = nil; d.over = [:]; d.templates.removeAll { Flow.isLesson($0.id) }; d.week = d.week.map { Flow.isLesson($0) ? nil : $0 }
        }
    }
    func unfollow() { change { d in d.program = nil; d.dates = d.dates.filter { k, _ in Self.date(k).map { Engine.days(self.clock(), $0) < 0 } ?? false } } }
    var following: (g: Program, week: Int, done: Bool)? {
        guard let j = data.program, let g = Market.programs.first(where: { $0.id == j.id }) else { return nil }
        let n = Engine.days(j.start, clock()); return (g, max(0, n) / 7 + 1, n >= g.weeks.count * 7)
    }
    var nextMonday: Date { Engine.cal.date(byAdding: .day, value: 7 - today, to: clock()) ?? clock() }

    // 活动
    func progress(_ c: Challenge) -> (now: Double, left: Int)? {
        guard let j = data.challenges.first(where: { $0.id == c.id }) else { return nil }
        let end = Engine.cal.date(byAdding: .day, value: c.days, to: j.start) ?? j.start
        let s = data.sessions.filter { $0.end >= j.start && $0.end < end }
        let v: Double
        switch c.kind {
        case .lifts: v = Double(s.filter { $0.run == nil }.count)
        case .km: v = s.compactMap { $0.run }.filter { $0.type == .run || $0.type == .walk }.reduce(0) { $0 + $1.km }
        case .early: v = Double(Set(s.filter { Engine.cal.component(.hour, from: $0.start) < 9 }.map { Self.key($0.start) }).count)
        case .streak:
            let days = Set(s.map { Engine.days(j.start, $0.end) }); var best = 0, run = 0
            for k in 0..<c.days { run = days.contains(k) ? run + 1 : 0; best = max(best, run) }
            v = Double(best)
        }
        return (v, max(0, Engine.days(clock(), end)))
    }
    func join(_ c: Challenge) { change { d in d.challenges.removeAll { $0.id == c.id }; d.challenges.append(Joined(id: c.id, start: Engine.cal.startOfDay(for: self.clock()))) } }
    func leave(_ c: Challenge) { change { $0.challenges.removeAll { $0.id == c.id } } }
    // 连着动了几天（今天还没动，就从昨天往回数）
    var streak: Int {
        let days = Set(data.sessions.map { Engine.days($0.end, clock()) }); var k = days.contains(0) ? 0 : 1, n = 0
        while days.contains(k) { n += 1; k += 1 }
        return n
    }

    // MARK: 有氧
    func startCardio(_ c: Course?, kind: CardioKind, outdoors: Bool) {
        let n = clock()
        change { $0.cardio = ActiveCardio(course: c?.id, name: c?.name ?? kind.rawValue, photo: c?.photo ?? "run", kind: kind, outdoors: outdoors, start: n) }
    }
    func editCardio(_ f: (inout ActiveCardio) -> Void) { change { if $0.cardio != nil { f(&$0.cardio!) } } }
    func cancelCardio() { change { $0.cardio = nil } }
    @discardableResult func finishCardio(km: Double?, effort: Int?, cadence: Double? = nil, hr: Double? = nil, top: Double? = nil) -> Session? {
        guard let a = data.cardio else { return nil }
        let n = clock(), min = a.elapsed(n) / 60
        let s = Session(name: a.name, look: a.photo, start: a.start, end: n, run: RunLog(km: km ?? a.km, minutes: min, kind: a.kind, splits: a.splits.isEmpty ? nil : a.splits, cadence: cadence, hr: hr, top: top), effort: effort)
        change { $0.sessions.append(s); $0.cardio = nil }
        return s
    }
    func setEffort(_ id: UUID, _ e: Int?) { change { d in if let k = d.sessions.firstIndex(where: { $0.id == id }) { d.sessions[k].effort = e } }; resettle(id, e) }

    // MARK: 截图用的样子（只有带 -sgDemo 打开才用，不会存进真数据）
    static func demo(now: Date) -> Store {
        let s = Store(file: nil)
        s.clock = { now }
        s.data.entered = true
        let c = Engine.cal
        func at(_ ago: Int, _ h: Int) -> Date { c.date(bySettingHour: h, minute: 10, second: 0, of: c.date(byAdding: .day, value: -ago, to: now)!)! }
        func add(_ id: String, _ ago: Int, _ kg: [String: Double]) {
            let t = Catalog.templates.first { $0.id == id }!
            let e = at(ago, 20), st = e.addingTimeInterval(-48 * 60)
            let logs = t.items.map { i -> ExLog in
                let w = kg[i.ex] ?? s.ex(i.ex)!.start
                return ExLog(ex: i.ex, sets: i.sets, reps: i.reps, rest: i.rest, kg: w, doing: i.reps, done: (0..<i.sets).map { SetLog(kg: w, reps: i.reps, at: st.addingTimeInterval(Double($0) * 120)) })
            }
            s.data.sessions.append(Session(name: t.name, look: t.look, template: id, start: st, end: e, items: logs))
        }
        for (k, w) in [(28, 50.0), (21, 52.5), (14, 55.0), (7, 57.5)] { add("legs", k, ["squat": w, "rdl": w - 10, "hipthrust": w + 10, "legext": 30]) }
        for (k, w) in [(27, 40.0), (20, 40.0), (13, 42.5), (6, 45.0)] { add("push", k, ["bench": w, "dbpress": 10]) }
        for (k, w) in [(22, 40.0), (15, 42.5), (8, 45.0), (1, 47.5)] { add("pull", k, ["row": w, "pulldown": 40]) }
        s.addRun(km: 5, minutes: 34, on: at(3, 18))
        s.data.sessions[0].effort = 3; for k in s.data.sessions.indices { s.data.sessions[k].effort = [2, 3, 1, 4, 2, 3][k % 6] }
        s.data.next = ["squat": 60, "rdl": 50, "hipthrust": 70, "legext": 30, "bulgarian": 10, "lunge": 10, "sumo": 20, "calf": 40, "bench": 47.5, "row": 50]
        s.data.body = BodyInfo(male: true, cm: 175, kg: 68, age: 20, move: 1, aim: 1)
        // 身体
        let kgs = [69.4, 69.1, 69.3, 68.9, 68.8, 69.0, 68.6, 68.5, 68.6]
        for (i, w) in kgs.enumerated() { s.data.weighs.append(Weigh(at: at(28 - i * 7 / 2, 7), kg: w)) }
        for k in 0..<28 {
            let r = { (a: Int, b: Int) in Double((k * 37 + a * 53 + k * k * 11) % b) }, d = Store.key(at(k, 12)), sl = 6.4 + r(1, 19) / 10
            var h: [String: Double] = ["steps": k == 0 ? 6240 : 6800 + r(2, 5200), "km": k == 0 ? 4.6 : 4.8 + r(2, 38) / 10, "floors": 4 + r(3, 9), "active": k == 0 ? 318 : 360 + r(4, 260), "exercise": k == 0 ? 24 : 22 + r(5, 46), "stand": 8 + r(6, 5), "rest": 58 + r(7, 5) + Double(k) / 9, "walk": 94 + r(8, 9), "hrv": 52 + r(9, 24), "sleep": k == 0 ? 7.5 : sl]
            h["bed"] = Double((23 * 60 + 10 + Int(r(1, 70))) % 1440); h["wake"] = 7 * 60 + r(4, 50); if k == 0 { h["bed"] = 1420; h["wake"] = 430 }
            for (n, v) in [("oxygen", 97 + r(1, 3)), ("breath", 14 + r(2, 3)), ("temp", 35.6 + r(3, 8) / 10), ("noise", 58 + r(4, 12)), ("phones", 66 + r(5, 12)), ("sun", 20 + r(6, 60))] { h[n] = v }
            if k % 6 == 0 { h["vo2"] = 44.2 - Double(k) / 14 }
            s.data.health[d] = h
            if k < 20, k % 4 != 3 { s.data.days[d] = DayLog(mood: [4, 4, 3, 3, 5, 4, 2][k % 7], tags: k == 0 ? ["身上酸"] : []) }
        }
        s.data.memos = [Memo(at: at(6, 21), text: "卧推第四组有人帮我看着，心里踏实多了。"), Memo(at: at(1, 21), text: "划船终于找到背发力的感觉：先沉肩，再拉。")]
        s.data.shots = [Shot(at: at(27, 20), file: "asset:shoulder"), Shot(at: at(13, 20), file: "asset:arm"), Shot(at: at(1, 20), file: "asset:pushup")]
        s.data.person = Person(name: "", years: 2); s.data.settings.health = true
        s.data.remind = Remind(train: 17 * 60 + 30, bed: true)
        s.data.link = FromFanpiao(at: now.timeIntervalSince1970, day: Store.key(now), kcal: 1333, kcalGoal: 2150, p: 74, pGoal: 118, ml: 1250, mlGoal: 1700, next: "晚餐：鸡胸肉、米饭、西兰花", nextYuan: 13)
        s.data.note = ["squat": "上次 57.5 公斤都做满了，这次加 2.5 公斤"]
        return s
    }
}
