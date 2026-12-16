import SwiftUI

// MARK: - 6.13 每型专属功能 · 第九批（每型再加 1 个；从「MBTI 方案」每型 30 项里挑、和前八批不重复，都只在手机上算）
//
// ISTJ 年度总表       ISFJ 生病照顾       ESTJ 钱花在哪         ESFJ 聚餐后轻松日
// ISTP 夜宵快速方案   ISFP 摆盘小建议     ESTP 每日一挑战       ESFP 冲动消费温和提醒
// INTJ 营养细项       INFJ 半年成长曲线   ENTJ 一次买齐一周     ENFJ 一起去食堂
// INTP 统计学周报     INFP 不完美徽章     ENTP 反向推荐         ENFP 热情指数
// 共用的小零件（Cap8、Num8、Box8……）在 Perks8.swift。

extension Perk {
    static let meta9: [Perk: PerkMeta6] = [
        .yearSheet: .init(owner: "ISTJ", name: "年度总表", sub: "今年一共记了多少天、吃够多少天、花了多少钱", icon: "tablecells", glyph: "总"),
        .sickCare: .init(owner: "ISFJ", name: "生病照顾", sub: "自己或室友不舒服时，吃什么好消化", icon: "cross.case", glyph: "护"),
        .moneyWhere: .init(owner: "ESTJ", name: "钱花在哪", sub: "这两周的饭钱花在主食、肉蛋、奶豆还是外面", icon: "chart.bar.doc.horizontal", glyph: "钱"),
        .afterFeast: .init(owner: "ESFJ", name: "聚餐后轻松日", sub: "聚完餐第二天，清淡但好吃，不说「你昨天吃多了」", icon: "leaf", glyph: "轻"),
        .lateSnack: .init(owner: "ISTP", name: "夜宵快速方案", sub: "深夜饿了，柜子里现成能吃、不太撑的", icon: "moon.haze", glyph: "宵"),
        .plating: .init(owner: "ISFP", name: "摆盘小建议", sub: "宿舍饭怎么摆更好看，四张图看会", icon: "fork.knife.circle", glyph: "摆"),
        .dailyDare: .init(owner: "ESTP", name: "每日一挑战", sub: "每天一个小挑战，做完点一下", icon: "flag", glyph: "挑"),
        .softNudge: .init(owner: "ESFP", name: "冲动消费温和提醒", sub: "这周第几杯奶茶、第几次外卖，只提醒不批评", icon: "bell.badge", glyph: "醒"),
        .nutriDetail: .init(owner: "INTJ", name: "营养细项", sub: "今天的钠、纤维、铁、蔬菜，和参考量比一比", icon: "list.bullet.indent", glyph: "细"),
        .halfYear: .init(owner: "INFJ", name: "半年成长曲线", sub: "看半年来每个月的变化，不盯着某一天", icon: "chart.xyaxis.line", glyph: "长"),
        .weekShop: .init(owner: "ENTJ", name: "一次买齐一周", sub: "按这周吃的，列一张周日一次买齐的清单", icon: "cart", glyph: "购"),
        .canteenCall: .init(owner: "ENFJ", name: "一起去食堂", sub: "饭点前问一句「谁一起去？」，一点就发", icon: "figure.2", glyph: "邀"),
        .statsWeek: .init(owner: "INTP", name: "统计学周报", sub: "14 天的平均数、波动大小和最高最低", icon: "function", glyph: "σ"),
        .imperfect: .init(owner: "INFP", name: "不完美徽章", sub: "断了又回来也算数，回来就有徽章", icon: "seal", glyph: "徽"),
        .reverse: .init(owner: "ENTP", name: "反向推荐", sub: "推荐一个最不像你会吃的，打破习惯", icon: "arrow.left.arrow.right", glyph: "反"),
        .zeal: .init(owner: "ENFP", name: "热情指数", sub: "这周比上周记得多还是少，降了就加点新鲜感", icon: "flame", glyph: "热"),
    ]
}

struct Perk9View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .yearSheet: YearSheetView(h: h)
        case .sickCare: SickCareView()
        case .moneyWhere: MoneyWhereView()
        case .afterFeast: AfterFeastView()
        case .lateSnack: LateSnackView()
        case .plating: PlatingView()
        case .dailyDare: DailyDareView()
        case .softNudge: SoftNudgeView()
        case .nutriDetail: NutriDetailView(h: h)
        case .halfYear: HalfYearView(h: h)
        case .weekShop: WeekShopView()
        case .canteenCall: CanteenCallView(h: h)
        case .statsWeek: StatsWeekView(h: h)
        case .imperfect: ImperfectView()
        case .reverse: ReverseView()
        case .zeal: ZealView()
        default: Perk10View(perk: perk, h: h)
        }
    }
}

private func sumP9(_ d: Hist7.Day) -> Double { d.items.reduce(0) { $0 + $1.p } }
private func sumK9(_ d: Hist7.Day) -> Double { d.items.reduce(0) { $0 + $1.k } }
private func sumCash9(_ d: Hist7.Day) -> Double { d.items.reduce(0) { $0 + $1.cash } }

/// 一行：名字 + 右边的值
private struct Row9: View {
    let l: String
    let r: String
    var dot: Color? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let dot { Dot8(color: dot, size: 5) }
            Text(l).font(.system(size: 14.5)).foregroundStyle(.white)
            Spacer()
            Text(r).font(.system(size: 14.5, design: .rounded)).foregroundStyle(PS.ink2).monospacedDigit()
        }
        .padding(.vertical, 8)
    }
}

// MARK: ISTJ 年度总表

struct YearSheetView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct Month: Identifiable { let m: Int; var logged = 0; var ok = 0; var cash = 0.0; var id: Int { m } }
    @State private var months: [Month]?
    @State private var grow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let months {
                let logged = months.reduce(0) { $0 + $1.logged }, ok = months.reduce(0) { $0 + $1.ok }
                let cash = months.reduce(0) { $0 + $1.cash }
                HStack(alignment: .top, spacing: 0) {
                    big("\(logged)", "天记了", .white)
                    big("\(ok)", "天吃够", red8)
                    big(Fmt.n(cash), "元饭钱", blue8)
                }
                .padding(16).glassCard(cornerRadius: 22)
                VStack(spacing: 0) {
                    HStack {
                        Text("月").frame(width: 30, alignment: .leading)
                        Text("记了").frame(maxWidth: .infinity, alignment: .trailing)
                        Text("吃够").frame(maxWidth: .infinity, alignment: .trailing)
                        Text("饭钱").frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .font(.system(size: 11.5)).foregroundStyle(PS.ink3).padding(.bottom, 6)
                    ForEach(months) { m in
                        HStack {
                            Text("\(m.m)").font(.system(size: 14, weight: .medium)).foregroundStyle(m.logged > 0 ? .white : PS.ink3).frame(width: 30, alignment: .leading)
                            Text(m.logged > 0 ? "\(m.logged)" : "—").frame(maxWidth: .infinity, alignment: .trailing)
                            HStack(spacing: 6) {
                                Spacer(minLength: 0)
                                if m.logged > 0 {
                                    Capsule().fill(red8).frame(width: 22 * CGFloat(Double(m.ok) / Double(max(1, m.logged))) * (grow ? 1 : 0), height: 3)
                                        .shadow(color: red8.opacity(0.6), radius: 3)
                                }
                                Text(m.logged > 0 ? "\(m.ok)" : "—")
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            Text(m.logged > 0 ? "¥\(Fmt.n(m.cash))" : "—").foregroundStyle(m.logged > 0 ? blue8 : PS.ink3).frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .font(.system(size: 14, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                        .padding(.vertical, 7)
                        .animation(.spring(response: 0.7, dampingFraction: 0.86).delay(Double(m.m) * 0.03), value: grow)
                        if m.m < (months.last?.m ?? 12) { Divider().overlay(Color.white.opacity(0.05)) }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                Note8(t: "按记了「吃了」的饭算；柜子里早就买了的不算饭钱。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(366) else { months = []; return }
            // 用引擎自己的「今天」（最后一天）定今年和这个月
            let today = hs.days.last?.d ?? h.date
            let year = String(today.prefix(4)), m0 = Int(today.dropFirst(5).prefix(2)) ?? 12
            var ms = (1...m0).map { Month(m: $0) }
            let goal = max(1, h.T.protein) * 0.95
            for d in hs.days where d.d.hasPrefix(year) && !d.items.isEmpty {
                guard let m = Int(d.d.dropFirst(5).prefix(2)), m >= 1, m <= m0 else { continue }
                ms[m - 1].logged += 1
                if sumP9(d) >= goal { ms[m - 1].ok += 1 }
                ms[m - 1].cash += sumCash9(d)
            }
            months = ms
            try? await Task.sleep(for: .milliseconds(200)); grow = true
        }
    }

    private func big(_ v: String, _ u: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.system(size: 34, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: c.opacity(0.5), radius: 12)
            Text(u).font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: ISFJ 生病照顾

struct SickCareView: View {
    struct Case9: Hashable { let n: String; let sym: String; let eat: [String]; let avoid: String }
    static let cases: [Case9] = [
        .init(n: "感冒发烧", sym: "thermometer.medium", eat: ["白粥或烂面条，加个蛋", "温的蜂蜜水、淡盐水，多喝", "蒸蛋羹、豆腐汤", "橙子、猕猴桃这类水果"], avoid: "先别吃油炸、太辣的；胃口不好就少量多次。"),
        .init(n: "拉肚子", sym: "drop.triangle", eat: ["白粥、米汤、馒头", "香蕉、苹果（蒸一下更好）", "口服补液盐，或者温的淡盐水", "好一点后加蒸蛋"], avoid: "先别喝牛奶、冰饮，少吃油和生冷。"),
        .init(n: "胃不舒服", sym: "circle.dashed", eat: ["小米粥、烂面条", "蒸南瓜、山药", "温的豆浆", "吃七分饱，细嚼慢咽"], avoid: "先别喝咖啡、浓茶、酒，别空腹太久。"),
        .init(n: "嗓子疼", sym: "waveform", eat: ["温的汤面、粥", "蒸梨、温蜂蜜水", "鸡蛋羹、嫩豆腐", "多喝温水"], avoid: "少吃辣、炸的、太烫的。"),
    ]
    @State private var sel = 0

    var body: some View {
        let c = Self.cases[sel]
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { ForEach(Array(Self.cases.enumerated()), id: \.offset) { i, x in Chip8(t: x.n, on: i == sel) { withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { sel = i } } } }
            }
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: c.sym).font(.system(size: 26, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.6), radius: 8)
                    Text(c.n).font(.system(size: 28, weight: .light)).foregroundStyle(.white)
                }
                ForEach(c.eat, id: \.self) { e in
                    HStack(alignment: .top, spacing: 10) {
                        Dot8(color: .white.opacity(0.8), size: 5).padding(.top, 7)
                        Text(e).font(.system(size: 15.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(c.avoid).font(.system(size: 13.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .id(sel).transition(.opacity.combined(with: .move(edge: .trailing)))
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            HStack(alignment: .top, spacing: 10) {
                Dot8(color: orange8, size: 6).padding(.top, 6)
                Text("这些情况去医院：烧到 38.5℃ 以上、拉肚子一天还不好、吐得喝不进水、或者越来越难受，就去校医院或医院，别硬扛。").font(.system(size: 13.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).glassCard(cornerRadius: 20)
            Note8(t: "这里只是吃饭上的建议，不是看病。首页「今天不一样 → 不舒服」能让今天的饭排得清淡一点。")
        }
    }
}

// MARK: ESTJ 钱花在哪

struct MoneyWhereView: View {
    @Environment(AppModel.self) private var model
    struct Part: Identifiable { let id: String; var cash = 0.0; var meals = 0 }
    @State private var parts: [Part]?
    @State private var grow = false
    private static let order = ["食堂外食", "肉蛋水产", "奶和豆", "主食", "蔬菜", "水果", "速食", "坚果", "补剂", "其他"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let parts {
                let total = parts.reduce(0) { $0 + $1.cash }
                if total <= 0 { Empty8(t: "这两周还没有花钱的记录。") }
                else {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .firstTextBaseline) {
                            Num8(text: Fmt.n(total), unit: "元 · 14 天", glow: blue8)
                            Spacer()
                        }
                        // 一条分段的钱蓝光，越大的越亮
                        GeometryReader { g in
                            HStack(spacing: 2) {
                                ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in
                                    Rectangle().fill(blue8.opacity(max(0.25, 1 - Double(i) * 0.16)))
                                        .frame(width: max(2, (g.size.width - CGFloat(parts.count) * 2) * CGFloat(p.cash / total) * (grow ? 1 : 0)))
                                }
                            }
                            .clipShape(Capsule()).shadow(color: blue8.opacity(0.5), radius: 6)
                        }
                        .frame(height: 8)
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                    VStack(spacing: 0) {
                        ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Circle().fill(blue8.opacity(max(0.25, 1 - Double(i) * 0.16))).frame(width: 7, height: 7)
                                Text(p.id == "食堂外食" ? "食堂和外面" : p.id).font(.system(size: 15)).foregroundStyle(.white)
                                Spacer()
                                Text("\(Int((p.cash / total * 100).rounded()))%").font(.system(size: 13, design: .rounded)).foregroundStyle(PS.ink3).monospacedDigit()
                                Text("¥\(Fmt.yuan(p.cash))").font(.system(size: 15, design: .rounded)).foregroundStyle(.white).monospacedDigit().frame(width: 60, alignment: .trailing)
                            }
                            .padding(.vertical, 9)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 6).glassCard(cornerRadius: 22)
                    Text(advice(parts, total)).font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
                }
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(14) else { parts = []; return }
            var by: [String: Part] = [:]
            for d in hs.days { for it in d.items where it.cash > 0 {
                let c = it.out ? "食堂外食" : (Self.order.contains(it.c) ? it.c : "其他")
                by[c, default: Part(id: c)].cash += it.cash; by[c, default: Part(id: c)].meals += 1
            } }
            parts = by.values.sorted { $0.cash > $1.cash }
            try? await Task.sleep(for: .milliseconds(200))
            withAnimation(.spring(response: 0.9, dampingFraction: 0.86)) { grow = true }
        }
    }

    private func advice(_ ps: [Part], _ total: Double) -> String {
        guard let top = ps.first else { return "" }
        let share = top.cash / total
        switch top.id {
        case "食堂外食": return share > 0.4 ? "一半左右的钱花在食堂和外面。同样的钱，荤菜打半份 + 自己加个蛋，蛋白常常更多。" : "食堂和外面占得最多，比较均衡。"
        case "肉蛋水产": return "钱主要花在肉蛋上，这是花在刀刃上。想省一点，可以把一部分换成鸡蛋和豆腐。"
        case "奶和豆": return "奶和豆花得最多，便宜又有蛋白，很会省。"
        default: return "\(top.id)花得最多。主食和零食吃饱不难，把钱多往蛋白上挪一点更划算。"
        }
    }
}

// MARK: ESFJ 聚餐后轻松日

struct AfterFeastView: View {
    static let meals: [(String, String, [String])] = [
        ("早餐", "sunrise", ["燕麦 + 牛奶 + 一个水果", "或者：包子 + 豆浆"]),
        ("午餐", "sun.max", ["食堂清蒸鱼 / 白切鸡 + 两个素菜", "米饭照常吃，不用饿着"]),
        ("加餐", "cup.and.saucer", ["一盒酸奶或者一个苹果"]),
        ("晚餐", "moon", ["番茄蛋花汤 + 嫩豆腐 + 青菜", "或者一碗清汤面加个卤蛋"]),
    ]
    @State private var show = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("昨天玩得开心就好。").font(.system(size: 24, weight: .light)).foregroundStyle(.white)
                Text("今天吃得清淡一点、照常吃饱，身体自己会调回来。不用饿一顿去「补偿」。").font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            VStack(spacing: 0) {
                ForEach(Array(Self.meals.enumerated()), id: \.offset) { i, m in
                    HStack(alignment: .top, spacing: 14) {
                        VStack(spacing: 0) {
                            Image(systemName: m.1).font(.system(size: 15, weight: .light)).foregroundStyle(.white).frame(width: 30, height: 30)
                                .background(Circle().fill(Color.white.opacity(0.07)))
                            if i < Self.meals.count - 1 { Rectangle().fill(Color.white.opacity(0.12)).frame(width: 0.6).frame(maxHeight: .infinity) }
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(m.0).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                            ForEach(m.2, id: \.self) { t in Text(t).font(.system(size: 15)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true) }
                        }
                        .padding(.bottom, 16)
                        Spacer(minLength: 0)
                    }
                    .opacity(show ? 1 : 0).offset(y: show ? 0 : 10)
                    .animation(.spring(response: 0.6, dampingFraction: 0.86).delay(Double(i) * 0.08), value: show)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            Note8(t: "多喝水，早点睡。昨天多吃的盐和油，今天清淡一点就好。")
        }
        .onAppear { show = true }
    }
}

// MARK: ISTP 夜宵快速方案

struct LateSnackView: View {
    @Environment(AppModel.self) private var model
    @State private var picks: [Hist7.Food]?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Num8(text: "≤ 250", unit: "千卡 · 不用开火")
                Spacer()
            }
            .padding(16).glassCard(cornerRadius: 22)
            if let picks {
                if picks.isEmpty { Empty8(t: "食物库里没有不用开火、又不太撑的。可以在食物库里打开牛奶、酸奶、鸡蛋这几样。") }
                else {
                    VStack(spacing: 0) {
                        ForEach(Array(picks.enumerated()), id: \.element.id) { i, f in
                            HStack(spacing: 12) {
                                Text("\(i + 1)").font(.system(size: 22, weight: .thin, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.n).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                                    Text("1 \(f.u) · \((f.ck ?? 0) == 0 ? "拆开就能吃" : "有热水就行")").font(.system(size: 12)).foregroundStyle(PS.ink3)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    HStack(spacing: 4) { Dot8(color: red8, size: 4); Text("\(Fmt.one(f.p)) g").font(.system(size: 14, design: .rounded)).foregroundStyle(.white).monospacedDigit() }
                                    HStack(spacing: 4) { Dot8(color: green8, size: 4); Text("\(Fmt.n(f.k)) 千卡").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink2).monospacedDigit() }
                                }
                            }
                            .padding(.vertical, 11)
                            if i < picks.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
                }
            } else { Loading8() }
            Note8(t: "按「每千卡里蛋白多」排的：蛋白抗饿，热量又不高，睡前吃不太撑。吃完别马上躺下。")
        }
        .task {
            guard let hs = await model.hist7(1) else { picks = []; return }
            picks = Array(hs.pool.filter { ($0.ck ?? 2) <= 1 && $0.k > 0 && $0.k <= 250 && $0.p >= 5 && $0.c != "补剂" && !$0.id.hasPrefix("o_") && !$0.id.hasPrefix("c_") }
                .sorted { $0.p / $0.k > $1.p / $1.k }.prefix(5))
        }
    }
}

// MARK: ISFP 摆盘小建议

struct PlatingView: View {
    struct Idea: Hashable { let n: String; let how: String; let kind: Int }
    static let ideas: [Idea] = [
        .init(n: "留白", how: "饭菜只放在盘子中间，边上空出一圈，就显得精致。", kind: 0),
        .init(n: "三角形", how: "主食、蛋白、蔬菜摆成三个角，颜色分开不混在一起。", kind: 1),
        .init(n: "堆高一点", how: "米饭用碗扣一下再倒出来，菜靠着它堆，立体感就有了。", kind: 2),
        .init(n: "一点点绿", how: "最后撒一点葱花、放两片青菜叶，整盘都亮起来。", kind: 3),
    ]
    @State private var sel = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TabView(selection: $sel) {
                ForEach(Array(Self.ideas.enumerated()), id: \.offset) { i, x in
                    VStack(spacing: 16) {
                        PlateDrawing9(kind: x.kind).frame(width: 190, height: 190)
                        VStack(spacing: 6) {
                            Text(x.n).font(.system(size: 24, weight: .light)).foregroundStyle(.white)
                            Text(x.how).font(.system(size: 14.5)).foregroundStyle(PS.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 10)
                        Spacer(minLength: 0)
                    }
                    .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity).glassCard(cornerRadius: 26)
                    .tag(i).padding(.horizontal, 2)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 380)
            HStack(spacing: 6) {
                ForEach(0..<Self.ideas.count, id: \.self) { i in
                    Capsule().fill(Color.white.opacity(i == sel ? 0.9 : 0.18)).frame(width: i == sel ? 16 : 6, height: 6)
                }
            }
            .frame(maxWidth: .infinity).animation(.spring(response: 0.4, dampingFraction: 0.8), value: sel)
            Note8(t: "好看的饭会让人吃得慢一点、更满足。拍下来还能放进心情日签。")
        }
    }
}

/// 一只俯视的白瓷盘，用光点和几何形状画出摆法（不用彩色，只用明暗）
private struct PlateDrawing9: View {
    let kind: Int
    @State private var t = false
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.04)], center: UnitPoint(x: 0.4, y: 0.35), startRadius: 4, endRadius: 100))
                .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                .shadow(color: .black.opacity(0.6), radius: 14, y: 10)
            Circle().strokeBorder(Color.white.opacity(0.1), lineWidth: 0.6).padding(22)
            Group {
                switch kind {
                case 0:
                    blob(70).offset(x: -20, y: -10)
                    blob(46, 0.55).offset(x: 32, y: 22)
                case 1:
                    blob(36).offset(y: -34)
                    blob(30, 0.6).offset(x: -32, y: 22)
                    blob(30, 0.35).offset(x: 32, y: 22)
                case 2:
                    ZStack {
                        Ellipse().fill(Color.white.opacity(0.85)).frame(width: 56, height: 44).offset(y: 6)
                        Ellipse().fill(Color.white).frame(width: 56, height: 22).offset(y: -10)
                    }
                    .shadow(color: .white.opacity(0.4), radius: 8).shadow(color: .black.opacity(0.5), radius: 6, x: 8, y: 10)
                    blob(26, 0.5).offset(x: 40, y: 18)
                default:
                    blob(44, 0.7)
                    ForEach(0..<7) { i in
                        Circle().fill(green8).frame(width: 4, height: 4).shadow(color: green8, radius: 3)
                            .offset(x: CGFloat([-12, 6, 14, -4, 10, -16, 2][i]), y: CGFloat([-8, -14, 2, 10, 14, 6, -2][i]))
                    }
                }
            }
            .scaleEffect(t ? 1 : 0.9).opacity(t ? 1 : 0)
        }
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.7).delay(0.1)) { t = true } }
    }
    private func blob(_ s: CGFloat, _ o: Double = 0.85) -> some View {
        Circle().fill(Color.white.opacity(o)).frame(width: s, height: s).shadow(color: .white.opacity(o * 0.5), radius: 6)
    }
}

// MARK: ESTP 每日一挑战

struct DailyDareView: View {
    static let dares = ["今天吃两种颜色不一样的蔬菜", "每一顿都有一样蛋白", "今天不喝含糖饮料", "午饭吃满 15 分钟再起身", "加餐换成一盒奶或一个蛋", "今天试一样没吃过的菜", "晚饭前喝一杯水", "今天的米饭换一半成粗粮", "三顿都在饭点前后半小时吃", "今天走路去食堂"]
    private let box = Box8<[String: Bool]>(key: "fp.p8.dailyDare", empty: [:])
    @State private var log: [String: Bool] = [:]
    @State private var flip = false

    private var today: String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date()) }
    /// 这周第 i 天（周一 = 0）的日期
    private func weekDate(_ i: Int) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date().addingTimeInterval(Double(i - weekday8()) * 86400))
    }

    var body: some View {
        let dare = Self.dares[Fun.dayIndex(Self.dares.count)]
        let done = log[today] == true
        let n = log.values.filter { $0 }.count
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Cap8(t: "今天的挑战")
                    Spacer()
                    Text("做完 \(n) 次").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3)
                }
                Text(dare).font(.system(size: 28, weight: .light)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    .shadow(color: .white.opacity(done ? 0.5 : 0.15), radius: done ? 18 : 8)
                Btn8(t: done ? "做到了 ✓" : "做到了", primary: !done) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { log[today] = !done; flip.toggle() }
                    box.save(log); Tap8.go()
                }
            }
            .padding(20).glassCard(cornerRadius: 26)
            .rotation3DEffect(.degrees(flip ? 360 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "这周")
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        let on = log[weekDate(i)] == true
                        VStack(spacing: 6) {
                            Circle().fill(on ? Color.white : Color.white.opacity(0.08)).frame(width: 12, height: 12)
                                .shadow(color: on ? .white.opacity(0.9) : .clear, radius: 6)
                                .overlay(Circle().strokeBorder(Color.white.opacity(i == weekday8() ? 0.6 : 0), lineWidth: 1).frame(width: 20, height: 20))
                            Text(weekNames8[i]).font(.system(size: 11)).foregroundStyle(i == weekday8() ? .white : PS.ink3)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            Note8(t: "没做到也没关系，明天换一个新的。不记失败，只记做到的。")
        }
        .onAppear {
            log = box.load()
            if LaunchArgs.has("-fpPerk") && log.isEmpty { for i in 0..<weekday8() where i % 2 == 0 { log[weekDate(i)] = true } }
        }
    }
}

// MARK: ESFP 冲动消费温和提醒

struct SoftNudgeView: View {
    @Environment(AppModel.self) private var model
    @State private var tea: Int?
    @State private var out = 0
    @State private var outCash = 0.0
    @State private var teaCash = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let tea {
                card("cup.and.saucer", "\(tea)", "杯奶茶 · 这周", tea == 0 ? "这周一杯都没喝。想喝的时候喝一杯也没关系。" : tea >= 4 ? "喝得开心就好。下一杯试试少糖、小杯，或者换成纯牛奶加一点点糖。" : "不多，想喝就喝，选少糖更好。", tea >= 4, teaCash)
                card("bag", "\(out)", "次外卖 · 这周", out == 0 ? "这周都在食堂和宿舍吃，又省钱又稳。" : out >= 5 ? "这周外卖有点多。明天中午去食堂走一走？" : "还好，忙的时候点外卖很正常。", out >= 5, outCash)
                Note8(t: "按这 7 天记的算。只是提醒一下，不打分、不批评。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(7) else { tea = 0; return }
            var t = 0, o = 0, tc = 0.0, oc = 0.0
            for d in hs.days {
                var meals: Set<String> = []
                for it in d.items {
                    if it.n.contains("奶茶") || it.id.contains("tea") { t += 1; tc += it.cash }
                    if it.out && !it.id.hasPrefix("c_") { meals.insert(it.slot); oc += it.cash }
                }
                o += meals.count
            }
            tea = t; out = o; teaCash = tc; outCash = oc
        }
    }

    private func card(_ sym: String, _ num: String, _ unit: String, _ tip: String, _ warn: Bool, _ cash: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: sym).font(.system(size: 18, weight: .light)).foregroundStyle(.white)
                if warn { Dot8(color: orange8, size: 6) }
                Spacer()
                if cash > 0 { Text("¥\(Fmt.n(cash))").font(.system(size: 14, design: .rounded)).foregroundStyle(blue8).monospacedDigit() }
            }
            Num8(text: num, unit: unit, glow: warn ? orange8 : .white)
            Text(tip).font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
    }
}

// MARK: INTJ 营养细项

struct NutriDetailView: View {
    let h: HomeVM
    @State private var grow = false

    var body: some View {
        let female = h.profile?.sex == "f"
        let e = h.eaten, p = h.planned
        let rows: [(String, Double, Double, Double, String, Bool)] = [
            ("钠", e.na, p.na, h.T.naMax, "mg 上限", true),
            ("膳食纤维", e.fb, p.fb, h.T.fbMin, "g 至少", false),
            ("铁", e.fe ?? 0, p.fe ?? 0, female ? 20 : 12, "mg 参考", false),
            ("蔬菜", e.veg, p.veg, 300, "g 至少", false),
        ]
        VStack(alignment: .leading, spacing: 12) {
            ForEach(0..<rows.count, id: \.self) { ri in
                let r = rows[ri]
                let over = r.5 && r.1 > r.3
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(r.0).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                        if over { Dot8(color: orange8, size: 6) }
                        Spacer()
                        Text(Fmt.n(r.1)).font(.system(size: 30, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                        Text("/ \(Fmt.n(r.3)) \(r.4)").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    }
                    ZStack(alignment: .leading) {
                        Bar8(v: r.2 / max(1, r.3), color: .white.opacity(0.42), on: grow)
                        Bar8(v: r.1 / max(1, r.3), color: over ? orange8 : .white, on: grow)
                    }
                    .animation(.spring(response: 0.8, dampingFraction: 0.86), value: grow)
                    Text(note(r.0, r.1, r.2, r.3)).font(.system(size: 12.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
            Note8(t: "亮的是已经吃了的，暗的是今天全部吃完后大约的量。铁的参考量按中国居民膳食营养素参考摄入量（成年男 12 mg、女 20 mg）。数字是按食物库估的。")
        }
        .task { try? await Task.sleep(for: .milliseconds(200)); grow = true }
    }

    private func note(_ n: String, _ eaten: Double, _ plan: Double, _ goal: Double) -> String {
        switch n {
        case "钠": return plan > goal ? "照计划吃完会超一点，咸菜、汤少喝几口就回来了。" : "照计划吃完在上限以内。"
        case "膳食纤维": return plan >= goal ? "照计划吃完能到。" : "照计划还差一点：加一份蔬菜或一个水果。"
        case "铁": return plan >= goal ? "照计划吃完差不多够。" : "差一点：红肉、动物血、豆腐有铁，配着吃点维 C 吸收更好。"
        default: return plan >= goal ? "照计划吃完能到 300 g。" : "差一点：食堂多打一份素菜。"
        }
    }
}

// MARK: INFJ 半年成长曲线

struct HalfYearView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct M: Identifiable { let key: String; var logged = 0; var ok = 0; var id: String { key } }
    @State private var ms: [M]?
    @State private var draw = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let ms {
                VStack(alignment: .leading, spacing: 12) {
                    Cap8(t: "每个月吃够蛋白的天数")
                    GeometryReader { g in
                        let top = Double(max(10, ms.map(\.ok).max() ?? 10))
                        let pts: [CGPoint] = ms.enumerated().map { i, m in
                            CGPoint(x: g.size.width * (CGFloat(i) + 0.5) / CGFloat(ms.count), y: g.size.height * (1 - CGFloat(Double(m.ok) / top)) * 0.86 + 8)
                        }
                        ZStack {
                            Path { p in
                                guard let f = pts.first else { return }
                                p.move(to: f)
                                for i in 1..<max(1, pts.count) {
                                    let a = pts[i - 1], b = pts[i]
                                    p.addCurve(to: b, control1: CGPoint(x: (a.x + b.x) / 2, y: a.y), control2: CGPoint(x: (a.x + b.x) / 2, y: b.y))
                                }
                            }
                            .trim(from: 0, to: draw ? 1 : 0)
                            .stroke(red8, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .shadow(color: red8.opacity(0.8), radius: 6)
                            ForEach(Array(pts.enumerated()), id: \.offset) { i, pt in
                                Circle().fill(Color.white).frame(width: 6, height: 6).shadow(color: .white, radius: 4).position(pt).opacity(draw ? 1 : 0)
                                Text("\(ms[i].ok)").font(.system(size: 11, design: .rounded)).foregroundStyle(PS.ink2).position(x: pt.x, y: pt.y - 14).opacity(draw ? 1 : 0)
                            }
                        }
                    }
                    .frame(height: 150)
                    HStack {
                        ForEach(ms) { m in Text("\(Int(m.key.suffix(2)) ?? 0)月").font(.system(size: 11)).foregroundStyle(PS.ink3).frame(maxWidth: .infinity) }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                Text(summary(ms)).font(.system(size: 15)).foregroundStyle(.white).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
                Note8(t: "看的是方向，不是哪一天。有起有落很正常。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(183) else { ms = []; return }
            var by: [String: M] = [:], keys: [String] = []
            let goal = max(1, h.T.protein) * 0.95
            for d in hs.days {
                let k = String(d.d.prefix(7))
                if by[k] == nil { by[k] = M(key: k); keys.append(k) }
                if !d.items.isEmpty { by[k]!.logged += 1; if sumP9(d) >= goal { by[k]!.ok += 1 } }
            }
            var list = keys.suffix(6).compactMap { by[$0] }
            while list.count > 2, let f = list.first, f.logged == 0 { list.removeFirst() }
            ms = list
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeInOut(duration: 1.4)) { draw = true }
        }
    }

    private func summary(_ ms: [M]) -> String {
        let used = ms.filter { $0.logged > 0 }
        guard used.count >= 2, let a = used.first, let b = used.last else { return "记的月份还少。半年后再来看，会看到一条属于你的线。" }
        if b.ok > a.ok { return "从 \(Int(a.key.suffix(2)) ?? 0) 月的 \(a.ok) 天，到 \(Int(b.key.suffix(2)) ?? 0) 月的 \(b.ok) 天。你在慢慢变好。" }
        if b.ok == a.ok { return "这几个月一直很稳，每个月大约 \(b.ok) 天吃够。稳定本身就很难得。" }
        return "最近一个月少了一点（\(b.ok) 天）。没关系，线会再往上走的，从下一顿开始就好。"
    }
}

// MARK: ENTJ 一次买齐一周

struct WeekShopView: View {
    @Environment(AppModel.self) private var model
    struct Item: Identifiable { let id: String; let n: String; let u: String; var qty: Double; var cash: Double }
    @State private var items: [Item]?
    @State private var got: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let items {
                if items.isEmpty { Empty8(t: "这 7 天吃的都是食堂和外面的，没有要囤的。") }
                else {
                    let total = items.reduce(0) { $0 + $1.cash }
                    HStack(alignment: .firstTextBaseline) {
                        Num8(text: Fmt.n(total), unit: "元 · \(items.count) 样", glow: blue8)
                        Spacer()
                        Text("勾了 \(got.count)").font(.system(size: 13)).foregroundStyle(PS.ink3)
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                    VStack(spacing: 0) {
                        ForEach(items) { it in
                            let on = got.contains(it.id)
                            Button {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { if on { _ = got.remove(it.id) } else { _ = got.insert(it.id) } }
                                Tap8.go()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 20, weight: .light)).foregroundStyle(on ? PS.done : PS.ink3)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(it.n).font(.system(size: 15.5)).foregroundStyle(on ? PS.ink3 : .white).strikethrough(on, color: PS.ink3)
                                        Text("\(Fmt.one(it.qty)) × \(it.u)").font(.system(size: 12)).foregroundStyle(PS.ink3)
                                    }
                                    Spacer()
                                    Text("¥\(Fmt.one(it.cash))").font(.system(size: 14, design: .rounded)).foregroundStyle(on ? PS.ink3 : blue8).monospacedDigit()
                                }
                                .padding(.vertical, 10).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
                    ShareLink(item: items.map { "□ \($0.n) \(Fmt.one($0.qty))\($0.u)" }.joined(separator: "\n") + "\n合计约 ¥\(Fmt.n(total))（来自饭票）") {
                        Label("复制 / 发出去", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                            .frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
                    }
                    Note8(t: "按这 7 天在宿舍吃的、不用开火的东西算（食堂和外卖不算）。数量是吃掉的份数，买的时候按包装凑整。")
                }
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(7) else { items = []; return }
            let units = Dictionary(hs.pool.map { ($0.id, ($0.u, $0.price)) }, uniquingKeysWith: { a, _ in a })
            let cook = Set(hs.pool.filter { ($0.ck ?? 0) >= 2 }.map(\.id))
            var by: [String: Item] = [:]
            for d in hs.days { for it in d.items where !it.out && !cook.contains(it.id) && !it.id.hasPrefix("c_") && !it.id.hasPrefix("o_") {
                let u = units[it.id] ?? ("份", 0)
                by[it.id, default: Item(id: it.id, n: it.n, u: u.0, qty: 0, cash: 0)].qty += it.qty
                by[it.id]!.cash += u.1 * it.qty
            } }
            items = by.values.sorted { $0.cash > $1.cash }
        }
    }
}

// MARK: ENFJ 一起去食堂

struct CanteenCallView: View {
    let h: HomeVM
    private let box = Box8<[String]>(key: "fp.p8.canteens", empty: ["一食堂", "二食堂", "三食堂"])
    @State private var places: [String] = []
    @State private var place = ""
    @State private var meal = "l"
    @State private var mins = 10
    @State private var newPlace = ""

    private func clock(_ v: Double) -> String { String(format: "%d:%02d", Int(v), Int(((v - Double(Int(v))) * 60).rounded())) }
    private var at: String {
        let t = h.prefs?.times
        let base = meal == "b" ? (t?.b ?? 7.5) : meal == "l" ? (t?.l ?? 12) : (t?.d ?? 18)
        return clock(base - Double(mins) / 60)
    }
    private var text: String {
        let m = ["b": "早饭", "l": "午饭", "d": "晚饭"][meal] ?? "饭"
        return "\(at) 楼下见，一起去\(place)吃\(m)？"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                Text(text).font(.system(size: 22, weight: .light)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity).animation(.easeInOut(duration: 0.25), value: text)
                ShareLink(item: text) {
                    Label("发到群里", systemImage: "paperplane").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
                }
            }
            .padding(18).glassCard(cornerRadius: 24)
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "哪一顿")
                HStack(spacing: 8) { ForEach(["b", "l", "d"], id: \.self) { k in Chip8(t: ["b": "早饭", "l": "午饭", "d": "晚饭"][k] ?? "", on: meal == k) { meal = k } } }
                Cap8(t: "去哪")
                FlowLayout8(spacing: 8) {
                    ForEach(places, id: \.self) { p in Chip8(t: p, on: place == p) { place = p } }
                    HStack(spacing: 6) {
                        TextField("加一个", text: $newPlace).font(.system(size: 13.5)).foregroundStyle(.white).frame(width: 64).onSubmit(add)
                        Button(action: add) { Image(systemName: "plus").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white) }
                    }
                    .padding(.horizontal, 12).frame(height: 34)
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 0.5, dash: [3, 3])))
                }
                Cap8(t: "提前几分钟在楼下集合")
                HStack(spacing: 8) { ForEach([5, 10, 15, 20], id: \.self) { m in Chip8(t: "早 \(m) 分", on: mins == m) { mins = m } } }
            }
            .padding(16).glassCard(cornerRadius: 22)
        }
        .onAppear {
            places = box.load(); place = places.first ?? "食堂"
            let hr = Calendar.current.component(.hour, from: Date())
            meal = hr < 10 ? "b" : hr < 15 ? "l" : "d"
        }
    }

    private func add() {
        let t = newPlace.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !places.contains(t) else { return }
        places.append(t); place = t; newPlace = ""; box.save(places)
    }
}

// MARK: INTP 统计学周报

struct StatsWeekView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct Stat { let n: String; let unit: String; let mean: Double; let sd: Double; let lo: Double; let hi: Double; let goal: Double; let color: Color; let vals: [Double] }
    @State private var stats: [Stat]?
    @State private var days = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let stats {
                if days < 3 { Empty8(t: "7 天里记了 \(days) 天，少于 3 天算不出波动。多记几天再来。") }
                else {
                    Text("样本：这 7 天里记了的 \(days) 天").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                    ForEach(stats, id: \.n) { s in statCard(s) }
                    Note8(t: "σ 是标准差：越小说明每天越稳。变异系数 = σ ÷ 平均数，小于 15% 算很稳。没记的天不算进样本。")
                }
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(7) else { stats = []; return }
            let used = hs.days.filter { !$0.items.isEmpty }
            days = used.count
            func mk(_ n: String, _ u: String, _ g: Double, _ c: Color, _ f: (Hist7.Day) -> Double) -> Stat {
                let v = used.map(f)
                let m = v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count)
                let sd = v.count < 2 ? 0 : sqrt(v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(v.count - 1))
                return Stat(n: n, unit: u, mean: m, sd: sd, lo: v.min() ?? 0, hi: v.max() ?? 0, goal: g, color: c, vals: v)
            }
            stats = [mk("蛋白", "g", h.T.protein, red8, sumP9), mk("热量", "千卡", h.T.kcal, green8, sumK9), mk("饭钱", "元", h.budget, blue8, sumCash9)]
        }
    }

    private func statCard(_ s: Stat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) { Dot8(color: s.color, size: 6); Text(s.n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white) }
                Spacer()
                Text("变异系数 \(Int((s.sd / max(0.01, s.mean) * 100).rounded()))%").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3).monospacedDigit()
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Fmt.n(s.mean)).font(.system(size: 38, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: s.color.opacity(0.5), radius: 12)
                Text("± \(Fmt.n(s.sd)) \(s.unit)").font(.system(size: 14, design: .rounded)).foregroundStyle(PS.ink2).monospacedDigit()
            }
            // 每天一个点，横轴是数值：看得出散得开还是挤在一起
            GeometryReader { g in
                let lo = min(s.lo, s.goal) * 0.9, hi = max(s.hi, s.goal) * 1.05
                let x: (Double) -> CGFloat = { g.size.width * CGFloat((($0 - lo) / max(1, hi - lo))) }
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.06)).frame(height: 2)
                    Capsule().fill(s.color).frame(width: max(2, x(s.mean + s.sd) - x(s.mean - s.sd)), height: 2.5).shadow(color: s.color.opacity(0.9), radius: 5).offset(x: x(s.mean - s.sd))
                    ForEach(Array(s.vals.enumerated()), id: \.offset) { _, v in
                        Circle().fill(Color.white.opacity(0.85)).frame(width: 5, height: 5).offset(x: x(v) - 2.5)
                    }
                    Rectangle().fill(Color.white.opacity(0.6)).frame(width: 1, height: 18).offset(x: x(s.goal))
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 22)
            HStack {
                Text("最低 \(Fmt.n(s.lo))").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                Spacer()
                Text("竖线 = 目标 \(Fmt.n(s.goal))").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                Spacer()
                Text("最高 \(Fmt.n(s.hi))").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
            }
            .monospacedDigit()
        }
        .padding(16).glassCard(cornerRadius: 22)
    }
}

// MARK: INFP 不完美徽章

struct ImperfectView: View {
    @Environment(AppModel.self) private var model
    struct Badge: Identifiable { let id: String; let n: String; let why: String; let sym: String; let on: Bool }
    @State private var badges: [Badge]?
    @State private var gapsText = "这里的徽章不奖励「每天都做到」，只奖励「回来了」。"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let badges {
                let n = badges.filter(\.on).count
                VStack(alignment: .leading, spacing: 6) {
                    Num8(text: "\(n)", unit: "/ \(badges.count) 个徽章")
                    Text(gapsText).font(.system(size: 13.5)).foregroundStyle(PS.ink2)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(badges) { b in
                        VStack(spacing: 10) {
                            ZStack {
                                Circle().fill(RadialGradient(colors: [Color.white.opacity(b.on ? 0.5 : 0.06), Color.white.opacity(b.on ? 0.08 : 0.02)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 1, endRadius: 36))
                                    .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(b.on ? 0.9 : 0.15), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                                    .shadow(color: .white.opacity(b.on ? 0.3 : 0), radius: 12)
                                Image(systemName: b.sym).font(.system(size: 22, weight: .light)).foregroundStyle(b.on ? .white : PS.ink3)
                            }
                            .frame(width: 64, height: 64)
                            Text(b.n).font(.system(size: 14, weight: .medium)).foregroundStyle(b.on ? .white : PS.ink3)
                            Text(b.why).font(.system(size: 11.5)).foregroundStyle(PS.ink3).multilineTextAlignment(.center).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14).frame(maxWidth: .infinity, minHeight: 170, alignment: .top).glassCard(cornerRadius: 20)
                    }
                }
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(60) else { badges = []; return }
            let logged = hs.days.map { !$0.items.isEmpty }
            var gaps: [Int] = [], run = 0, started = false
            for l in logged {
                if l { if started && run > 0 { gaps.append(run) }; started = true; run = 0 } else if started { run += 1 }
            }
            let total = logged.filter { $0 }.count
            if gaps.isEmpty && total > 0 { gapsText = "还没断过，很稳。哪天断了也别担心，回来就有徽章。" }
            let half = hs.days.filter { d in !d.items.isEmpty && d.items.count <= 2 }.count
            var b: [Badge] = [
                .init(id: "back1", n: "回来了", why: "断了以后又记了一天", sym: "arrow.uturn.left", on: !gaps.isEmpty),
                .init(id: "back3", n: "又回来了", why: "断过 3 次，每次都回来了", sym: "arrow.triangle.2.circlepath", on: gaps.count >= 3),
                .init(id: "long", n: "久别重逢", why: "隔了 5 天以上还回来", sym: "sparkles", on: gaps.contains { $0 >= 5 }),
                .init(id: "half", n: "半顿也算", why: "只记了一两样的那天也算数", sym: "circle.lefthalf.filled", on: half > 0),
                .init(id: "ten", n: "十天", why: "两个月里记满 10 天（不用连着）", sym: "10.circle", on: total >= 10),
                .init(id: "thirty", n: "三十天", why: "两个月里记满 30 天（不用连着）", sym: "moon.stars", on: total >= 30),
            ]
            badges = b
        }
    }
}

// MARK: ENTP 反向推荐

struct ReverseView: View {
    @Environment(AppModel.self) private var model
    @State private var pick: Hist7.Food?
    @State private var why = ""
    @State private var cands: [Hist7.Food] = []
    @State private var turn = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let pick {
                VStack(spacing: 16) {
                    Text(pick.c).font(.system(size: 12, weight: .medium)).foregroundStyle(PS.ink2)
                        .padding(.horizontal, 10).frame(height: 24).overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
                    Text(pick.n).font(.system(size: 38, weight: .thin)).foregroundStyle(.white).multilineTextAlignment(.center).shadow(color: .white.opacity(0.35), radius: 16)
                    Text(why).font(.system(size: 14)).foregroundStyle(PS.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 18) {
                        HStack(spacing: 4) { Dot8(color: red8, size: 4); Text("\(Fmt.one(pick.p)) g").font(.system(size: 13, design: .rounded)).foregroundStyle(.white) }
                        HStack(spacing: 4) { Dot8(color: green8, size: 4); Text("\(Fmt.n(pick.k)) 千卡").font(.system(size: 13, design: .rounded)).foregroundStyle(.white) }
                        HStack(spacing: 4) { Dot8(color: blue8, size: 4); Text("¥\(Fmt.yuan(pick.price))").font(.system(size: 13, design: .rounded)).foregroundStyle(.white) }
                    }
                    .monospacedDigit()
                    Text("1 \(pick.u)").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
                .padding(.vertical, 28).padding(.horizontal, 18).frame(maxWidth: .infinity).glassCard(cornerRadius: 26)
                .id(pick.id).transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity), removal: .opacity))
                Btn8(t: "再反一个", primary: false) { roll() }
                Note8(t: "从你最近一个月最少吃的那类里挑，只挑不用开火的。不想吃，就再点一下。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(30) else { return }
            var catCount: [String: Int] = [:]
            let eaten = Set(hs.days.flatMap { $0.items.map(\.id) })
            for d in hs.days { for it in d.items { catCount[it.c, default: 0] += 1 } }
            let pool = hs.pool.filter { !eaten.contains($0.id) && ($0.ck ?? 2) <= 1 && !$0.c.isEmpty && $0.c != "补剂" && $0.c != "食堂外食" }
            cands = pool.sorted { (catCount[$0.c] ?? 0) < (catCount[$1.c] ?? 0) }
            roll()
        }
    }

    private func roll() {
        guard !cands.isEmpty else { return }
        let low = cands.first.map { c in cands.filter { $0.c == c.c } } ?? cands
        let base = low.count >= 2 ? Array(cands.prefix(max(6, low.count))) : Array(cands.prefix(6))
        var next = base.randomElement()!
        if base.count > 1 { while next.id == pick?.id { next = base.randomElement()! } }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) { pick = next; turn += 180 }
        why = "你最近很少吃「\(next.c)」这一类，这一样最近一个月没吃过。不用开火，买来就能吃。"
    }
}

// MARK: ENFP 热情指数

struct ZealView: View {
    @Environment(AppModel.self) private var model
    @State private var weeks: [Int]?
    @State private var grow = false
    static let fresh = ["试一样没吃过的水果", "换一个没去过的食堂窗口", "打开「新组合实验室」配一组", "约一个朋友一起吃顿好的", "给这周换一个首页样式", "看一个「菜的小故事」"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let weeks, weeks.count == 4 {
                let now = weeks[3], last = weeks[2]
                let up = now >= last
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Num8(text: "\(now)/7", unit: "天 · 热情指数 \(now * 100 / 7)%")
                        Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.system(size: 18, weight: .light)).foregroundStyle(up ? .white : orange8)
                        Spacer()
                    }
                    Text(up ? (now == last ? "和上周一样稳，记了 \(now) 天。" : "比上周多记了 \(now - last) 天，热情在往上走。") : "比上周少了 \(last - now) 天。没关系，加点新鲜感：")
                        .font(.system(size: 15)).foregroundStyle(PS.ink2)
                }
                .padding(18).glassCard(cornerRadius: 24)
                VStack(alignment: .leading, spacing: 10) {
                    Cap8(t: "最近 4 周，每周记了几天")
                    HStack(alignment: .bottom, spacing: 14) {
                        ForEach(0..<4) { i in
                            VStack(spacing: 6) {
                                Text("\(weeks[i])").font(.system(size: 13, design: .rounded)).foregroundStyle(i == 3 ? .white : PS.ink3)
                                Capsule()
                                    .fill(LinearGradient(colors: [Color.white.opacity(i == 3 ? 1 : 0.5), Color.white.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                                    .frame(width: 6, height: max(4, 110 * CGFloat(weeks[i]) / 7 * (grow ? 1 : 0.03)))
                                    .shadow(color: .white.opacity(i == 3 ? 0.7 : 0.2), radius: 8)
                                    .animation(.spring(response: 0.8, dampingFraction: 0.8).delay(Double(i) * 0.07), value: grow)
                                Text(i == 3 ? "这周" : "\(3 - i) 周前").font(.system(size: 11)).foregroundStyle(PS.ink3)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 160, alignment: .bottom)
                }
                .padding(16).glassCard(cornerRadius: 22)
                if !up || now <= 3 {
                    VStack(alignment: .leading, spacing: 0) {
                        Cap8(t: "加点新鲜感").padding(.bottom, 4)
                        ForEach(0..<3) { k in
                            HStack(spacing: 10) { Dot8(color: .white.opacity(0.8), size: 5); Text(Self.fresh[(Fun.dayIndex(Self.fresh.count) + k) % Self.fresh.count]).font(.system(size: 15)).foregroundStyle(.white) }
                                .padding(.vertical, 8)
                        }
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                }
                Note8(t: "热情指数 = 这 7 天记了几天 ÷ 7，换成百分比。不和别人比，只和上周的自己比。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(28) else { weeks = [0, 0, 0, 0]; return }
            let l = hs.days.map { $0.items.isEmpty ? 0 : 1 }
            weeks = (0..<4).map { w in l[(w * 7)..<min(l.count, w * 7 + 7)].reduce(0, +) }
            try? await Task.sleep(for: .milliseconds(200)); grow = true
        }
    }
}
