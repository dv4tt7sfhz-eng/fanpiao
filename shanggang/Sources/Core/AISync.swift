import Foundation

// 连 AI：把允许看的整理成一份给服务器；AI 让改的在手机上照做，每一样都能撤回。
// 从 Apple 健康读来的东西一样都不给：当初问用户要的时候说好只存在手机里。

// 一次改动碰到的那几样，改以前和改以后各记一份
struct AIPatch: Codable, Hashable {
    var sids: [UUID] = [], sessions: [Session] = []
    var exs: [String] = [], next: [String: Double] = [:], fails: [String: Int] = [:], note: [String: String] = [:]
    var wids: [UUID] = [], wdays: [String] = [], weighs: [Weigh] = []
    var tids: [String] = [], templates: [Template] = []
    var days: [String] = [], dates: [String: String] = [:]
    var week: [String?]?, turn: [String]?
    var key: String?, value: Int?
}
struct AITodo: Codable, Hashable {
    struct Body: Codable, Hashable {
        struct Move: Codable, Hashable { var move: String; var sets: Double?; var rows: [[Double]]?; var reps: Int?; var rest: Int?; var kg: Double?
            enum CodingKeys: String, CodingKey { case move, sets, reps, rest, kg }
            // sets 有两种写法：练过的是每组 [重量, 次数]，计划里是组数
            init(move: String, sets: Double? = nil, rows: [[Double]]? = nil, reps: Int? = nil, rest: Int? = nil, kg: Double? = nil) { self.move = move; self.sets = sets; self.rows = rows; self.reps = reps; self.rest = rest; self.kg = kg }
            init(from d: Decoder) throws {
                let c = try d.container(keyedBy: CodingKeys.self); move = try c.decode(String.self, forKey: .move)
                if let r = try? c.decode([[Double]].self, forKey: .sets) { rows = r } else { sets = try c.decodeIfPresent(Double.self, forKey: .sets) }
                reps = try c.decodeIfPresent(Int.self, forKey: .reps); rest = try c.decodeIfPresent(Int.self, forKey: .rest); kg = try c.decodeIfPresent(Double.self, forKey: .kg)
            }
            func encode(to e: Encoder) throws { var c = e.container(keyedBy: CodingKeys.self); try c.encode(move, forKey: .move); if let rows { try c.encode(rows, forKey: .sets) } else { try c.encodeIfPresent(sets, forKey: .sets) }; try c.encodeIfPresent(reps, forKey: .reps); try c.encodeIfPresent(rest, forKey: .rest); try c.encodeIfPresent(kg, forKey: .kg) }
        }
        enum Value: Codable, Hashable { case on(Bool), n(Int)
            init(from d: Decoder) throws { let c = try d.singleValueContainer(); if let b = try? c.decode(Bool.self) { self = .on(b) } else { self = .n(try c.decode(Int.self)) } }
            func encode(to e: Encoder) throws { var c = e.singleValueContainer(); switch self { case .on(let b): try c.encode(b); case .n(let n): try c.encode(n) } }
            var int: Int { switch self { case .on(let b): b ? 1 : 0; case .n(let n): n } }
        }
        var date: String?, start: String?, name: String?, minutes: Int?, effort: Int?, items: [Move]?, target: String?, kg: Double?, id: String?, edit: Bool?, days: [String: String]?, value: Value?, key: String?, type: String?
    }
    var id: String, app: String, kind: String, body: Body, at: Double
}
struct AIResult: Codable, Hashable { var id: String; var ok: Bool?; var why: String?; var undone: Bool? }
struct AIFail: Error { var why: String }

extension Store {
    // MARK: 给服务器的那一份
    func aiSnap() -> [String: Any] {
        let d = data, now = clock(), st = d.settings
        func r1(_ v: Double) -> Double { (v * 100).rounded() / 100 }
        func day(_ x: Date) -> String { Self.key(x) }
        var o: [String: Any] = ["v": 1, "tz": Engine.cal.timeZone.secondsFromGMT(for: now) / 60, "can": ["train": st.aiRead, "body": st.aiBody, "note": st.aiNote, "plan": st.aiWrite],
            "settings": ["warm": st.warm, "count": st.count, "sound": st.sound, "buzz": st.buzz, "voice": st.voice, "forget": st.forget] as [String: Any]]
        var alias: [String: [String]] = [:]; for (n, id) in PlanText.alias { alias[id, default: []].append(n) }
        var moves: [[String: Any]] = []
        for e in exercises { let a: [String] = alias[e.id] ?? []; let x: [String: Any] = ["id": e.id, "name": e.name, "part": e.part.rawValue, "gear": e.shelf.name, "sec": e.seconds, "side": e.perSide, "alias": a]; moves.append(x) }
        o["moves"] = moves
        var by: [String: String] = [:], tby: [String: String] = [:]
        for e in d.aiLog where e.wrote && e.undone != true {
            if let a = e.act { by[a] = e.app.name }
            if let w = e.was, w.templates.isEmpty, let n = e.now { for t in n.templates { tby[t.id] = e.app.name } }
        }
        if st.aiRead {
            // 手表经过 Apple 健康来的有氧不给
            let ss = d.sessions.filter { Engine.days($0.end, now) <= 366 && !($0.from == "手表" && $0.run != nil) }.sorted { $0.end < $1.end }.suffix(400)
            let sessions = ss.map { s -> [String: Any] in
                var x: [String: Any] = ["id": s.id.uuidString, "date": day(s.end), "name": s.name, "minutes": s.minutes]
                if let e = s.effort { x["effort"] = e }; if let b = by[s.id.uuidString] { x["by"] = b }
                if let r = s.run { x["kind"] = r.type.rawValue; if r.km > 0 { x["km"] = r1(r.km) } }
                else {
                    var xs: [[String: Any]] = []
                    for l in s.items where !l.done.isEmpty { let n: String = ex(l.ex)?.name ?? l.ex; let g: [[Double]] = l.done.map { [r1($0.kg), Double($0.reps)] }; xs.append(["move": l.ex, "name": n, "sets": g]) }
                    x["items"] = xs
                }
                return x
            }
            func its(_ xs: [PlanItem]) -> [[String: Any]] {
                var o: [[String: Any]] = []
                for i in xs { guard let e = ex(i.ex) else { continue }; let w: Double = r1(kg(i.ex)); o.append(["move": i.ex, "name": e.name, "sets": i.sets, "reps": i.reps, "rest": i.rest, "kg": w]) }
                return o
            }
            let days: [[String: Any]] = (0..<14).map { k -> [String: Any] in
                let x = Engine.cal.date(byAdding: .day, value: k, to: now) ?? now; var y: [String: Any] = ["date": day(x)]
                if let p = plan(on: x) { y["name"] = p.name; y["id"] = p.id; if case .c = p { y["kind"] = "有氧" } else { y["kind"] = "练" } } else { y["kind"] = turning && k > 0 ? "轮着练，没定" : "休息" }
                if finished(on: x) != nil { y["done"] = true }; return y
            }
            let l = Vital.load(d.sessions, now: now)
            var load: [String: Any] = ["this_week": r1(l.week), "words": Vital.words(l).1]; if let u = l.usual { load["usual"] = r1(u) }
            var best: [[String: Any]] = []
            for e in exercises { guard let b = Engine.best(e.id, in: d.sessions) else { continue }
                var x: [String: Any] = ["move": e.id, "name": e.name, "best_kg": r1(b.kg), "best_reps": b.reps, "next": r1(kg(e.id))]; let p = Engine.mosts(e, d.sessions).suffix(12)
                if !p.isEmpty { x["est"] = p.map { ["date": day($0.date), "kg": r1($0.v)] as [String: Any] } }; best.append(x) }
            var temps: [[String: Any]] = [], muscles: [[String: Any]] = []
            for t in d.templates { var x: [String: Any] = ["id": t.id, "name": t.name, "locked": Flow.isLesson(t.id), "items": its(t.items)]; if let b = tby[t.id] { x["by"] = b }; temps.append(x) }
            for h in heal { var x: [String: Any] = ["name": h.flesh.name, "pct": h.percent, "rest_days": h.days]; if let l = h.last { x["days_ago"] = l }; muscles.append(x) }
            let courses: [[String: Any]] = Cardio.all.map { ["id": $0.id, "name": $0.name, "kind": $0.kind.rawValue, "minutes": $0.minutes, "effort": $0.effort] }
            let mode = d.flow != nil ? "会自己变的课表" : turning ? "轮着练" : d.program != nil ? "多周计划" : "每周固定"
            var t: [String: Any] = ["sessions": sessions, "templates": temps, "courses": courses, "days": days, "mode": mode, "load": load, "best": best, "muscles": muscles]
            if let j = d.avoid { t["avoid"] = j.rawValue + "不舒服" }
            if let g = d.here { t["gear"] = ["name": g.name, "bar": g.bar, "plates_pairs": g.plates, "dumbbells": g.bells] as [String: Any] }
            o["train"] = t
        }
        if st.aiBody {
            var ws: [[String: Any]] = []
            for w in d.weighs where w.from != "健康" && Engine.days(w.at, now) <= 366 { var x: [String: Any] = ["id": w.id.uuidString, "date": day(w.at), "kg": r1(w.kg)]; if let y = by[w.id.uuidString] { x["by"] = y }; ws.append(x) }
            var b: [String: Any] = ["weights": ws]
            if let g = d.goalKg { b["goal"] = g }
            let own = d.days.filter { k, _ in Self.date(k).map { Engine.days($0, now) <= 92 } ?? false }.sorted { $0.key < $1.key }
            b["sleep"] = own.compactMap { k, v in v.hours.map { ["date": k, "hours": r1($0)] as [String: Any] } }
            let feel = ["很差", "不太好", "一般", "不错", "很好"]; var mood: [[String: Any]] = []
            for (k, v) in own { if let m = v.mood { let w = feel[max(0, min(4, m - 1))]; mood.append(["date": k, "mood": w, "tags": v.tags]) } }
            b["mood"] = mood
            var p: [String: Any] = ["trained_for": Vital.years[max(0, min(Vital.years.count - 1, d.person.years))]]
            if let i = d.body { p["height_cm"] = i.cm; p["age"] = i.age; p["sex"] = i.male ? "男" : "女" }
            b["person"] = p; o["body"] = b
        }
        return o
    }

    // MARK: 照做
    // 现在这几样是什么样
    private func grab(_ p: AIPatch) -> AIPatch {
        var o = p; let d = data
        o.sessions = d.sessions.filter { p.sids.contains($0.id) }; o.next = d.next.filter { p.exs.contains($0.key) }; o.fails = d.fails.filter { p.exs.contains($0.key) }; o.note = d.note.filter { p.exs.contains($0.key) }
        o.weighs = d.weighs.filter { p.wids.contains($0.id) || p.wdays.contains(Self.key($0.at)) }; o.templates = d.templates.filter { p.tids.contains($0.id) }; o.dates = d.dates.filter { p.days.contains($0.key) }
        if p.week != nil { o.week = d.week }; if p.turn != nil { o.turn = d.turn ?? [] }
        if let k = p.key { o.value = setting(k) }
        return o
    }
    private func setting(_ k: String) -> Int? { let s = data.settings; switch k { case "warm": return s.warm ? 1 : 0; case "count": return s.count ? 1 : 0; case "sound": return s.sound ? 1 : 0; case "buzz": return s.buzz ? 1 : 0; case "voice": return s.voice ? 1 : 0; case "forget": return s.forget; case "goal": return data.goalKg.map { Int(($0 * 10).rounded()) } ?? 0; default: return nil } }
    private func set(_ k: String, _ v: Int) { if k == "goal" { change { $0.goalKg = v == 0 ? nil : Double(v) / 10 }; return }; change { d in switch k { case "warm": d.settings.warm = v != 0; case "count": d.settings.count = v != 0; case "sound": d.settings.sound = v != 0; case "buzz": d.settings.buzz = v != 0; case "voice": d.settings.voice = v != 0; case "forget": d.settings.forget = max(0, min(180, v)); default: break } } }
    private func aiDay(_ s: String?) throws -> Date { guard let s, let d = Self.date(s) else { throw AIFail(why: "日期不对") }; return d }
    private func logs(_ xs: [AITodo.Body.Move], at: Date, minutes: Int, old: Session?) throws -> [ExLog] {
        let all = max(1, xs.reduce(0) { $0 + ($1.rows?.count ?? 0) }), start = at.addingTimeInterval(-Double(minutes) * 60); var k = 0
        return try xs.map { m in
            guard let e = ex(m.move), let r = m.rows, !r.isEmpty, r.count <= 20, r.allSatisfy({ $0.count == 2 && $0[0] >= 0 && $0[0] <= 500 && $0[1] >= 1 && $0[1] <= 600 }) else { throw AIFail(why: "有个动作不认识或者数字不对") }
            let was = old?.items.first { $0.ex == e.id }
            let done = r.enumerated().map { i, v -> SetLog in
                k += 1
                // 没变的那组原样留着，手表记的快慢、左右都还在
                if let w = was, w.done.indices.contains(i), abs(w.done[i].kg - v[0]) < 0.001, w.done[i].reps == Int(v[1]) { return w.done[i] }
                return SetLog(kg: v[0], reps: Int(v[1]), at: start.addingTimeInterval(Double(minutes) * 60 * Double(k) / Double(all)))
            }
            // 原来那次的备注、连着做、热身都留着
            let n = r.count, reps = Int(r[0][1])
            var l = was ?? ExLog(ex: e.id, sets: n, reps: reps, rest: 90, kg: r[0][0], doing: reps)
            l.sets = n; l.kg = r[0][0]; l.doing = reps; l.done = done
            return l
        }
    }
    private func item(_ m: AITodo.Body.Move, _ w: PlanItem?) -> PlanItem {
        let sets = Int(max(1.0, min(10.0, m.sets ?? 3))), reps: Int = max(1, min(300, m.reps ?? 10)), rest: Int = max(15, min(300, m.rest ?? 60))
        var i = PlanItem(ex: m.move, sets: sets, reps: reps, rest: rest); if let w { i.id = w.id; i.link = w.link }
        return i
    }
    private func look(_ xs: [String]) -> String {
        var n: [String: Int] = [:]; for i in xs { switch ex(i)?.part { case .leg: n["legs", default: 0] += 1; case .chest, .shoulder: n["push", default: 0] += 1; case .back: n["pull", default: 0] += 1; default: n["arm", default: 0] += 1 } }
        return n.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key ?? "arm"
    }
    // 做一样。做过的不再做；做不了就说为什么
    @discardableResult func aiDo(_ t: AITodo) -> [AIResult] {
        if data.aiDone.contains(t.id) { return [AIResult(id: t.id, ok: true)] }
        do { let extra = try aiRun(t); change { $0.aiDone = Array(($0.aiDone + [t.id]).suffix(400)) }; return [AIResult(id: t.id, ok: true)] + extra }
        catch { let w = (error as? AIFail)?.why ?? "做不了"; change { d in d.aiDone = Array((d.aiDone + [t.id]).suffix(400)) }; mark(t) { $0.why = w }; return [AIResult(id: t.id, ok: false, why: w)] }
    }
    private func mark(_ t: AITodo, _ f: (inout AIEvent) -> Void) {
        change { d in
            if let k = d.aiLog.firstIndex(where: { $0.act == t.id }) { f(&d.aiLog[k]) }
            else { var e = AIEvent(app: AIApp(rawValue: t.app) ?? .claude, at: Date(timeIntervalSince1970: t.at), what: "改了一样东西", wrote: true, act: t.id); f(&e); d.aiLog.insert(e, at: 0) }
        }
    }
    private func aiRun(_ t: AITodo) throws -> [AIResult] {
        let b = t.body, st = data.settings; guard let id = UUID(uuidString: t.id) else { throw AIFail(why: "编号不对") }
        switch t.kind {
        case "undo": guard let a = b.target else { throw AIFail(why: "编号不对") }; guard aiUndo(a) else { throw AIFail(why: "后来又改过了，撤不回来") }; return [AIResult(id: a, undone: true)]
        case "template", "days", "setting": guard st.aiWrite else { throw AIFail(why: "用户关掉了「改计划」") }
        case "delete": guard b.type == "template" ? st.aiWrite : st.aiNote else { throw AIFail(why: "用户关掉了") }
        default: guard st.aiNote else { throw AIFail(why: "用户关掉了「帮我记」") }
        }
        var touch = AIPatch(); let now = clock(), act: () throws -> Void
        switch t.kind {
        case "workout", "edit_workout":
            let old = b.target.flatMap { UUID(uuidString: $0) }.flatMap { i in data.sessions.first { $0.id == i } }
            if t.kind == "edit_workout" && (old == nil || old?.run != nil) { throw AIFail(why: "那次训练已经不在了") }
            let d = try aiDay(b.date), mins = max(1, min(1440, b.minutes ?? old?.minutes ?? 40)), items = b.items ?? []; guard !items.isEmpty else { throw AIFail(why: "没有动作") }
            var end = min(Engine.cal.date(bySettingHour: 19, minute: 0, second: 0, of: d) ?? d, now); if let o = old, Engine.cal.isDate(o.end, inSameDayAs: d) { end = o.end }
            // 说了几点开始就照那个时间；还没到的时间不算
            if let c = b.start?.split(separator: ":").compactMap({ Int($0) }), c.count == 2, let f = Engine.cal.date(bySettingHour: c[0], minute: c[1], second: 0, of: d) { end = f.addingTimeInterval(Double(mins) * 60); guard end <= now.addingTimeInterval(60) else { throw AIFail(why: "照这个时间算，现在还没练完") } }
            let xs = try logs(items, at: end, minutes: mins, old: old)
            var s = old ?? Session(id: id, name: b.name ?? "随便练", look: look(xs.map(\.ex)), start: end, end: end)
            s.name = b.name ?? s.name; s.end = end; if old == nil || old!.minutes != mins || old!.end != end { s.start = end.addingTimeInterval(-Double(mins) * 60 - (s.paused ?? 0)) }; s.items = xs; s.effort = b.effort ?? s.effort
            touch.sids = [s.id]; touch.exs = Array(Set(xs.map(\.ex) + (old?.items.map(\.ex) ?? []))).sorted(); act = { self.keep(s) }
        case "effort":
            guard let i = b.target.flatMap({ UUID(uuidString: $0) }), let s = data.sessions.first(where: { $0.id == i }), let v = b.value?.int, (1...4).contains(v) else { throw AIFail(why: "那次训练已经不在了") }
            touch.sids = [i]; touch.exs = s.items.map(\.ex); act = { self.setEffort(i, v) }
        case "weight", "edit_weight":
            guard let kg = b.kg, (25...300).contains(kg) else { throw AIFail(why: "体重不对") }
            let d = try aiDay(b.date), at = min(Engine.cal.date(bySettingHour: 8, minute: 0, second: 0, of: d) ?? d, now), old = b.target.flatMap { UUID(uuidString: $0) }.flatMap { i in data.weighs.first { $0.id == i } }
            if t.kind == "edit_weight" && old == nil { throw AIFail(why: "那次体重已经不在了") }
            let w = old?.id ?? id; touch.wids = [w]; touch.wdays = [Self.key(at)] + (old.map { [Self.key($0.at)] } ?? [])
            act = { if let old { self.change { $0.weighs.removeAll { $0.id == old.id } } }; self.weigh(kg, on: old.map { Engine.cal.isDate($0.at, inSameDayAs: at) ? $0.at : at } ?? at); self.change { d in if let k = d.weighs.firstIndex(where: { Engine.cal.isDate($0.at, inSameDayAs: at) }) { d.weighs[k].id = w } } }
        case "template":
            guard let tid = b.id, !Flow.isLesson(tid), let xs = b.items, !xs.isEmpty, xs.count <= 20, xs.allSatisfy({ ex($0.move) != nil }) else { throw AIFail(why: "这套训练不对") }
            let old = template(tid); if b.edit == true && old == nil { throw AIFail(why: "那套训练已经不在了") }
            let its: [PlanItem] = xs.map { m in self.item(m, old?.items.first { $0.ex == m.move }) }
            touch.tids = [tid]; touch.exs = xs.filter { $0.kg != nil }.map(\.move)
            act = { self.change { d in
                let n = String((b.name ?? old?.name ?? "训练").prefix(12)); if let k = d.templates.firstIndex(where: { $0.id == tid }) { d.templates[k].name = n; d.templates[k].items = its } else { d.templates.append(Template(id: tid, name: n, look: self.look(its.map(\.ex)), items: its)) }
                for m in xs { if let k = m.kg, (0...500).contains(k) { d.next[m.move] = k; d.note[m.move] = nil } }
            } }
        case "days":
            guard let ds = b.days, !ds.isEmpty, ds.count <= 100, ds.keys.allSatisfy({ Self.date($0) != nil }) else { throw AIFail(why: "日期不对") }
            guard ds.values.allSatisfy({ $0 == "rest" || planned($0) != nil }) else { throw AIFail(why: "有一套训练已经不在了") }
            touch.days = ds.keys.sorted(); act = { self.change { d in for (k, v) in ds { d.dates[k] = v; d.flow?.mine.removeAll { $0 == k } } } }
        case "delete":
            guard let x = b.target else { throw AIFail(why: "编号不对") }
            // 手机上再查一遍：只能删它自己写的
            let own = data.aiLog.contains { e -> Bool in
                guard e.app.rawValue == t.app, e.wrote, e.undone != true else { return false }
                if e.act == x { return true }
                guard let w = e.was, let n = e.now else { return false }
                return w.templates.isEmpty && n.templates.contains { $0.id == x }
            }
            guard own else { throw AIFail(why: "只能删自己写的") }
            switch b.type {
            case "workout": guard let i = UUID(uuidString: x), let s = data.sessions.first(where: { $0.id == i }) else { throw AIFail(why: "已经不在了") }; touch.sids = [i]; touch.exs = s.items.map(\.ex); act = { self.removeSession(i) }
            case "weight": guard let i = UUID(uuidString: x), let w = data.weighs.first(where: { $0.id == i }) else { throw AIFail(why: "已经不在了") }; touch.wids = [i]; touch.wdays = [Self.key(w.at)]; act = { self.unweigh(i) }
            default:
                guard template(x) != nil else { throw AIFail(why: "已经不在了") }
                touch.tids = [x]; touch.week = data.week; touch.turn = data.turn ?? []; touch.days = data.dates.filter { $0.value == x }.map(\.key)
                act = { self.change { d in d.templates.removeAll { $0.id == x }; d.week = d.week.map { $0 == x ? nil : $0 }; d.dates = d.dates.filter { $0.value != x }; d.turn?.removeAll { $0 == x }; if d.turn?.isEmpty == true { d.turn = nil } } }
            }
        case "setting": guard let k = b.key, setting(k) != nil, let v = b.value?.int else { throw AIFail(why: "没有这一项") }
            if k == "goal", v > 0, let l = leanest, Double(v) / 10 < l { throw AIFail(why: "目标太低了。照用户的身高，至少 \(Engine.num(l)) 公斤才算健康") }
            touch.key = k; act = { self.set(k, v) }
        default: throw AIFail(why: "这一样现在的版本还不会做，更新上杠再试")
        }
        let was = grab(touch); try act(); let new = grab(touch); mark(t) { $0.was = was; $0.now = new }
        return []
    }
    // MARK: 撤回
    // 后来自己又改过的就不撤，免得把新的盖掉。重量这种会一直变的，只退还没变过的
    @discardableResult func aiUndo(_ act: String) -> Bool {
        guard let e = data.aiLog.first(where: { $0.act == act }), e.canUndo, let w = e.was, let n = e.now else { return false }
        let c = grab(n)
        // 感觉、纪录会跟着别的训练变，只比动作和组
        func core(_ ss: [Session]) -> [[ExLog]] { ss.map { $0.items.map { var l = $0; l.memo = nil; return l } } }
        func kgs(_ ws: [Weigh]) -> [String] { ws.map { "\($0.id) \($0.kg)" } }
        guard core(c.sessions) == core(n.sessions), kgs(c.weighs) == kgs(n.weighs) else { return false }
        guard c.templates == n.templates, c.dates == n.dates, c.value == n.value else { return false }
        change { d in
            if !w.sids.isEmpty {
                d.sessions.removeAll { w.sids.contains($0.id) }; for s in w.sessions { d.sessions.insert(s, at: d.sessions.firstIndex { $0.end > s.end } ?? d.sessions.count) }
                let r = Engine.records(d.sessions, self.ex); for i in d.sessions.indices where d.sessions[i].run == nil { d.sessions[i].records = r[d.sessions[i].id] ?? [] }
            }
            for x in w.exs { if c.next[x] == n.next[x] { d.next[x] = w.next[x]; d.fails[x] = w.fails[x]; d.note[x] = w.note[x] } }
            if !w.wdays.isEmpty { d.weighs.removeAll { w.wids.contains($0.id) || w.wdays.contains(Self.key($0.at)) }; d.weighs += w.weighs; d.weighs.sort { $0.at < $1.at }; if d.body != nil, let l = d.weighs.last { d.body!.kg = l.kg } }
            for x in w.tids {
                if let t = w.templates.first(where: { $0.id == x }) { if let k = d.templates.firstIndex(where: { $0.id == x }) { d.templates[k] = t } else { d.templates.append(t) } }
                else { d.templates.removeAll { $0.id == x }; d.week = d.week.map { $0 == x ? nil : $0 }; d.dates = d.dates.filter { $0.value != x }; d.turn?.removeAll { $0 == x }; if d.turn?.isEmpty == true { d.turn = nil } }
            }
            for k in w.days { d.dates[k] = w.dates[k] }
            if let x = w.week, d.week == n.week { d.week = x }; if let x = w.turn, (d.turn ?? []) == n.turn { d.turn = x.isEmpty ? nil : x }
            if let k = d.aiLog.firstIndex(where: { $0.act == act }) { d.aiLog[k].undone = true; d.aiLog[k].was = nil; d.aiLog[k].now = nil }
        }
        if let k = w.key, let v = w.value { set(k, v) }
        return true
    }
    // 服务器说 AI 做过什么
    func aiHeard(_ xs: [AIEvent]) {
        guard !xs.isEmpty else { return }; let n = clock()
        change { d in
            for e in xs { if let a = e.act, let k = d.aiLog.firstIndex(where: { $0.act == a }) { d.aiLog[k].what = e.what; d.aiLog[k].at = e.at } else { d.aiLog.append(e) } }
            d.aiLog.sort { $0.at > $1.at }; d.aiLog = Array(d.aiLog.prefix(200))
            for k in d.aiLog.indices where Engine.days(d.aiLog[k].at, n) > 30 { d.aiLog[k].was = nil; d.aiLog[k].now = nil }     // 一个月以后就不留撤回用的了
        }
    }
}
