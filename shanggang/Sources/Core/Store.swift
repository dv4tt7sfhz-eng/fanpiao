import Foundation
import Observation

// 上杠：所有数据都存在手机里的一个文件，改了就存。
@Observable final class Store {
    private(set) var data: AppData
    @ObservationIgnored private let file: URL?
    @ObservationIgnored var clock: () -> Date = { Date() }
    @ObservationIgnored private(set) var broken = false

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
    func change(_ f: (inout AppData) -> Void) { var d = data; f(&d); data = d; save() }
    func save() {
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
    func items(_ t: Template) -> [PlanItem] { Engine.avoid(t.items.filter { ex($0.ex) != nil }, data.avoid, all: exercises) }
    func minutes(_ t: Template) -> Int { Engine.minutes(items(t), ex) }
    func kg(_ id: String) -> Double { data.next[id] ?? ex(id)?.start ?? 0 }
    func setKg(_ id: String, _ v: Double) { change { $0.next[id] = max(0, v); $0.note[id] = nil } }

    var today: Int { Engine.weekday(clock()) }
    var todayPlan: Template? { template(data.week[today]) }
    var trainingDays: Int { data.week.filter { template($0) != nil }.count }
    func finished(on d: Date) -> Session? { data.sessions.filter { $0.run == nil && Engine.cal.isDate($0.end, inSameDayAs: d) }.max { $0.end < $1.end } }
    // 今天以后的几个训练日
    func upcoming(_ n: Int) -> [(day: Int, t: Template)] {
        (1...7).compactMap { k in let d = (today + k) % 7; return template(data.week[d]).map { (d, $0) } }.prefix(n).map { ($0.0, $0.1) }
    }
    func dateOf(weekday d: Int) -> Date { Engine.cal.date(byAdding: .day, value: d - today, to: clock()) ?? clock() }

    // MARK: 训练中
    var active: Active? { data.active }
    func start(_ t: Template) {
        let now = clock()
        let logs = items(t).map { i in ExLog(ex: i.ex, sets: i.sets, reps: i.reps, rest: i.rest, kg: kg(i.ex), doing: i.reps) }
        change { $0.active = Active(session: Session(name: t.name, look: t.look, template: t.id, start: now, end: now, items: logs)) }
    }
    func edit(_ f: (inout Active) -> Void) { change { if $0.active != nil { f(&$0.active!) } } }
    func addToActive(_ id: String) {
        guard let e = ex(id) else { return }
        edit { a in
            a.session.items.insert(ExLog(ex: id, sets: 3, reps: e.seconds ? 30 : 10, rest: 60, kg: self.kg(id), doing: e.seconds ? 30 : 10), at: min(a.index + 1, a.session.items.count))
        }
    }
    // 记一组。返回 true 表示要歇
    @discardableResult func logSet() -> Bool {
        guard let a = data.active, a.session.items.indices.contains(a.index) else { return false }
        let now = clock()
        var rest = false
        edit { a in
            var l = a.session.items[a.index]
            l.done.append(SetLog(kg: l.kg, reps: l.doing, at: now))
            a.session.items[a.index] = l
            a.session.end = now
            a.restAfter = l.done.count
            // 整场最后一组做完就不用歇了
            if a.session.items.allSatisfy(\.full) { a.restUntil = nil } else {
                a.restTotal = Double(max(15, l.rest)); a.restUntil = now.addingTimeInterval(a.restTotal); rest = true
            }
        }
        return rest
    }
    func moreRest(_ s: Double) { edit { a in if let u = a.restUntil { a.restUntil = u.addingTimeInterval(s); a.restTotal = max(a.restTotal, u.addingTimeInterval(s).timeIntervalSince(self.clock())) } } }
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
    @discardableResult func finish() -> Session? {
        guard let a = data.active else { return nil }
        var s = a.session
        s.items = s.items.filter { !$0.done.isEmpty }
        guard !s.items.isEmpty else { cancel(); return nil }
        s.end = s.items.flatMap(\.done).map(\.at).max() ?? clock()
        s.records = s.items.filter { l in ex(l.ex).map { Engine.isRecord(l, $0, before: data.sessions) } ?? false }.map(\.ex)
        change { d in
            for l in s.items {
                guard let e = self.ex(l.ex), let p = Engine.progress(l, e, fails: d.fails[l.ex] ?? 0, bar: d.settings.bar) else { continue }
                d.next[l.ex] = p.kg; d.fails[l.ex] = p.fails; d.note[l.ex] = p.note
            }
            d.sessions.append(s); d.active = nil
        }
        return s
    }
    func addRun(km: Double, minutes: Double, on d: Date) {
        change { $0.sessions.append(Session(name: "跑步 \(Engine.num(km)) 公里", look: "run", start: d.addingTimeInterval(-minutes * 60), end: d, run: RunLog(km: km, minutes: minutes))) }
    }
    func removeSession(_ id: UUID) { change { $0.sessions.removeAll { $0.id == id } } }

    // MARK: 恢复
    var recovery: [Muscle: Engine.Rest] { Engine.recovery(data.sessions, now: clock(), ex) }
    // 今天适合练哪套
    var fit: (t: Template?, tired: [Muscle]) {
        let r = recovery
        let tired = Muscle.allCases.filter { (r[$0]?.days ?? 0) > 0 }
        func ok(_ t: Template) -> Bool {
            var c: [Muscle: Int] = [:]
            for i in items(t) { for m in ex(i.ex)?.main ?? [] { c[m, default: 0] += i.sets } }
            let top = c.values.max() ?? 0
            return !c.contains { $0.value * 2 >= top && tired.contains($0.key) }
        }
        if let t = todayPlan, ok(t) { return (t, tired) }
        return (upcoming(6).map(\.t).first(where: ok) ?? data.templates.first(where: ok), tired)
    }

    // MARK: 排一周
    func apply(_ d: WeekDraft, avoid: Joint?) {
        change { x in
            if d.byAI { x.templates.removeAll { $0.id.hasPrefix("ai-") }; x.templates += d.made }
            // 现成的三套被删过的话，按规则排的时候补回来
            for id in Set(d.week.compactMap { $0 }) where !x.templates.contains(where: { $0.id == id }) {
                if let t = Catalog.templates.first(where: { $0.id == id }) { x.templates.append(t) }
            }
            x.week = d.week; x.avoid = avoid
        }
    }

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
        s.data.next = ["squat": 60, "rdl": 50, "hipthrust": 70, "legext": 30, "bulgarian": 10, "lunge": 10, "sumo": 20, "calf": 40, "bench": 47.5, "row": 50]
        s.data.note = ["squat": "上次 57.5 公斤都做满了，这次加 2.5 公斤"]
        return s
    }
}
