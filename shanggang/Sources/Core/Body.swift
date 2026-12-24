import Foundation

// 身体：睡觉、心情、体重、照片、手记、个人情况、提醒，还有从 Apple 健康读来的数。
struct DayLog: Codable, Hashable {
    var mood: Int?                 // 1 很差 2 不太好 3 一般 4 不错 5 很好
    var moodAt: Date?              // 什么时候选的（和饭票同步时看谁新）
    var tags: [String] = []
    var bed: Int?                  // 几点睡、几点起：从零点开始数的分钟
    var wake: Int?
    var hours: Double? { bed.flatMap { b in wake.map { Double(($0 - b + 1440) % 1440) / 60 } } }
}
struct Weigh: Codable, Hashable, Identifiable { var id = UUID(); var at: Date; var kg: Double; var from: String? }
struct Shot: Codable, Hashable, Identifiable { var id = UUID(); var at: Date; var file: String }
struct Memo: Codable, Hashable, Identifiable { var id = UUID(); var at: Date; var text: String }
struct Person: Codable, Hashable {
    var name = ""
    var years = 0                  // 练了多久：Vital.years 里的第几个
    var rest: Double?              // 安静心率
    var max: Double?               // 自己测过的最大心率
}
struct Remind: Codable, Hashable {
    var train: Int?                // 几点提醒，nil 就是没开
    var water = false              // 1.4 起吃喝的提醒在饭票里，这两个不用了
    var supp: Int?
    var weigh: Int?
    var bed = false
    var any: Bool { train != nil || weigh != nil || bed }
}

// Apple 健康里的数
enum Metric: String, CaseIterable, Codable, Hashable {
    case steps, km, floors, active, exercise, stand, rest, walk, hrv, vo2, sleep, oxygen, breath, temp, noise, phones, sun, mind
    var name: String { switch self { case .steps: "步数"; case .km: "走路和跑步"; case .floors: "爬楼"; case .active: "活动热量"; case .exercise: "锻炼"; case .stand: "站立"; case .rest: "安静心率"; case .walk: "走路心率"; case .hrv: "心率变化"; case .vo2: "心肺能力"; case .sleep: "睡觉"; case .oxygen: "血氧"; case .breath: "呼吸"; case .temp: "手腕温度"; case .noise: "周围声音"; case .phones: "耳机音量"; case .sun: "晒太阳"; case .mind: "正念" } }
    var unit: String { switch self { case .steps: "步"; case .km: "公里"; case .floors: "层"; case .active: "千卡"; case .exercise, .sun, .mind: "分钟"; case .stand, .sleep: "小时"; case .rest, .walk: "次/分"; case .hrv: "毫秒"; case .vo2: "分"; case .oxygen: "%"; case .breath: "次/分"; case .temp: "℃"; case .noise, .phones: "分贝" } }
    var about: String { switch self {
        case .steps: "手机和手表一起数的。"; case .km: "走路和跑步加起来。"; case .floors: "大约三米算一层。"; case .active: "动的时候多用掉的，不算躺着也会用掉的。"
        case .exercise: "快走以上才算。"; case .stand: "有多少个小时站起来走动过。"; case .rest: "不动的时候的心率。练久了一般会慢慢变低。"; case .walk: "平常走路时的心率。"
        case .hrv: "两次心跳间隔的变化。每个人差很多，只和自己比。"; case .vo2: "跑步、快走的时候手表估的，越高越能跑。"; case .sleep: "手表或者手机记的睡觉时间。"
        case .oxygen: "手表抽空测的平均。"; case .breath: "睡着时一分钟呼吸几次。"; case .temp: "睡着时手腕的温度。"; case .noise: "身边有多吵。常在 80 分贝以上，耳朵会累。"; case .phones: "戴耳机听的平均音量。"
        case .sun: "白天在外面的时间。"; case .mind: "正念或者呼吸练习的时间。" } }
    var sum: Bool { [.steps, .km, .floors, .active, .exercise, .stand, .sun, .mind].contains(self) }
    var group: String { switch self { case .steps, .km, .floors, .active, .exercise, .stand: "动了多少"; case .rest, .walk, .hrv, .vo2: "心脏"; case .sleep, .oxygen, .breath, .temp: "睡着的时候"; default: "身边" } }
    static let groups = ["动了多少", "心脏", "睡着的时候", "身边"]
    func text(_ v: Double) -> String { switch self { case .km, .sleep, .temp, .vo2, .breath: Engine.num((v * 10).rounded() / 10); default: Engine.num(v.rounded()) } }
}

// 趋势里能看的
enum Trend: String, CaseIterable, Hashable {
    case train = "训练", kg = "体重", sleep = "睡觉", mood = "心情", steps = "步数", rest = "安静心率"
    var unit: String { switch self { case .kg: "公斤"; case .sleep: "小时"; case .train: "分钟"; case .mood: "分"; case .steps: "步"; case .rest: "次/分" } }
    var line: Bool { self == .kg || self == .rest || self == .mood }       // 画线还是画柱子
    func text(_ v: Double) -> String { switch self { case .kg, .sleep, .mood: Engine.num((v * 10).rounded() / 10); default: Engine.num(v.rounded()) } }
}

enum Vital {
    static let moods = ["很差", "不太好", "一般", "不错", "很好"]
    static let tags = ["精神好", "身上酸", "没睡够", "压力大", "没胃口", "不舒服", "经期"]
    static let years = ["刚开始", "不到半年", "半年到两年", "两年以上"]

    // 心率区间：最大心率用 208 − 0.7 × 年龄（Tanaka 公式）；知道安静心率就算得更准
    struct Zone: Hashable { var name: String, lo: Int, hi: Int, about: String }
    static func zones(age: Int, rest: Double?, max m: Double?) -> [Zone] {
        let top = m ?? (208 - 0.7 * Double(age)), r = rest ?? 0
        func at(_ p: Double) -> Int { Int((r + (top - r) * p).rounded()) }
        let w = [("热身", 0.5, "随便聊天"), ("轻松", 0.6, "能说整句话，练耐力主要靠它"), ("有点累", 0.7, "说几个字要喘一下"), ("很累", 0.8, "说不了话，能撑十几分钟"), ("拼命", 0.9, "只能撑一两分钟")]
        return w.enumerated().map { i, x in Zone(name: x.0, lo: at(x.1), hi: i == 4 ? Int(top.rounded()) : at(w[i + 1].1) - 1, about: x.2) }
    }

    // 训练负荷：分钟 × 累的程度（轻松 3、适中 5、困难 7、竭尽全力 9；没选就当适中）
    static func load(_ s: Session) -> Double { Double(s.minutes) * [3.0, 5, 7, 9][min(3, max(0, (s.effort ?? 2) - 1))] }
    struct Load: Equatable { var week = 0.0; var usual: Double?; var days: [Double]; var weeks: [Double]; var ratio: Double? { usual.flatMap { $0 > 0 ? week / $0 : nil } } }
    static func load(_ ss: [Session], now: Date) -> Load {
        var days = [Double](repeating: 0, count: 7), weeks = [Double](repeating: 0, count: 6)
        for s in ss { let d = Engine.days(s.end, now); guard d >= 0, s.end <= now else { continue }; if d < 7 { days[6 - d] += load(s) }; if d < 42 { weeks[5 - d / 7] += load(s) } }
        // 平时：之前四周的平均。至少要有两周练过，才拿来比
        let old = Array(weeks[1..<5]), had = old.filter { $0 > 0 }.count
        return Load(week: weeks[5], usual: had >= 2 ? old.reduce(0, +) / Double(had) : nil, days: days, weeks: weeks)
    }
    static func words(_ l: Load) -> (String, String) {
        guard let r = l.ratio else { return ("再练两周\n就能比了", "每次练完选一下「感觉怎么样」，算得更准。") }
        let p = Int((abs(r - 1) * 100).rounded())
        if r < 0.6 { return ("这周\n练得少", "比平时少 \(p)%。忙就忙，回来先从平时的六成开始。") }
        if r < 1.3 { return ("和平时\n差不多", p < 5 ? "这个量身体习惯了，照着练。" : "比平时\(r > 1 ? "多" : "少") \(p)%，在身体习惯的范围里。") }
        if r < 1.6 { return ("比平时\n多一点", "多了 \(p)%。睡够、吃够，接下来别再往上加。") }
        return ("一下子\n多太多", "多了 \(p)%。身体要时间跟上，后面几天练轻一点，或者多歇一天。")
    }

    // 练一次大约多用掉多少千卡（已经减掉躺着也会用掉的）。粗估，只拿来调今天多吃还是少吃
    static func burn(_ k: CardioKind?, minutes: Double, km: Double, kg: Double) -> Double {
        let h = max(0, minutes) / 60
        switch k {
        case nil: return 4 * kg * h                       // 力量训练，算上组间休息
        case .run?: return km > 0 ? 0.95 * kg * km : 8 * kg * h
        case .walk?: return km > 0 ? 0.5 * kg * km : 2.5 * kg * h
        case .bike?: return 5.8 * kg * h
        case .rope?: return 9 * kg * h
        case .stairs?: return 6.5 * kg * h
        case .other?: return 4.5 * kg * h
        }
    }

    // 体重：看几天的平均，一天一天的上下不算数
    static func recent(_ w: [Weigh], now: Date, back: Int = 0) -> Double? {
        let x = w.filter { let d = Engine.days($0.at, now); return d >= back && d < back + 7 }.map(\.kg)
        return x.isEmpty ? nil : x.reduce(0, +) / Double(x.count)
    }
    static func moon(_ hours: Double) -> Double { min(1, max(0.03, hours / 8)) }      // 睡满 8 小时就是满月
    static func hours(_ h: Double) -> String { let m = Int((h * 60).rounded()); return m % 60 == 0 ? "\(m / 60) 小时" : m < 60 ? "\(m) 分钟" : "\(m / 60) 小时 \(m % 60) 分" }
    // 手表把睡觉记成很多小段，几个 App 还会重复记：先合在一起，再算到醒来的那一天
    static func nights(_ xs: [(from: Date, to: Date)]) -> [String: (hours: Double, bed: Int, wake: Int)] {
        var merged: [(from: Date, to: Date)] = []
        for x in xs.filter({ $0.to > $0.from }).sorted(by: { $0.from < $1.from }) { if let l = merged.last, x.from <= l.to { merged[merged.count - 1].to = max(l.to, x.to) } else { merged.append(x) } }
        var by: [String: [(from: Date, to: Date)]] = [:]
        for m in merged { by[Store.key(m.to.addingTimeInterval(6 * 3600)), default: []].append(m) }     // 晚上六点以后睡的，算第二天的
        return by.mapValues { l in
            // 隔了一个半小时以上就是另外一觉；几点睡几点起看最长的那一觉
            var naps: [[(from: Date, to: Date)]] = []
            for m in l { if let e = naps.last?.last?.to, m.from.timeIntervalSince(e) < 5400 { naps[naps.count - 1].append(m) } else { naps.append([m]) } }
            func len(_ a: [(from: Date, to: Date)]) -> Double { a.reduce(0) { $0 + $1.to.timeIntervalSince($1.from) } }
            let main = naps.max { len($0) < len($1) }!
            func min(_ d: Date) -> Int { let c = Engine.cal.dateComponents([.hour, .minute], from: d); return (c.hour ?? 0) * 60 + (c.minute ?? 0) }
            return ((len(l) / 360).rounded() / 10, min(main[0].from), min(main[main.count - 1].to))
        }
    }
    static func clock(_ m: Int) -> String { String(format: "%d:%02d", m / 60 % 24, m % 60) }
}

// 一条亮点：今天和前七天比
struct High: Hashable, Identifiable { var id: String; var title: String; var value: String; var text: String; var up: Bool? }
// 一条提醒：某一天的某个时候，或者每天、每周重复
struct Nudge: Hashable, Identifiable { var id: String; var title: String; var body: String; var date: Date?; var minute = 0; var weekday: Int? }

extension Store {
    // MARK: 今天的状态
    func log(on d: Date) -> DayLog { data.days[Self.key(d)] ?? DayLog() }
    var todayLog: DayLog { log(on: clock()) }
    func setLog(on d: Date? = nil, _ f: (inout DayLog) -> Void) { let k = Self.key(d ?? clock()); change { x in var l = x.days[k] ?? DayLog(); f(&l); x.days[k] = l == DayLog() ? nil : l } }
    func health(_ m: Metric, on d: Date) -> Double? { data.health[Self.key(d)]?[m.rawValue] }
    // 自己写的算数，没写就用健康里的
    func slept(on d: Date) -> (hours: Double, bed: Int?, wake: Int?, mine: Bool)? {
        let l = log(on: d); if let h = l.hours { return (h, l.bed, l.wake, true) }
        guard let h = health(.sleep, on: d), h > 0 else { return nil }
        let x = data.health[Self.key(d)] ?? [:]; return (h, x["bed"].map { Int($0) }, x["wake"].map { Int($0) }, false)
    }
    func sleepWords(_ h: Double) -> String { h < 5 ? "睡太少了，今天练轻一点" : h < 6.5 ? "少了一点，中午补一会儿" : h <= 9.5 ? "睡够了" : "睡得挺久，起来动一动" }

    // MARK: 体重、照片、手记
    func weigh(_ kg: Double, on d: Date? = nil, from: String? = nil) {
        let at = d ?? clock()
        change { x in
            x.weighs.removeAll { Engine.cal.isDate($0.at, inSameDayAs: at) }     // 一天只留一次
            x.weighs.append(Weigh(at: at, kg: kg, from: from)); x.weighs.sort { $0.at < $1.at }
            if x.body != nil, let l = x.weighs.last { x.body!.kg = l.kg }
        }
    }
    func unweigh(_ id: UUID) { let n = clock().timeIntervalSince1970; change { x in if let w = x.weighs.first(where: { $0.id == id }) { x.dropped["kg-" + Self.key(w.at)] = n }; x.weighs.removeAll { $0.id == id } } }
    var weighWords: String {
        guard let l = data.weighs.last else { return "每周称一两次就够了" }
        let n = clock(); guard let a = Vital.recent(data.weighs, now: n), let b = Vital.recent(data.weighs, now: n, back: 21) ?? Vital.recent(data.weighs, now: n, back: 14) else { return "\(dayWord(l.at))称的。再称几次就能看出变化" }
        let d = ((a - b) * 10).rounded() / 10
        return abs(d) < 0.3 ? "这几周很稳" : "比三周前\(d > 0 ? "多" : "少")了 \(Engine.num(abs(d))) 公斤"
    }
    func dayWord(_ d: Date) -> String { let n = Engine.days(d, clock()); return n == 0 ? "今天" : n == 1 ? "昨天" : "\(n) 天前" }
    func memo(_ t: String, id: UUID? = nil) {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines), n = clock()
        change { x in if let id { if s.isEmpty { x.memos.removeAll { $0.id == id } } else if let k = x.memos.firstIndex(where: { $0.id == id }) { x.memos[k].text = s } } else if !s.isEmpty { x.memos.append(Memo(at: n, text: s)) } }
    }

    // MARK: 健康
    func merge(_ h: [String: [String: Double]]) {
        change { x in
            for (d, v) in h { x.health[d, default: [:]].merge(v) { $1 } }
            let n = self.clock(); x.health = x.health.filter { k, _ in Self.date(k).map { Engine.days($0, n) <= 120 } ?? false }
        }
    }
    // 手表记的体能训练：同一段时间已经记过的、自己删掉的，都不再加
    @discardableResult func bring(_ ss: [Session]) -> Int {
        let new = ss.filter { s in !data.gone.contains(s.id) && !data.sessions.contains { $0.id == s.id || ($0.start < s.end && s.start < $0.end) } }
        if !new.isEmpty { change { $0.sessions.append(contentsOf: new); $0.sessions.sort { $0.end < $1.end } } }
        return new.count
    }

    // MARK: 和饭票互通
    static func burn(_ s: Session, kg: Double) -> Double { s.run.map { Vital.burn($0.type, minutes: $0.minutes, km: $0.km, kg: kg) } ?? Vital.burn(nil, minutes: Double(s.minutes), km: 0, kg: kg) }
    private func burn(_ p: Planned?, kg: Double) -> Double {
        switch p { case .t(let t)?: Vital.burn(nil, minutes: Double(minutes(t)), km: 0, kg: kg); case .c(let c)?: Vital.burn(c.kind, minutes: Double(c.minutes), km: 0, kg: kg); case nil: 0 }
    }
    // 给饭票的：今天练什么、大约用掉多少，还有最近一个月的体重和心情
    var linkOut: FromShanggang {
        let n = clock(), kg = data.weighs.last?.kg ?? data.body?.kg ?? 65; var o = FromShanggang()
        let today = data.sessions.filter { Engine.cal.isDate($0.end, inSameDayAs: n) }, wait = todayDone == nil && (Engine.cal.component(.hour, from: n) < 22 || active != nil) ? todayPlan : nil
        o.at = n.timeIntervalSince1970; o.day = Self.key(n); o.done = todayDone != nil
        o.name = todayDone?.name ?? wait?.name ?? today.last?.name
        o.kcal = (today.reduce(0) { $0 + Self.burn($1, kg: kg) } + burn(wait, kg: kg)).rounded()
        var m = Double(today.reduce(0) { $0 + $1.minutes }); if case .t(let t)? = wait { m += Double(minutes(t)) } else if case .c(let c)? = wait { m += Double(c.minutes) }; o.minutes = m
        o.usual = (week(0).reduce(0) { $0 + burn(plan(on: $1), kg: kg) } / 7).rounded()
        for w in data.weighs where Engine.days(w.at, n) <= 30 { o.kg[Self.key(w.at)] = LinkValue(v: w.kg, at: w.at.timeIntervalSince1970) }
        for (k, l) in data.days { if let v = l.mood, let d = Self.date(k), Engine.days(d, n) <= 30 { o.mood[k] = LinkValue(v: Double(v), at: (l.moodAt ?? d).timeIntervalSince1970) } }
        return o
    }
    // 收饭票的：体重、心情看谁后记的
    @discardableResult func linkIn(_ x: FromFanpiao) -> Bool {
        guard x != data.link else { return false }
        if let l = data.link, x.at < l.at { return false }
        change { $0.link = x }
        for (k, v) in x.kg.sorted(by: { $0.key < $1.key }) {
            guard let d = Self.date(k), v.v >= 25, v.v <= 250, v.at > (data.dropped["kg-" + k] ?? 0) else { continue }
            let mine = data.weighs.last { Self.key($0.at) == k }
            if mine == nil || (abs(mine!.kg - v.v) > 0.04 && v.at > mine!.at.timeIntervalSince1970) { let t = Date(timeIntervalSince1970: v.at); weigh(v.v, on: Self.key(t) == k ? t : d, from: "饭票") }
        }
        for (k, v) in x.mood { guard let d = Self.date(k), (1...5).contains(Int(v.v)) else { continue }
            let l = log(on: d); if l.mood == nil && v.at > (data.dropped["mood-" + k] ?? 0) || (l.mood != nil && l.mood != Int(v.v) && v.at > (l.moodAt ?? d).timeIntervalSince1970) { setLog(on: d) { $0.mood = Int(v.v); $0.moodAt = Date(timeIntervalSince1970: v.at) } }
        }
        return true
    }
    func setMood(_ i: Int?) { let n = clock(); setLog { $0.mood = i; $0.moodAt = i == nil ? nil : n }; if i == nil { change { $0.dropped["mood-" + Self.key(n)] = n.timeIntervalSince1970 } } }
    var eaten: FromFanpiao? { data.link.flatMap { $0.day == Self.key(clock()) ? $0 : nil } }      // 今天的才算

    // MARK: 趋势
    func value(_ t: Trend, on d: Date) -> Double? {
        switch t {
        case .kg: return data.weighs.last { Engine.cal.isDate($0.at, inSameDayAs: d) }?.kg
        case .sleep: return slept(on: d)?.hours
        case .train: return Double(data.sessions.filter { Engine.cal.isDate($0.end, inSameDayAs: d) }.reduce(0) { $0 + $1.minutes })
        case .mood: return log(on: d).mood.map(Double.init)
        case .steps: return health(.steps, on: d)
        case .rest: return health(.rest, on: d)
        }
    }
    // 一格一天；看得久的时候一格一周（取有数的那几天的平均，训练是加起来）
    func series(_ t: Trend, days n: Int) -> [(date: Date, v: Double?)] {
        let now = clock(); func day(_ k: Int) -> Date { Engine.cal.date(byAdding: .day, value: -k, to: now) ?? now }
        if n <= 31 { return (0..<n).reversed().map { (day($0), value(t, on: day($0))) } }
        return (0..<n / 7).reversed().map { w in
            let v = (0..<7).compactMap { value(t, on: day(w * 7 + $0)) }
            return (day(w * 7), v.isEmpty ? nil : t == .train ? v.reduce(0, +) : v.reduce(0, +) / Double(v.count))
        }
    }

    // MARK: 亮点
    var highs: [High] {
        let n = clock(); var o: [High] = []
        func before(_ f: (Date) -> Double?) -> Double? { let v = (1...7).compactMap { Engine.cal.date(byAdding: .day, value: -$0, to: n).flatMap(f) }.filter { $0 > 0 }; return v.count >= 3 ? v.reduce(0, +) / Double(v.count) : nil }
        func add(_ id: String, _ title: String, _ now: Double?, _ avg: Double?, _ unit: String, digits: Double = 1) {
            guard let v = now, v > 0, let a = avg, a > 0 else { return }
            func s(_ x: Double) -> String { Engine.num((x * digits).rounded() / digits) }
            let d = v - a, near = abs(d) < a * 0.08
            o.append(High(id: id, title: title, value: "\(s(v)) \(unit)", text: near ? "和前七天平均差不多" : d > 0 ? "比前七天平均多 \(s(d)) \(unit)" : "前七天平均 \(s(a)) \(unit)，还差 \(s(-d))", up: near ? nil : d > 0))
        }
        for m in [Metric.steps, .km, .floors, .active, .exercise] { add(m.rawValue, m.name, health(m, on: n), before { self.health(m, on: $0) }, m.unit, digits: m == .km ? 10 : 1) }
        // 训练按一周来比
        func week(_ w: Int) -> Double { (0..<7).reduce(0) { $0 + (Engine.cal.date(byAdding: .day, value: -(w * 7 + $1), to: n).flatMap { value(.train, on: $0) } ?? 0) } }
        let a = week(0), b = week(1); if a > 0 || b > 0 { let d = a - b; o.append(High(id: "train", title: "这七天练了", value: "\(Engine.num(a)) 分钟", text: b == 0 ? "再上一个七天没练" : abs(d) < 10 ? "和再上一个七天差不多" : "比再上一个七天\(d > 0 ? "多" : "少") \(Engine.num(abs(d))) 分钟", up: b == 0 || abs(d) < 10 ? nil : d > 0)) }
        return o
    }

    // MARK: 提醒
    var alerts: [Nudge] {
        let r = data.remind, n = clock(); var o: [Nudge] = []
        if let t = r.train { for k in 0..<14 {
            guard let d = Engine.cal.date(byAdding: .day, value: k, to: n), let p = plan(on: d), let at = Engine.cal.date(bySettingHour: t / 60, minute: t % 60, second: 0, of: d), at > n, k > 0 || todayDone == nil else { continue }
            let body: String; switch p { case .t(let x): body = "\(items(x).count) 个动作，大约 \(minutes(x)) 分钟"; case .c(let c): body = "\(c.minutes) 分钟，\(c.about)" }
            o.append(Nudge(id: "train-\(k)", title: "今天练\(p.name)", body: body, date: at))
            // 会变的课表：这天要是没来，第二天问一句。练了以后提醒会重排，这条就没了
            if flow != nil, Flow.isLesson(p.id), !o.contains(where: { $0.id == "miss" }), let e = Engine.cal.date(byAdding: .day, value: 1, to: at), !Flow.isLesson(plan(on: e)?.id) { o.append(Nudge(id: "miss", title: "\(p.name)还没练", body: "今天来也行，点开就帮你挪好", date: e)) }
        } }
        if let t = r.weigh { o.append(Nudge(id: "weigh", title: "称一下体重", body: "起床后、吃早饭前称最准", minute: t, weekday: 0)) }
        if r.bed { o.append(Nudge(id: "bed", title: "该准备睡了", body: "你说好 \(Vital.clock(data.goals.sleep)) 睡，还有半小时", minute: (data.goals.sleep + 1410) % 1440)) }
        return o
    }

    // 练了多少：第一次是哪天、一共几次、几小时
    var life: (count: Int, hours: Int, since: Date?) { (data.sessions.count, data.sessions.reduce(0) { $0 + $1.minutes } / 60, data.sessions.map(\.start).min()) }
    var zones: [Vital.Zone] { Vital.zones(age: data.body?.age ?? 20, rest: data.person.rest ?? restAverage, max: data.person.max) }
    var restAverage: Double? { let v = (0..<14).compactMap { Engine.cal.date(byAdding: .day, value: -$0, to: clock()).flatMap { health(.rest, on: $0) } }; return v.isEmpty ? nil : (v.reduce(0, +) / Double(v.count)).rounded() }
    // 身体状态给教练便签用的话
    var bodyCoach: [String] {
        var o: [String] = []; let n = clock(), l = todayLog
        let low = (0..<3).allSatisfy { k in Engine.cal.date(byAdding: .day, value: -k, to: n).flatMap { log(on: $0).mood }.map { $0 <= 2 } ?? false }
        if low { o.append("连着几天都不好受。找个信得过的人说说话，今天不练也行。") }
        if l.tags.contains("不舒服") { o.append("身体不舒服就先歇着，好了再练，不会退步的。") }
        if let s = slept(on: n), s.hours < 6 { o.append("昨晚只睡了 \(Vital.hours(s.hours))。今天别加重量，练完早点睡。") }
        if let r = Vital.load(data.sessions, now: n).ratio, r >= 1.6 { o.append("这周练得比平时多很多。后面几天轻一点。") }
        return o
    }
}
extension Store {
    // 本月练了几小时
    var monthHours: Double { Double(data.sessions.filter { Engine.cal.isDate($0.end, equalTo: clock(), toGranularity: .month) }.reduce(0) { $0 + $1.minutes }) / 60 }
    // 教练便签：看你最近的记录说一句，按固定规则写的
    var coach: [String] {
        var o = bodyCoach
        let now = clock(), h = Engine.cal.component(.hour, from: now)
        if let l = data.sessions.map(\.end).max() { let d = Engine.days(l, now)
            if d >= 7 { o.append("隔了 \(d) 天。先用平时六成的重量，把感觉找回来。") } else if d == 0 { o.append("今天练过了。早点睡，肌肉是睡觉的时候长的。") } }
        else { o.append("第一次不用练多。把动作做对，就赢了。") }
        if streak >= 6 { o.append("已经连着动了 \(streak) 天。明天歇一天，不算偷懒。") }
        if let f = fit.t, case .t(let t)? = todayPlan, t.id != f.id, todayDone == nil { o.append("今天排的是\(t.name)，但是身上还没歇好。换成\(f.name)也行。") }
        if let e = eaten, !e.nonum, h >= 17, e.pGoal - e.p > 25 { o.append("饭票说蛋白还差 \(Int(e.pGoal - e.p)) 克。练完记得补上。") }
        if case .c(let c)? = todayPlan, todayDone == nil { o.append("今天是\(c.name)。慢一点没关系，做完就行。") }
        if case .t(let t)? = todayPlan, todayDone == nil, let i = items(t).first, let x = ex(i.ex) { o.append("今天先做\(x.name)。前两组就当热身，别着急加重量。") }
        o += ["记不住动作要点，就点训练里的问号。", "练不动的时候，做一组也比不做强。", "睡够了，比多练一天有用。", "重量放下去的时候慢一点，效果更好。"]
        return o
    }
}
