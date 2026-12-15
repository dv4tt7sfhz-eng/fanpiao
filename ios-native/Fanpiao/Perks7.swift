import SwiftUI

// MARK: - 6.11 每型专属功能 · 第七批（每型再加 1 个；从「MBTI 方案」每型 30 项里挑、和前六批不重复，都只在手机上算）
//
// ISTJ 吃过次数       ISFJ 当季便宜菜     ESTJ 外卖占比       ESFJ 宿舍购物清单
// ISTP 网购价格记录   ISFP 心情配色       ESTP 今日最佳一顿   ESFP 快乐指数
// INTJ 决策日志       INFJ 感恩一餐       ENTJ 没吃够复盘     ENFJ 推荐给朋友的菜单
// INTP 每周冷知识     INFP 情绪进食理解卡 ENTP 新鲜度提醒     ENFP 心情光带（文档里叫「心情彩虹」，钛与光里不用彩虹，换成一条光）
// 钛与光：卡片是玻璃，数字细、大；彩色只给数据（钱蓝、蛋白红、热量绿），提醒才用橙色，打勾用银白。

extension Perk {
    static let meta7: [Perk: PerkMeta6] = [
        .eatCount: .init(owner: "ISTJ", name: "吃过次数", sub: "最近一个月，每样东西吃过几天、花了多少", icon: "number.square", glyph: "次"),
        .seasonVeg: .init(owner: "ISFJ", name: "当季便宜菜", sub: "这个月正当季的菜和水果，通常又新鲜又便宜", icon: "leaf.circle", glyph: "蔬"),
        .outRatio: .init(owner: "ESTJ", name: "外卖占比", sub: "这一周的饭，食堂、外卖、宿舍各占几顿、各花多少", icon: "chart.pie", glyph: "占"),
        .shareList: .init(owner: "ESFJ", name: "宿舍购物清单", sub: "宿舍一起要买的东西放一个清单，谁买了就勾掉", icon: "checklist", glyph: "单"),
        .priceLog: .init(owner: "ISTP", name: "网购价格记录", sub: "记下每次买的价格，下次一眼知道现在贵不贵", icon: "tag", glyph: "码"),
        .colorMood: .init(owner: "ISFP", name: "心情配色", sub: "选一个今天想要的颜色，推荐那个颜色的吃的", icon: "circle.lefthalf.filled", glyph: "色"),
        .bestMeal: .init(owner: "ESTP", name: "今日最佳一顿", sub: "评出今天吃得最值的一顿，给它点个赞", icon: "star", glyph: "佳"),
        .happyScore: .init(owner: "ESFP", name: "快乐指数", sub: "每顿吃完打个开心分，看哪些饭最让你开心", icon: "sun.max", glyph: "悦"),
        .decisionLog: .init(owner: "INTJ", name: "决策日志", sub: "每次改方案写一句为什么，以后回看", icon: "doc.text.magnifyingglass", glyph: "志"),
        .gratitude: .init(owner: "INFJ", name: "感恩一餐", sub: "记下今天让你感谢的一顿饭", icon: "heart.text.square", glyph: "恩"),
        .missReview: .init(owner: "ENTJ", name: "没吃够复盘", sub: "蛋白没吃够的那天选个原因，看哪种最多", icon: "arrow.uturn.backward.circle", glyph: "复"),
        .friendMenu: .init(owner: "ENFJ", name: "推荐给朋友的菜单", sub: "按朋友的目标和加餐预算，挑几样最值得加的，直接发过去", icon: "paperplane", glyph: "荐"),
        .weeklyFact: .init(owner: "INTP", name: "每周冷知识", sub: "每周一条营养冷知识，标好证据强不强", icon: "text.book.closed", glyph: "知"),
        .emoEat: .init(owner: "INFP", name: "情绪进食理解卡", sub: "难过的时候吃多了，看看这几张卡", icon: "cloud.rain", glyph: "懂"),
        .freshness: .init(owner: "ENTP", name: "新鲜度提醒", sub: "同一样连着吃了 3 天，给一个差不多价钱的新选择", icon: "arrow.triangle.2.circlepath", glyph: "换"),
        .moodBand: .init(owner: "ENFP", name: "心情光带", sub: "一周的心情连成一条光，越开心越亮", icon: "waveform", glyph: "光"),
    ]
}

/// 第七批每一页的内容（Perk6View 的 default 走到这里）
struct Perk7View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .eatCount: EatCountView()
        case .seasonVeg: SeasonVegView()
        case .outRatio: OutRatioView()
        case .shareList: ShareListView()
        case .priceLog: PriceLogView()
        case .colorMood: ColorMoodView()
        case .bestMeal: BestMealView()
        case .happyScore: HappyScoreView()
        case .decisionLog: DecisionLogView()
        case .gratitude: GratitudeView()
        case .missReview: MissReviewView()
        case .friendMenu: FriendMenuView()
        case .weeklyFact: WeeklyFactView()
        case .emoEat: EmoEatView()
        case .freshness: FreshnessView()
        case .moodBand: MoodBandView()
        default: Perk8View(perk: perk, h: h)
        }
    }
}

// MARK: - 共用

private let blue7 = Color(hex: 0x0a84ff)
private let red7 = Color(hex: 0xff375f)
private let green7 = Color(hex: 0x30d158)
private let orange7 = Color(hex: 0xff9f0a)

/// 引擎给的：最近几天每一顿真正吃了什么 + 能排的食物
struct Hist7: Decodable, Sendable {
    struct Item: Decodable, Sendable, Hashable { var id: String; var n: String; var c: String; var slot: String; var qty: Double; var p: Double; var k: Double; var cash: Double; var out: Bool }
    struct Day: Decodable, Sendable { var d: String; var items: [Item] }
    struct Food: Decodable, Sendable, Hashable {
        var id: String; var n: String; var c: String; var u: String; var p: Double; var k: Double; var price: Double
        /// 6.12 起：ck 加工（0 即食 / 1 有热水就行 / 2 要开火），s 适合哪几餐（b l s d）
        var ck: Double?; var s: String?
        enum CodingKeys: String, CodingKey { case id, n, c, u, p, k, price = "$", ck, s }
    }
    var days: [Day]
    var pool: [Food]
}

extension AppModel {
    func hist7(_ n: Int) async -> Hist7? {
        (try? await engine.call("eatenHistory", [.raw(state), .str(AppModel.today), .num(Double(n))], as: StateWith<Hist7>.self))?.v
    }
}

private let slotName7: [String: String] = ["b": "早餐", "l": "午餐", "s": "加餐", "d": "晚餐"]
private let slotOrder7 = ["b", "l", "s", "d"]

private struct Cap7: View {
    let t: String
    var body: some View { Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2) }
}

private struct Num7: View {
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

private struct Btn7: View {
    let t: String
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(t).font(.system(size: 16, weight: .semibold)).foregroundStyle(.black)
                .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(PS.done))
        }
        .buttonStyle(.press(0.97))
    }
}

private struct Field7: View {
    let ph: String
    @Binding var text: String
    var num = false
    var body: some View {
        TextField(ph, text: $text).keyboardType(num ? .decimalPad : .default)
            .font(.system(size: 15)).foregroundStyle(.white)
            .padding(.horizontal, 12).frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
    }
}

/// 一颗会呼吸的小光点（选中的、亮着的）
private struct Dot7: View {
    var color: Color = .white
    var size: CGFloat = 8
    var body: some View { Circle().fill(color).frame(width: size, height: size).shadow(color: color.opacity(0.9), radius: size * 0.6) }
}

/// 玻璃小胶囊（选项）
private struct Chip7: View {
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

/// 横着滑的一排：右边渐渐淡掉，看得出还能往右滑（不是被切掉）
private extension View {
    func fadeTrailing7() -> some View {
        mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
    }
}

/// 存成 JSON 的小列表（只在手机上）
private struct Store7<T: Codable> {
    let key: String
    func load() -> [T] { (UserDefaults.standard.data(forKey: key)).flatMap { try? JSONDecoder().decode([T].self, from: $0) } ?? [] }
    func save(_ v: [T]) { if let d = try? JSONEncoder().encode(v) { UserDefaults.standard.set(d, forKey: key) } }
}

private func md7(_ d: String) -> String {
    let p = d.split(separator: "-")
    guard p.count == 3 else { return d }
    return "\(Int(p[1]) ?? 0)/\(Int(p[2]) ?? 0)"
}

private func n7(_ s: String) -> Double { Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }

private struct Loading7: View {
    var body: some View { ProgressView().tint(.white).frame(maxWidth: .infinity).padding(.vertical, 40) }
}

private struct Empty7: View {
    let t: String
    var body: some View {
        Text(t).font(.system(size: 14)).foregroundStyle(PS.ink2).frame(maxWidth: .infinity, alignment: .leading).padding(16).glassCard(cornerRadius: 20)
    }
}

// MARK: ISTJ 吃过次数

struct EatCountView: View {
    @Environment(AppModel.self) private var model
    struct Row: Identifiable { var n: String; var days: Int; var qty: Double; var cash: Double; var id: String { n } }
    @State private var rows: [Row]?
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let rows {
                if rows.isEmpty { Empty7(t: "最近一个月还没有打勾记过的东西。记几天再来看。") }
                else {
                    HStack(alignment: .firstTextBaseline) {
                        Num7(text: "\(rows.count)", unit: "样")
                        Spacer()
                        Text("最近 30 天吃过").font(.system(size: 13)).foregroundStyle(PS.ink3)
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                    let top = Double(rows.first?.days ?? 1)
                    VStack(spacing: 0) {
                        HStack {
                            Text("吃的").frame(maxWidth: .infinity, alignment: .leading)
                            Text("天数").frame(width: 44, alignment: .trailing)
                            Text("花了").frame(width: 58, alignment: .trailing)
                        }
                        .font(.system(size: 11.5)).foregroundStyle(PS.ink3).padding(.bottom, 8)
                        ForEach(Array(rows.prefix(14).enumerated()), id: \.element.id) { i, r in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(r.n).font(.system(size: 14.5)).foregroundStyle(.white).lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text("\(r.days)").font(.system(size: 15, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit().frame(width: 44, alignment: .trailing)
                                    Text("¥\(Fmt.n(r.cash))").font(.system(size: 13, design: .rounded)).foregroundStyle(blue7).monospacedDigit().frame(width: 58, alignment: .trailing)
                                }
                                // 银白的细条：吃的天数（最多的那样是满的）
                                GeometryReader { g in
                                    Capsule().fill(Color.white.opacity(0.07))
                                        .overlay(alignment: .leading) {
                                            Capsule().fill(LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0.35)], startPoint: .leading, endPoint: .trailing))
                                                .frame(width: g.size.width * CGFloat(Double(r.days) / max(1, top)) * (shown ? 1 : 0.02))
                                                .shadow(color: .white.opacity(0.4), radius: 3)
                                                .animation(.spring(response: 0.8, dampingFraction: 0.85).delay(Double(i) * 0.04), value: shown)
                                        }
                                }
                                .frame(height: 3)
                            }
                            .padding(.vertical, 8)
                            if i < min(14, rows.count) - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                        }
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                    Text("「花了」是这 30 天在这一样上花的钱；柜子里早就买了的不算。").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
            } else { Loading7() }
        }
        .task {
            guard let h = await model.hist7(30) else { rows = []; return }
            var days: [String: Set<String>] = [:], qty: [String: Double] = [:], cash: [String: Double] = [:]
            for d in h.days { for it in d.items { days[it.n, default: []].insert(d.d); qty[it.n, default: 0] += it.qty; cash[it.n, default: 0] += it.cash } }
            rows = days.map { Row(n: $0.key, days: $0.value.count, qty: qty[$0.key] ?? 0, cash: cash[$0.key] ?? 0) }
                .sorted { $0.days != $1.days ? $0.days > $1.days : $0.qty > $1.qty }
            try? await Task.sleep(for: .milliseconds(250))
            shown = true
        }
    }
}

// MARK: ISFJ 当季便宜菜

struct SeasonVegView: View {
    struct Pick: Hashable { let n: String; let why: String }
    /// 按月份：常见上市季节（大部分地区），价格以食堂、超市当天为准
    private static let byMonth: [Int: [Pick]] = [
        1: [.init(n: "大白菜", why: "冬天的当家菜，炖、炒、做汤都行"), .init(n: "白萝卜", why: "冬天最便宜的根菜之一"), .init(n: "菠菜", why: "冬菠菜更甜，焯一下就能吃"), .init(n: "橙子", why: "冬天上市，维 C 多，配着补铁"), .init(n: "莲藕", why: "冬藕粉糯，炖汤、清炒都行")],
        2: [.init(n: "大白菜", why: "还在当季，耐放"), .init(n: "白萝卜", why: "便宜耐放"), .init(n: "菠菜", why: "开春前的菠菜嫩"), .init(n: "橙子", why: "还在季节里"), .init(n: "苹果", why: "冷库苹果一年四季都便宜")],
        3: [.init(n: "春笋", why: "春天才有，鲜"), .init(n: "菠菜", why: "春菠菜正好"), .init(n: "韭菜", why: "头茬韭菜最香"), .init(n: "豆芽", why: "一年都便宜，蛋白也有一点"), .init(n: "草莓", why: "春天大量上市，价格往下走")],
        4: [.init(n: "春笋", why: "还在季节里"), .init(n: "莴笋", why: "春天上市，清脆"), .init(n: "豌豆", why: "春天的嫩豌豆，带点蛋白"), .init(n: "生菜", why: "便宜，凉拌、夹馒头都行"), .init(n: "草莓", why: "季末更便宜")],
        5: [.init(n: "黄瓜", why: "初夏便宜，生吃就行"), .init(n: "西红柿", why: "开始大量上市"), .init(n: "空心菜", why: "夏天的快手菜"), .init(n: "毛豆", why: "带蛋白的蔬菜"), .init(n: "樱桃", why: "初夏才有")],
        6: [.init(n: "黄瓜", why: "夏天最便宜的菜之一"), .init(n: "西红柿", why: "正当季，又便宜又好吃"), .init(n: "茄子", why: "夏天的当家菜"), .init(n: "毛豆", why: "带蛋白的蔬菜"), .init(n: "西瓜", why: "夏天大量上市")],
        7: [.init(n: "西红柿", why: "正当季"), .init(n: "茄子", why: "便宜"), .init(n: "冬瓜", why: "夏天上市，做汤清淡"), .init(n: "丝瓜", why: "夏天的家常菜"), .init(n: "西瓜", why: "正当季")],
        8: [.init(n: "冬瓜", why: "便宜，耐放"), .init(n: "南瓜", why: "夏末开始上市"), .init(n: "空心菜", why: "还在季节里"), .init(n: "玉米", why: "鲜玉米正当季，当主食也行"), .init(n: "葡萄", why: "夏末上市")],
        9: [.init(n: "南瓜", why: "秋天当季，当主食也行"), .init(n: "玉米", why: "鲜玉米还在"), .init(n: "红薯", why: "秋天新红薯上市"), .init(n: "莲藕", why: "秋藕粉糯"), .init(n: "梨", why: "秋天大量上市")],
        10: [.init(n: "红薯", why: "正当季，宿舍微波炉就能做"), .init(n: "南瓜", why: "便宜耐放"), .init(n: "莲藕", why: "秋天当季"), .init(n: "山药", why: "秋冬上市"), .init(n: "苹果", why: "新苹果下来了，最便宜的时候")],
        11: [.init(n: "大白菜", why: "冬储白菜上市，最便宜的时候"), .init(n: "白萝卜", why: "秋冬当季"), .init(n: "红薯", why: "还在季节里"), .init(n: "山药", why: "当季"), .init(n: "橘子", why: "秋冬正当季")],
        12: [.init(n: "大白菜", why: "冬天的当家菜，量大便宜"), .init(n: "白萝卜", why: "冬天最便宜的根菜之一"), .init(n: "菠菜", why: "冬菠菜更甜"), .init(n: "橙子", why: "冬天上市，配着吃铁吸收更好"), .init(n: "冬笋", why: "冬天才有，炒肉片很香")],
    ]
    private var month: Int { Calendar.current.component(.month, from: Date()) }

    var body: some View {
        let list = Self.byMonth[month] ?? []
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Num7(text: "\(month)", unit: "月")
                Spacer()
                Text("正当季的 \(list.count) 样").font(.system(size: 13)).foregroundStyle(PS.ink3)
            }
            .padding(16).glassCard(cornerRadius: 22)
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.offset) { i, x in
                    HStack(alignment: .top, spacing: 12) {
                        Dot7(color: .white, size: 6).padding(.top, 7)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(x.n).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                            Text(x.why).font(.system(size: 13)).foregroundStyle(PS.ink2)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)
                    if i < list.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 6).glassCard(cornerRadius: 22)
            Text("按大部分地区常见的上市季节写的，具体价钱看食堂和超市当天的。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
    }
}

// MARK: ESTJ 外卖占比

struct OutRatioView: View {
    @Environment(AppModel.self) private var model
    struct Part: Identifiable { let id: String; let n: String; var meals: Int; var cash: Double; let tone: Double }
    @State private var parts: [Part]?
    @State private var grow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let parts {
                let total = parts.reduce(0) { $0 + $1.meals }
                if total == 0 { Empty7(t: "这一周还没有打勾记过的饭。") }
                else {
                    let out = parts.first { $0.id == "out" }?.meals ?? 0
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .firstTextBaseline) {
                            Num7(text: "\(Int((Double(out) / Double(total) * 100).rounded()))", unit: "% 外卖", glow: blue7)
                            Spacer()
                            Text("这 7 天一共 \(total) 顿").font(.system(size: 13)).foregroundStyle(PS.ink3)
                        }
                        // 一条分段的光：外卖是钱蓝，食堂银白，宿舍暗一点的钛灰
                        GeometryReader { g in
                            HStack(spacing: 3) {
                                ForEach(parts.filter { $0.meals > 0 }) { p in
                                    Capsule().fill(p.id == "out" ? AnyShapeStyle(blue7) : AnyShapeStyle(Color.white.opacity(p.tone)))
                                        .frame(width: max(6, (g.size.width - 6) * CGFloat(Double(p.meals) / Double(total)) * (grow ? 1 : 0.05)))
                                        .shadow(color: p.id == "out" ? blue7.opacity(0.7) : .white.opacity(0.25), radius: 4)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                        .frame(height: 8)
                        .animation(.spring(response: 0.9, dampingFraction: 0.85), value: grow)
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                    VStack(spacing: 0) {
                        ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in
                            HStack {
                                Dot7(color: p.id == "out" ? blue7 : Color.white.opacity(p.tone), size: 7)
                                Text(p.n).font(.system(size: 15)).foregroundStyle(.white)
                                Spacer()
                                Text("\(p.meals) 顿").font(.system(size: 15, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                                Text("¥\(Fmt.n(p.cash))").font(.system(size: 14, design: .rounded)).foregroundStyle(blue7).monospacedDigit().frame(width: 64, alignment: .trailing)
                            }
                            .padding(.vertical, 12)
                            if i < parts.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                        }
                    }
                    .padding(.horizontal, 16).glassCard(cornerRadius: 22)
                    if out > 0, let o = parts.first(where: { $0.id == "out" }), let c = parts.first(where: { $0.id == "canteen" }), c.meals > 0 {
                        let per = o.cash / Double(max(1, o.meals)) - c.cash / Double(max(1, c.meals))
                        if per > 0.5 {
                            Text("外卖平均一顿比食堂贵 ¥\(Fmt.one(per))。换一顿成食堂，这周大约能省这么多。").font(.system(size: 13)).foregroundStyle(PS.ink2)
                        }
                    }
                    Text("一顿里有外面买的（外卖、店里）就算外卖；有食堂的菜算食堂；都不是算宿舍。").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
            } else { Loading7() }
        }
        .task {
            guard let h = await model.hist7(7) else { parts = []; return }
            var ps = [Part(id: "canteen", n: "食堂", meals: 0, cash: 0, tone: 0.8), Part(id: "out", n: "外卖 / 外面", meals: 0, cash: 0, tone: 1), Part(id: "dorm", n: "宿舍", meals: 0, cash: 0, tone: 0.35)]
            for d in h.days {
                for s in slotOrder7 {
                    let its = d.items.filter { $0.slot == s }
                    guard !its.isEmpty else { continue }
                    let k = its.contains { $0.id.hasPrefix("o_") } ? 1 : its.contains { $0.id.hasPrefix("c_") } ? 0 : 2
                    ps[k].meals += 1; ps[k].cash += its.reduce(0) { $0 + $1.cash }
                }
            }
            parts = ps
            try? await Task.sleep(for: .milliseconds(250))
            grow = true
        }
    }
}

// MARK: ESFJ 宿舍购物清单

struct ShareListView: View {
    struct Item: Codable, Identifiable, Hashable { var id = UUID(); var n: String; var who: String; var done = false }
    private let store = Store7<Item>(key: "fp.perk7.shareList")
    @State private var items: [Item] = []
    @State private var name = ""
    @State private var who = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Cap7(t: "加一样")
                HStack(spacing: 8) {
                    Field7(ph: "要买什么，比如 鸡蛋 30 个", text: $name)
                    Field7(ph: "谁买", text: $who).frame(width: 84)
                }
                Btn7(t: "加进清单") {
                    let n = name.trimmingCharacters(in: .whitespaces)
                    guard !n.isEmpty else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { items.insert(Item(n: n, who: who.trimmingCharacters(in: .whitespaces)), at: 0) }
                    name = ""; store.save(items)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            if items.isEmpty { Empty7(t: "清单是空的。加一样，再发到宿舍群里。") }
            else {
                VStack(spacing: 0) {
                    ForEach(items) { it in
                        HStack(spacing: 12) {
                            Button {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                                    if let i = items.firstIndex(of: it) { items[i].done.toggle() }
                                }
                                store.save(items)
                            } label: {
                                Image(systemName: it.done ? "checkmark.circle.fill" : "circle").font(.system(size: 20, weight: .light))
                                    .foregroundStyle(it.done ? PS.done : PS.ink3)
                            }
                            .buttonStyle(.press(0.9))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(it.n).font(.system(size: 15)).foregroundStyle(it.done ? PS.ink3 : .white).strikethrough(it.done, color: PS.ink3)
                                if !it.who.isEmpty { Text(it.who + (it.done ? "买好了" : "去买")).font(.system(size: 12)).foregroundStyle(PS.ink3) }
                            }
                            Spacer()
                            Button {
                                withAnimation { items.removeAll { $0.id == it.id } }
                                store.save(items)
                            } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(PS.ink3).frame(width: 28, height: 28) }
                        }
                        .padding(.vertical, 10)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
                ShareLink(item: shareText) {
                    Label("发到宿舍群", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 46).glassCard(cornerRadius: 23)
                }
                if items.contains(where: \.done) {
                    Button("清掉已经买好的") { withAnimation { items.removeAll { $0.done } }; store.save(items) }
                        .font(.system(size: 13)).foregroundStyle(PS.ink2).frame(maxWidth: .infinity)
                }
            }
        }
        .onAppear {
            items = store.load()
            if items.isEmpty && LaunchArgs.has("-fpDemo") {
                items = [Item(n: "鸡蛋 30 个", who: "我"), Item(n: "纯牛奶 一箱", who: "小王", done: true), Item(n: "全麦面包", who: "阿杰"), Item(n: "卷纸", who: "")]
            }
        }
    }

    private var shareText: String {
        "宿舍要买的：\n" + items.map { ($0.done ? "✓ " : "· ") + $0.n + ($0.who.isEmpty ? "" : "（\($0.who)）") }.joined(separator: "\n")
    }
}

// MARK: ISTP 网购价格记录

struct PriceLogView: View {
    struct Rec: Codable, Identifiable, Hashable { var id = UUID(); var n: String; var price: Double; var qty: Double; var d: String }
    private let store = Store7<Rec>(key: "fp.perk7.priceLog")
    @State private var recs: [Rec] = []
    @State private var name = ""
    @State private var price = ""
    @State private var qty = ""
    @State private var check: [String: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Cap7(t: "记一次")
                Field7(ph: "买的什么，比如 即食鸡胸", text: $name)
                HStack(spacing: 8) {
                    Field7(ph: "一共多少钱", text: $price, num: true)
                    Field7(ph: "几个 / 几袋", text: $qty, num: true)
                }
                Btn7(t: "记下来") {
                    let n = name.trimmingCharacters(in: .whitespaces), p = n7(price), q = max(1, n7(qty))
                    guard !n.isEmpty, p > 0 else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { recs.insert(Rec(n: n, price: p, qty: q, d: AppModel.today), at: 0) }
                    store.save(recs); price = ""; qty = ""
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            let dict = Dictionary(grouping: recs, by: \.n)
            let names = dict.keys.sorted { (dict[$0]?.first?.d ?? "") > (dict[$1]?.first?.d ?? "") }
            if names.isEmpty { Empty7(t: "还没记过。每次网购记一下，一个单价就够了。") }
            ForEach(names, id: \.self) { key in
                let g = (key: key, value: dict[key] ?? [])
                let unit = g.value.map { $0.price / max(1, $0.qty) }
                let low = unit.min() ?? 0, last = unit.first ?? 0
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(g.key).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                        Spacer()
                        Text("记了 \(g.value.count) 次").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 18) {
                        stat("最低一个", low)
                        stat("上次一个", last)
                    }
                    HStack(spacing: 8) {
                        Field7(ph: "现在看到的单价", text: Binding(get: { check[g.key] ?? "" }, set: { check[g.key] = $0 }), num: true)
                        let now = n7(check[g.key] ?? "")
                        if now > 0, low > 0 {
                            let pct = (now - low) / low * 100
                            Text(pct <= 0.5 ? "不贵，可以买" : "比最低贵 \(Int(pct.rounded()))%")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(pct <= 0.5 ? PS.done : orange7)
                                .fixedSize()
                        }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
        }
        .onAppear {
            recs = store.load()
            if recs.isEmpty && LaunchArgs.has("-fpDemo") {
                recs = [Rec(n: "即食鸡胸", price: 39.9, qty: 10, d: "2026-12-10"), Rec(n: "即食鸡胸", price: 45, qty: 10, d: "2026-11-20"), Rec(n: "乳清蛋白粉", price: 199, qty: 2, d: "2026-11-02")]
                check["即食鸡胸"] = "4.5"
            }
        }
    }

    private func stat(_ t: String, _ v: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("¥" + String(format: "%.2f", v)).font(.system(size: 22, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
            Text(t).font(.system(size: 11.5)).foregroundStyle(PS.ink3)
        }
    }
}

// MARK: ISFP 心情配色

struct ColorMoodView: View {
    @Environment(AppModel.self) private var model
    struct Hue: Identifiable { let id: String; let n: String; let c: Color; let words: [String]; let line: String }
    private let hues: [Hue] = [
        // 颜色都很淡（像光照在钛上的一点色温），只用在小光点和细边上；不用黄、不用金
        .init(id: "green", n: "绿", c: Color(hex: 0xb8e6c4), words: ["西兰花", "黄瓜", "生菜", "菠菜", "青菜", "绿叶", "芹菜", "青椒", "毛豆", "猕猴桃", "牛油果", "海带"], line: "清清爽爽的一天"),
        .init(id: "red", n: "红", c: Color(hex: 0xf2b8c2), words: ["番茄", "西红柿", "牛肉", "苹果", "草莓", "红枣", "胡萝卜"], line: "想要一点热闹"),
        .init(id: "white", n: "白", c: Color(hex: 0xf2f2f7), words: ["豆腐", "牛奶", "酸奶", "鸡胸", "米饭", "馒头", "燕麦", "鱼", "虾", "蛋清"], line: "干干净净、简简单单"),
        .init(id: "violet", n: "紫", c: Color(hex: 0xcfc6f2), words: ["紫薯", "葡萄", "蓝莓", "茄子", "紫甘蓝"], line: "今天想安静一点"),
    ]
    @AppStorage("fp.perk7.hue") private var pick = "green"
    @State private var pool: [Hist7.Food] = []

    var body: some View {
        let h = hues.first { $0.id == pick } ?? hues[0]
        // 食堂的「荤菜 / 素菜」看不出颜色，不算
        let foods = pool.filter { f in !f.id.hasPrefix("c_") && h.words.contains { f.n.contains($0) } }.sorted { $0.p > $1.p }
        VStack(alignment: .leading, spacing: 14) {
            // 一团光：选的颜色，慢慢呼吸
            ZStack {
                Circle().fill(RadialGradient(colors: [h.c.opacity(0.28), h.c.opacity(0.04), .clear], center: .center, startRadius: 2, endRadius: 90))
                    .frame(width: 180, height: 180)
                    .phaseAnimator([0.92, 1.06]) { v, s in v.scaleEffect(s) } animation: { _ in .easeInOut(duration: 2.6) }
                VStack(spacing: 4) {
                    Text(h.line).font(.system(size: 20, weight: .light)).foregroundStyle(.white)
                    Text("今天的颜色").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
            }
            .frame(maxWidth: .infinity).frame(height: 200)
            .animation(.spring(response: 0.6, dampingFraction: 0.85), value: pick)
            HStack(spacing: 12) {
                ForEach(hues) { x in
                    Button { withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { pick = x.id } } label: {
                        VStack(spacing: 6) {
                            // 钛色的小珠子，只有一圈很淡的色光；选中的那颗亮起来
                            Circle().fill(Color.white.opacity(pick == x.id ? 0.22 : 0.08)).frame(width: 26, height: 26)
                                .overlay(Circle().strokeBorder(x.c.opacity(pick == x.id ? 0.95 : 0.45), lineWidth: 1.2))
                                .overlay(Circle().fill(x.c).frame(width: 6, height: 6).opacity(pick == x.id ? 1 : 0.6))
                                .shadow(color: x.c.opacity(pick == x.id ? 0.7 : 0), radius: 8)
                            Text(x.n).font(.system(size: 12)).foregroundStyle(pick == x.id ? .white : PS.ink3)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.press(0.9))
                }
            }
            .padding(.vertical, 12).glassCard(cornerRadius: 22)
            VStack(alignment: .leading, spacing: 0) {
                Cap7(t: "你的食物库里是这个颜色的").padding(.bottom, 6)
                if foods.isEmpty {
                    Text("食物库里暂时没有这个颜色的。可以在「我的 → 食物库」打开几样。").font(.system(size: 13)).foregroundStyle(PS.ink2).padding(.vertical, 8)
                }
                ForEach(foods.prefix(6), id: \.id) { f in
                    HStack {
                        Dot7(color: h.c, size: 6)
                        Text(f.n).font(.system(size: 15)).foregroundStyle(.white)
                        Spacer()
                        Text("蛋白 \(Fmt.one(f.p))g").font(.system(size: 12.5)).foregroundStyle(red7)
                        Text("¥\(Fmt.one(f.price))").font(.system(size: 12.5, design: .rounded)).foregroundStyle(blue7).frame(width: 46, alignment: .trailing)
                    }
                    .padding(.vertical, 9)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
        }
        .task { pool = await model.hist7(1)?.pool ?? [] }
    }
}

// MARK: ESTP 今日最佳一顿

struct BestMealView: View {
    @Environment(AppModel.self) private var model
    struct M: Identifiable { let slot: String; let items: [Hist7.Item]; var id: String { slot }
        var p: Double { items.reduce(0) { $0 + $1.p } }
        var cash: Double { items.reduce(0) { $0 + $1.cash } }
        /// 蛋白够多、又不贵的那顿分高：蛋白 × 每块钱蛋白（开平方，别让 ¥0 的柜子货一下子满分）
        var score: Double { p * sqrt(p / max(2, cash)) }
    }
    @State private var meals: [M]?
    @AppStorage("fp.perk7.likes") private var likes = 0
    @AppStorage("fp.perk7.likedDay") private var likedDay = ""
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let meals {
                // 没花钱的那顿（全是柜子里早就买了的）不参加评比，除非今天只有这样的
                let paid = meals.filter { $0.cash >= 0.5 }
                if let best = (paid.isEmpty ? meals : paid).max(by: { $0.score < $1.score }) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("今日最佳").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                            Spacer()
                            Image(systemName: "crown").font(.system(size: 15, weight: .light)).foregroundStyle(.white)
                                .shadow(color: .white.opacity(pulse ? 0.9 : 0.2), radius: pulse ? 12 : 3)
                        }
                        Text(slotName7[best.slot] ?? "").font(.system(size: 40, weight: .thin)).foregroundStyle(.white)
                        Text(best.items.map(\.n).joined(separator: "、")).font(.system(size: 14)).foregroundStyle(PS.ink2).lineLimit(2)
                        HStack(spacing: 18) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(Fmt.n(best.p))g").font(.system(size: 24, weight: .light, design: .rounded)).foregroundStyle(red7)
                                Text("蛋白").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("¥\(Fmt.one(best.cash))").font(.system(size: 24, weight: .light, design: .rounded)).foregroundStyle(blue7)
                                Text("花了").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(best.cash > 0.4 ? "\(Fmt.one(best.p / best.cash))g" : "—").font(.system(size: 24, weight: .light, design: .rounded)).foregroundStyle(.white)
                                Text("每块钱蛋白").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                            }
                        }
                    }
                    .padding(18).glassCard(cornerRadius: 24)
                    let liked = likedDay == AppModel.today
                    Btn7(t: liked ? "已经点过赞了 · 一共 \(likes) 个" : "给这一顿点个赞") {
                        guard !liked else { return }
                        likes += 1; likedDay = AppModel.today
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { pulse = true }
                        Task { try? await Task.sleep(for: .milliseconds(700)); withAnimation(.easeOut(duration: 0.8)) { pulse = false } }
                    }
                    .sensoryFeedback(.success, trigger: likes)
                    if meals.count > 1 {
                        VStack(spacing: 0) {
                            ForEach(meals.sorted { $0.score > $1.score }) { m in
                                HStack {
                                    Text(slotName7[m.slot] ?? "").font(.system(size: 14.5)).foregroundStyle(m.slot == best.slot ? .white : PS.ink2)
                                    Spacer()
                                    Text("蛋白 \(Fmt.n(m.p))g").font(.system(size: 13)).foregroundStyle(red7)
                                    Text("¥\(Fmt.one(m.cash))").font(.system(size: 13, design: .rounded)).foregroundStyle(blue7).frame(width: 56, alignment: .trailing)
                                }
                                .padding(.vertical, 10)
                            }
                        }
                        .padding(.horizontal, 16).glassCard(cornerRadius: 20)
                    }
                    Text("怎么评的：蛋白多、每块钱买到的蛋白也多的那顿最高。柜子里早就买了的不算钱。").font(.system(size: 12)).foregroundStyle(PS.ink3)
                } else { Empty7(t: "今天还没有打勾记过的饭。吃完一顿再来评。") }
            } else { Loading7() }
        }
        .task {
            guard let h = await model.hist7(1), let d = h.days.last else { meals = []; return }
            meals = slotOrder7.compactMap { s in let its = d.items.filter { $0.slot == s }; return its.isEmpty ? nil : M(slot: s, items: its) }
        }
    }
}

// MARK: ESFP 快乐指数

struct HappyScoreView: View {
    @Environment(AppModel.self) private var model
    struct Rate: Codable, Hashable { var d: String; var slot: String; var names: [String]; var v: Int }
    private let store = Store7<Rate>(key: "fp.perk7.happy")
    @State private var rates: [Rate] = []
    struct TM: Identifiable { let slot: String; let names: [String]; var id: String { slot } }
    @State private var today: [TM] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Cap7(t: "今天的饭，开心吗")
                if today.isEmpty { Text("今天还没有打勾记过的饭。").font(.system(size: 13)).foregroundStyle(PS.ink2).padding(.vertical, 8) }
                ForEach(today) { m in
                    let cur = rates.first { $0.d == AppModel.today && $0.slot == m.slot }?.v ?? 0
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(slotName7[m.slot] ?? "").font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                            Text(m.names.joined(separator: "、")).font(.system(size: 12.5)).foregroundStyle(PS.ink3).lineLimit(1)
                        }
                        HStack(spacing: 10) {
                            ForEach(1...5, id: \.self) { k in
                                Button { set(m.slot, m.names, k) } label: {
                                    Circle().fill(Color.white.opacity(k <= cur ? 0.25 + 0.15 * Double(k) : 0.08))
                                        .frame(width: 26, height: 26)
                                        .shadow(color: .white.opacity(k <= cur ? 0.6 : 0), radius: k <= cur ? 6 : 0)
                                        .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
                                }
                                .buttonStyle(.press(0.85))
                            }
                            Spacer()
                            Text(cur == 0 ? "点一下打分" : ["", "一般", "还行", "不错", "开心", "超开心"][cur]).font(.system(size: 12.5)).foregroundStyle(cur == 0 ? PS.ink3 : .white)
                        }
                    }
                    .padding(.vertical, 10)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16).glassCard(cornerRadius: 22)
            let top = topFoods()
            VStack(alignment: .leading, spacing: 8) {
                Cap7(t: "最让你开心的")
                if top.isEmpty { Text("打几次分以后，这里会排出让你最开心的几样。").font(.system(size: 13)).foregroundStyle(PS.ink2) }
                ForEach(Array(top.prefix(5).enumerated()), id: \.offset) { i, x in
                    HStack {
                        Text("\(i + 1)").font(.system(size: 13, weight: .light, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 18)
                        Text(x.0).font(.system(size: 15)).foregroundStyle(.white)
                        Spacer()
                        Text(String(format: "%.1f", x.1)).font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(.white)
                            .shadow(color: .white.opacity(0.5), radius: 6)
                        Text("分").font(.system(size: 11)).foregroundStyle(PS.ink3)
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            Text("只是给自己看的，不会因为分低就少排它。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .task {
            rates = store.load()
            if let h = await model.hist7(1), let d = h.days.last {
                today = slotOrder7.compactMap { s in let n = d.items.filter { $0.slot == s }.map(\.n); return n.isEmpty ? nil : TM(slot: s, names: n) }
            }
            if rates.isEmpty && LaunchArgs.has("-fpDemo") {
                rates = [Rate(d: "2026-12-10", slot: "l", names: ["黄焖鸡米饭"], v: 5), Rate(d: "2026-12-11", slot: "b", names: ["燕麦片", "纯牛奶"], v: 3), Rate(d: "2026-12-12", slot: "d", names: ["食堂荤菜", "食堂米饭"], v: 4)]
            }
        }
    }

    private func set(_ slot: String, _ names: [String], _ v: Int) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            rates.removeAll { $0.d == AppModel.today && $0.slot == slot }
            rates.append(Rate(d: AppModel.today, slot: slot, names: names, v: v))
        }
        store.save(rates)
    }

    private func topFoods() -> [(String, Double)] {
        var sum: [String: (Double, Int)] = [:]
        for r in rates { for n in r.names { let s = sum[n] ?? (0, 0); sum[n] = (s.0 + Double(r.v), s.1 + 1) } }
        return sum.map { ($0.key, $0.value.0 / Double($0.value.1)) }.sorted { $0.1 > $1.1 }
    }
}

// MARK: INTJ 决策日志

struct DecisionLogView: View {
    struct Entry: Codable, Identifiable, Hashable { var id = UUID(); var d: String; var what: String; var why: String }
    private let store = Store7<Entry>(key: "fp.perk7.decisions")
    @State private var list: [Entry] = []
    @State private var what = ""
    @State private var why = ""
    private let quick = ["换成省钱版", "早餐加一个蛋", "蛋白目标调高", "少点外卖", "晚上不吃夜宵"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Cap7(t: "改了什么")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) { ForEach(quick, id: \.self) { q in Chip7(t: q, on: what == q) { what = q } }; Color.clear.frame(width: 24) }
                }
                .fadeTrailing7()
                Field7(ph: "或者自己写", text: $what)
                Cap7(t: "为什么")
                Field7(ph: "一句话就好，比如 这周钱有点紧", text: $why)
                Btn7(t: "记下这个决定") {
                    let w = what.trimmingCharacters(in: .whitespaces)
                    guard !w.isEmpty else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { list.insert(Entry(d: AppModel.today, what: w, why: why.trimmingCharacters(in: .whitespaces)), at: 0) }
                    store.save(list); what = ""; why = ""
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            if list.isEmpty { Empty7(t: "还没有记过。下次改方案时写一句，过一个月回来看看当时怎么想的。") }
            else {
                // 一条竖着的时间线：一颗光点一个决定
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, e in
                        HStack(alignment: .top, spacing: 12) {
                            VStack(spacing: 0) {
                                Dot7(color: .white, size: i == 0 ? 8 : 6).padding(.top, 5)
                                if i < list.count - 1 { Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1).frame(maxHeight: .infinity) }
                            }
                            .frame(width: 10)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(md7(e.d)).font(.system(size: 11.5, design: .rounded)).foregroundStyle(PS.ink3)
                                Text(e.what).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                                if !e.why.isEmpty { Text("因为 " + e.why).font(.system(size: 13)).foregroundStyle(PS.ink2) }
                            }
                            .padding(.bottom, 14)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
        }
        .onAppear {
            list = store.load()
            if list.isEmpty && LaunchArgs.has("-fpDemo") {
                list = [Entry(d: "2026-12-12", what: "换成省钱版", why: "这个月花得有点快"), Entry(d: "2026-12-05", what: "早餐加一个蛋", why: "上午总是饿"), Entry(d: "2026-11-28", what: "蛋白目标调高", why: "开始练腿了")]
            }
        }
    }
}

// MARK: INFJ 感恩一餐

struct GratitudeView: View {
    struct Note: Codable, Identifiable, Hashable { var id = UUID(); var d: String; var meal: String; var text: String }
    private let store = Store7<Note>(key: "fp.perk7.gratitude")
    @State private var notes: [Note] = []
    @State private var meal = "午餐"
    @State private var text = ""
    private let prompts = ["室友帮我带的饭", "妈妈寄来的", "食堂阿姨多给了一勺", "一个人好好吃了一顿", "朋友请的"]

    var body: some View {
        let todayNote = notes.first { $0.d == AppModel.today }
        VStack(alignment: .leading, spacing: 12) {
            if let n = todayNote {
                VStack(alignment: .leading, spacing: 10) {
                    Text("今天").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    Text(n.text).font(.system(size: 22, weight: .light)).foregroundStyle(.white)
                    Text("— \(n.meal)").font(.system(size: 13)).foregroundStyle(PS.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20).glassCard(cornerRadius: 24)
                .overlay(alignment: .topTrailing) { Dot7(color: .white, size: 7).padding(18) }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Cap7(t: "今天哪一顿让你想说声谢谢")
                    HStack(spacing: 6) { ForEach(["早餐", "午餐", "晚餐", "加餐"], id: \.self) { m in Chip7(t: m, on: meal == m) { meal = m } } }
                    Text("因为").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) { ForEach(prompts, id: \.self) { p in Chip7(t: p, on: text == p) { text = p } }; Color.clear.frame(width: 24) }
                    }
                    .fadeTrailing7()
                    Field7(ph: "或者自己写一句", text: $text)
                    Btn7(t: "存下来") {
                        let t = text.trimmingCharacters(in: .whitespaces)
                        guard !t.isEmpty else { return }
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { notes.insert(Note(d: AppModel.today, meal: meal, text: t), at: 0) }
                        store.save(notes); text = ""
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
            let past = notes.filter { $0.d != AppModel.today }
            if !past.isEmpty {
                Cap7(t: "以前的").padding(.top, 4)
                ForEach(past.prefix(10)) { n in
                    HStack(alignment: .top, spacing: 12) {
                        Text(md7(n.d)).font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 40, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(n.text).font(.system(size: 14.5)).foregroundStyle(.white)
                            Text(n.meal).font(.system(size: 12)).foregroundStyle(PS.ink3)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14).glassCard(cornerRadius: 18)
                }
            }
        }
        .onAppear {
            notes = store.load()
            if notes.isEmpty && LaunchArgs.has("-fpDemo") {
                notes = [Note(d: "2026-12-12", meal: "晚餐", text: "室友帮我带的饭"), Note(d: "2026-12-10", meal: "午餐", text: "食堂阿姨多给了一勺")]
            }
        }
    }
}

// MARK: ENTJ 没吃够复盘

struct MissReviewView: View {
    @Environment(AppModel.self) private var model
    @State private var days: [DayRecord]?
    @AppStorage("fp.perk7.miss") private var raw = ""
    private let reasons = ["太忙了", "钱不够", "没胃口", "有聚餐", "忘了记", "不想吃"]

    private var map: [String: String] {
        get { (try? JSONDecoder().decode([String: String].self, from: Data(raw.utf8))) ?? [:] }
    }
    private func setReason(_ d: String, _ r: String) {
        var m = map; m[d] = m[d] == r ? nil : r
        raw = (try? String(data: JSONEncoder().encode(m), encoding: .utf8)) ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let days {
                let miss = days.filter { $0.e.p > 0 && $0.e.p < $0.T.protein * 0.95 && $0.d != AppModel.today }
                let tally = Dictionary(grouping: miss.compactMap { map[$0.d] }, by: { $0 }).mapValues(\.count).sorted { $0.value > $1.value }
                HStack(alignment: .firstTextBaseline) {
                    Num7(text: "\(miss.count)", unit: "天没吃够", glow: red7)
                    Spacer()
                    Text("最近 14 天").font(.system(size: 13)).foregroundStyle(PS.ink3)
                }
                .padding(16).glassCard(cornerRadius: 22)
                if let top = tally.first {
                    VStack(alignment: .leading, spacing: 10) {
                        Cap7(t: "最常见的原因")
                        Text(top.key).font(.system(size: 30, weight: .thin)).foregroundStyle(.white)
                        ForEach(tally, id: \.key) { t in
                            HStack(spacing: 10) {
                                Text(t.key).font(.system(size: 13)).foregroundStyle(PS.ink2).frame(width: 56, alignment: .leading)
                                GeometryReader { g in
                                    Capsule().fill(Color.white.opacity(0.75)).frame(width: max(6, g.size.width * CGFloat(Double(t.value) / Double(max(1, top.value)))))
                                        .shadow(color: .white.opacity(0.35), radius: 3)
                                }
                                .frame(height: 4)
                                Text("\(t.value)").font(.system(size: 13, design: .rounded)).foregroundStyle(.white).frame(width: 20, alignment: .trailing)
                            }
                        }
                        Text(advice(top.key)).font(.system(size: 13)).foregroundStyle(PS.ink2).padding(.top, 2)
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                }
                if miss.isEmpty { Empty7(t: "最近 14 天蛋白都吃够了（或者没记）。保持就好。") }
                ForEach(miss.reversed()) { d in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(md7(d.d)).font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(.white)
                            Spacer()
                            Text("蛋白 \(Fmt.n(d.e.p)) / \(Fmt.n(d.T.protein))g").font(.system(size: 12.5)).foregroundStyle(red7)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) { ForEach(reasons, id: \.self) { r in Chip7(t: r, on: map[d.d] == r) { withAnimation(.spring(response: 0.35)) { setReason(d.d, r) } } }; Color.clear.frame(width: 24) }
                        }
                        .fadeTrailing7()
                    }
                    .padding(14).glassCard(cornerRadius: 18)
                }
            } else { Loading7() }
        }
        .task {
            days = (await model.records(14))?.days ?? []
            if raw.isEmpty, LaunchArgs.has("-fpDemo"), let ds = days {
                var m: [String: String] = [:]
                for (i, d) in ds.filter({ $0.e.p > 0 && $0.e.p < $0.T.protein * 0.95 && $0.d != AppModel.today }).enumerated() { m[d.d] = i % 3 == 2 ? "钱不够" : "太忙了" }
                raw = (try? String(data: JSONEncoder().encode(m), encoding: .utf8)) ?? ""
            }
        }
    }

    private func advice(_ r: String) -> String {
        switch r {
        case "太忙了": return "忙的日子在「今天不一样」里点「这周很忙」，饭票会优先推荐即食的、拿了就走的。"
        case "钱不够": return "钱紧时用省钱版：鸡蛋、牛奶、豆腐这些每块钱蛋白最多。"
        case "没胃口": return "没胃口时少量多次：一盒牛奶、一个鸡蛋，也算数。"
        case "有聚餐": return "有饭局提前在「今天不一样」里说一声，其他几顿会先补蛋白。"
        case "忘了记": return "可能不是没吃够，是忘了记。饭点提醒可以打开。"
        default: return "不想吃的日子，吃一点点也很好。"
        }
    }
}

// MARK: ENFJ 推荐给朋友的菜单

struct FriendMenuView: View {
    @Environment(AppModel.self) private var model
    @State private var goal = "gain"
    @State private var budget = 12.0
    @State private var name = ""
    @State private var pool: [Hist7.Food] = []
    private let goals: [(String, String)] = [("gain", "想长肌肉"), ("cut", "想减脂"), ("save", "想省钱")]

    var body: some View {
        let menu = make()
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Field7(ph: "朋友的名字（可以不填）", text: $name)
                HStack(spacing: 6) { ForEach(goals, id: \.0) { g in Chip7(t: g.1, on: goal == g.0) { withAnimation(.spring(response: 0.4)) { goal = g.0 } } } }
                HStack {
                    Text("加餐每天大约").font(.system(size: 13)).foregroundStyle(PS.ink2)
                    Text("¥\(Int(budget))").font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(blue7).monospacedDigit()
                    Spacer()
                }
                Slider(value: $budget, in: 5...30, step: 1).tint(.white)
            }
            .padding(16).glassCard(cornerRadius: 22)
            VStack(alignment: .leading, spacing: 10) {
                Text((name.isEmpty ? "给你" : "给\(name)") + "的加餐").font(.system(size: 20, weight: .light)).foregroundStyle(.white)
                ForEach(Array(menu.items.enumerated()), id: \.offset) { _, fq in
                    let f = fq.0, q = fq.1
                    HStack {
                        Text(clean(f.n)).font(.system(size: 15)).foregroundStyle(.white)
                        Text("× \(Fmt.one(q))").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                        Spacer()
                        Text("蛋白 \(Fmt.n(f.p * q))g").font(.system(size: 12.5)).foregroundStyle(red7)
                    }
                }
                Divider().overlay(Color.white.opacity(0.08))
                HStack(spacing: 18) {
                    Text("蛋白 \(Fmt.n(menu.p))g").foregroundStyle(red7)
                    Text("\(Fmt.n(menu.k)) 千卡").foregroundStyle(green7)
                    Text("¥\(Fmt.one(menu.cash))").foregroundStyle(blue7)
                }
                .font(.system(size: 14, design: .rounded))
                Text("三顿正餐照常吃，这几样是在正餐之外最值得加的。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            .padding(18).glassCard(cornerRadius: 24)
            ShareLink(item: share(menu)) {
                Label("发给朋友", systemImage: "square.and.arrow.up").font(.system(size: 16, weight: .semibold)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(PS.done))
            }
        }
        .task { pool = await model.hist7(1)?.pool ?? [] }
    }

    struct Menu { var items: [(Hist7.Food, Double)]; var p: Double; var k: Double; var cash: Double }

    /// 从食物库里挑 4 样：长肌肉按蛋白多、减脂按每千卡蛋白多、省钱按每块钱蛋白多；加起来不超过加餐预算
    private func make() -> Menu {
        let cand = pool.filter { $0.p >= 3 && $0.price > 0 && !$0.id.hasPrefix("c_") }
        let key: (Hist7.Food) -> Double = {
            switch goal {
            case "cut": return $0.p / max(20, $0.k)
            case "save": return $0.p / max(0.3, $0.price)
            default: return $0.p
            }
        }
        var left = budget, out: [(Hist7.Food, Double)] = []
        for f in cand.sorted(by: { key($0) > key($1) }) where out.count < 4 {
            if f.price <= left { out.append((f, 1)); left -= f.price }
        }
        return Menu(items: out, p: out.reduce(0) { $0 + $1.0.p * $1.1 }, k: out.reduce(0) { $0 + $1.0.k * $1.1 }, cash: out.reduce(0) { $0 + $1.0.price * $1.1 })
    }

    /// 名字里的「（生）」这种做法说明不写进推荐
    private func clean(_ n: String) -> String {
        n.replacingOccurrences(of: "（生）", with: "").replacingOccurrences(of: "(生)", with: "")
    }

    private func share(_ m: Menu) -> String {
        let g = goals.first { $0.0 == goal }?.1 ?? ""
        return (name.isEmpty ? "" : "\(name)，") + "你\(g)，正餐之外可以每天加这几样：\n" + m.items.map { "· \(clean($0.0.n))" }.joined(separator: "\n")
            + "\n一共大约蛋白 \(Fmt.n(m.p))g、¥\(Fmt.one(m.cash))。（饭票算的）"
    }
}

// MARK: INTP 每周冷知识

struct WeeklyFactView: View {
    struct Fact { let t: String; let body: String; let ev: Int }   // ev 证据：3 强 2 中 1 弱
    static let facts: [Fact] = [
        .init(t: "米饭配豆子，蛋白更完整", body: "谷物里赖氨酸少，豆类里蛋氨酸少，一起吃正好互相补上。食堂的米饭 + 豆腐就是这个道理。", ev: 3),
        .init(t: "一个鸡蛋约 6 克蛋白", body: "蛋黄里也有不少，大约占四成。只吃蛋白，蛋白质会少一截。", ev: 3),
        .init(t: "1 克蛋白 4 千卡，1 克脂肪 9 千卡", body: "同样重量，油的热量是蛋白、碳水的两倍多。炒菜多一勺油，大约多 90 千卡。", ev: 3),
        .init(t: "放凉的米饭，升糖慢一点", body: "米饭煮好放凉，一部分淀粉会变成不容易消化的「抗性淀粉」，升糖会慢一点。差别不大，但是真的。", ev: 2),
        .init(t: "蛋白分几顿吃，比一顿吃完好用", body: "研究里每顿 20–40 克，分 3–4 顿，比集中在一顿更利于长肌肉。所以饭票每顿都排一点。", ev: 2),
        .init(t: "铁和维 C 一起吃，吸收得更好", body: "蔬菜、豆子里的铁不好吸收，一起吃个橙子、猕猴桃，吸收能多不少。茶和咖啡会拦一点，隔开喝。", ev: 3),
        .init(t: "一盒 250 毫升牛奶约 8 克蛋白", body: "还有大约 260 毫克钙。早餐一盒奶，蛋白和钙一起解决一部分。", ev: 3),
        .init(t: "咖啡因的半衰期大约 5 小时", body: "下午 3 点喝一杯，晚上 8 点身体里还剩一半左右。所以饭票会算「最好几点前喝完」。", ev: 3),
        .init(t: "北豆腐比南豆腐蛋白更多", body: "北豆腐压得更实、水少，同样重量蛋白和钙都更多。想补蛋白选北豆腐（老豆腐）。", ev: 3),
        .init(t: "睡不够，第二天更想吃高热量的", body: "几项研究发现睡眠不足时食欲激素会变，更想吃甜的、油的。早点睡也是在帮自己少吃零食。", ev: 2),
        .init(t: "口渴有时会被当成饿", body: "有人觉得饿的时候先喝杯水，过一会儿就没那么饿了。这方面的研究还不多，可以自己试试。", ev: 1),
        .init(t: "慢慢吃，更容易知道饱了", body: "吃饱的信号传到大脑要一段时间。吃得慢一点，往往不知不觉就吃得少一点。", ev: 2),
    ]
    @State private var idx: Int = {
        let w = Calendar.current.component(.weekOfYear, from: Date())
        return w % WeeklyFactView.facts.count
    }()
    private var thisWeek: Int { Calendar.current.component(.weekOfYear, from: Date()) % Self.facts.count }

    var body: some View {
        let f = Self.facts[idx]
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(idx == thisWeek ? "这周" : "第 \(idx + 1) 条").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    Spacer()
                    evidence(f.ev)
                }
                Text(f.t).font(.system(size: 26, weight: .light)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                Text(f.body).font(.system(size: 15)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(3)
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            .id(idx)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: 30)), removal: .opacity.combined(with: .offset(x: -30))))
            HStack(spacing: 10) {
                Button { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { idx = (idx - 1 + Self.facts.count) % Self.facts.count } } label: {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 46, height: 46).glassCard(cornerRadius: 23)
                }
                Spacer()
                HStack(spacing: 5) { ForEach(0..<Self.facts.count, id: \.self) { k in Circle().fill(Color.white.opacity(k == idx ? 0.95 : 0.18)).frame(width: 5, height: 5) } }
                Spacer()
                Button { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { idx = (idx + 1) % Self.facts.count } } label: {
                    Image(systemName: "chevron.right").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 46, height: 46).glassCard(cornerRadius: 23)
                }
            }
            Text("证据：强 = 很多研究都这么说；中 = 有研究支持，但还不算定论；弱 = 研究不多，仅供参考。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
    }

    private func evidence(_ e: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(1...3, id: \.self) { k in Capsule().fill(Color.white.opacity(k <= e ? 0.9 : 0.15)).frame(width: 12, height: 4) }
            Text(["", "证据弱", "证据中", "证据强"][e]).font(.system(size: 11.5)).foregroundStyle(PS.ink2)
        }
    }
}

// MARK: INFP 情绪进食理解卡

struct EmoEatView: View {
    private let cards: [(String, String)] = [
        ("难过的时候想吃东西，很正常", "吃东西会让人暂时舒服一点，这是身体在照顾你。很多人都这样，不是你意志力不够。"),
        ("吃多了，也没关系", "一顿多吃，不会改变什么。不用补偿，不用饿下一顿，下一顿照常吃就好。"),
        ("可以先试试这几件小事", "喝几口温水；出去走五分钟；给一个人发条消息说说话。做完还想吃，就好好吃，慢慢吃。"),
        ("你不用一个人扛着", "如果这样的时候越来越多，或者让你很难受，可以和信任的人聊聊，学校的心理中心也可以去。"),
    ]
    @State private var i = 0
    @AppStorage("fp.perk7.emoSeen") private var seen = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                ForEach(Array(cards.enumerated()), id: \.offset) { k, c in
                    if k >= i && k < i + 3 {
                        let depth = CGFloat(k - i)
                        // 后面堆着的卡只有玻璃和边，不放字（以前磨砂透出后面卡的字，两层叠在一起）
                        VStack(alignment: .leading, spacing: 14) {
                            Text("\(k + 1) / \(cards.count)").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3)
                            Text(c.0).font(.system(size: 24, weight: .light)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                            Text(c.1).font(.system(size: 15)).foregroundStyle(PS.ink2).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .opacity(depth == 0 ? 1 : 0)
                        .padding(22)
                        .frame(maxWidth: .infinity, minHeight: 280, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color.black.opacity(depth == 0 ? 0.55 : 0.2)))
                        .glassCard(cornerRadius: 26)
                        // 后面的卡越远越暗、越小、越往上
                        .scaleEffect(1 - depth * 0.05)
                        .offset(y: -depth * 14)
                        .opacity(1 - Double(depth) * 0.35)
                        .blur(radius: depth * 1.2)
                        .zIndex(Double(10 - k))
                        .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .offset(y: 40)).combined(with: .scale(scale: 0.96))))
                    }
                }
            }
            .padding(.top, 28)
            .animation(.spring(response: 0.55, dampingFraction: 0.85), value: i)
            if i < cards.count - 1 {
                Btn7(t: "下一张") { i += 1; seen = max(seen, i) }
            } else {
                Btn7(t: "从头再看") { i = 0 }
            }
            Text("这里不会记任何东西，也不会算热量。").font(.system(size: 12)).foregroundStyle(PS.ink3).frame(maxWidth: .infinity)
        }
    }
}

// MARK: ENTP 新鲜度提醒

struct FreshnessView: View {
    @Environment(AppModel.self) private var model
    struct Row: Identifiable { let n: String; let streak: Int; let c: String; let price: Double; let alt: Hist7.Food?; var id: String { n } }
    @State private var rows: [Row]?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let rows {
                HStack(alignment: .firstTextBaseline) {
                    Num7(text: "\(rows.count)", unit: rows.isEmpty ? "样，挺新鲜" : "样连着吃了 3 天以上")
                    Spacer()
                }
                .padding(16).glassCard(cornerRadius: 22)
                if rows.isEmpty { Empty7(t: "最近没有哪一样连着吃 3 天。换着吃，挺好。") }
                ForEach(rows) { r in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(r.n).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                            Spacer()
                            // 连着几天：几颗光点
                            HStack(spacing: 4) { ForEach(0..<min(7, r.streak), id: \.self) { _ in Dot7(color: .white, size: 5) } }
                            Text("连着 \(r.streak) 天").font(.system(size: 12)).foregroundStyle(PS.ink3)
                        }
                        if let a = r.alt {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.turn.down.right").font(.system(size: 13, weight: .light)).foregroundStyle(PS.ink3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("换换：\(a.n)").font(.system(size: 15)).foregroundStyle(.white)
                                    Text("同样是\(a.c)，蛋白 \(Fmt.one(a.p))g / \(unitShort(a.u))").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
                                }
                                Spacer()
                                Text("¥\(Fmt.one(a.price))").font(.system(size: 15, design: .rounded)).foregroundStyle(blue7)
                            }
                            .padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.05)))
                        } else {
                            Text("食物库里没找到差不多价钱的同类，可以去「我的 → 食物库」多打开几样。").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
                        }
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                }
                Text("只是提个醒：喜欢就接着吃，不会因为这个改你的计划。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            } else { Loading7() }
        }
        .task {
            guard let h = await model.hist7(10) else { rows = []; return }
            let byDay = h.days.map { Set($0.items.map(\.n)) }
            guard byDay.count >= 2 else { rows = []; return }
            let all = h.days.flatMap(\.items)
            let recent = Set(all.map(\.id))
            var out: [Row] = []
            for n in Set(all.map(\.n)) {
                // 从最近一天（今天没吃就从昨天）往回数连着几天
                var k = byDay.count - 1
                if !byDay[k].contains(n) { k -= 1 }
                var s = 0
                while k >= 0, byDay[k].contains(n) { s += 1; k -= 1 }
                guard s >= 3, let it = all.last(where: { $0.n == n }) else { continue }
                let price = it.qty > 0 ? it.cash / it.qty : 0
                let alt = h.pool.filter { $0.c == it.c && $0.id != it.id && !recent.contains($0.id) && $0.price > 0 }
                    .min { abs($0.price - price) < abs($1.price - price) }
                out.append(Row(n: n, streak: s, c: it.c, price: price, alt: alt))
            }
            rows = out.sorted { $0.streak > $1.streak }
        }
    }

    private func unitShort(_ u: String) -> String {
        let w = u.split(separator: "(").first.map(String.init) ?? u
        return w.split(separator: "（").first.map(String.init) ?? w
    }
}

// MARK: ENFP 心情光带

struct MoodBandView: View {
    @Environment(AppModel.self) private var model
    @State private var days: [DayRecord]?
    @State private var grow = false
    private let words = ["没记", "有点低", "一般", "还行", "不错", "很开心"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let days {
                let ms = days.map { $0.x?.m ?? 0 }
                let rec = ms.filter { $0 > 0 }
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .firstTextBaseline) {
                        Num7(text: rec.isEmpty ? "—" : String(format: "%.1f", Double(rec.reduce(0, +)) / Double(rec.count)), unit: "/ 5")
                        Spacer()
                        Text(trend(ms)).font(.system(size: 13)).foregroundStyle(PS.ink2)
                    }
                    // 一条光：七颗光点按心情高低排开，中间用渐亮的光连起来；越开心越亮、越高
                    GeometryReader { g in
                        let w = g.size.width, hgt = g.size.height
                        let pts: [CGPoint] = ms.enumerated().map { i, m in
                            CGPoint(x: w * (CGFloat(i) + 0.5) / CGFloat(max(1, ms.count)), y: hgt - hgt * CGFloat(m == 0 ? 0.08 : 0.15 + 0.17 * Double(m)))
                        }
                        ZStack {
                            // 只连记了心情的相邻两天；没记的那天断开（以前被当成 0 画到底，看着像心情掉到谷底）
                            let band = Path { p in
                                for k in 1..<max(1, pts.count) where ms[k - 1] > 0 && ms[k] > 0 {
                                    let a = pts[k - 1], b = pts[k]
                                    p.move(to: a)
                                    p.addCurve(to: b, control1: CGPoint(x: (a.x + b.x) / 2, y: a.y), control2: CGPoint(x: (a.x + b.x) / 2, y: b.y))
                                }
                            }
                            // 一宽一细两层：外面一层模糊的光，里面一条亮线
                            band.trim(from: 0, to: grow ? 1 : 0)
                                .stroke(Color.white.opacity(0.22), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                                .blur(radius: 6)
                            band.trim(from: 0, to: grow ? 1 : 0)
                                .stroke(LinearGradient(colors: [.white.opacity(0.4), .white.opacity(0.95)], startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                .shadow(color: .white.opacity(0.6), radius: 6)
                            ForEach(Array(pts.enumerated()), id: \.offset) { i, pt in
                                let m = ms[i]
                                Circle().fill(Color.white.opacity(m == 0 ? 0.15 : 0.35 + 0.13 * Double(m)))
                                    .frame(width: m == 0 ? 6 : 8 + CGFloat(m) * 1.6, height: m == 0 ? 6 : 8 + CGFloat(m) * 1.6)
                                    .shadow(color: .white.opacity(m == 0 ? 0 : 0.2 * Double(m)), radius: CGFloat(m) * 3)
                                    .position(pt)
                                    .opacity(grow ? 1 : 0)
                                    .animation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.15 + Double(i) * 0.09), value: grow)
                            }
                        }
                    }
                    .frame(height: 140)
                    .animation(.easeInOut(duration: 1.2), value: grow)
                    HStack {
                        ForEach(days) { d in
                            Text(weekday(d.d)).font(.system(size: 11)).foregroundStyle(d.d == AppModel.today ? .white : PS.ink3).frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(18).glassCard(cornerRadius: 24)
                if let best = days.max(by: { ($0.x?.m ?? 0) < ($1.x?.m ?? 0) }), (best.x?.m ?? 0) >= 4 {
                    Text("\(weekday(best.d))最亮：那天心情「\(words[best.x?.m ?? 0])」。那天吃了 \(Fmt.n(best.e.p))g 蛋白、花了 ¥\(Fmt.one(best.e.cost))。")
                        .font(.system(size: 13.5)).foregroundStyle(PS.ink2).padding(.horizontal, 4)
                }
                if rec.isEmpty { Empty7(t: "这周还没记心情。在「这周」页顶上点一下今天的心情，这里就会亮起来。") }
            } else { Loading7() }
        }
        .task {
            days = (await model.records(7))?.days ?? []
            try? await Task.sleep(for: .milliseconds(250))
            grow = true
        }
    }

    private func weekday(_ d: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "zh_CN")
        guard let dt = f.date(from: d) else { return "" }
        return ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][Calendar.current.component(.weekday, from: dt) - 1]
    }

    private func trend(_ ms: [Int]) -> String {
        let a = ms.prefix(3).filter { $0 > 0 }, b = ms.suffix(3).filter { $0 > 0 }
        guard !a.isEmpty, !b.isEmpty else { return "这一周" }
        let d = Double(b.reduce(0, +)) / Double(b.count) - Double(a.reduce(0, +)) / Double(a.count)
        return d > 0.4 ? "这几天越来越亮" : d < -0.4 ? "这几天暗了一点，照顾好自己" : "这一周挺平稳"
    }
}
