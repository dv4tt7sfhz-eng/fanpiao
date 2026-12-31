import SwiftUI
import UserNotifications

// MARK: - 5.6 饭票人格（MBTI）
//
// 用户：「软件多一些选择性，不同 MBTI 有不同的 UI 和推送策略」，方案见文档「饭票 · 16 型 MBTI 个性化方案」。
// 做法：16 型每型一套默认（首页样式、管饭猫说多少、说话语气、要不要数字、推送哪几条、每天最多几条），
// 选了类型就套上；每一项都能在设置里自己改。MBTI 只是入口，不准就改。

enum Tone: String, CaseIterable, Identifiable {
    case data, warm, hot, punchy, playful
    var id: String { rawValue }
    var name: String {
        switch self {
        case .data: return "数据型"
        case .warm: return "温暖型"
        case .hot: return "热情型"
        case .punchy: return "带劲型"
        case .playful: return "俏皮型"
        }
    }
    var sample: String {
        switch self {
        case .data: return "午餐 12:00：米饭 2 份 + 青菜，¥10.5，蛋白 33g"
        case .warm: return "午饭时间到啦，饭票帮你挑好了，吃饱饱再去上课"
        case .hot: return "冲呀！午饭吃完，今天的蛋白就搞定一大半～"
        case .punchy: return "还差 33g，午饭拿下！"
        case .playful: return "蛋白说它在午饭里等你，别让它等太久"
        }
    }
}

enum CatLevel: Int, CaseIterable, Identifiable {
    case quiet = 0, normal, chatty
    var id: Int { rawValue }
    var name: String { ["安静", "适中", "常在"][rawValue] }
}

enum PushKind: String, CaseIterable {
    case morning, preB, preL, preD, missedL, missedD, protein, behind, evening, tomorrow, mood, reveal, tea, weekly, back
    var name: String {
        switch self {
        case .morning: return "早上的清单"
        case .preB: return "早饭前"
        case .preL: return "午饭前"
        case .preD: return "晚饭前"
        case .missedL: return "午饭漏记"
        case .missedD: return "晚饭漏记"
        case .protein: return "蛋白还差很多"
        case .behind: return "进度落后"
        case .evening: return "晚上小结"
        case .tomorrow: return "明天排好了"
        case .mood: return "心情签到"
        case .reveal: return "今天的首页"
        case .tea: return "下午茶怎么点"
        case .weekly: return "周报"
        case .back: return "欢迎回来"
        }
    }
}

struct PType: Identifiable {
    let code: String
    /// 吃饭人格
    let name: String
    let one: String
    let style: HomeStyle
    var rotate = false
    let cat: CatLevel
    let tone: Tone
    var nonum = false
    /// 不用红字「超标」，换成「明天帮你调回来」
    var gentle = false
    /// 晚上第一句先说做得好的
    var goodFirst = false
    let pushes: [PushKind]
    let cap: Int
    /// 「蛋白还差很多」的门槛（克）
    var gap: Double = 30
    var id: String { code }
    var group: String {
        let s = code.contains("S"), j = code.hasSuffix("J")
        return s ? (j ? "守护者 SJ" : "体验派 SP") : (j ? "远见派 NJ" : "灵感派 NP")
    }
}

enum Persona {
    static let key = "fp.mbti"
    static let askedKey = "fp.personaAsked"
    static let toneKey = "fp.tone"
    static let catKey = "fp.catLevel"
    static let rotateKey = "fp.homeRotate"
    static let offsetKey = "fp.rotateOffset"
    static let pushKey = "fp.personaPush"

    static let types: [PType] = [
        PType(code: "ISTJ", name: "准点干饭人", one: "说到做到，按时按量", style: .receipt, cat: .quiet, tone: .data, pushes: [.morning, .preL, .preD, .tomorrow], cap: 4),
        PType(code: "ISFJ", name: "默默照顾人的饭友", one: "照顾别人，也要照顾好自己", style: .receipt, cat: .chatty, tone: .warm, gentle: true, goodFirst: true, pushes: [.morning, .preD, .evening], cap: 3),
        PType(code: "ESTJ", name: "干饭总指挥", one: "要结果，要效率", style: .receipt, cat: .quiet, tone: .data, pushes: [.morning, .preL, .preD, .evening, .weekly], cap: 4),
        PType(code: "ESFJ", name: "饭局组织者", one: "大家好，我才好", style: .receipt, cat: .chatty, tone: .hot, gentle: true, goodFirst: true, pushes: [.morning, .preL, .evening, .weekly], cap: 3),
        PType(code: "ISTP", name: "极简干饭人", one: "能用就行，别烦我", style: .bento, cat: .quiet, tone: .data, pushes: [.protein], cap: 1, gap: 40),
        PType(code: "ISFP", name: "好看就吃派", one: "看心情，要好看", style: .bento, cat: .normal, tone: .warm, gentle: true, goodFirst: true, pushes: [.preD], cap: 1),
        PType(code: "ESTP", name: "说吃就吃派", one: "现在就要，马上见效", style: .bento, cat: .normal, tone: .punchy, pushes: [.protein], cap: 2, gap: 20),
        PType(code: "ESFP", name: "快乐干饭人", one: "开心最重要", style: .bento, cat: .chatty, tone: .playful, gentle: true, pushes: [.preL, .tea, .weekly], cap: 2),
        PType(code: "INTJ", name: "最优解干饭人", one: "给我最优解，然后别打扰", style: .rings, cat: .quiet, tone: .data, pushes: [.tomorrow, .weekly], cap: 1),
        PType(code: "INFJ", name: "有意义地吃", one: "不完美也没关系", style: .rings, cat: .normal, tone: .warm, gentle: true, goodFirst: true, pushes: [.morning, .mood, .back], cap: 2),
        PType(code: "ENTJ", name: "目标干饭人", one: "定目标，冲", style: .rings, cat: .quiet, tone: .data, pushes: [.morning, .behind, .evening, .weekly], cap: 3),
        PType(code: "ENFJ", name: "带大家一起吃", one: "带着大家一起变好", style: .rings, cat: .chatty, tone: .hot, gentle: true, goodFirst: true, pushes: [.preL, .evening], cap: 2),
        PType(code: "INTP", name: "忘了吃饭的思考者", one: "先搞懂原理", style: .ticket, cat: .normal, tone: .playful, pushes: [.missedL, .missedD], cap: 2),
        PType(code: "INFP", name: "看心情吃饭的诗人", one: "按自己的心意，温柔一点", style: .ticket, cat: .chatty, tone: .warm, nonum: true, gentle: true, goodFirst: true, pushes: [.mood, .back], cap: 1),
        PType(code: "ENTP", name: "天天尝新派", one: "新鲜感，别无聊", style: .ticket, rotate: true, cat: .normal, tone: .playful, pushes: [.reveal, .missedL], cap: 2),
        PType(code: "ENFP", name: "热情饭搭子", one: "热情来得快，要一直有鼓励", style: .ticket, cat: .chatty, tone: .hot, gentle: true, goodFirst: true, pushes: [.preL, .evening, .back], cap: 2),
    ]
    static let byCode: [String: PType] = Dictionary(uniqueKeysWithValues: types.map { ($0.code, $0) })

    private static var d: UserDefaults { .standard }
    /// 截图用 -fpMBTI ENTP
    static var code: String { LaunchArgs.value("-fpMBTI") ?? d.string(forKey: key) ?? "" }
    static var type: PType? { byCode[code] }
    static var tone: Tone {
        if let t = Tone(rawValue: d.string(forKey: toneKey) ?? "") { return t }
        return type?.tone ?? .warm
    }
    static var cat: CatLevel {
        let v = d.object(forKey: catKey) as? Int ?? -1
        return CatLevel(rawValue: v) ?? type?.cat ?? .normal
    }
    static var gentle: Bool { type?.gentle ?? false }
    static var goodFirst: Bool { type?.goodFirst ?? false }
    static var rotate: Bool { LaunchArgs.has("-fpMBTI") ? (type?.rotate ?? false) : d.bool(forKey: rotateKey) }
    static var pushOn: Bool { d.object(forKey: pushKey) as? Bool ?? true }

    /// 每天换一个首页：四种轮着来，连着两天不会一样
    static func rotated(_ date: Date = Date(), offset: Int? = nil) -> HomeStyle {
        let o = offset ?? d.integer(forKey: offsetKey)
        let n = Int(date.timeIntervalSince1970 / 86400 + 8.0 / 24)
        return HomeStyle.daily[((n + o) % 4 + 4) % 4]
    }

    /// 选好类型：套上这一型的默认
    @MainActor
    static func apply(_ code: String, model: AppModel, ask: Bool = true) async {
        d.set(code, forKey: key)
        d.set(true, forKey: askedKey)
        guard let t = byCode[code] else { return }
        d.set(t.style.rawValue, forKey: HomeStyle.key)
        // 正在用「此刻场景」的不换掉（ENTP 的每天换除外）
        if t.rotate { d.set(false, forKey: UIMode.key) }
        d.set(t.rotate, forKey: rotateKey)
        d.set(-1, forKey: catKey)
        d.set("", forKey: toneKey)
        if t.nonum != (model.home?.nonum ?? false) { await model.herSet(["nonum": t.nonum]) }
        // 6.38 AI 帮着换的时候不弹「允许通知」
        if ask, pushOn, model.home?.prefs?.remind != true, await Reminders.ask() {
            await model.setPrefs(["remind": true])
        }
        PushPlan.reset()
        if let h = model.home { PushPlan.sync(h) }
    }

    /// 4 道吃饭小题：每题定一个字母
    static let quiz: [(q: String, a: String, b: String, ab: (String, String))] = [
        ("一个人去吃饭，你觉得？", "有点无聊，想叫人一起", "挺舒服的", ("E", "I")),
        ("看推荐时，你更想先知道？", "每样多少克、多少钱", "这样吃对我的目标有什么用", ("S", "N")),
        ("吃多了的时候，你更想听到？", "明天怎么调回来", "没关系，你已经做得很好", ("T", "F")),
        ("早上你更想？", "一睁眼就看到全天安排", "到饭点再说", ("J", "P")),
    ]
}

// MARK: - 按类型排推送（手机本地定时，不用服务器）

@MainActor
enum PushPlan {
    struct Item: Identifiable, Hashable {
        let kind: PushKind
        let at: Date
        let title: String
        let body: String
        var id: String { "fp.p.\(kind.rawValue).\(Int(at.timeIntervalSince1970))" }
    }
    private static var lastSig = ""
    private static let ignoredKey = "fp.pushIgnored"
    private static let countedKey = "fp.pushCounted"

    static func reset() { lastSig = "" }

    /// 今天和明天要推的（每天最多几条按类型；23 点到 7 点不推；已经做了的不推）
    static func items(_ h: HomeVM, now: Date = Date()) -> [Item] {
        guard let t = Persona.type else { return [] }
        let tone = Persona.tone
        let cal = Calendar.current
        let times = h.prefs?.times
        let ign = UserDefaults.standard.dictionary(forKey: ignoredKey) as? [String: Int] ?? [:]
        let moodLow = (h.x?.mood?.v ?? 3) <= 2
        var out: [Item] = []
        for day in 0...1 {
            // 5.8 开心日：今天不推
            if day == 0, PerkStore.happyToday { continue }
            guard let base = cal.date(byAdding: .day, value: day, to: cal.startOfDay(for: now)) else { continue }
            let today = day == 0
            let doy = cal.ordinality(of: .day, in: .year, for: base) ?? 0
            func at(_ hr: Double) -> Date { base.addingTimeInterval(hr * 3600) }
            func meal(_ s: String) -> Meal? { today ? h.meals.first(where: { $0.slot == s }) : nil }
            func mt(_ s: String) -> Double {
                switch s { case "b": return times?.b ?? 7.5; case "l": return times?.l ?? 12; default: return times?.d ?? 18 }
            }
            func done(_ s: String) -> Bool { meal(s)?.items.contains(where: \.done) ?? false }
            var dayItems: [Item] = []
            func add(_ k: PushKind, _ hr: Double, _ tb: (String, String)) {
                let d = at(hr)
                guard d > now.addingTimeInterval(60), hr >= 7, hr < 23 else { return }
                // 同一种推送连着 3 次没点开：隔一天推一次
                if (ign[k.rawValue] ?? 0) >= 3, doy % 2 == 1 { return }
                dayItems.append(Item(kind: k, at: d, title: tb.0, body: tb.1))
            }
            for k in t.pushes {
                switch k {
                case .morning: add(k, 7, PushText.morning(t, tone, today ? h : nil))
                case .preB, .preL, .preD:
                    let s = k == .preB ? "b" : k == .preL ? "l" : "d"
                    if !done(s) { add(k, mt(s) - 0.25, PushText.pre(t, tone, s, meal(s), mt(s))) }
                case .missedL, .missedD:
                    let s = k == .missedL ? "l" : "d"
                    if !done(s) { add(k, mt(s) + 2, PushText.missed(tone, s, mt(s) + 2)) }
                case .protein:
                    let left = h.T.protein - h.eaten.p
                    if !today || left >= t.gap { add(k, 19, PushText.protein(t, tone, today ? left : nil)) }
                case .behind:
                    if !today || h.eaten.p < h.T.protein * 0.5 { add(k, 17, PushText.behind(tone, today ? h : nil)) }
                case .evening: add(k, 21, PushText.evening(t, tone, today ? h : nil))
                case .tomorrow: add(k, 21.5, PushText.tomorrow(tone, mt("b")))
                case .mood: if !(today && h.x?.mood != nil) { add(k, 21, PushText.mood(tone)) }
                case .reveal:
                    if !today || Persona.rotate { add(k, 7.5, PushText.reveal(Persona.rotated(base))) }
                case .tea: add(k, 15, PushText.tea(tone))
                case .weekly, .back: break
                }
            }
            dayItems.sort { $0.at < $1.at }
            out += dayItems.prefix(t.cap)
        }
        // 周报：周日 20:00（INTJ 周一 8:00）；心情不好的那天不推分享
        if t.pushes.contains(.weekly), !moodLow {
            let wd = t.code == "INTJ" ? 2 : 1, hr = t.code == "INTJ" ? 8 : 20
            if let next = cal.nextDate(after: now, matching: DateComponents(hour: hr, weekday: wd), matchingPolicy: .nextTime),
               next.timeIntervalSince(now) < 8 * 86400 {
                out.append(Item(kind: .weekly, at: next, title: PushText.weeklyTitle(t, tone), body: PushText.weeklyBody(t, tone)))
            }
        }
        // 欢迎回来：3 天没打开才会推（每次打开都往后挪）
        if t.pushes.contains(.back), let b = cal.date(byAdding: .day, value: 3, to: cal.startOfDay(for: now)) {
            out.append(Item(kind: .back, at: b.addingTimeInterval(12 * 3600), title: "欢迎回来", body: "从今天的午饭开始就好，饭票已经帮你挑好了。"))
        }
        return out
    }

    /// 每次首页刷新都调：没变就什么都不做
    static func sync(_ h: HomeVM) {
        let c = UNUserNotificationCenter.current()
        let on = Persona.type != nil && Persona.pushOn && (h.prefs?.remind ?? false)
        let list = on ? items(h) : []
        let sig = list.map { "\($0.id)|\($0.body)" }.joined(separator: ";")
        guard sig != lastSig else { return }
        lastSig = sig
        Task {
            // 推了没点开的，记一次「没理」
            let delivered = await c.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix("fp.p.") }
            let ud = UserDefaults.standard
            var counted = Set(ud.stringArray(forKey: countedKey) ?? [])
            var ign = ud.dictionary(forKey: ignoredKey) as? [String: Int] ?? [:]
            for id in delivered where !counted.contains(id) {
                counted.insert(id)
                let k = id.split(separator: ".").dropFirst(2).first.map(String.init) ?? ""
                ign[k, default: 0] += 1
            }
            ud.set(Array(counted.suffix(200)), forKey: countedKey)
            ud.set(ign, forKey: ignoredKey)
            let pending = await c.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("fp.p.") }
            c.removePendingNotificationRequests(withIdentifiers: pending)
            for it in list {
                let n = UNMutableNotificationContent()
                n.title = it.title
                n.body = it.body
                n.sound = .default
                n.threadIdentifier = "fanpiao"
                let dc = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: it.at)
                try? await c.add(UNNotificationRequest(identifier: it.id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)))
            }
        }
    }

    /// 点开了：这种推送不算「没理」了
    nonisolated static func opened(_ id: String) {
        guard id.hasPrefix("fp.p.") else { return }
        let k = id.split(separator: ".").dropFirst(2).first.map(String.init) ?? ""
        let ud = UserDefaults.standard
        var ign = ud.dictionary(forKey: ignoredKey) as? [String: Int] ?? [:]
        ign[k] = 0
        ud.set(ign, forKey: ignoredKey)
    }
}

/// 推送文案：同一件事，按语气说
enum PushText {
    private static func name(_ s: String) -> String { s == "b" ? "早饭" : s == "l" ? "午饭" : s == "d" ? "晚饭" : "加餐" }
    private static func hm(_ h: Double) -> String { String(format: "%d:%02d", Int(h), Int((h - Double(Int(h))) * 60 + 0.5)) }

    static func morning(_ t: PType, _ tone: Tone, _ h: HomeVM?) -> (String, String) {
        let cost = h.map { "约 ¥\(Fmt.yuan($0.planned.cost))" } ?? ""
        let p = h.map { "蛋白 \(Fmt.n($0.T.protein))g" } ?? "蛋白目标"
        switch tone {
        case .data: return (t.code == "ENTJ" ? "今天的目标" : "今天的清单", "三顿已排好\(cost.isEmpty ? "" : "，\(cost)")，\(p)。打开看明细。")
        case .warm: return ("早上好", t.code == "INFJ" ? "今天的小目标：吃够蛋白就好，不用每样都完美。" : "今天的饭都排好啦，照着吃就好。")
        case .hot: return ("早呀！", "今天的饭排好啦，和室友约一顿？")
        case .punchy: return ("开工", "今天 \(p)，冲。")
        case .playful: return ("早", "今天的饭已经在排队等你了。")
        }
    }

    static func pre(_ t: PType, _ tone: Tone, _ s: String, _ m: Meal?, _ time: Double) -> (String, String) {
        let n = name(s)
        let what = m.map { $0.items.prefix(3).map(\.n).joined(separator: "、") } ?? ""
        let detail = m.map { "¥\(Fmt.yuan($0.sum.cost))，蛋白 \(Fmt.n($0.sum.p))g" } ?? ""
        if t.code == "ISFP" { return ("今天的\(n)有点好看", what.isEmpty ? "打开看看今天推荐什么。" : "\(what)，\(detail)。") }
        if t.code == "ESFJ" || t.code == "ENFJ" { return ("\(n)时间快到了", "约室友一起去？\(what.isEmpty ? "" : "今天吃\(what)。")") }
        switch tone {
        case .data: return ("\(n) \(hm(time))", what.isEmpty ? "打开看今天吃什么。" : "\(what)，\(detail)")
        case .warm: return ("\(n)时间快到啦", what.isEmpty ? "饭票帮你挑好了，吃饱饱～" : "饭票帮你挑好了：\(what)。")
        case .hot: return ("\(n)走起！", what.isEmpty ? "吃完今天就搞定一大半～" : "\(what)，吃完今天就搞定一大半～")
        case .punchy: return ("\(n)", what.isEmpty ? "15 分钟后开吃。" : "\(what)。拿下。")
        case .playful: return ("\(n)在等你", what.isEmpty ? "它说它快凉了。" : "\(what)说它们快凉了。")
        }
    }

    static func missed(_ tone: Tone, _ s: String, _ at: Double) -> (String, String) {
        let n = name(s)
        switch tone {
        case .data: return ("\(n)还没记", "现在 \(hm(at))，吃了就点一下，没吃就吃点。")
        case .warm: return ("\(n)吃了吗？", "吃了点一下就好；还没吃的话，先去吃点东西吧。")
        case .hot: return ("\(n)吃了没！", "别饿着，吃了点一下～")
        case .punchy: return ("\(n)？", "还没记。")
        case .playful: return ("现在 \(hm(at))", "\(n)还没吃。大脑也是要吃饭的。")
        }
    }

    static func protein(_ t: PType, _ tone: Tone, _ left: Double?) -> (String, String) {
        let g = left.map { "\(Fmt.n($0))g" } ?? "不少"
        switch tone {
        case .data: return ("蛋白还差 \(g)", "牛奶 2 盒约 ¥5 补齐。")
        case .punchy: return ("还差 \(g) 蛋白", "今晚能拿下吗？")
        case .warm: return ("蛋白还差一点", "睡前来杯牛奶就好。")
        case .hot: return ("就差一点点！", "蛋白还差 \(g)，加个鸡蛋就搞定～")
        case .playful: return ("蛋白余额不足", "还差 \(g)，建议充值一盒牛奶。")
        }
    }

    static func behind(_ tone: Tone, _ h: HomeVM?) -> (String, String) {
        let pct = h.map { "\(Int(min(1, $0.eaten.p / max(1, $0.T.protein)) * 100))%" } ?? "不到一半"
        return ("进度：蛋白 \(pct)", tone == .data ? "晚饭照计划吃可以补回来。" : "晚饭多吃点肉蛋奶，还来得及。")
    }

    static func evening(_ t: PType, _ tone: Tone, _ h: HomeVM?) -> (String, String) {
        guard let h else { return ("晚上小结", "看看今天吃得怎么样，明天的饭也排好了。") }
        let done = h.meals.filter { m in m.items.contains(where: \.done) }.count
        let all = h.meals.filter { !$0.items.isEmpty && !$0.skip }.count
        let pct = Int(min(1, h.eaten.p / max(1, h.T.protein)) * 100)
        if t.goodFirst {
            return ("今天辛苦啦", done > 0 ? "今天好好吃了 \(done) 顿，你把自己照顾得很好。明天的饭也排好啦。" : "不管今天吃得怎样，明天的饭已经排好啦。")
        }
        switch tone {
        case .data: return ("今天完成 \(pct)%", "记了 \(done)/\(all) 顿。\(pct >= 100 ? "达标。" : "差一点，明天补。")")
        default: return ("今天的小结", "记了 \(done) 顿，蛋白完成 \(pct)%。")
        }
    }

    static func tomorrow(_ tone: Tone, _ b: Double) -> (String, String) {
        tone == .data ? ("明日方案已排好", "早餐 \(hm(b))。打开可以一键改。") : ("明天的饭排好啦", "早餐 \(hm(b))，早点睡。")
    }

    static func mood(_ tone: Tone) -> (String, String) {
        ("今天过得怎么样？", "不管吃了什么，记下来就很好。点一下记个心情。")
    }

    static func reveal(_ s: HomeStyle) -> (String, String) {
        ("今天的首页换成了「\(s.name)」", "换个心情吃饭？")
    }

    static func tea(_ tone: Tone) -> (String, String) {
        ("想喝奶茶？", "三分糖、不加奶盖，一样好喝，少 200 千卡左右。")
    }

    static func weeklyTitle(_ t: PType, _ tone: Tone) -> String { tone == .data ? "本周数据" : "这周的你" }
    static func weeklyBody(_ t: PType, _ tone: Tone) -> String {
        t.code.hasPrefix("E") && t.code.contains("F") ? "这周吃得怎么样？生成一张卡发给朋友看看。" : "这周吃够了几天、花了多少，打开看看。"
    }
}

// MARK: - 选类型 / 4 道小题 / 吃饭人格卡

struct PersonaSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var step: Int
    @State private var ans: [Int] = []
    @State private var code: String
    @State private var image: Image?

    init(start: Int = 0, code: String = "") {
        _step = State(initialValue: start)
        _code = State(initialValue: code)
    }

    var body: some View {
        SheetFrame(title: "我的饭票人格") {
            Group {
                if step == 0 { pick }
                else if step <= 4 { question(step - 1) }
                else { result }
            }
            .transition(.opacity.combined(with: .offset(y: 10)))
            .animation(.spring(response: 0.4, dampingFraction: 0.86), value: step)
        }
        .task {
            if let s = LaunchArgs.value("-fpPersonaStep"), let n = Int(s) { step = n; if n == 5, code.isEmpty { code = Persona.code.isEmpty ? "ENFP" : Persona.code } }
        }
    }

    private var pick: some View {
        VStack(alignment: .leading, spacing: 14) {
            EmblemHeader(kind: .persona, height: 190)
            Text("选你的 MBTI，首页、饭票说话的方式和提醒会换成适合你的样子。不准随时能改。")
                .font(.system(size: 14)).foregroundStyle(PS.ink2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(Persona.types) { t in
                    let on = t.code == Persona.code
                    Button { withAnimation { code = t.code; step = 5 } } label: {
                        VStack(spacing: 3) {
                            Text(t.code).font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                            Text(t.name).font(.system(size: 9.5, weight: .semibold)).foregroundStyle(PS.ink2).lineLimit(2).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).frame(height: 64)
                        .glassCard(cornerRadius: 16, tint: on ? PS.red.opacity(0.3) : nil, interactive: true)
                    }
                    .buttonStyle(.press(0.94))
                }
            }
            Button { withAnimation { ans = []; step = 1 } } label: {
                Label("不知道？做 4 道吃饭小题", systemImage: "questionmark.bubble.fill")
                    .font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
            Button {
                UserDefaults.standard.set(true, forKey: Persona.askedKey)
                dismiss()
            } label: {
                Text("先跳过").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2).frame(maxWidth: .infinity).frame(height: 40)
            }
        }
    }

    private func question(_ i: Int) -> some View {
        let q = Persona.quiz[i]
        return VStack(alignment: .leading, spacing: 16) {
            Text("第 \(i + 1) / 4 题").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink3)
            Text(q.q).font(.system(size: 24, weight: .heavy)).foregroundStyle(.white)
            ForEach(0..<2, id: \.self) { k in
                Button {
                    ans.append(k)
                    if ans.count == 4 {
                        code = zip(Persona.quiz, ans).map { $1 == 0 ? $0.ab.0 : $0.ab.1 }.joined()
                        withAnimation { step = 5 }
                    } else { withAnimation { step += 1 } }
                } label: {
                    Text(k == 0 ? q.a : q.b)
                        .font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).frame(minHeight: 64)
                        .glassCard(cornerRadius: 20, interactive: true)
                }
                .buttonStyle(.press(0.96))
            }
        }
        .id(i)
    }

    private var result: some View {
        VStack(spacing: 16) {
            PersonaCard(code: code).frame(maxWidth: .infinity)
            Button {
                Task { await Persona.apply(code, model: model); dismiss() }
            } label: {
                Text("就用这个").font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 54).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
            HStack(spacing: 10) {
                if let image {
                    ShareLink(item: image, preview: SharePreview("我的饭票人格", image: image)) {
                        Label("分享", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 46).glassCapsule()
                    }
                }
                Button { withAnimation { step = 0 } } label: {
                    Label("重新选", systemImage: "arrow.uturn.left").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 46).glassCapsule()
                }
                .buttonStyle(.press(0.96))
            }
        }
        .task(id: code) {
            let r = ImageRenderer(content: PersonaCard(code: code).frame(width: 340))
            r.scale = 3
            if let ui = r.uiImage { image = Image(uiImage: ui) }
        }
    }
}

/// 吃饭人格卡：可以分享
struct PersonaCard: View {
    let code: String
    var body: some View {
        let t = Persona.byCode[code]
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("我的饭票人格").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white.opacity(0.7))
                Spacer()
                Text(t?.group ?? "").font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.6))
            }
            Text(code).font(.system(size: 64, weight: .black, design: .rounded)).foregroundStyle(.white)
            Text(t?.name ?? "").font(.system(size: 26, weight: .heavy)).foregroundStyle(hx(0xffd27a))
            Text(t?.one ?? "").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
            Spacer(minLength: 8)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("首页：\(t?.style.name ?? "")\(t?.rotate == true ? "（每天换）" : "")")
                    Text("说话：\(t?.tone.name ?? "")")
                    Text("每天最多提醒 \(t?.cap ?? 0) 次")
                }
                .font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            Text("饭票 · 下一顿，吃这个").font(.system(size: 11, weight: .heavy)).foregroundStyle(.white.opacity(0.5))
        }
        .padding(22)
        .frame(height: 420)
        .background {
            // 6.25 人格卡垫这一型的科幻人格图（专属功能页同一套），图在右下，左上压暗放字
            ZStack {
                Color.black
                PTypeImage(code: code)
                    .mask(LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0), .init(color: .black, location: 0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                LinearGradient(stops: [.init(color: .black.opacity(0.55), location: 0), .init(color: .clear, location: 0.55)], startPoint: .top, endPoint: .bottom)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .depthTilt(12, shine: true, radius: 28)
    }
}

// MARK: - 设置里的「我的饭票人格」

struct PersonaSettings: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Persona.key) private var code = ""
    @AppStorage(Persona.catKey) private var cat = -1
    @AppStorage(Persona.toneKey) private var tone = ""
    @AppStorage(Persona.pushKey) private var push = true
    @State private var sheet = false
    @State private var preview = false

    var body: some View {
        let t = Persona.byCode[LaunchArgs.value("-fpMBTI") ?? code]
        VStack(alignment: .leading, spacing: 14) {
            Button { sheet = true } label: {
                HStack(spacing: 12) {
                    Text(t?.code ?? "?").font(.system(size: 22, weight: .black, design: .rounded)).foregroundStyle(PS.onRed)
                        .frame(width: 66, height: 50).background(PS.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t?.name ?? "还没选").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                        Text(t == nil ? "选 MBTI 或做 4 道小题" : "\(t!.group) · 点这里换").font(.system(size: 12)).foregroundStyle(PS.ink2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(PS.ink3)
                }
            }
            .buttonStyle(.press(0.97))
            VStack(alignment: .leading, spacing: 6) {
                Text("饭票说多少").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
                Picker("饭票", selection: $cat) {
                    Text("按类型").tag(-1)
                    ForEach(CatLevel.allCases) { Text($0.name).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
            }
            HStack {
                Text("说话语气")
                Spacer()
                Picker("说话语气", selection: $tone) {
                    Text("按类型").tag("")
                    ForEach(Tone.allCases) { Text($0.name).tag($0.rawValue) }
                }
            }
            Text(Persona.tone.sample).font(.system(size: 12.5)).foregroundStyle(PS.ink3)
            Toggle("按我的类型推送", isOn: $push)
                .onChange(of: push) { _, _ in PushPlan.reset(); if let h = model.home { PushPlan.sync(h) } }
            Button { preview = true } label: {
                HStack { Text("看看今天会收到哪些提醒"); Spacer(); Image(systemName: "chevron.right").foregroundStyle(PS.ink3) }
            }
            .foregroundStyle(.white)
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
        .sheet(isPresented: $sheet) { PersonaSheet().environment(model) }
        .sheet(isPresented: $preview) { PushPreview().environment(model) }
    }
}

/// 推送预览：今天、明天会收到哪几条
struct PushPreview: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        SheetFrame(title: "提醒预览", bg: "bg_push", cold: true) {
            EmblemHeader(kind: .push, height: 180)
            let t = Persona.type
            Text(t == nil ? "还没选类型，先在「我的饭票人格」里选一个。" : "\(t!.code) \(t!.name)：每天最多 \(t!.cap) 条，23 点到 7 点不推；已经做了的事不会再提醒；同一种提醒连着 3 次没点开，就隔一天推一次。")
                .font(.system(size: 14)).foregroundStyle(PS.ink2)
            if model.home?.prefs?.remind != true {
                Text("提醒现在是关着的：在设置的「提醒」里打开。").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.warn)
            }
            let list = model.home.map { PushPlan.items($0) } ?? []
            if list.isEmpty {
                Text("今天和明天没有要推的。").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
            }
            ForEach(list) { it in
                HStack(alignment: .top, spacing: 12) {
                    Text(Self.when(it.at)).font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(PS.red).frame(width: 78, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(it.title).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        Text(it.body).font(.system(size: 13)).foregroundStyle(PS.ink2)
                        Text(it.kind.name).font(.system(size: 11, weight: .bold)).foregroundStyle(PS.ink3)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .glassCard(cornerRadius: 18)
            }
        }
    }

    static func when(_ d: Date) -> String {
        let c = Calendar.current
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        let day = c.isDateInToday(d) ? "今天" : c.isDateInTomorrow(d) ? "明天" : "\(c.component(.month, from: d))/\(c.component(.day, from: d))"
        return "\(day) \(f.string(from: d))"
    }
}
