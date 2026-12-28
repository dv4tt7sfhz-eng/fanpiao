import Foundation

// 上杠：算东西的地方。
struct Plate: Hashable, Identifiable { var id: Int; var kg: Double }

enum Engine {
    static var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .current; c.locale = Locale(identifier: "zh_CN"); return c }
    static let plateKinds: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]
    static let dayNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    static func weekday(_ d: Date) -> Int { (cal.component(.weekday, from: d) + 5) % 7 }   // 周一 = 0
    static func days(_ a: Date, _ b: Date) -> Int { cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0 }

    static func num(_ v: Double) -> String {
        let r = (v * 100).rounded() / 100
        if r == r.rounded() { return String(Int(r)) }
        var s = String(format: "%.2f", r)
        while s.hasSuffix("0") { s.removeLast() }
        return s
    }
    static func cn(_ n: Int) -> String {
        let d = ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]
        return n >= 0 && n <= 10 ? d[n] : " \(n) "
    }

    // 每边放哪些片。left 是凑不出来的重量（两边合计）
    static func plates(_ kg: Double, bar: Double) -> (side: [Plate], left: Double) {
        var side = max(0, (kg - bar) / 2), out: [Plate] = []
        for k in plateKinds { while side >= k - 0.001 { out.append(Plate(id: out.count, kg: k)); side -= k } }
        return (out, side < 0.001 ? 0 : side * 2)
    }

    // 练一次大概多久（分钟，凑到 5）
    static func seconds(_ items: [PlanItem], _ find: (String) -> Exercise?) -> Double {
        items.reduce(0.0) { t, i in
            let e = find(i.ex)
            let one = (e?.seconds ?? false) ? Double(i.reps) : Double(i.reps) * 3 * ((e?.perSide ?? false) ? 2 : 1)
            return t + Double(i.sets) * (one + Double(i.rest)) + 20
        }
    }
    static func minutes(_ items: [PlanItem], _ find: (String) -> Exercise?) -> Int { max(5, Int((seconds(items, find) / 300).rounded()) * 5) }

    // 下次用多重：都做满就加，没做满不变，连着 3 次没做满就退一点
    struct Step: Equatable { var kg: Double; var fails: Int; var note: String }
    // 哑铃加一格相当于重很多：先一次多做一下，做到几次才加重。加一格不算多的，或者没有更重的了，返回 nil
    // ws：你那里有的重量
    static func cap(_ e: Exercise, _ w: Double, _ ws: [Double]? = nil, reps: Int) -> Int? {
        guard e.gear == .dumbbell, !e.seconds, w > 0, reps > 0, let up = ws == nil ? w + e.step : nextUp(w, ws), (up - w) / w > 0.06 else { return nil }
        var n = reps; while n < reps + 4, w * (1 + Double(n) / 30) < up * (1 + Double(reps) / 30) { n += 1 }
        return n > reps ? n : nil
    }
    // 上次每组都做满了、这次还是一样重：每组打算多做一下
    static func more(_ l: ExLog?, _ e: Exercise, kg: Double, _ ws: [Double]? = nil, reps: Int) -> Int? {
        guard let l, l.full, e.gear == .dumbbell, !e.seconds, l.done.allSatisfy({ abs($0.kg - kg) < 0.01 }), let low = l.done.map(\.reps).min(), low >= reps else { return nil }
        if let ws, nextUp(kg, ws) == nil { return min(30, low + 1) }          // 没有更重的了，就一直加次数
        return cap(e, kg, ws, reps: reps).flatMap { low < $0 ? low + 1 : nil }
    }
    static func progress(_ log: ExLog, _ e: Exercise, fails: Int, bar: Double, _ ws: [Double]? = nil) -> Step? {
        guard !log.done.isEmpty else { return nil }
        if e.gear == .body {
            let best = log.topReps
            let word = e.seconds ? "秒" : "次"
            if e.step > 0, log.full, log.top > 0 || best >= 12, log.done.allSatisfy({ $0.reps >= log.reps }) {
                let kg = log.top + e.step
                return Step(kg: kg, fails: 0, note: "上次都做满了，这次可以挂 \(num(kg)) 公斤")
            }
            if e.seconds, log.full, let low = log.done.map(\.reps).min(), low >= log.reps, low < 180 { return Step(kg: log.top, fails: 0, note: "上次都撑满 \(low) 秒，这次试试 \(low / 5 * 5 + 5) 秒") }
            return Step(kg: log.top, fails: 0, note: "上次最多一组 \(best) \(word)")
        }
        let w = log.top
        let work = log.done.filter { $0.kg >= w - 0.001 }
        // 一组比一组重（或轻）的练法：记住这个走法，下次照着来，不按「每组都一样」算
        let kgs = log.done.map(\.kg)
        if (kgs.max() ?? 0) - (kgs.min() ?? 0) > 0.1 { return Step(kg: w, fails: 0, note: "上次从 \(num(kgs[0])) 做到最重 \(num(w)) 公斤") }
        let ok = work.count >= log.sets && work.allSatisfy { $0.reps >= log.reps }
        if ok, (log.done.last?.spare ?? 0) < 3, let top = cap(e, w, ws, reps: log.reps), let low = work.map(\.reps).min(), low < top {
            return Step(kg: w, fails: 0, note: "上次每组都有 \(low) 次，这次多做 1 次，做到 \(top) 次再加重")
        }
        if ok { return Step(kg: w + e.step, fails: 0, note: "上次 \(num(w)) 公斤都做满了，这次加 \(num(e.step)) 公斤") }
        let f = fails + 1
        if f >= 3 {
            let low = e.gear == .barbell ? bar : e.step
            let g = e.gear == .barbell ? 2.5 : max(1, e.step)
            let kg = max(low, (w * 0.9 / g).rounded(.down) * g)
            if kg < w { return Step(kg: kg, fails: 0, note: "连着 3 次没做满，先退到 \(num(kg)) 公斤，练稳了再加") }
        }
        return Step(kg: w, fails: f, note: "上次 \(num(w)) 公斤没做满，这次还用这个重量")
    }

    // 上次是一组一个重量的，这次照着排好：都做满就整体加一点
    static func wave(_ last: ExLog?, _ e: Exercise, sets: Int, reps: Int) -> [SetPlan]? {
        guard let l = last, l.done.count >= 2, let hi = l.done.map(\.kg).max(), let lo = l.done.map(\.kg).min(), hi - lo > 0.1 else { return nil }
        let up = l.done.count >= l.sets && l.done.allSatisfy { $0.reps >= min(l.reps, 3) } && l.done.filter { $0.kg == hi }.allSatisfy { $0.reps >= l.done.map(\.reps).min()! } ? e.step : 0
        return (0..<sets).map { i in let d = l.done[min(i, l.done.count - 1)]; return SetPlan(kg: d.kg + up, reps: d.reps) }
    }

    // 以前最好的成绩（不算这一次）
    static func best(_ ex: String, in sessions: [Session]) -> (kg: Double, reps: Int)? {
        let logs = sessions.flatMap(\.items).filter { $0.ex == ex && $0.timed != true && !$0.done.isEmpty }
        guard !logs.isEmpty else { return nil }
        return (logs.map(\.top).max() ?? 0, logs.map(\.topReps).max() ?? 0)
    }
    static func isRecord(_ log: ExLog, _ e: Exercise, before: [Session]) -> Bool {
        guard !log.done.isEmpty, log.timed != true, let b = best(log.ex, in: before) else { return false }
        if e.gear == .body && log.top == 0 { return b.kg == 0 && log.topReps > b.reps }
        return log.top > b.kg + 0.001
    }

    // 肌肉恢复：还要歇几天
    struct Rest: Equatable { var muscle: Muscle; var days: Int; var last: Int? }  // last：几天前练过

    // 避开不舒服的地方：去掉会压到的动作，用同一个部位的别的动作补上
    static func avoid(_ items: [PlanItem], _ j: Joint?, all: [Exercise]) -> [PlanItem] {
        guard let j else { return items }
        let map = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var out = items.filter { !(map[$0.ex]?.stress.contains(j) ?? false) }
        for gone in items where map[gone.ex]?.stress.contains(j) ?? false {
            guard let g = map[gone.ex] else { continue }
            let c = all.filter { e in !e.custom && !e.stress.contains(j) && e.part == g.part && !out.contains { $0.ex == e.id } && !items.contains { $0.ex == e.id } }
                .max { a, b in Set(a.main).intersection(g.main).count < Set(b.main).intersection(g.main).count }
            if let c { out.append(PlanItem(id: gone.id, ex: c.id, sets: gone.sets, reps: c.seconds ? 30 : max(gone.reps, 10), rest: gone.rest)) }
        }
        return out.isEmpty ? items : out
    }

    // 不连 AI 时按规则排一周
    enum Goal: String, CaseIterable { case leg = "臀腿", chest = "胸", back = "背", all = "都要" }
    static func schedule(days n: Int, goal: Goal) -> [String?] {
        let slots = [3: [0, 2, 4], 4: [0, 1, 3, 5], 5: [0, 1, 2, 4, 5], 6: [0, 1, 2, 3, 4, 5]][n] ?? [0, 2, 4]
        let base: [String]
        switch goal {
        case .leg: base = ["legs", "push", "pull", "legs", "push", "pull"]
        case .chest: base = ["push", "pull", "legs", "push", "pull", "legs"]
        case .back: base = ["pull", "push", "legs", "pull", "push", "legs"]
        case .all: base = ["push", "legs", "pull", "push", "legs", "pull"]
        }
        return (0..<7).map { d in slots.firstIndex(of: d).map { base[$0] } }
    }

    // 进步曲线：每天取最好的一次
    struct Point: Hashable { var date: Date; var v: Double }
    enum Kind { case kg, reps, seconds; var word: String { switch self { case .kg: "公斤"; case .reps: "次"; case .seconds: "秒" } } }
    static func curve(_ e: Exercise, _ sessions: [Session]) -> (points: [Point], kind: Kind) {
        let logs = sessions.flatMap { s in s.items.filter { $0.ex == e.id && $0.timed != true && !$0.done.isEmpty }.map { (s.end, $0) } }
        let kind: Kind = e.seconds ? .seconds : (e.gear == .body && !logs.contains { $0.1.top > 0 }) ? .reps : .kg
        var byDay: [Date: Double] = [:]
        for (d, l) in logs { let k = cal.startOfDay(for: d); byDay[k] = max(byDay[k] ?? 0, kind == .kg ? l.top : Double(l.topReps)) }
        return (byDay.map { Point(date: $0.key, v: $0.value) }.sorted { $0.date < $1.date }, kind)
    }
    static func headline(_ name: String, _ p: [Point], _ kind: Kind) -> (String, String) {
        guard let a = p.first, let b = p.last else { return (name, "还没练过") }
        if p.count == 1 { return (name, "做到 \(num(b.v)) \(kind.word)") }
        let w = max(1, Int((Double(days(a.date, b.date)) / 7).rounded()))
        let d = b.v - a.v
        let two = d > 0 ? "多了 \(num(d)) \(kind.word)" : d < 0 ? "少了 \(num(-d)) \(kind.word)" : "一直是 \(num(b.v)) \(kind.word)"
        return (name + (days(a.date, b.date) < 7 ? "这几天" : cn(w) + "周"), two)
    }
}

// AI 排的一周：先检查合不合格，再给人看
struct WeekDraft: Equatable {
    var why: String
    var week: [String?]
    var made: [Template]       // AI 新配的训练；按规则排时是空的
    var byAI: Bool
}

enum AIPlan {
    struct Bad: Error, Equatable { var why: String }

    static func prompt(days: Int, goal: Engine.Goal, avoid: Joint?, words: String, sessions: [Session], all: [Exercise], now: Date) -> String {
        let list = all.filter { a in avoid.map { !a.stress.contains($0) } ?? true }.map { "\($0.id)=\($0.name)（\($0.part.rawValue)\($0.seconds ? "，按秒" : "")）" }.joined(separator: "，")
        let recent = sessions.sorted { $0.end > $1.end }.prefix(6).map { s -> String in
            let ago = Engine.days(s.end, now)
            if let r = s.run { return "\(ago) 天前 跑步 \(Engine.num(r.km)) 公里" }
            return "\(ago) 天前 \(s.name)，\(s.setCount) 组"
        }.joined(separator: "；")
        return """
        你是健身教练。给一个大学生排一周的力量训练，从周一到周日。
        要求：
        - 正好练 \(days) 天，其他天休息。
        - 最想练：\(goal.rawValue)。
        - 不舒服、要避开：\(avoid?.rawValue ?? "没有")。
        - 同一个大部位不要连着两天练。每个部位练完最好歇 48 小时。
        - 每天 5 到 8 个动作，大动作放前面。每个动作 2 到 5 组，每组 5 到 20 次；按秒的动作每组 20 到 90 秒。
        - 只能用下面这些动作的编号，不能自己编。
        \(words.isEmpty ? "" : "- 他还说：\(words)")
        最近练过：\(recent.isEmpty ? "还没有记录" : recent)
        动作：\(list)
        只回一个 JSON，不要别的字：
        {"why":"一两句简单的中文，说为什么这样排","week":[{"day":1,"name":"臀腿","items":[{"id":"squat","sets":4,"reps":8}]}]}
        day 是 1 到 7（1 是周一）。休息的天不用写。name 不超过 6 个字。
        """
    }

    // 只做一套
    static func onePrompt(_ words: String, avoid: Joint?, all: [Exercise]) -> String {
        let list = all.filter { a in avoid.map { !a.stress.contains($0) } ?? true }.map { "\($0.id)=\($0.name)（\($0.part.rawValue)，\($0.gear.name)\($0.seconds ? "，按秒" : "")）" }.joined(separator: "，")
        return """
        你是健身教练。给一个大学生配一套训练。
        他的要求：\(words.isEmpty ? "随便，练全身" : words)
        \(avoid.map { "不舒服、要避开：\($0.rawValue)。" } ?? "")
        要求：3 到 8 个动作，大动作放前面。每个动作 2 到 5 组，每组 5 到 20 次；按秒的动作每组 20 到 90 秒。
        只能用下面这些动作的编号，不能自己编。
        动作：\(list)
        只回一个 JSON，不要别的字：
        {"name":"不超过 6 个字的名字","items":[{"id":"squat","sets":4,"reps":8}]}
        """
    }
    static func readOne(_ text: String, avoid: Joint?, all: [Exercise]) throws -> Template {
        struct One: Decodable { var name: String?; var items: [Raw.Item] }
        guard let a = text.firstIndex(of: "{"), let b = text.lastIndex(of: "}"), a < b, let r = try? JSONDecoder().decode(One.self, from: Data(text[a...b].utf8)) else {
            // 没按格式回，就当成普通文字来认
            let f = PlanText.parse(text, all).found
            guard f.count >= 2 else { throw Bad(why: "AI 回的内容看不懂") }
            let its = PlanText.items(f, all); return Template(id: "", name: "AI 配的", look: look(its, Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { x, _ in x })), items: its)
        }
        let map = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { x, _ in x })
        var its: [PlanItem] = []
        for i in r.items { guard let e = map[i.id], !its.contains(where: { $0.ex == i.id }) else { continue }
            if let avoid, e.stress.contains(avoid) { continue }
            its.append(PlanItem(ex: e.id, sets: min(5, max(1, i.sets)), reps: e.seconds ? min(120, max(15, i.reps)) : min(30, max(3, i.reps)), rest: e.gear == .barbell && e.part != .arm ? 90 : 60)) }
        guard its.count >= 2 else { throw Bad(why: "AI 用的动作这里都没有") }
        let n = String((r.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(8))
        return Template(id: "", name: n.isEmpty ? "AI 配的" : n, look: look(its, map), items: Array(its.prefix(9)))
    }

    private struct Raw: Decodable { var why: String?; var week: [Day]
        struct Day: Decodable { var day: Int; var name: String?; var items: [Item] }
        struct Item: Decodable { var id: String; var sets: Int; var reps: Int } }

    static func read(_ text: String, days: Int, avoid: Joint?, all: [Exercise]) throws -> WeekDraft {
        guard let a = text.firstIndex(of: "{"), let b = text.lastIndex(of: "}"), a < b,
              let raw = try? JSONDecoder().decode(Raw.self, from: Data(text[a...b].utf8)) else { throw Bad(why: "AI 回的内容看不懂") }
        let map = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { x, _ in x })
        var week = [String?](repeating: nil, count: 7), made: [Template] = []
        for d in raw.week {
            guard (1...7).contains(d.day), week[d.day - 1] == nil else { throw Bad(why: "AI 把日子排重了") }
            var items: [PlanItem] = []
            for i in d.items {
                guard let e = map[i.id], !items.contains(where: { $0.ex == i.id }) else { continue }
                if let avoid, e.stress.contains(avoid) { throw Bad(why: "AI 排了会压到\(avoid.rawValue)的动作") }
                let big = e.gear == .barbell && e.main.count > 0 && e.part != .arm
                items.append(PlanItem(ex: e.id, sets: min(5, max(2, i.sets)), reps: e.seconds ? min(90, max(20, i.reps)) : min(20, max(5, i.reps)), rest: big ? 90 : 60))
            }
            guard items.count >= 3 else { throw Bad(why: "AI 给\(Engine.dayNames[d.day - 1])排的动作太少") }
            let id = "ai-\(d.day)"
            let name = String((d.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(8))
            made.append(Template(id: id, name: name.isEmpty ? "训练" : name, look: look(items, map), items: Array(items.prefix(9))))
            week[d.day - 1] = id
        }
        guard made.count == days else { throw Bad(why: "你要练 \(days) 天，AI 排了 \(made.count) 天") }
        for d in 0..<6 {
            if let x = week[d], let y = week[d + 1], let p = made.first(where: { $0.id == x }), let q = made.first(where: { $0.id == y }), p.look == q.look, mostly(p.items, map) == mostly(q.items, map) {
                throw Bad(why: "AI 把同一个部位连着排了两天")
            }
        }
        return WeekDraft(why: String((raw.why ?? "").prefix(80)), week: week, made: made.sorted { $0.id < $1.id }, byAI: true)
    }
    static func mostly(_ items: [PlanItem], _ map: [String: Exercise]) -> Part {
        var c: [Part: Int] = [:]
        for i in items { if let e = map[i.ex] { c[e.part, default: 0] += i.sets } }
        return Part.allCases.max { (c[$0] ?? 0) < (c[$1] ?? 0) } ?? .leg
    }
    static func look(_ items: [PlanItem], _ map: [String: Exercise]) -> String {
        switch mostly(items, map) { case .leg: "legs"; case .back, .arm: "pull"; default: "push" }
    }
}
