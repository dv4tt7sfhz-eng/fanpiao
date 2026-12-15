import SwiftUI

// MARK: - 6.12 每型专属功能 · 第八批（每型再加 1 个；从「MBTI 方案」每型 30 项里挑、和前七批不重复，都只在手机上算）
//
// ISTJ 菜品备注       ISFJ 省钱小办法     ESTJ 周日 5 分钟复盘   ESFJ 饭搭子排班
// ISTP 自制菜计算     ISFP 好看的低糖甜品 ESTP 我饿了           ESFP 主题周
// INTJ 偏离警报       INFJ 精力和吃饭     ENTJ 1 分钟早会        ENFJ 一周不剩饭
// INTP 最少决定的一周 INFP 菜的小故事     ENTP 新组合实验室      ENFP 这周的故事
// 钛与光：卡片是玻璃，数字细、大；彩色只给数据（钱蓝、蛋白红、热量绿），提醒才用橙色，打勾用银白。
// 每个功能的 glyph 不能和以前的重复（钛徽章按字找图标）。

extension Perk {
    static let meta8: [Perk: PerkMeta6] = [
        .dishNote: .init(owner: "ISTJ", name: "菜品备注", sub: "给每样吃的写一句备注，比如「二食堂这家偏咸」", icon: "note.text", glyph: "注"),
        .saveTips: .init(owner: "ISFJ", name: "省钱小办法", sub: "每周一条省钱又吃够蛋白的办法", icon: "yensign.arrow.circlepath", glyph: "俭"),
        .sundayReview: .init(owner: "ESTJ", name: "周日 5 分钟复盘", sub: "固定 3 个问题，5 分钟答完这一周", icon: "checklist.checked", glyph: "盘"),
        .buddyShift: .init(owner: "ESFJ", name: "饭搭子排班", sub: "这周每顿和谁一起吃，提前排好发到群里", icon: "calendar.badge.clock", glyph: "班"),
        .homeCook: .init(owner: "ISTP", name: "自制菜计算", sub: "宿舍自己做的菜，按用料算每份多少蛋白、多少钱", icon: "frying.pan", glyph: "厨"),
        .sweets: .init(owner: "ISFP", name: "好看的低糖甜品", sub: "想吃甜的时候，挑好看、糖又少一点的", icon: "birthday.cake", glyph: "甜"),
        .hungry: .init(owner: "ESTP", name: "我饿了", sub: "一按就给现在最快能吃到的，不用想", icon: "bolt.circle", glyph: "饿"),
        .themeWeek: .init(owner: "ESFP", name: "主题周", sub: "辣味周、面食周……每周一个主题，配更好的吃法", icon: "sparkles.tv", glyph: "题"),
        .drift: .init(owner: "INTJ", name: "偏离警报", sub: "连续 3 天没吃够才算偏离，偶尔一次不打扰", icon: "waveform.path.ecg", glyph: "偏"),
        .energy: .init(owner: "INFJ", name: "精力和吃饭", sub: "每天点一下精力好不好，看和吃得够不够有没有关系", icon: "battery.75percent", glyph: "能"),
        .brief: .init(owner: "ENTJ", name: "1 分钟早会", sub: "早上 4 张卡，把今天的目标、钱、吃什么一次说完", icon: "sunrise", glyph: "晨"),
        .noWaste: .init(owner: "ENFJ", name: "一周不剩饭", sub: "发起一周不剩饭，每天点亮一格，叫上朋友一起", icon: "leaf.arrow.triangle.circlepath", glyph: "净"),
        .fewChoices: .init(owner: "INTP", name: "最少决定的一周", sub: "一周只用 4 样东西轮着吃，每顿不用再想", icon: "square.grid.2x2", glyph: "少"),
        .foodStory: .init(owner: "INFP", name: "菜的小故事", sub: "常吃的东西，背后的来历和小知识", icon: "book.pages", glyph: "故"),
        .comboLab: .init(owner: "ENTP", name: "新组合实验室", sub: "把没一起吃过的两样配在一起试试", icon: "flask", glyph: "混"),
        .weekStory: .init(owner: "ENFP", name: "这周的故事", sub: "把这一周吃的饭写成一章小故事", icon: "book.closed", glyph: "章"),
    ]
}

/// 第八批每一页的内容（Perk7View 的 default 走到这里）
struct Perk8View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .dishNote: DishNoteView()
        case .saveTips: SaveTipsView()
        case .sundayReview: SundayReviewView(h: h)
        case .buddyShift: BuddyShiftView()
        case .homeCook: HomeCookView()
        case .sweets: SweetsView()
        case .hungry: HungryView()
        case .themeWeek: ThemeWeekView()
        case .drift: DriftView(h: h)
        case .energy: EnergyView(h: h)
        case .brief: BriefView(h: h)
        case .noWaste: NoWasteView()
        case .fewChoices: FewChoicesView()
        case .foodStory: FoodStoryView()
        case .comboLab: ComboLabView()
        case .weekStory: WeekStoryView(h: h)
        default: Perk9View(perk: perk, h: h)
        }
    }
}

// MARK: - 共用

let blue8 = Color(hex: 0x0a84ff)
let red8 = Color(hex: 0xff375f)
let green8 = Color(hex: 0x30d158)
let orange8 = Color(hex: 0xff9f0a)

struct Cap8: View {
    let t: String
    var body: some View { Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2) }
}

struct Note8: View {
    let t: String
    var body: some View { Text(t).font(.system(size: 12)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true) }
}

struct Num8: View {
    let text: String
    var unit = ""
    var glow: Color = .white
    var size: CGFloat = 48
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(text).font(.system(size: size, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                .contentTransition(.numericText())
            if !unit.isEmpty { Text(unit).font(.system(size: size * 0.3, weight: .light)).foregroundStyle(PS.ink3) }
        }
        .shadow(color: glow.opacity(0.45), radius: 16)
    }
}

struct Btn8: View {
    let t: String
    var primary = true
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(t).font(.system(size: 16, weight: .semibold)).foregroundStyle(primary ? .black : .white)
                .frame(maxWidth: .infinity).frame(height: 48)
                .background(Capsule().fill(primary ? AnyShapeStyle(PS.done) : AnyShapeStyle(Color.white.opacity(0.07))))
                .overlay(Capsule().strokeBorder(Color.white.opacity(primary ? 0 : 0.14), lineWidth: 0.5))
        }
        .buttonStyle(.press(0.97))
    }
}

struct Field8: View {
    let ph: String
    @Binding var text: String
    var num = false
    var body: some View {
        TextField(ph, text: $text, axis: num ? .horizontal : .vertical).keyboardType(num ? .decimalPad : .default)
            .font(.system(size: 15)).foregroundStyle(.white)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
    }
}

struct Dot8: View {
    var color: Color = .white
    var size: CGFloat = 8
    var body: some View { Circle().fill(color).frame(width: size, height: size).shadow(color: color.opacity(0.9), radius: size * 0.6) }
}

struct Chip8: View {
    let t: String
    let on: Bool
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(t).font(.system(size: 13.5, weight: on ? .semibold : .regular)).foregroundStyle(on ? .black : .white)
                .padding(.horizontal, 13).frame(height: 34)
                .background(Capsule().fill(on ? AnyShapeStyle(PS.done) : AnyShapeStyle(Color.white.opacity(0.06))))
                .overlay(Capsule().strokeBorder(Color.white.opacity(on ? 0 : 0.12), lineWidth: 0.5))
        }
        .buttonStyle(.press(0.95))
    }
}

struct Loading8: View {
    @State private var on = false
    var body: some View {
        Circle().fill(Color.white).frame(width: 8, height: 8)
            .shadow(color: .white.opacity(0.9), radius: on ? 12 : 4)
            .scaleEffect(on ? 1.25 : 0.8).opacity(on ? 1 : 0.4)
            .frame(maxWidth: .infinity).padding(.vertical, 40)
            .onAppear { withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { on = true } }
    }
}

struct Empty8: View {
    let t: String
    var body: some View {
        Text(t).font(.system(size: 14)).foregroundStyle(PS.ink2).frame(maxWidth: .infinity, alignment: .leading).padding(16).glassCard(cornerRadius: 20)
    }
}

/// 存成 JSON 的值（只在手机上）
struct Box8<T: Codable> {
    let key: String
    let empty: T
    func load() -> T { (UserDefaults.standard.data(forKey: key)).flatMap { try? JSONDecoder().decode(T.self, from: $0) } ?? empty }
    func save(_ v: T) { if let d = try? JSONEncoder().encode(v) { UserDefaults.standard.set(d, forKey: key) } }
}

func md8(_ d: String) -> String {
    let p = d.split(separator: "-")
    guard p.count == 3 else { return d }
    return "\(Int(p[1]) ?? 0)/\(Int(p[2]) ?? 0)"
}

/// 展示用的名字：去掉「（生）」「(生)」这类括号说明
func clean8(_ n: String) -> String {
    var t = n
    for x in ["（生）", "(生)", "（干）", "(干)"] { t = t.replacingOccurrences(of: x, with: "") }
    return t
}

func n8(_ s: String) -> Double { Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }

/// 这一周（周一开始）在一年里是第几周，用来每周换一条
func weekIndex8(_ n: Int) -> Int {
    var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    let w = c.component(.weekOfYear, from: Date()) + c.component(.yearForWeekOfYear, from: Date()) * 53
    return ((w % n) + n) % n
}

func weekKey8() -> String {
    var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    return "\(c.component(.yearForWeekOfYear, from: Date()))-W\(c.component(.weekOfYear, from: Date()))"
}

/// 今天是这周的第几天（周一 = 0）
func weekday8() -> Int {
    let w = Calendar(identifier: .gregorian).component(.weekday, from: Date())   // 周日 = 1
    return (w + 5) % 7
}

let weekNames8 = ["一", "二", "三", "四", "五", "六", "日"]

/// 一条细的光带进度（银白，或者数据色）
struct Bar8: View {
    let v: Double
    var color: Color = .white
    var on = true
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Color.white.opacity(0.07))
                .overlay(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [color.opacity(0.95), color.opacity(0.4)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(3, g.size.width * CGFloat(min(1, max(0, v))) * (on ? 1 : 0.02)))
                        .shadow(color: color.opacity(0.5), radius: 4)
                }
        }
        .frame(height: 4)
    }
}

// MARK: ISTJ 菜品备注

struct DishNoteView: View {
    @Environment(AppModel.self) private var model
    private let box = Box8<[String: String]>(key: "fp.p8.dishNotes", empty: [:])
    @State private var notes: [String: String] = [:]
    @State private var foods: [Hist7.Food]?
    @State private var recent: [String] = []
    @State private var ago: [String: Int] = [:]
    @State private var q = ""
    @State private var editing: String?
    @State private var draft = ""

    private var list: [Hist7.Food] {
        guard let foods else { return [] }
        let rank = Dictionary(uniqueKeysWithValues: recent.enumerated().map { ($1, $0) })
        let f = q.isEmpty ? foods : foods.filter { $0.n.contains(q) }
        return f.sorted { a, b in
            let na = notes[a.id] != nil, nb = notes[b.id] != nil
            if na != nb { return na }
            let ra = rank[a.id] ?? 999, rb = rank[b.id] ?? 999
            return ra != rb ? ra < rb : a.n < b.n
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Num8(text: "\(notes.count)", unit: "条备注")
                Spacer()
                Text("写过的排在最前面").font(.system(size: 13)).foregroundStyle(PS.ink3)
            }
            .padding(16).glassCard(cornerRadius: 22)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(PS.ink3)
                TextField("找一样吃的", text: $q).foregroundStyle(.white)
            }
            .font(.system(size: 15)).padding(.horizontal, 14).frame(height: 42)
            .background(Capsule().fill(Color.white.opacity(0.06)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
            if foods == nil { Loading8() }
            else {
                VStack(spacing: 0) {
                    ForEach(Array(list.prefix(24).enumerated()), id: \.element.id) { i, f in
                        row(f)
                        if i < min(24, list.count) - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
                Note8(t: "备注只存在这台手机上。最近吃过的排在前面。")
            }
        }
        .task {
            notes = box.load()
            guard let h = await model.hist7(21) else { foods = []; return }
            var seen: [String] = []
            for (k, d) in h.days.reversed().enumerated() { for it in d.items where !seen.contains(it.id) { seen.append(it.id); ago[it.id] = k } }
            recent = seen
            foods = h.pool
            if LaunchArgs.has("-fpPerk") && notes.isEmpty {
                let demo = ["泡牛奶比泡水好吃，加半根香蕉", "冰的直接喝会胀，热一下", "二食堂中午这家偏咸"]
                for (i, id) in seen.prefix(3).enumerated() { notes[id] = demo[i] }
            }
        }
    }

    @ViewBuilder private func row(_ f: Hist7.Food) -> some View {
        let open = editing == f.id
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                    if open { commit() } else { editing = f.id; draft = notes[f.id] ?? "" }
                }
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: notes[f.id] == nil ? "square.and.pencil" : "note.text")
                        .font(.system(size: 14)).foregroundStyle(notes[f.id] == nil ? PS.ink3 : .white)
                        .frame(width: 20).padding(.top, 2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(f.n).font(.system(size: 15.5, weight: .medium)).foregroundStyle(.white)
                        if let t = notes[f.id], !open {
                            Text(t).font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    if let k = ago[f.id] { Text(k == 0 ? "今天吃过" : "\(k) 天前").font(.system(size: 11)).foregroundStyle(PS.ink3).monospacedDigit() }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                Field8(ph: "比如：这家偏咸 / 选大份更划算", text: $draft)
                HStack(spacing: 10) {
                    if notes[f.id] != nil {
                        Button("删掉") { withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { notes[f.id] = nil; box.save(notes); editing = nil } }
                            .font(.system(size: 14)).foregroundStyle(PS.ink2)
                    }
                    Spacer()
                    Button { withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { commit() } } label: {
                        Text("存好").font(.system(size: 14, weight: .semibold)).foregroundStyle(.black)
                            .padding(.horizontal, 18).frame(height: 34).background(Capsule().fill(PS.done))
                    }
                    .buttonStyle(.press(0.95))
                }
            }
        }
        .padding(.vertical, 11)
    }

    private func commit() {
        guard let id = editing else { return }
        let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        notes[id] = t.isEmpty ? nil : t
        box.save(notes)
        editing = nil
    }
}

// MARK: ISFJ 省钱小办法

struct SaveTipsView: View {
    @Environment(AppModel.self) private var model
    struct TipRow: Hashable { let t: String; let how: String }
    static let tips: [TipRow] = [
        .init(t: "鸡蛋是最便宜的好蛋白", how: "早餐、加餐都能放一个。煮蛋一次多煮几个，放宿舍冰箱两三天没问题。"),
        .init(t: "食堂的「荤菜半份」更划算", how: "很多食堂荤菜可以打半份，两个半份比一个整份多一种菜，钱差不多。"),
        .init(t: "豆腐、豆干便宜又有蛋白", how: "同样花几块钱，豆制品的蛋白常常比肉多。素菜里优先挑带豆腐的。"),
        .init(t: "牛奶买大盒的", how: "1 升装平均下来比小盒便宜不少。宿舍有冰箱就买大的，没冰箱买常温的。"),
        .init(t: "米饭打少一点，菜多一点", how: "主食吃饱不难，蛋白才是缺的。少一两米饭，把钱换成一个蛋。"),
        .init(t: "外卖凑满减不如不凑", how: "为了满减多点的那样，往往是最不需要的。先看看一个人吃够没有。"),
        .init(t: "囤货挑「耐放 + 高蛋白」", how: "燕麦、奶粉、即食鸡胸、罐头鱼都放得住。买前先看囤货柜里还剩什么。"),
        .init(t: "奶茶换成纯牛奶 + 自己加点糖", how: "想喝甜的可以，但一杯奶茶的钱够买好几盒奶，蛋白还多。"),
        .init(t: "晚上食堂快关门时去", how: "有的窗口快收摊会打折或者给得多。时间别太晚，免得没得挑。"),
        .init(t: "拼单的配送费分一分", how: "和室友一起点同一家，配送费、包装费分开算，一个人省好几块。"),
        .init(t: "一周定一次「最省钱的那天」", how: "挑一天只吃食堂最便宜的组合，蛋白照样够。别天天这样，一周一天就好。"),
        .init(t: "水果挑当季的", how: "当季的水果又多又便宜。反季的贵，营养也差不多。"),
    ]
    @State private var best: [Hist7.Food] = []
    @State private var show = false

    var body: some View {
        let i = weekIndex8(Self.tips.count)
        let tip = Self.tips[i]
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Cap8(t: "这周的一条")
                    Spacer()
                    Text("\(i + 1) / \(Self.tips.count)").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3).monospacedDigit()
                }
                Text(tip.t).font(.system(size: 26, weight: .light)).foregroundStyle(.white)
                    .shadow(color: blue8.opacity(0.35), radius: 14)
                    .fixedSize(horizontal: false, vertical: true)
                Text(tip.how).font(.system(size: 15)).foregroundStyle(PS.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).glassCard(cornerRadius: 24)
            .opacity(show ? 1 : 0).offset(y: show ? 0 : 10)
            if !best.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Cap8(t: "你的食物库里，每块钱蛋白最多的 3 样")
                    let top = best.first.map { $0.p / max(0.01, $0.price) } ?? 1
                    ForEach(Array(best.enumerated()), id: \.element.id) { k, f in
                        let r = f.p / max(0.01, f.price)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(f.n).font(.system(size: 15)).foregroundStyle(.white)
                                Spacer()
                                Text("\(Fmt.one(r)) g / 元").font(.system(size: 14, design: .rounded)).foregroundStyle(blue8).monospacedDigit()
                            }
                            Bar8(v: r / max(0.01, top), color: blue8, on: show)
                                .animation(.spring(response: 0.8, dampingFraction: 0.86).delay(0.15 + Double(k) * 0.06), value: show)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
            VStack(alignment: .leading, spacing: 0) {
                Cap8(t: "以前的几条").padding(.bottom, 6)
                ForEach(1..<4) { k in
                    let t = Self.tips[(i - k + Self.tips.count * 4) % Self.tips.count]
                    HStack(alignment: .top, spacing: 10) {
                        Dot8(color: .white.opacity(0.6), size: 5).padding(.top, 7)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.t).font(.system(size: 14.5)).foregroundStyle(.white)
                            Text(t.how).font(.system(size: 12.5)).foregroundStyle(PS.ink3).lineLimit(2)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
            Note8(t: "每周一换一条。「每块钱蛋白」按你食物库里的默认价钱算。")
        }
        .task {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.86)) { show = true }
            guard let h = await model.hist7(1) else { return }
            best = Array(h.pool.filter { $0.price > 0 && $0.p >= 3 }.sorted { $0.p / $0.price > $1.p / $1.price }.prefix(3))
        }
    }
}

// MARK: ESTJ 周日 5 分钟复盘

struct SundayReviewView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct Entry: Codable, Hashable { var week: String; var okDays: Int; var issue: String; var next: String }
    private let box = Box8<[Entry]>(key: "fp.p8.sundayReview", empty: [])
    static let issues = ["早餐没吃", "加餐忘了", "外卖太多", "钱花超了", "太忙忘了记", "没什么问题"]
    @State private var okDays: Int?
    @State private var step = 0
    @State private var issue = ""
    @State private var next = ""
    @State private var log: [Entry] = []
    @State private var start = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let used = min(300, ctx.date.timeIntervalSince(start))
                HStack(spacing: 14) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.08), lineWidth: 3)
                        Circle().trim(from: 0, to: CGFloat(1 - used / 300))
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90)).shadow(color: .white.opacity(0.6), radius: 4)
                        Text("\(Int((300 - used) / 60)):\(String(format: "%02d", Int(300 - used) % 60))")
                            .font(.system(size: 13, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                    }
                    .frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("第 \(min(step + 1, 3)) / 3 问").font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                        Text("5 分钟答完，答不完也没关系").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                    }
                    Spacer()
                }
            }
            .padding(16).glassCard(cornerRadius: 22)

            question(1, "这周吃够蛋白几天？") {
                if let okDays {
                    HStack(alignment: .firstTextBaseline) {
                        Num8(text: "\(okDays)", unit: "/ 7 天", glow: red8, size: 44)
                        Spacer()
                        Text("按记的算的，不用你回想").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    }
                    HStack(spacing: 4) {
                        ForEach(0..<7) { i in
                            Capsule().fill(i < okDays ? red8 : Color.white.opacity(0.08)).frame(height: 4)
                                .shadow(color: i < okDays ? red8.opacity(0.6) : .clear, radius: 3)
                        }
                    }
                    if step == 0 { Btn8(t: "下一问") { go(1) }.padding(.top, 4) }
                } else { Loading8() }
            }
            if step >= 1 {
                question(2, "最大的问题是哪个？") {
                    FlowLayout8(spacing: 8) {
                        ForEach(Self.issues, id: \.self) { s in Chip8(t: s, on: issue == s) { issue = s; if step == 1 { go(2) } } }
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if step >= 2 {
                question(3, "下周只改一件事") {
                    Field8(ph: suggestion, text: $next)
                    Btn8(t: "存好这周的复盘") { save() }.padding(.top, 2)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if step >= 3 {
                Label("存好了，下周日再来", systemImage: "checkmark.circle.fill").font(.system(size: 15, weight: .medium)).foregroundStyle(PS.done)
                    .frame(maxWidth: .infinity).padding(14).glassCard(cornerRadius: 20)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
            if !log.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Cap8(t: "以前的复盘").padding(.bottom, 6)
                    ForEach(log.suffix(4).reversed(), id: \.self) { e in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(e.okDays) 天").font(.system(size: 15, weight: .light, design: .rounded)).foregroundStyle(.white).frame(width: 44, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.issue).font(.system(size: 13.5)).foregroundStyle(.white)
                                if !e.next.isEmpty { Text("→ \(e.next)").font(.system(size: 12.5)).foregroundStyle(PS.ink2) }
                            }
                            Spacer()
                            Text(e.week.replacingOccurrences(of: "-W", with: " 第 ") + " 周").font(.system(size: 11)).foregroundStyle(PS.ink3)
                        }
                        .padding(.vertical, 8)
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
        }
        .task {
            log = box.load()
            guard let hs = await model.hist7(7) else { okDays = 0; return }
            let goal = max(1, h.T.protein) * 0.95
            okDays = hs.days.filter { d in d.items.reduce(0) { $0 + $1.p } >= goal }.count
            if LaunchArgs.has("-fpPerk") {
                if log.isEmpty { log = [.init(week: "2026-W49", okDays: 4, issue: "早餐没吃", next: "前一晚把燕麦泡好"), .init(week: "2026-W50", okDays: 5, issue: "外卖太多", next: "中午先去食堂")] }
                try? await Task.sleep(for: .milliseconds(900)); go(1)
                try? await Task.sleep(for: .milliseconds(700)); issue = "加餐忘了"; go(2)
            }
        }
    }

    private var suggestion: String {
        switch issue {
        case "早餐没吃": return "比如：前一晚把燕麦泡好"
        case "加餐忘了": return "比如：书包里放一盒牛奶"
        case "外卖太多": return "比如：中午先去食堂"
        case "钱花超了": return "比如：周三吃一天最省钱的"
        case "太忙忘了记": return "比如：吃完马上按「吃了」"
        default: return "比如：保持现在这样"
        }
    }

    private func go(_ s: Int) { withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { step = max(step, s) } }

    private func save() {
        var e = Entry(week: weekKey8(), okDays: okDays ?? 0, issue: issue.isEmpty ? "没选" : issue, next: next.trimmingCharacters(in: .whitespaces))
        if e.next.isEmpty { e.next = String(suggestion.dropFirst(3)) }
        log.removeAll { $0.week == e.week }
        log.append(e)
        box.save(log)
        go(3)
    }

    @ViewBuilder private func question<C: View>(_ n: Int, _ t: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("\(n)").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.black)
                    .frame(width: 20, height: 20).background(Circle().fill(PS.done))
                Text(t).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
            }
            content()
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
    }
}

/// 一行排不下就换行的胶囊
struct FlowLayout8: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x > 0 && x + z.width > w { x = 0; y += row + spacing; row = 0 }
            x += z.width + spacing; row = max(row, z.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x > b.minX && x + z.width > b.maxX { x = b.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(z))
            x += z.width + spacing; row = max(row, z.height)
        }
    }
}

// MARK: ESFJ 饭搭子排班

struct BuddyShiftView: View {
    struct Plan: Codable { var week: String = ""; var people: [String] = []; var cells: [String: String] = [:] }
    private let box = Box8<Plan>(key: "fp.p8.buddyShift", empty: Plan())
    @State private var plan = Plan()
    @State private var newName = ""
    @State private var pick: String?

    private let slotIDs = ["l", "d"]
    private let slotNames = ["午", "晚"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "饭搭子")
                FlowLayout8(spacing: 8) {
                    ForEach(plan.people, id: \.self) { p in Chip8(t: p, on: pick == p) { pick = pick == p ? nil : p } }
                    HStack(spacing: 6) {
                        TextField("加一个人", text: $newName).font(.system(size: 13.5)).foregroundStyle(.white).frame(width: 74)
                            .onSubmit(add)
                        Button(action: add) { Image(systemName: "plus").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white) }
                    }
                    .padding(.horizontal, 12).frame(height: 34)
                    .background(Capsule().fill(Color.white.opacity(0.04)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 0.5, dash: [3, 3])))
                }
                Text(pick == nil ? "先点一个人，再点下面的格子" : "点格子：这顿和「\(pick!)」一起吃，再点一下取消")
                    .font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            .padding(16).glassCard(cornerRadius: 22)

            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text("").frame(width: 22)
                    ForEach(0..<7) { i in
                        Text(weekNames8[i]).font(.system(size: 12, weight: i == weekday8() ? .semibold : .regular))
                            .foregroundStyle(i == weekday8() ? .white : PS.ink3).frame(maxWidth: .infinity)
                    }
                }
                ForEach(0..<2, id: \.self) { si in
                    HStack(spacing: 6) {
                        Text(slotNames[si]).font(.system(size: 12)).foregroundStyle(PS.ink3).frame(width: 22)
                        ForEach(0..<7, id: \.self) { i in cell("\(i)\(slotIDs[si])", past: i < weekday8()) }
                    }
                }
            }
            .padding(14).glassCard(cornerRadius: 22)

            let filled = plan.cells.count
            HStack {
                Text("这周排了 \(filled) 顿").font(.system(size: 14)).foregroundStyle(PS.ink2)
                Spacer()
                ShareLink(item: shareText) {
                    Label("发到群里", systemImage: "square.and.arrow.up").font(.system(size: 14, weight: .semibold)).foregroundStyle(.black)
                        .padding(.horizontal, 16).frame(height: 36).background(Capsule().fill(PS.done))
                }
                .disabled(filled == 0)
            }
            Note8(t: "只存在这台手机上，每周一自动清空。")
        }
        .onAppear {
            var p = box.load()
            if p.week != weekKey8() { p.cells = [:]; p.week = weekKey8() }
            if LaunchArgs.has("-fpPerk") && p.people.isEmpty {
                p.people = ["小林", "阿杰", "室友们"]
                p.cells = ["0l": "小林", "1d": "阿杰", "2l": "小林", "3d": "室友们", "4l": "阿杰", "5d": "室友们"]
            }
            plan = p
            pick = p.people.first
        }
    }

    @ViewBuilder private func cell(_ k: String, past: Bool) -> some View {
        let who = plan.cells[k]
        Button {
            guard let pick else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { plan.cells[k] = who == pick ? nil : pick }
            box.save(plan)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(who == nil ? 0.04 : 0.12))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(who == nil ? 0.08 : 0.3), lineWidth: 0.5))
                if let who {
                    Text(String(who.prefix(3))).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                        .shadow(color: .white.opacity(0.5), radius: 4)
                }
            }
            .frame(height: 40).opacity(past ? 0.45 : 1)
        }
        .buttonStyle(.press(0.92))
    }

    private func add() {
        let t = newName.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !plan.people.contains(t) else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { plan.people.append(t) }
        pick = t; newName = ""; box.save(plan)
    }

    private var shareText: String {
        var lines = ["这周的饭搭子排班 🍚"]
        for i in 0..<7 {
            let l = plan.cells["\(i)l"], d = plan.cells["\(i)d"]
            if l == nil && d == nil { continue }
            var s = "周\(weekNames8[i])："
            if let l { s += "午饭和\(l)" }
            if let d { s += (l == nil ? "" : "，") + "晚饭和\(d)" }
            lines.append(s)
        }
        lines.append("（来自饭票）")
        return lines.joined(separator: "\n")
    }
}

// MARK: ISTP 自制菜计算

struct HomeCookView: View {
    @Environment(AppModel.self) private var model
    struct Part: Codable, Hashable { var id: String; var qty: Double }
    struct Dish: Codable, Hashable { var name: String; var parts: [Part]; var serve: Int }
    private let box = Box8<[Dish]>(key: "fp.p8.homeCook", empty: [])
    @State private var pool: [Hist7.Food] = []
    @State private var parts: [Part] = []
    @State private var serve = 2
    @State private var name = ""
    @State private var q = ""
    @State private var saved: [Dish] = []

    private func food(_ id: String) -> Hist7.Food? { pool.first { $0.id == id } }
    private var total: (p: Double, k: Double, cash: Double) {
        var p = 0.0, k = 0.0, c = 0.0
        for x in parts { if let f = food(x.id) { p += f.p * x.qty; k += f.k * x.qty; c += f.price * x.qty } }
        return (p, k, c)
    }

    var body: some View {
        let t = total, s = Double(max(1, serve))
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Cap8(t: "每一份")
                    Spacer()
                    Stepper("分成 \(serve) 份", value: $serve, in: 1...8).font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize()
                }
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    stat(Fmt.n(t.p / s), "g 蛋白", red8)
                    stat(Fmt.n(t.k / s), "千卡", green8)
                    stat(Fmt.yuan(t.cash / s), "元", blue8)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)

            VStack(alignment: .leading, spacing: 0) {
                Cap8(t: parts.isEmpty ? "用了哪些料（从下面点）" : "用了 \(parts.count) 样料").padding(.bottom, 4)
                ForEach($parts, id: \.id) { $x in
                    if let f = food(x.id) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.n).font(.system(size: 15)).foregroundStyle(.white)
                                Text("\(Fmt.one(x.qty)) × \(f.u)").font(.system(size: 12)).foregroundStyle(PS.ink3)
                            }
                            Spacer()
                            Stepper("", value: $x.qty, in: 0.5...20, step: 0.5).labelsHidden()
                            Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { parts.removeAll { $0.id == x.id } } } label: {
                                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3).frame(width: 28, height: 28)
                            }
                        }
                        .padding(.vertical, 7)
                    }
                }
            }
            .padding(16).glassCard(cornerRadius: 22)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(PS.ink3)
                TextField("找料：鸡蛋、挂面、番茄…", text: $q).foregroundStyle(.white)
            }
            .font(.system(size: 15)).padding(.horizontal, 14).frame(height: 42)
            .background(Capsule().fill(Color.white.opacity(0.06)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(candidates, id: \.id) { f in
                        Chip8(t: "+ \(f.n)", on: false) {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { parts.append(.init(id: f.id, qty: 1)) }
                        }
                    }
                }
                .padding(.trailing, 24)
            }
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.85), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
            HStack(spacing: 10) {
                Field8(ph: "给这道菜起个名", text: $name)
                Button {
                    let n = name.trimmingCharacters(in: .whitespaces)
                    guard !n.isEmpty, !parts.isEmpty else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { saved.removeAll { $0.name == n }; saved.insert(.init(name: n, parts: parts, serve: serve), at: 0) }
                    box.save(saved)
                } label: {
                    Text("存下").font(.system(size: 14, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 18).frame(height: 42).background(Capsule().fill(PS.done))
                }
                .buttonStyle(.press(0.95))
            }
            if !saved.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Cap8(t: "存下的菜").padding(.bottom, 4)
                    ForEach(saved, id: \.self) { d in
                        Button {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { parts = d.parts; serve = d.serve; name = d.name }
                        } label: {
                            HStack {
                                Text(d.name).font(.system(size: 15)).foregroundStyle(.white)
                                Spacer()
                                Text("\(d.parts.count) 样料 · \(d.serve) 份").font(.system(size: 12)).foregroundStyle(PS.ink3)
                                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(PS.ink3)
                            }
                            .padding(.vertical, 9).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
            Note8(t: "按你食物库里每样的营养和默认价钱算；油、盐、调料没算进去。")
        }
        .task {
            saved = box.load()
            guard let h = await model.hist7(1) else { return }
            pool = h.pool
            if LaunchArgs.has("-fpPerk") && parts.isEmpty {
                let ids = ["egg", "tomato", "tofu"].filter { id in pool.contains { $0.id == id } }
                parts = ids.map { .init(id: $0, qty: $0 == "egg" ? 3 : 1) }
                if parts.isEmpty { parts = pool.prefix(3).map { .init(id: $0.id, qty: 1) } }
                name = "番茄豆腐炒蛋"
                if saved.isEmpty { saved = [.init(name: "电锅鸡胸饭", parts: parts, serve: 2)] }
            }
        }
    }

    private var candidates: [Hist7.Food] {
        let used = Set(parts.map(\.id))
        let base = pool.filter { !used.contains($0.id) && !$0.id.hasPrefix("o_") && !$0.id.hasPrefix("c_") }
        let f = q.isEmpty ? base : base.filter { $0.n.contains(q) }
        return Array(f.prefix(16))
    }

    private func stat(_ v: String, _ u: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.system(size: 32, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().contentTransition(.numericText())
                .shadow(color: c.opacity(0.5), radius: 12)
            HStack(spacing: 5) { Dot8(color: c, size: 5); Text(u).font(.system(size: 12)).foregroundStyle(PS.ink3) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: ISFP 好看的低糖甜品

struct SweetsView: View {
    struct Sweet: Hashable { let n: String; let look: String; let how: String; let sym: String }
    static let list: [Sweet] = [
        .init(n: "无糖酸奶 + 一把水果", look: "白的酸奶上铺一层切好的水果，装在透明杯里", how: "酸奶选配料表里没有白砂糖的，甜味靠水果", sym: "cup.and.saucer"),
        .init(n: "烤红薯", look: "外皮焦一点，掰开是橙色的瓤", how: "本身就甜，不用加任何东西；当主食吃，米饭少一点", sym: "flame"),
        .init(n: "双皮奶（小份）", look: "白白一碗，上面一层奶皮", how: "点小份、少糖；有蛋白，比奶茶好", sym: "circle.bottomhalf.filled"),
        .init(n: "冻香蕉「冰淇淋」", look: "香蕉冻硬打成泥，像软冰淇淋", how: "只有香蕉，可以加一勺花生酱", sym: "snowflake"),
        .init(n: "红豆汤（少糖）", look: "深红一碗，冬天捧着很暖", how: "红豆本身有蛋白和纤维；让店里少放糖", sym: "mug"),
        .init(n: "黑巧克力两小块", look: "一小块一小块掰着吃", how: "选可可 70% 以上的，两块就够", sym: "square.grid.2x2"),
        .init(n: "芒果西米露（小杯）", look: "黄白两色，冰冰凉凉", how: "点小杯、少糖；当下午的加餐，不当正餐", sym: "drop"),
        .init(n: "燕麦奶冻", look: "像布丁一样会晃，上面撒肉桂粉", how: "燕麦 + 牛奶煮好放冰箱一晚，甜一点加半根香蕉", sym: "takeoutbag.and.cup.and.straw"),
    ]
    @State private var sel = 0
    @State private var spin = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TabView(selection: $sel) {
                ForEach(Array(Self.list.enumerated()), id: \.offset) { i, s in card(s).tag(i).padding(.horizontal, 2) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 286)
            HStack(spacing: 6) {
                ForEach(0..<Self.list.count, id: \.self) { i in
                    Capsule().fill(Color.white.opacity(i == sel ? 0.9 : 0.18)).frame(width: i == sel ? 16 : 6, height: 6)
                        .shadow(color: .white.opacity(i == sel ? 0.6 : 0), radius: 4)
                }
            }
            .frame(maxWidth: .infinity).animation(.spring(response: 0.4, dampingFraction: 0.8), value: sel)
            Btn8(t: "帮我挑一个") {
                var n = sel
                while n == sel { n = Int.random(in: 0..<Self.list.count) }
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) { sel = n; spin.toggle() }
            }
            Note8(t: "想吃甜的不是错。挑一个好看的，慢慢吃，吃完就不惦记了。")
        }
        .task { if LaunchArgs.has("-fpPerk") { sel = Fun.dayIndex(Self.list.count) } }
    }

    private func card(_ s: Sweet) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                Circle().fill(RadialGradient(colors: [.white.opacity(0.28), .white.opacity(0.0)], center: .center, startRadius: 2, endRadius: 70))
                    .frame(width: 140, height: 140).blur(radius: 6)
                Image(systemName: s.sym).font(.system(size: 40, weight: .thin)).foregroundStyle(.white)
                    .shadow(color: .white.opacity(0.7), radius: 10)
                    .rotation3DEffect(.degrees(spin ? 360 : 0), axis: (x: 0, y: 1, z: 0))
            }
            .frame(maxWidth: .infinity).frame(height: 110)
            Text(s.n).font(.system(size: 24, weight: .light)).foregroundStyle(.white)
            Text(s.look).font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lightbulb").font(.system(size: 12)).foregroundStyle(PS.ink3).padding(.top, 2)
                Text(s.how).font(.system(size: 13)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glassCard(cornerRadius: 26)
    }
}

// MARK: ESTP 我饿了

struct HungryView: View {
    @Environment(AppModel.self) private var model
    @State private var pool: [Hist7.Food] = []
    @State private var picks: [Hist7.Food] = []
    @State private var round = 0
    @State private var pulse = false
    @State private var pressed = false

    var body: some View {
        VStack(spacing: 18) {
            Button(action: go) {
                ZStack {
                    // 一圈一圈往外散的光
                    ForEach(0..<3) { i in
                        Circle().stroke(Color.white.opacity(pulse ? 0 : 0.35), lineWidth: 1)
                            .scaleEffect(pulse ? 1.6 + CGFloat(i) * 0.18 : 1)
                            .animation(.easeOut(duration: 1.1).delay(Double(i) * 0.12), value: pulse)
                    }
                    Circle().fill(LinearGradient(colors: [Color(hex: 0xf2f2f5), Color(hex: 0x9a9aa2), Color(hex: 0x4a4a50)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(0.9), .clear], center: UnitPoint(x: 0.32, y: 0.26), startRadius: 1, endRadius: 60)))
                        .overlay(Circle().strokeBorder(LinearGradient(colors: [.white, .white.opacity(0.1)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                        .shadow(color: .black.opacity(0.7), radius: 18, y: 12)
                        .shadow(color: .white.opacity(0.18), radius: 30)
                    VStack(spacing: 2) {
                        Text("我饿了").font(.system(size: 24, weight: .semibold)).foregroundStyle(.black.opacity(0.85))
                        Text("按一下").font(.system(size: 12)).foregroundStyle(.black.opacity(0.5))
                    }
                }
                .frame(width: 170, height: 170)
            }
            .buttonStyle(.press(0.93))
            .padding(.top, 10)

            if !picks.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Cap8(t: "现在就能吃的（不用开火）").padding(.bottom, 4)
                    ForEach(Array(picks.enumerated()), id: \.element.id) { i, f in
                        HStack(spacing: 12) {
                            Text("\(i + 1)").font(.system(size: 13, weight: .light, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 14)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.n).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                                Text("1 \(f.u)").font(.system(size: 12)).foregroundStyle(PS.ink3)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                HStack(spacing: 4) { Dot8(color: red8, size: 4); Text("\(Fmt.one(f.p)) g").font(.system(size: 13, design: .rounded)).foregroundStyle(.white).monospacedDigit() }
                                Text("\(Fmt.n(f.k)) 千卡 · ¥\(Fmt.yuan(f.price))").font(.system(size: 11.5)).foregroundStyle(PS.ink3).monospacedDigit()
                            }
                        }
                        .padding(.vertical, 10)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                        .id("\(round)-\(f.id)")
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                Note8(t: "按「每千卡里蛋白多」排的，再按一下换一组。现在是\(slotName)，挑的是适合这时候吃的。")
            } else if !pool.isEmpty {
                Note8(t: "按一下，给你三样不用开火、马上能吃的。")
            }
        }
        .frame(maxWidth: .infinity)
        .task {
            guard let h = await model.hist7(1) else { return }
            pool = h.pool
            if LaunchArgs.has("-fpPerk") { try? await Task.sleep(for: .milliseconds(700)); go() }
        }
    }

    private var slot: String {
        let hr = Calendar.current.component(.hour, from: Date())
        return hr < 10 ? "b" : hr < 14 ? "l" : hr < 17 ? "s" : hr < 21 ? "d" : "s"
    }
    private var slotName: String { ["b": "早上", "l": "中午", "s": "加餐时间", "d": "晚上"][slot] ?? "现在" }

    private func go() {
        Tap8.go()
        pulse = false
        withAnimation { pulse = true }
        let ready = pool.filter { ($0.ck ?? 2) == 0 && $0.p >= 5 && $0.k >= 60 && !$0.id.hasPrefix("c_") && !$0.id.hasPrefix("o_") }
        let fit = ready.filter { ($0.s ?? "").contains(slot) }
        let base = (fit.count >= 3 ? fit : ready).sorted { $0.p / $0.k > $1.p / $1.k }
        guard !base.isEmpty else { return }
        let top = Array(base.prefix(9))
        let start = (round * 3) % max(1, top.count)
        var out: [Hist7.Food] = []
        for k in 0..<min(3, top.count) { out.append(top[(start + k) % top.count]) }
        round += 1
        withAnimation(.spring(response: 0.5, dampingFraction: 0.84)) { picks = out }
    }
}

// MARK: ESFP 主题周

struct ThemeWeekView: View {
    struct Theme8: Hashable { let n: String; let line: String; let sym: String; let picks: [String] }
    static let themes: [Theme8] = [
        .init(n: "辣味周", line: "想吃辣就吃，挑带蛋白的辣", sym: "flame", picks: ["水煮肉片少油版：多吃肉片少喝汤", "麻婆豆腐：豆腐就是蛋白", "辣子鸡丁配一碗米饭", "酸辣粉加一个卤蛋"]),
        .init(n: "面食周", line: "面条、饺子、包子，加点蛋白就完整了", sym: "circle.grid.cross", picks: ["牛肉面多要一份牛肉", "饺子选肉馅、配一杯豆浆", "番茄鸡蛋面", "肉包 + 鸡蛋 + 牛奶"]),
        .init(n: "汤汤水水周", line: "天冷喝点热的，汤里放够料", sym: "mug", picks: ["番茄蛋花汤配米饭", "冬瓜排骨汤，排骨吃掉", "豆腐味噌汤", "鸡汤面，鸡肉别剩"]),
        .init(n: "豆制品周", line: "便宜的蛋白，一周换着吃", sym: "square.stack.3d.up", picks: ["家常豆腐", "卤豆干当加餐", "豆浆当早餐", "腐竹炒青菜"]),
        .init(n: "鱼虾周", line: "清蒸、白灼，少油也很好吃", sym: "water.waves", picks: ["清蒸鱼配米饭", "白灼虾", "番茄龙利鱼", "金枪鱼罐头拌饭"]),
        .init(n: "早餐升级周", line: "这周早餐都加一样蛋白", sym: "sunrise", picks: ["包子 + 鸡蛋", "燕麦 + 牛奶", "全麦面包夹蛋", "豆浆 + 茶叶蛋"]),
        .init(n: "鸡蛋周", line: "最便宜的好蛋白，换着花样吃", sym: "oval", picks: ["番茄炒蛋盖饭", "茶叶蛋当加餐", "蒸蛋羹配米饭", "鸡蛋饼夹生菜"]),
        .init(n: "甜品周", line: "每天可以有一小份甜的", sym: "birthday.cake", picks: ["双皮奶小份", "无糖酸奶 + 水果", "红豆汤少糖", "黑巧两小块"]),
    ]
    private let box = Box8<[String: [Int]]>(key: "fp.p8.themeWeek", empty: [:])
    @State private var done: Set<Int> = []
    @State private var show = false

    var body: some View {
        let t = Self.themes[weekIndex8(Self.themes.count)]
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Cap8(t: "这周的主题")
                    Spacer()
                    Image(systemName: t.sym).font(.system(size: 22, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.6), radius: 8)
                }
                Text(t.n).font(.system(size: 40, weight: .thin)).foregroundStyle(.white)
                    .shadow(color: .white.opacity(0.35), radius: 18)
                    .scaleEffect(show ? 1 : 0.94, anchor: .leading).opacity(show ? 1 : 0)
                Text(t.line).font(.system(size: 15)).foregroundStyle(PS.ink2)
                HStack(spacing: 6) {
                    ForEach(0..<7) { i in
                        let on = done.contains(i)
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { if on { _ = done.remove(i) } else { _ = done.insert(i) } }
                            Tap8.go()
                            var all = box.load(); all[weekKey8()] = Array(done); box.save(all)
                        } label: {
                            VStack(spacing: 6) {
                                Circle().fill(on ? Color.white : Color.white.opacity(0.08)).frame(width: 26, height: 26)
                                    .overlay(Circle().strokeBorder(Color.white.opacity(i == weekday8() ? 0.6 : 0.12), lineWidth: 0.8))
                                    .overlay { if on { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.black) } }
                                    .shadow(color: on ? .white.opacity(0.7) : .clear, radius: 6)
                                Text(weekNames8[i]).font(.system(size: 11)).foregroundStyle(i == weekday8() ? .white : PS.ink3)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.press(0.9))
                    }
                }
                Text(done.isEmpty ? "试了一次主题就点亮那天" : "这周试了 \(done.count) 次").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            .padding(18).glassCard(cornerRadius: 24)
            VStack(alignment: .leading, spacing: 0) {
                Cap8(t: "这样吃更好").padding(.bottom, 4)
                ForEach(Array(t.picks.enumerated()), id: \.offset) { i, p in
                    HStack(spacing: 12) {
                        Dot8(color: .white.opacity(0.75), size: 5)
                        Text(p).font(.system(size: 15)).foregroundStyle(.white)
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .opacity(show ? 1 : 0).offset(x: show ? 0 : 16)
                    .animation(.spring(response: 0.5, dampingFraction: 0.86).delay(0.1 + Double(i) * 0.06), value: show)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            HStack(spacing: 8) {
                Text("下周").font(.system(size: 13)).foregroundStyle(PS.ink3)
                Text(Self.themes[(weekIndex8(Self.themes.count) + 1) % Self.themes.count].n).font(.system(size: 13, weight: .medium)).foregroundStyle(PS.ink2)
            }
        }
        .onAppear {
            done = Set(box.load()[weekKey8()] ?? [])
            if LaunchArgs.has("-fpPerk") && done.isEmpty { done = Set((0..<max(1, weekday8())).filter { $0 % 2 == 0 }) }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.84)) { show = true }
        }
    }
}

// MARK: INTJ 偏离警报

struct DriftView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct Day: Identifiable { let d: String; let p: Double; let logged: Bool; var id: String { d } }
    @State private var days: [Day]?
    @State private var grow = false

    var body: some View {
        let goal = max(1, h.T.protein)
        VStack(alignment: .leading, spacing: 12) {
            if let days {
                let run = streak(days, goal)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Dot8(color: run >= 3 ? orange8 : .white, size: 7)
                        Text(run >= 3 ? "偏离了" : "在轨道上").font(.system(size: 13, weight: .semibold)).foregroundStyle(run >= 3 ? orange8 : PS.ink2)
                    }
                    Num8(text: "\(run)", unit: "天连着没吃够", glow: run >= 3 ? orange8 : .white)
                    Text(run >= 3 ? "已经连着 \(run) 天蛋白不到 90%。不用一下补回来，从下一顿开始：多一个蛋，或者加一盒奶。" : run > 0 ? "偶尔一两天没吃够不算偏离，不打扰你。连着 3 天才会亮橙灯。" : "最近一天吃够了。连着 3 天没吃够才会亮橙灯。")
                        .font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Cap8(t: "最近 \(days.count) 天蛋白")
                        Spacer()
                        Text("线 = 90% 目标").font(.system(size: 11)).foregroundStyle(PS.ink3)
                    }
                    GeometryReader { g in
                        let top = max(goal * 1.3, days.map(\.p).max() ?? 0)
                        let line = g.size.height * (1 - CGFloat(goal * 0.9 / top))
                        ZStack(alignment: .topLeading) {
                            HStack(alignment: .bottom, spacing: 5) {
                                ForEach(Array(days.enumerated()), id: \.element.id) { i, d in
                                    let ok = d.p >= goal * 0.9
                                    let inRun = i >= days.count - run && run >= 3
                                    VStack(spacing: 0) {
                                        Spacer(minLength: 0)
                                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                                            .fill(d.logged ? (ok ? red8 : red8.opacity(0.35)) : Color.white.opacity(0.06))
                                            .frame(height: max(3, g.size.height * CGFloat(d.p / top) * (grow ? 1 : 0.02)))
                                            .shadow(color: ok ? red8.opacity(0.6) : .clear, radius: 4)
                                            .overlay(alignment: .top) { if inRun { Dot8(color: orange8, size: 4).offset(y: -8) } }
                                            .animation(.spring(response: 0.7, dampingFraction: 0.86).delay(Double(i) * 0.025), value: grow)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            Rectangle().fill(Color.white.opacity(0.35)).frame(height: 0.6).offset(y: line)
                        }
                    }
                    .frame(height: 120)
                    HStack {
                        Text(md8(days.first?.d ?? "")).font(.system(size: 11)).foregroundStyle(PS.ink3)
                        Spacer()
                        Text("今天").font(.system(size: 11)).foregroundStyle(PS.ink3)
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                Note8(t: "没记的那天是暗的，不算没吃够。只看蛋白，因为它最容易缺。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(14) else { days = []; return }
            var ds = hs.days.map { Day(d: $0.d, p: $0.items.reduce(0) { $0 + $1.p }, logged: !$0.items.isEmpty) }
            while ds.count > 7, let f = ds.first, !f.logged { ds.removeFirst() }
            days = ds
            try? await Task.sleep(for: .milliseconds(200)); grow = true
        }
    }

    /// 从最近一天往前数，连着几天「记了但没吃够 90%」（今天还没吃完，今天没吃够不算）
    private func streak(_ ds: [Day], _ goal: Double) -> Int {
        var n = 0
        for (i, d) in ds.reversed().enumerated() {
            if i == 0 && d.p < goal * 0.9 { continue }
            if d.logged && d.p < goal * 0.9 { n += 1 } else { break }
        }
        return n
    }
}

// MARK: INFJ 精力和吃饭

struct EnergyView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    private let box = Box8<[String: Int]>(key: "fp.p8.energy", empty: [:])
    @State private var marks: [String: Int] = [:]
    @State private var prot: [(String, Double)] = []
    @State private var shown = false
    static let names = ["很累", "有点累", "一般", "不错", "很好"]

    var body: some View {
        let today = h.date
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                Cap8(t: "今天精力怎么样？")
                HStack(spacing: 0) {
                    ForEach(1...5, id: \.self) { v in
                        let on = marks[today] == v
                        Button {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.72)) { marks[today] = v }
                            box.save(marks); Tap8.go()
                        } label: {
                            VStack(spacing: 8) {
                                Circle().fill(Color.white.opacity(on ? 1 : 0.16))
                                    .overlay(Circle().strokeBorder(Color.white.opacity(on ? 0 : 0.25), lineWidth: 0.6))
                                    .frame(width: 14 + CGFloat(v) * 4, height: 14 + CGFloat(v) * 4)
                                    .shadow(color: .white.opacity(on ? 0.9 : 0), radius: on ? 12 : 0)
                                    .scaleEffect(on ? 1.25 : 1)
                                    .frame(height: 44)
                                Text(Self.names[v - 1]).font(.system(size: 11.5, weight: on ? .semibold : .regular)).foregroundStyle(on ? .white : PS.ink3)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.press(0.9))
                    }
                }
            }
            .padding(16).glassCard(cornerRadius: 22)

            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "最近 14 天：光点是精力，竖线是蛋白")
                GeometryReader { g in
                    let top = max(h.T.protein * 1.3, prot.map { $0.1 }.max() ?? 1)
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(Array(prot.enumerated()), id: \.offset) { i, x in
                            let e = marks[x.0]
                            ZStack(alignment: .bottom) {
                                Capsule().fill(red8.opacity(0.55)).frame(width: 2.5, height: max(2, g.size.height * 0.62 * CGFloat(x.1 / top) * (shown ? 1 : 0)))
                                if let e {
                                    Circle().fill(Color.white).frame(width: 7, height: 7).shadow(color: .white, radius: 4)
                                        .offset(y: -g.size.height * (0.66 + 0.06 * CGFloat(e)) * (shown ? 1 : 0.6) + g.size.height * 0.36)
                                        .opacity(0.35 + 0.13 * Double(e))
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            .animation(.spring(response: 0.7, dampingFraction: 0.84).delay(Double(i) * 0.03), value: shown)
                        }
                    }
                }
                .frame(height: 130)
                Text(insight).font(.system(size: 14)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).glassCard(cornerRadius: 22)
            Note8(t: "只是自己看看有没有规律，不是结论。精力还和睡觉、考试、天气有关。")
        }
        .task {
            marks = box.load()
            guard let hs = await model.hist7(14) else { return }
            prot = hs.days.map { ($0.d, $0.items.reduce(0) { $0 + $1.p }) }
            if LaunchArgs.has("-fpPerk") && marks.count < 3 {
                let goal = max(1, h.T.protein)
                for (d, p) in prot.dropLast() where p > 0 { marks[d] = min(5, max(1, Int((p / goal * 4).rounded()) + (d.hasSuffix("3") ? -1 : 0))) }
            }
            try? await Task.sleep(for: .milliseconds(200)); shown = true
        }
    }

    private var insight: String {
        let goal = max(1, h.T.protein) * 0.9
        var hi: [Int] = [], lo: [Int] = []
        for (d, p) in prot { guard let e = marks[d], p > 0 else { continue }; if p >= goal { hi.append(e) } else { lo.append(e) } }
        guard hi.count >= 2, lo.count >= 2 else { return "再点几天精力，就能看出吃够蛋白的那几天，精力是不是更好。" }
        let a = Double(hi.reduce(0, +)) / Double(hi.count), b = Double(lo.reduce(0, +)) / Double(lo.count)
        if a - b >= 0.5 { return "吃够蛋白的 \(hi.count) 天，精力平均\u{00A0}\(Fmt.one(a))\u{00A0}分；没吃够的 \(lo.count) 天是\u{00A0}\(Fmt.one(b))\u{00A0}分。你的身体好像在说：吃够了更有劲。" }
        if b - a >= 0.5 { return "这几天吃够的日子精力反而低一点，可能是别的事更累（睡觉、考试）。再看几周。" }
        return "吃够和没吃够的日子，精力差不多（\(Fmt.one(a)) 和 \(Fmt.one(b)) 分）。再看几周。"
    }
}

// MARK: ENTJ 1 分钟早会

struct BriefView: View {
    let h: HomeVM
    @State private var page = 0
    @State private var t0 = Date()
    @State private var paused = false
    private let per: Double = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { ctx in
                let el = ctx.date.timeIntervalSince(t0)
                HStack(spacing: 4) {
                    ForEach(0..<4) { i in
                        GeometryReader { g in
                            Capsule().fill(Color.white.opacity(0.15))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(Color.white)
                                        .frame(width: g.size.width * CGFloat(i < page ? 1 : i > page ? 0 : min(1, el / per)))
                                        .shadow(color: .white.opacity(0.7), radius: 3)
                                }
                        }
                        .frame(height: 3)
                    }
                }
                .onChange(of: el >= per) { _, over in if over && page < 3 { next() } }
            }
            ZStack {
                slide.id(page)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
            }
            .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
            .padding(20).glassCard(cornerRadius: 26)
            .contentShape(Rectangle())
            .onTapGesture { if page < 3 { next() } else { withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) { page = 0; t0 = Date() } } }
            HStack {
                Text(page < 3 ? "点卡片下一张 · 6 秒自动翻" : "点卡片从头再看").font(.system(size: 12)).foregroundStyle(PS.ink3)
                Spacer()
                Button { paused.toggle(); if !paused { t0 = Date() } } label: {
                    Image(systemName: paused ? "play.fill" : "pause.fill").font(.system(size: 12)).foregroundStyle(.white)
                        .frame(width: 34, height: 34).background(Circle().fill(Color.white.opacity(0.08)))
                }
            }
        }
        .task { if LaunchArgs.has("-fpPerk") { try? await Task.sleep(for: .milliseconds(1200)); next() } }
    }

    private func next() { withAnimation(.spring(response: 0.55, dampingFraction: 0.88)) { page = min(3, page + 1); t0 = Date() } }

    private var left: [Meal] { h.meals.filter { !$0.skip && $0.items.contains { !$0.done } } }
    private var nextMeal: Meal? { left.first }

    private func clock(_ v: Double) -> String { String(format: "%d:%02d", Int(v), Int(((v - Double(Int(v))) * 60).rounded())) }

    private func time(_ slot: String) -> String? {
        guard let t = h.prefs?.times else { return nil }
        switch slot { case "b": return clock(t.b); case "l": return clock(t.l); case "d": return clock(t.d); default: return nil }
    }

    @ViewBuilder private var slide: some View {
        switch page {
        case 0:
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "1 / 4 · 今天的目标")
                Num8(text: Fmt.n(h.T.protein), unit: "g 蛋白", glow: red8, size: 56)
                Num8(text: Fmt.n(h.T.kcal), unit: "千卡", glow: green8, size: 34)
                Text("已经吃了 \(Fmt.n(h.eaten.p)) g，还差 \(Fmt.n(max(0, h.T.protein - h.eaten.p))) g。").font(.system(size: 15)).foregroundStyle(PS.ink2)
            }
        case 1:
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "2 / 4 · 今天的钱")
                if let m = h.money {
                    Num8(text: Fmt.n(m.can), unit: "元 今天能花", glow: blue8, size: 56)
                    if h.planned.cost > m.can + 0.5 {
                        HStack(spacing: 6) { Dot8(color: orange8, size: 6); Text("计划比能花的多 ¥\(Fmt.yuan(h.planned.cost - m.can))，早上可以选省钱版").font(.system(size: 13)).foregroundStyle(.white) }
                    }
                    Text("计划花 ¥\(Fmt.yuan(h.planned.cost))，这个月还剩 ¥\(Fmt.n(m.leftMoney))，\(Fmt.n(m.left)) 天。").font(.system(size: 15)).foregroundStyle(PS.ink2)
                } else {
                    Num8(text: Fmt.yuan(h.planned.cost), unit: "元 计划", glow: blue8, size: 56)
                    Text("今天预算 ¥\(Fmt.n(h.budget))。").font(.system(size: 15)).foregroundStyle(PS.ink2)
                }
            }
        case 2:
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "3 / 4 · 还要吃的 \(left.count) 顿")
                ForEach(left.prefix(4)) { m in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(m.name).font(.system(size: 15, weight: .medium)).foregroundStyle(.white).frame(width: 44, alignment: .leading)
                        Text(m.items.filter { !$0.done }.map(\.n).joined(separator: "、")).font(.system(size: 13.5)).foregroundStyle(PS.ink2).lineLimit(2)
                        Spacer(minLength: 0)
                        Text("\(Fmt.n(m.sum.p))g").font(.system(size: 12.5, design: .rounded)).foregroundStyle(PS.ink3).monospacedDigit()
                    }
                }
                if left.isEmpty { Text("今天的都吃完了。").font(.system(size: 15)).foregroundStyle(PS.ink2) }
            }
        default:
            VStack(alignment: .leading, spacing: 14) {
                Cap8(t: "4 / 4 · 下一步")
                if let m = nextMeal {
                    Text("下一顿：\(m.items.filter { !$0.done }.first?.n ?? m.name)\(time(m.slot).map { "，\($0)" } ?? "")")
                        .font(.system(size: 26, weight: .light)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                        .shadow(color: .white.opacity(0.3), radius: 12)
                    Text("吃完按「吃了」，后面自动排好。").font(.system(size: 14)).foregroundStyle(PS.ink2)
                } else {
                    Text("今天收工。").font(.system(size: 26, weight: .light)).foregroundStyle(.white)
                }
                Label("早会结束", systemImage: "checkmark.circle.fill").font(.system(size: 14, weight: .medium)).foregroundStyle(PS.done).padding(.top, 8)
            }
        }
    }
}

// MARK: ENFJ 一周不剩饭

struct NoWasteView: View {
    struct Rec: Codable { var week: String = ""; var days: [Int] = []; var total: Int = 0 }
    private let box = Box8<Rec>(key: "fp.p8.noWaste", empty: Rec())
    @State private var rec = Rec()
    @State private var glow = false

    var body: some View {
        let today = weekday8()
        let lit = rec.days.count
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 18) {
                ZStack {
                    ForEach(0..<7) { i in
                        let on = rec.days.contains(i)
                        let a = Angle.degrees(Double(i) / 7 * 360 - 90)
                        Circle().fill(on ? Color.white : Color.white.opacity(0.08))
                            .frame(width: on ? 16 : 12, height: on ? 16 : 12)
                            .shadow(color: on ? .white.opacity(0.9) : .clear, radius: 8)
                            .overlay(Circle().strokeBorder(Color.white.opacity(i == today ? 0.7 : 0), lineWidth: 1).frame(width: 22, height: 22))
                            .offset(x: cos(a.radians) * 96, y: sin(a.radians) * 96)
                    }
                    VStack(spacing: 2) {
                        Text("\(lit)").font(.system(size: 54, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                            .contentTransition(.numericText()).shadow(color: .white.opacity(glow ? 0.6 : 0.2), radius: glow ? 20 : 8)
                        Text("/ 7 天没剩饭").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    }
                }
                .frame(height: 230)
                let on = rec.days.contains(today)
                Btn8(t: on ? "今天没剩 ✓（再点取消）" : "今天一粒米都没剩", primary: !on) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                        if on { rec.days.removeAll { $0 == today }; rec.total -= 1 } else { rec.days.append(today); rec.total += 1; glow = true }
                    }
                    Tap8.go(); box.save(rec)
                    Task { try? await Task.sleep(for: .milliseconds(700)); withAnimation(.easeOut(duration: 0.8)) { glow = false } }
                }
            }
            .padding(18).glassCard(cornerRadius: 24)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) { Text("\(rec.total)").font(.system(size: 30, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit(); Text("天 · 一共").font(.system(size: 13)).foregroundStyle(PS.ink3) }
                    Text("一顿剩下的饭大约是一小碗，少剩一点就是少浪费一点").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
                Spacer()
            }
            .padding(16).glassCard(cornerRadius: 22)

            ShareLink(item: "这周一起「不剩饭」吧：每顿打少一点、吃干净。我已经坚持 \(lit) 天了，你也来点亮 7 格？（来自饭票）") {
                Label("叫朋友一起", systemImage: "person.2").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 46)
                    .background(Capsule().fill(Color.white.opacity(0.07)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            }
            Note8(t: "吃不完就打少一点，不用为了「不剩」硬撑。每周一重新开始。")
        }
        .onAppear {
            var r = box.load()
            if r.week != weekKey8() { r.week = weekKey8(); r.days = [] }
            if LaunchArgs.has("-fpPerk") && r.total == 0 { r.days = Array(0..<min(4, max(1, today))); r.total = 11 }
            rec = r
        }
    }
}

// MARK: INTP 最少决定的一周

struct FewChoicesView: View {
    @Environment(AppModel.self) private var model
    @State private var sets: [[Hist7.Food]] = []
    @State private var k = 0
    @State private var show = false
    static let cats = ["主食", "肉蛋水产", "奶和豆", "蔬菜"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if sets.isEmpty { Loading8() }
            else {
                let s = sets[k % sets.count]
                let p = s.reduce(0) { $0 + $1.p * 2 }, cost = s.reduce(0) { $0 + $1.price * 2 }
                let show4 = Array(s.prefix(4))
                VStack(alignment: .leading, spacing: 12) {
                    Cap8(t: s.count == 5 ? "这周只用这 5 样（主食两样换着来）" : "这周只用这几样")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(Array((s.count == 5 ? s : show4).enumerated()), id: \.offset) { i, f in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(f.c).font(.system(size: 11)).foregroundStyle(PS.ink3)
                                Text(f.n).font(.system(size: 17, weight: .medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                                Text("每\(f.u) \(Fmt.one(f.p))g · ¥\(Fmt.yuan(f.price))").font(.system(size: 11.5)).foregroundStyle(PS.ink2).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.05)))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
                            .rotation3DEffect(.degrees(show ? 0 : 70), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
                            .opacity(show ? 1 : 0)
                            .animation(.spring(response: 0.55, dampingFraction: 0.82).delay(Double(i) * 0.06), value: show)
                        }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)

                VStack(alignment: .leading, spacing: 10) {
                    Cap8(t: "一周怎么轮")
                    HStack(spacing: 5) {
                        Text("").frame(width: 18)
                        ForEach(0..<7, id: \.self) { d in
                            Text(weekNames8[d]).font(.system(size: 11.5, weight: d == weekday8() ? .semibold : .regular)).foregroundStyle(d == weekday8() ? .white : PS.ink3).frame(maxWidth: .infinity)
                        }
                    }
                    ForEach(0..<2, id: \.self) { row in
                        HStack(spacing: 5) {
                            Text(row == 0 ? "午" : "晚").font(.system(size: 11.5)).foregroundStyle(PS.ink3).frame(width: 18)
                            ForEach(0..<7, id: \.self) { d in cell(s, d, row) }
                        }
                    }
                    Text("每格：主食 + 一样蛋白（晚上再加一份\(s.count > 3 ? clean8(s[3].n) : "蔬菜")）").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                }
                .padding(16).glassCard(cornerRadius: 22)

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) { Dot8(color: red8, size: 5); Text("一天约 \(Fmt.n(p / 2)) g 蛋白").font(.system(size: 13)).foregroundStyle(PS.ink2) }
                        HStack(spacing: 5) { Dot8(color: blue8, size: 5); Text("约 ¥\(Fmt.yuan(cost / 2)) / 天").font(.system(size: 13)).foregroundStyle(PS.ink2) }
                    }
                    Spacer()
                    Button {
                        show = false
                        Task { try? await Task.sleep(for: .milliseconds(160)); k += 1; show = true }
                    } label: {
                        Label("换一组", systemImage: "arrow.triangle.2.circlepath").font(.system(size: 14, weight: .semibold)).foregroundStyle(.black)
                            .padding(.horizontal, 16).frame(height: 38).background(Capsule().fill(PS.done))
                    }
                    .buttonStyle(.press(0.95))
                }
                Note8(t: "每一类挑「每块钱蛋白」最多的几样组合。只是参考，想换哪样直接换。")
            }
        }
        .task {
            guard let h = await model.hist7(1) else { return }
            var by: [[Hist7.Food]] = []
            for c in Self.cats {
                let l = h.pool.filter { $0.c == c && $0.price > 0 && !$0.id.hasPrefix("o_") }
                    .sorted { ($0.p + 0.5) / $0.price > ($1.p + 0.5) / $1.price }
                by.append(Array(l.prefix(3)))
            }
            guard by.allSatisfy({ !$0.isEmpty }) else { sets = [Array(h.pool.prefix(4))]; show = true; return }
            // 主食挑两样，午饭、晚饭各用一样（一周 14 顿不全是同一种主食）
            sets = (0..<3).map { r in
                let st = by[0], a = st[r % st.count], b = st[(r + 1) % st.count]
                return [a, by[1][min(r, by[1].count - 1)], by[2][min(r, by[2].count - 1)], by[3][min(r, by[3].count - 1)], b]
            }
            try? await Task.sleep(for: .milliseconds(150)); show = true
        }
    }

    /// 一格：午饭用第一样主食、晚饭用第二样；蛋白单双日在肉蛋和奶豆之间换
    @ViewBuilder private func cell(_ s: [Hist7.Food], _ d: Int, _ row: Int) -> some View {
        let staple = s.count == 5 ? (row == 0 ? s[0] : s[4]) : s.first
        let prot = s.count >= 3 ? ((d + row) % 2 == 0 ? s[1] : s[2]) : s.last
        VStack(spacing: 3) {
            Text(String(clean8(staple?.n ?? "").prefix(2))).font(.system(size: 10.5)).foregroundStyle(PS.ink2)
            Text(String(clean8(prot?.n ?? "").prefix(2))).font(.system(size: 11, weight: .medium)).foregroundStyle(.white)
        }
        .lineLimit(1).frame(maxWidth: .infinity).frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(d == weekday8() ? 0.12 : 0.05)))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(d == weekday8() ? 0.35 : 0.08), lineWidth: 0.5))
    }
}

// MARK: INFP 菜的小故事

struct FoodStoryView: View {
    struct Story: Hashable { let n: String; let tag: String; let text: String }
    static let all: [Story] = [
        .init(n: "豆腐", tag: "传说", text: "相传是西汉淮南王刘安的门客炼丹时，用石膏点豆浆，意外做出了豆腐。是不是真的没人说得清，但「点豆腐」这个说法一直留到今天。"),
        .init(n: "馒头", tag: "传说", text: "相传诸葛亮南征时，用面包着肉做成人头的样子代替祭祀，叫「蛮头」，后来写成了「馒头」。那时候的馒头其实是有馅的，更像现在的包子。"),
        .init(n: "红薯", tag: "历史", text: "明朝万历年间，福建人陈振龙从吕宋（今天的菲律宾）把红薯藤偷偷带回国。红薯好种、产量高，后来救过很多次饥荒。"),
        .init(n: "西红柿", tag: "历史", text: "西红柿明朝时传到中国，叫「番柿」，很长一段时间大家只种来看、不敢吃。现在它是食堂里最常见的菜之一。"),
        .init(n: "鸡蛋", tag: "小知识", text: "蛋黄颜色深浅，主要看母鸡吃了什么（比如玉米、万寿菊），和营养关系不大。红皮蛋、白皮蛋也只是鸡的品种不同。"),
        .init(n: "牛奶", tag: "小知识", text: "很多中国人长大后消化乳糖的能力变弱，喝奶会胀气。换成酸奶通常好一些——里面的乳糖已经被细菌吃掉了一部分。"),
        .init(n: "米饭", tag: "小知识", text: "煮好的米饭放凉以后，一部分淀粉会变成「抗性淀粉」，消化得慢一点。所以隔夜饭做的蛋炒饭，其实更抗饿一点点。"),
        .init(n: "燕麦", tag: "小知识", text: "燕麦抗饿，主要靠一种叫 β-葡聚糖的可溶性纤维，泡水以后会变黏，在胃里待得更久。"),
        .init(n: "鸡胸肉", tag: "小知识", text: "鸡胸是鸡扇翅膀用的肌肉。鸡不太会飞，这块肉用得少，所以颜色浅、脂肪少，蛋白就占得多。"),
        .init(n: "豆浆", tag: "小知识", text: "生豆浆煮到冒泡时常常是「假沸」，温度还不够。看到泡沫后再小火煮几分钟才算煮熟。"),
        .init(n: "毛豆", tag: "小知识", text: "毛豆就是还没长老的黄豆。所以它也带不少蛋白，是蔬菜里少见的「蛋白担当」。"),
        .init(n: "饺子", tag: "传说", text: "相传东汉医生张仲景冬天看到百姓耳朵冻烂，就用面皮包上羊肉和驱寒的药材煮给大家吃，形状像耳朵，叫「娇耳」。"),
    ]
    @Environment(AppModel.self) private var model
    @State private var order: [Story] = Self.all
    @State private var sel = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TabView(selection: $sel) {
                ForEach(Array(order.enumerated()), id: \.element) { i, s in page(s).tag(i).padding(.horizontal, 2) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 340)
            HStack {
                Text("\(sel + 1) / \(order.count)").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3).monospacedDigit()
                Spacer()
                Text("左右滑看下一个").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            Note8(t: "「传说」是流传的说法，不一定是真的；「小知识」「历史」是有记载的。你最近吃过的排在前面。")
        }
        .task {
            guard let h = await model.hist7(14) else { return }
            let eaten = Set(h.days.flatMap { $0.items.map(\.n) })
            let hit = Self.all.filter { s in eaten.contains { $0.contains(s.n) || s.n.contains($0) } }
            order = hit + Self.all.filter { !hit.contains($0) }
        }
    }

    private func page(_ s: Story) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(s.tag).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.black)
                    .padding(.horizontal, 9).frame(height: 22).background(Capsule().fill(s.tag == "传说" ? Color.white.opacity(0.55) : PS.done))
                Spacer()
                Image(systemName: "quote.opening").font(.system(size: 18, weight: .thin)).foregroundStyle(PS.ink3)
            }
            Text(s.n).font(.system(size: 44, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.35), radius: 16)
            Text(s.text).font(.system(size: 16)).foregroundStyle(PS.ink2).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(22).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glassCard(cornerRadius: 28)
    }
}

// MARK: ENTP 新组合实验室

struct ComboLabView: View {
    @Environment(AppModel.self) private var model
    struct Tried: Codable, Hashable { var a: String; var b: String; var score: Int }
    private let box = Box8<[Tried]>(key: "fp.p8.comboLab", empty: [])
    @State private var pool: [Hist7.Food] = []
    @State private var together: Set<String> = []
    @State private var pair: (Hist7.Food, Hist7.Food)?
    @State private var merged = false
    @State private var score = 0
    @State private var tried: [Tried] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let pair {
                VStack(spacing: 16) {
                    ZStack {
                        orb(clean8(pair.0.n)).offset(x: merged ? -58 : -110)
                        orb(clean8(pair.1.n)).offset(x: merged ? 58 : 110)
                        Image(systemName: "plus").font(.system(size: 10, weight: .semibold)).foregroundStyle(.black)
                            .frame(width: 20, height: 20).background(Circle().fill(PS.done)).shadow(color: .white.opacity(0.8), radius: 6)
                            .opacity(merged ? 1 : 0).scaleEffect(merged ? 1 : 0.4)
                    }
                    .frame(height: 130)
                    HStack(spacing: 0) {
                        stat(Fmt.one(pair.0.p + pair.1.p), "g 蛋白", red8)
                        stat(Fmt.n(pair.0.k + pair.1.k), "千卡", green8)
                        stat(Fmt.yuan(pair.0.price + pair.1.price), "元", blue8)
                    }
                    Text("各 1 \(pair.0.u.split(separator: "(").first ?? "") / \(pair.1.u.split(separator: "(").first ?? "")，你还没一起吃过。").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                }
                .padding(18).glassCard(cornerRadius: 24)

                VStack(alignment: .leading, spacing: 10) {
                    Cap8(t: "试过了？打个分")
                    HStack(spacing: 10) {
                        ForEach(1...5, id: \.self) { v in
                            Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { score = v } } label: {
                                Circle().fill(v <= score ? Color.white : Color.white.opacity(0.08)).frame(width: 30, height: 30)
                                    .shadow(color: v <= score ? .white.opacity(0.7) : .clear, radius: 6)
                                    .overlay(Text("\(v)").font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(v <= score ? .black : PS.ink3))
                            }
                            .buttonStyle(.press(0.9))
                        }
                        Spacer()
                        Button("存下") {
                            guard score > 0 else { return }
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { tried.insert(.init(a: pair.0.n, b: pair.1.n, score: score), at: 0) }
                            box.save(tried); reroll()
                        }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(score > 0 ? .white : PS.ink3)
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)

                Btn8(t: "再配一组") { reroll() }

                if !tried.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Cap8(t: "试过的组合").padding(.bottom, 4)
                        ForEach(tried.sorted { $0.score > $1.score }.prefix(6), id: \.self) { t in
                            HStack {
                                Text("\(clean8(t.a)) + \(clean8(t.b))").font(.system(size: 14)).foregroundStyle(.white).lineLimit(1)
                                Spacer()
                                HStack(spacing: 3) { ForEach(0..<5) { i in Circle().fill(Color.white.opacity(i < t.score ? 0.9 : 0.12)).frame(width: 5, height: 5) } }
                            }
                            .padding(.vertical, 8)
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
                }
            } else { Loading8() }
        }
        .task {
            tried = box.load()
            guard let h = await model.hist7(30) else { return }
            pool = h.pool.filter { !$0.id.hasPrefix("o_") && $0.p > 0 }
            for d in h.days { let ids = Set(d.items.map(\.id)); for a in ids { for b in ids where a < b { together.insert(a + "|" + b) } } }
            if LaunchArgs.has("-fpPerk") && tried.isEmpty { tried = [.init(a: "烤红薯", b: "无糖酸奶", score: 5), .init(a: "燕麦", b: "花生酱", score: 4)] }
            reroll()
        }
    }

    private func reroll() {
        guard pool.count >= 2 else { return }
        merged = false; score = 0
        var best: (Hist7.Food, Hist7.Food)?
        for _ in 0..<40 {
            let a = pool.randomElement()!, b = pool.randomElement()!
            guard a.id != b.id, a.c != b.c else { continue }
            let key = a.id < b.id ? a.id + "|" + b.id : b.id + "|" + a.id
            if together.contains(key) { continue }
            best = (a, b); break
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { pair = best ?? (pool[0], pool[1]) }
        Task { try? await Task.sleep(for: .milliseconds(350)); withAnimation(.spring(response: 0.7, dampingFraction: 0.62)) { merged = true } }
    }

    private func orb(_ n: String) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [.white.opacity(0.22), .white.opacity(0.03)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 2, endRadius: 60))
                .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8))
                .shadow(color: .white.opacity(merged ? 0.25 : 0.08), radius: 18)
            Text(n).font(.system(size: 13.5, weight: .medium)).foregroundStyle(.white).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7).padding(16)
        }
        .frame(width: 104, height: 104)
    }

    private func stat(_ v: String, _ u: String, _ c: Color) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(size: 26, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: c.opacity(0.5), radius: 10)
            HStack(spacing: 4) { Dot8(color: c, size: 4); Text(u).font(.system(size: 11.5)).foregroundStyle(PS.ink3) }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: ENFP 这周的故事

struct WeekStoryView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var paras: [String] = []
    @State private var title = ""
    @State private var shown = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if paras.isEmpty { Loading8() }
            else {
                VStack(alignment: .leading, spacing: 16) {
                    Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3).tracking(0.5)
                    ForEach(Array(paras.enumerated()), id: \.offset) { i, p in
                        Text(p).font(.system(size: i == 0 ? 22 : 16, weight: i == 0 ? .light : .regular)).foregroundStyle(i == 0 ? .white : PS.ink2)
                            .lineSpacing(i == 0 ? 3 : 6).fixedSize(horizontal: false, vertical: true)
                            .opacity(i < shown ? 1 : 0).blur(radius: i < shown ? 0 : 6).offset(y: i < shown ? 0 : 8)
                    }
                    HStack { Spacer(); Text("—— 未完待续").font(.system(size: 13)).foregroundStyle(PS.ink3).opacity(shown >= paras.count ? 1 : 0) }
                }
                .padding(22).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 26)
                ShareLink(item: ([title] + paras).joined(separator: "\n\n") + "\n\n（来自饭票）") {
                    Label("发给朋友看", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
                }
                Note8(t: "按这 7 天记的饭写的。记得越多，故事越长。")
            }
        }
        .task {
            guard let hs = await model.hist7(7) else { return }
            build(hs)
            for i in 0...paras.count {
                try? await Task.sleep(for: .milliseconds(i == 0 ? 60 : 480))
                withAnimation(.spring(response: 0.8, dampingFraction: 0.9)) { shown = i + 1 }
            }
        }
    }

    private func build(_ hs: Hist7) {
        let goal = max(1, h.T.protein) * 0.95
        let logged = hs.days.filter { !$0.items.isEmpty }
        let ok = hs.days.filter { $0.items.reduce(0) { $0 + $1.p } >= goal }
        var cnt: [String: Int] = [:]
        for d in hs.days { for n in Set(d.items.map(\.n)) { cnt[n, default: 0] += 1 } }
        let fav = cnt.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }
        let best = hs.days.max { $0.items.reduce(0) { $0 + $1.p } < $1.items.reduce(0) { $0 + $1.p } }
        let names = Set(hs.days.flatMap { $0.items.map(\.n) })
        let cash = hs.days.reduce(0) { $0 + $1.items.reduce(0) { $0 + $1.cash } }
        var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = c.timeZone
        title = "第 \(c.component(.weekOfYear, from: f.date(from: hs.days.last?.d ?? h.date) ?? Date())) 章"
        var p: [String] = []
        if logged.isEmpty {
            p.append("这一章还是空白的。")
            p.append("没关系，故事从哪一顿开始都可以。下一顿吃完按一下「吃了」，第一句就写好了。")
        } else {
            p.append(ok.count >= 5 ? "这一周，主角吃够了 \(ok.count) 天。" : ok.count >= 1 ? "这一周，主角认真吃饭的日子有\u{00A0}\(logged.count)\u{00A0}天。" : "这一周，主角一直在路上。")
            if let fav { p.append("出场最多的配角是「\(fav.key)」，一共来了 \(fav.value) 天，像个靠谱的老朋友。") }
            if let best, !best.items.isEmpty {
                let bp = best.items.reduce(0) { $0 + $1.p }
                p.append("最精彩的一天是 \(md8(best.d))：吃了\u{00A0}\(Fmt.n(bp))\u{00A0}克蛋白，\(best.items.count)\u{00A0}样东西轮番上场。")
            }
            p.append("这 7 天一共见了 \(names.count) 种吃的，花了 ¥\(Fmt.n(cash))。" + ((fav?.value ?? 0) >= 5 ? "老朋友很靠谱，下周也可以认识一个新朋友。" : names.count >= 10 ? "冒险的味道很足。" : "下周要不要认识一个新朋友？"))
            p.append(ok.count >= 5 ? "下一章，继续保持这个节奏。" : "下一章，从下一顿开始就好。")
        }
        paras = p
    }
}

/// 轻轻震一下
enum Tap8 {
    @MainActor static func go() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}
