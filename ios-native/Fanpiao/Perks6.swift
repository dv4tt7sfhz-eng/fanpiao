import SwiftUI

// MARK: - 6.9 每型专属功能 · 第六批（每型再加 1 个；都只在手机上算，从「MBTI 方案」每型 30 项里挑、和前五批不重复）
//
// 这一晚做的是「钱的场景」，所以这批尽量和钱有关：
// ISTJ 月度对账       ISFJ 吃多了也没关系   ESTJ 超支提前预警   ESFJ 拼单团长
// ISTP 任意商品比价   ISFP 今日一味         ESTP 极限省钱挑战   ESFP 省下的钱换奶茶
// INTJ 约束下最便宜   INFJ 每月一个小改变   ENTJ 预算优化建议   ENFJ 温柔的提醒措辞库
// INTP 数据沙盒       INFP 最小方案         ENTP 头脑风暴菜单   ENFP 惊喜成就
// 钛与光：卡片是玻璃，数字细、大；钱用钱蓝的光，蛋白红、热量绿只给数据，提醒才用橙色。

struct PerkMeta6 { let owner: String, name: String, sub: String, icon: String, glyph: String }

extension Perk {
    static let meta6: [Perk: PerkMeta6] = [
        .reconcile: .init(owner: "ISTJ", name: "月度对账", sub: "这个月每天能花多少、实际花了多少，一行一行对", icon: "list.number", glyph: "账"),
        .overOk: .init(owner: "ISFJ", name: "吃多了也没关系", sub: "多吃了一点，温柔地算给你看为什么没关系", icon: "heart.text.square", glyph: "暖"),
        .overspend: .init(owner: "ESTJ", name: "超支提前预警", sub: "照现在的花法，提前告诉你哪天会花完", icon: "exclamationmark.triangle", glyph: "警"),
        .groupOrder: .init(owner: "ESFJ", name: "拼单团长", sub: "一起点外卖：满减、配送费分好，每人该付多少", icon: "person.3.sequence", glyph: "拼"),
        .priceCheck: .init(owner: "ISTP", name: "任意商品比价", sub: "输价格和蛋白，算每块钱买多少蛋白", icon: "scalemass", glyph: "比"),
        .oneTaste: .init(owner: "ISFP", name: "今日一味", sub: "每天只推一样，最可能想吃的那个", icon: "sparkle.magnifyingglass", glyph: "味"),
        .saveWeek: .init(owner: "ESTP", name: "极限省钱挑战", sub: "一周最少花多少钱，还能吃够蛋白", icon: "flag.checkered", glyph: "省"),
        .teaFund: .init(owner: "ESFP", name: "省下的钱换奶茶", sub: "这个月省下的钱，够奖励自己几杯", icon: "cup.and.saucer", glyph: "茶"),
        .cheapest: .init(owner: "INTJ", name: "约束下最便宜", sub: "蛋白够的前提下，今天最便宜能花多少", icon: "function", glyph: "解"),
        .monthHabit: .init(owner: "INFJ", name: "每月一个小改变", sub: "每月只改一个习惯，不贪多", icon: "leaf", glyph: "改"),
        .budgetTip: .init(owner: "ENTJ", name: "预算优化建议", sub: "同样的蛋白，怎么少花钱", icon: "chart.line.downtrend.xyaxis", glyph: "优"),
        .gentleWords: .init(owner: "ENFJ", name: "温柔的提醒措辞", sub: "提醒朋友吃饭的话，点一下就复制", icon: "text.bubble", glyph: "语"),
        .sandbox: .init(owner: "INTP", name: "数据沙盒", sub: "随便改数字看结果，不影响真实记录", icon: "slider.horizontal.below.square.filled.and.square", glyph: "盒"),
        .tinyMeal: .init(owner: "INFP", name: "最小方案", sub: "不想吃饭的时候，只给一个最简单的", icon: "fork.knife.circle", glyph: "小"),
        .brainstorm: .init(owner: "ENTP", name: "头脑风暴菜单", sub: "一次给 10 个搭配点子，自己挑", icon: "lightbulb", glyph: "想"),
        .secretBadges: .init(owner: "ENFP", name: "惊喜成就", sub: "做了意想不到的事，会点亮隐藏成就", icon: "seal", glyph: "惊"),
    ]
    var m6: PerkMeta6? { Self.meta6[self] ?? Self.meta7[self] ?? Self.meta8[self] ?? Self.meta9[self] ?? Self.meta10[self] ?? Self.meta11[self] ?? Self.meta12[self] ?? Self.meta13[self] }
}

/// 第六批每一页的内容（PerkSheet 的 default 走到这里）
struct Perk6View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .reconcile: ReconcileView(h: h)
        case .overOk: OverOkView(h: h)
        case .overspend: OverspendView(h: h)
        case .groupOrder: GroupOrderView()
        case .priceCheck: PriceCheckView()
        case .oneTaste: OneTasteView()
        case .saveWeek: SaveWeekView(h: h)
        case .teaFund: TeaFundView(h: h)
        case .cheapest: CheapestView()
        case .monthHabit: MonthHabitView()
        case .budgetTip: BudgetTipView(h: h)
        case .gentleWords: GentleWordsView()
        case .sandbox: SandboxView(h: h)
        case .tinyMeal: TinyMealView()
        case .brainstorm: BrainstormView()
        case .secretBadges: SecretBadgesView()
        default: Perk7View(perk: perk, h: h)
        }
    }
}

// MARK: - 共用的小零件

private let blue = Color(hex: 0x0a84ff)
private let orange = Color(hex: 0xff9f0a)

/// 一块玻璃卡片里的小标题
private struct Cap: View {
    let t: String
    var body: some View { Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2) }
}

/// 细的大数字，后面一层同色的光
private struct LightNum: View {
    let text: String
    var unit = ""
    var color: Color = .white
    var glow: Color = Color(hex: 0x0a84ff)
    var size: CGFloat = 52
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(text).font(.system(size: size, weight: .thin, design: .rounded)).foregroundStyle(color).monospacedDigit()
                .contentTransition(.numericText())
            if !unit.isEmpty { Text(unit).font(.system(size: size * 0.3, weight: .light)).foregroundStyle(PS.ink3) }
        }
        .shadow(color: glow.opacity(0.5), radius: 16)
    }
}

/// 银白底黑字的主按钮
private struct TiButton: View {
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

/// 玻璃输入框
private struct GlassField: View {
    let ph: String
    @Binding var text: String
    var num = true
    var body: some View {
        TextField(ph, text: $text).keyboardType(num ? .decimalPad : .default)
            .font(.system(size: 15)).foregroundStyle(.white)
            .padding(.horizontal, 12).frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
    }
}

private func unit6(_ u: String) -> String {
    let w = u.split(separator: "(").first.map(String.init) ?? u
    return w.split(separator: "（").first.map(String.init) ?? w
}

private func num(_ s: String) -> Double { Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }

// MARK: ISTJ 月度对账

struct ReconcileView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var vm: MoneyPageVM?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let m = vm?.money, m.month > 0 {
                let days = (m.days ?? []).reversed()
                let total = (m.days ?? []).reduce(0) { $0 + $1.cash }
                let allow = m.avg * Double((m.days ?? []).count)
                VStack(alignment: .leading, spacing: 4) {
                    Cap(t: "\(MoneyWords.md(m.start)) 到昨天 · \((m.days ?? []).count) 天")
                    HStack(alignment: .firstTextBaseline) {
                        LightNum(text: "¥" + Fmt.n(total), size: 44)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("应花 ¥\(Fmt.n(allow))").font(.system(size: 13)).foregroundStyle(PS.ink2)
                            Text(total > allow ? "多花 ¥\(Fmt.n(total - allow))" : "省了 ¥\(Fmt.n(allow - total))")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(total > allow ? orange : blue)
                        }
                        .monospacedDigit()
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                VStack(spacing: 0) {
                    row("日期", "应花", "实际", "差", head: true)
                    ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                        let diff = d.cash - m.avg
                        row(Days5.md(d.d) + " " + Days5.wd(d.d), Fmt.yuan(m.avg), Fmt.yuan(d.cash), (diff >= 0 ? "+" : "−") + Fmt.yuan(abs(diff)), over: diff > m.avg * 0.25)
                        if i < days.count - 1 { Divider().overlay(Color.white.opacity(0.05)) }
                    }
                }
                .padding(.vertical, 6)
                .glassCard(cornerRadius: 20)
                Text("「应花」= 这个月饭钱 ÷ 这个月天数。囤货买的那天算进那天。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            } else if vm != nil {
                Text("先在首页「今天能花」那里设一下每月饭钱，就能一天一天对账。").font(.system(size: 14)).foregroundStyle(PS.ink2)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
            }
        }
        .task { vm = await model.moneyPage() }
    }

    private func row(_ a: String, _ b: String, _ c: String, _ d: String, head: Bool = false, over: Bool = false) -> some View {
        HStack {
            Text(a).frame(maxWidth: .infinity, alignment: .leading)
            Text(b).frame(width: 58, alignment: .trailing)
            Text(c).frame(width: 58, alignment: .trailing).foregroundStyle(head ? PS.ink3 : .white)
            Text(d).frame(width: 62, alignment: .trailing).foregroundStyle(head ? PS.ink3 : (over ? orange : PS.ink2))
        }
        .font(.system(size: head ? 11.5 : 13.5, weight: head ? .semibold : .regular, design: head ? .default : .monospaced))
        .foregroundStyle(head ? PS.ink3 : PS.ink2)
        .padding(.horizontal, 14).padding(.vertical, 8)
    }
}

// MARK: ISFJ 吃多了也没关系

struct OverOkView: View {
    let h: HomeVM
    var body: some View {
        let over = h.eaten.kcal - h.T.kcal
        let week = h.T.kcal * 7
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Cap(t: over > 0 ? "今天多吃了" : "今天还在目标里")
                if over > 0 { LightNum(text: Fmt.n(over), unit: "千卡", glow: PS.kcal) }
                else { LightNum(text: "刚刚好", glow: PS.kcal, size: 40) }
                if over > 0 {
                    Text("只占这一周的 \(Fmt.one(over / max(1, week) * 100))%。身体是按一周、一个月算账的，不按一顿。")
                        .font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            ForEach(Array(lines(over).enumerated()), id: \.offset) { i, s in
                HStack(alignment: .top, spacing: 12) {
                    Circle().fill(PS.done).frame(width: 6, height: 6).padding(.top, 7).shadow(color: .white.opacity(0.6), radius: 3)
                    Text(s).font(.system(size: 14.5)).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 18)
                .appear(i + 1)
            }
        }
    }
    private func lines(_ over: Double) -> [String] {
        var a: [String] = []
        if over > 0 {
            a.append("多出来的 \(Fmt.n(over)) 千卡，大约是 \(Fmt.one(over / 7700 * 1000)) 克脂肪的量，第二天体重涨的半斤多半是水和没消化的食物。")
            a.append("明天照原来的计划吃就好，不用饿一顿补回来——饿过头下一顿更容易吃多。")
        }
        a.append("和朋友吃顿好的、开心地吃一顿，也是在照顾自己。")
        a.append("今天已经记下来了，这本身就很了不起。")
        return a
    }
}

// MARK: ESTJ 超支提前预警

struct OverspendView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var vm: MoneyPageVM?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let m = vm?.money, m.month > 0 {
                let runout = m.runout ?? ""
                VStack(alignment: .leading, spacing: 6) {
                    Cap(t: runout.isEmpty ? "照现在的花法" : "照现在的花法，钱会在")
                    Text(runout.isEmpty ? "撑得到发生活费" : MoneyWords.md(runout) + " 花完")
                        .font(.system(size: 30, weight: .light)).foregroundStyle(runout.isEmpty ? .white : orange)
                    Text("最近平均每天 ¥\(Fmt.yuan(m.perDay ?? m.avg))，\(MoneyWords.md(m.end)) 发生活费。")
                        .font(.system(size: 13)).foregroundStyle(PS.ink2)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
                Projection(m: m).frame(height: 150).padding(16).glassCard(cornerRadius: 22)
                VStack(alignment: .leading, spacing: 8) {
                    Cap(t: "从今天起每天花多少就够")
                    HStack(alignment: .firstTextBaseline) {
                        LightNum(text: "¥" + Fmt.yuan(m.can), size: 40)
                        Spacer()
                        let cut = (m.perDay ?? m.avg) - m.can
                        if cut > 0.5 { Text("比现在少 ¥\(Fmt.yuan(cut)) / 天").font(.system(size: 13, weight: .semibold)).foregroundStyle(orange) }
                    }
                    Text(m.auto == "" ? "想让饭票自动帮你省：在「饭钱」页打开「花得快时自动省钱」。" : "已经在帮你省了：今天排的是省钱版。")
                        .font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                }
                .padding(16).glassCard(cornerRadius: 22)
            } else if vm != nil {
                Text("先设一下每月饭钱，才能算会不会超。").font(.system(size: 14)).foregroundStyle(PS.ink2).padding(16).glassCard(cornerRadius: 20)
            }
        }
        .task { vm = await model.moneyPage() }
    }
}

/// 这个月剩下的钱：实线是已经过去的日子，虚线是照这个速度往后推，横线是 0
private struct Projection: View {
    let m: MoneyVM
    @State private var t: CGFloat = 0
    var body: some View {
        GeometryReader { g in
            let W = g.size.width, H = g.size.height
            let total = max(1, m.total)
            let x = { (i: Double) in W * CGFloat(i / total) }
            let y = { (v: Double) in H * (1 - CGFloat(max(0, min(1, v / max(1, m.month))))) }
            let days = m.days ?? []
            let pts: [CGPoint] = {
                var left = m.month
                var a = [CGPoint(x: 0, y: y(left))]
                for (i, d) in days.enumerated() { left -= d.cash; a.append(CGPoint(x: x(Double(i + 1)), y: y(left))) }
                return a
            }()
            let last = pts.last ?? .zero
            let per = m.perDay ?? m.avg
            let endLeft = m.month - m.spent - per * Double(m.left)
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: 0, y: H)); p.addLine(to: CGPoint(x: W, y: H)) }.stroke(Color.white.opacity(0.18), lineWidth: 0.75)
                Path { p in p.move(to: CGPoint(x: 0, y: y(m.month))); p.addLine(to: CGPoint(x: W, y: H)) }
                    .stroke(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 0.75, dash: [2, 4]))
                Path { p in p.addLines(pts) }.trim(from: 0, to: t)
                    .stroke(blue, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)).shadow(color: blue.opacity(0.8), radius: 5)
                Path { p in p.move(to: last); p.addLine(to: CGPoint(x: W, y: endLeft < 0 ? H : y(endLeft))) }.trim(from: 0, to: t)
                    .stroke(endLeft < 0 ? orange : blue.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                Circle().fill(.white).frame(width: 7, height: 7).shadow(color: .white, radius: 4).position(last)
                Text("今天").font(.system(size: 10.5)).foregroundStyle(PS.ink3).position(x: last.x, y: max(10, last.y - 14))
                Text("虚线：照这个速度").font(.system(size: 10.5)).foregroundStyle(PS.ink3).position(x: W - 50, y: 8)
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.2)) { t = 1 } }
    }
}

// MARK: ESFJ 拼单团长

struct GroupOrderView: View {
    @State private var rows: [(String, String)] = [("我", "28"), ("室友 A", "22"), ("室友 B", "31")]
    @State private var cut = "10"
    @State private var fee = "4"
    @State private var copied = false

    var body: some View {
        let amts = rows.map { num($0.1) }
        let sum = amts.reduce(0, +)
        let pay = amts.map { a in sum > 0 ? a - num(cut) * a / sum + num(fee) / Double(max(1, rows.count)) : 0 }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Cap(t: "每人点了多少（原价）")
                ForEach(rows.indices, id: \.self) { i in
                    HStack(spacing: 8) {
                        GlassField(ph: "名字", text: Binding(get: { rows[i].0 }, set: { rows[i].0 = $0 }), num: false).frame(width: 110)
                        GlassField(ph: "¥", text: Binding(get: { rows[i].1 }, set: { rows[i].1 = $0 }))
                        Text("付 ¥\(Fmt.yuan(pay[i]))").font(.system(size: 15, weight: .regular, design: .rounded)).foregroundStyle(blue).frame(width: 82, alignment: .trailing).monospacedDigit()
                    }
                }
                HStack(spacing: 10) {
                    Button { withAnimation { rows.append(("室友 \(rows.count)", "")) } } label: {
                        Label("加一个人", systemImage: "plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    }
                    if rows.count > 2 {
                        Button { withAnimation { _ = rows.popLast() } } label: { Label("去掉", systemImage: "minus").font(.system(size: 13)).foregroundStyle(PS.ink3) }
                    }
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) { Cap(t: "满减"); GlassField(ph: "0", text: $cut) }
                VStack(alignment: .leading, spacing: 6) { Cap(t: "配送费 + 包装"); GlassField(ph: "0", text: $fee) }
            }
            .padding(16).glassCard(cornerRadius: 22)
            Text("满减按每人点的多少分（点得多的减得多），配送费大家平分。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            TiButton(t: copied ? "已复制，发到群里吧" : "复制到群里") {
                let lines = rows.indices.map { "\(rows[$0].0)：¥\(Fmt.yuan(pay[$0]))" }
                UIPasteboard.general.string = "这单一共 ¥\(Fmt.yuan(sum - num(cut) + num(fee)))（满减 \(Fmt.yuan(num(cut)))，配送 \(Fmt.yuan(num(fee)))）\n" + lines.joined(separator: "\n")
                withAnimation { copied = true }
            }
            .sensoryFeedback(.success, trigger: copied)
        }
    }
}

// MARK: ISTP 任意商品比价

struct PriceCheckView: View {
    @State private var rows: [(String, String, String)] = [("即食鸡胸 100g", "6.5", "23"), ("鸡蛋 10 个", "12", "65"), ("蛋白粉 1 桶", "199", "1680")]

    var body: some View {
        let calc = rows.map { r -> (String, Double) in let p = num(r.1), g = num(r.2); return (r.0, p > 0 ? g / p : 0) }
        let best = calc.map(\.1).max() ?? 1
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 10) {
                HStack { Text("东西").frame(maxWidth: .infinity, alignment: .leading); Text("价钱 ¥").frame(width: 70); Text("蛋白 g").frame(width: 70) }
                    .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(PS.ink3)
                ForEach(rows.indices, id: \.self) { i in
                    HStack(spacing: 8) {
                        GlassField(ph: "名字", text: Binding(get: { rows[i].0 }, set: { rows[i].0 = $0 }), num: false)
                        GlassField(ph: "0", text: Binding(get: { rows[i].1 }, set: { rows[i].1 = $0 })).frame(width: 70)
                        GlassField(ph: "0", text: Binding(get: { rows[i].2 }, set: { rows[i].2 = $0 })).frame(width: 70)
                    }
                }
                Button { withAnimation { rows.append(("", "", "")) } } label: {
                    Label("再加一样", systemImage: "plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            VStack(alignment: .leading, spacing: 12) {
                Cap(t: "每 1 块钱能买多少克蛋白")
                ForEach(Array(calc.enumerated().sorted { $0.element.1 > $1.element.1 }), id: \.offset) { _, x in
                    if x.1 > 0 {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(x.0.isEmpty ? "（没写名字）" : x.0).font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
                                if x.1 == best { Text("最划算").font(.system(size: 11, weight: .semibold)).foregroundStyle(blue) }
                                Spacer()
                                Text("\(Fmt.one(x.1)) g / ¥").font(.system(size: 14, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                            }
                            GeometryReader { g in
                                Capsule().fill(Color.white.opacity(0.06))
                                    .overlay(alignment: .leading) {
                                        Capsule().fill(LinearGradient(colors: [blue.opacity(0.5), blue], startPoint: .leading, endPoint: .trailing))
                                            .frame(width: g.size.width * CGFloat(x.1 / max(0.01, best))).shadow(color: blue.opacity(0.7), radius: 4)
                                    }
                            }
                            .frame(height: 5)
                        }
                    }
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            .animation(.spring(response: 0.5, dampingFraction: 0.85), value: calc.map(\.1))
        }
    }
}

// MARK: ISFP 今日一味

struct OneTasteView: View {
    @Environment(AppModel.self) private var model
    @State private var foods: [Food] = []
    @AppStorage("fp.oneTaste.skip") private var skip = ""
    @State private var lit = false

    var body: some View {
        let list = foods.filter { $0.on && $0.p >= 4 && $0.price > 0 }
        let extra = skip == AppModel.today ? 7 : 0
        let seed = extra + 3
        VStack(spacing: 16) {
            if !list.isEmpty {
                let f = list[stableIndex(AppModel.today, extra, list.count)]
                VStack(spacing: 10) {
                    Text("今天就它了").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                    Text(f.n).font(.system(size: 34, weight: .light)).foregroundStyle(.white).multilineTextAlignment(.center)
                        .shadow(color: .white.opacity(lit ? 0.45 : 0), radius: 18)
                    HStack(spacing: 14) {
                        Text("蛋白 \(Fmt.one(f.p))g").foregroundStyle(PS.pro)
                        Text("\(Fmt.n(f.k)) 千卡").foregroundStyle(PS.kcal)
                        Text("¥\(Fmt.yuan(f.price))").foregroundStyle(blue)
                    }
                    .font(.system(size: 13, weight: .medium)).monospacedDigit()
                    Text(line(f, seed)).font(.system(size: 14)).foregroundStyle(PS.ink2).multilineTextAlignment(.center).padding(.top, 4)
                }
                .padding(.vertical, 34).padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
                .background {
                    Circle().fill(RadialGradient(colors: [Color.white.opacity(lit ? 0.12 : 0), .clear], center: .center, startRadius: 0, endRadius: 160))
                        .frame(width: 320, height: 320).blur(radius: 10)
                }
                .glassCard(cornerRadius: 30)
                .id(f.id)
                .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .opacity))
                if skip != AppModel.today {
                    Button { withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { skip = AppModel.today } } label: {
                        Text("今天不想吃这个，换一次").font(.system(size: 14, weight: .medium)).foregroundStyle(PS.ink2)
                    }
                } else {
                    Text("每天只换一次。少一点选择，多一点期待。").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                }
            }
        }
        .task {
            foods = (await model.foods())?.foods ?? []
            withAnimation(.easeOut(duration: 1.4).delay(0.3)) { lit = true }
        }
    }
    private func stableIndex(_ d: String, _ extra: Int, _ n: Int) -> Int {
        var x: UInt64 = 1469598103934665603
        for c in (d + "\(extra)").utf8 { x = (x ^ UInt64(c)) &* 1099511628211 }
        return Int(x % UInt64(max(1, n)))
    }
    private func line(_ f: Food, _ s: Int) -> String {
        let a = ["今天的风刚好适合它。", "简单的东西，认真吃就很好。", "给今天留一点小小的期待。", "不用想太多，就它吧。"]
        return a[stableIndex(f.id, s, a.count)]
    }
}

// MARK: ESTP 极限省钱挑战

struct SaveWeekView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @AppStorage("fp.saveWeek.goal") private var goal = 140.0
    @State private var days: [DayRecord] = []

    var body: some View {
        let wd = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
        let week = Array(days.suffix(wd + 1))
        let spent = week.reduce(0) { $0 + $1.e.cost }
        let okDays = week.filter { Days5.ok($0) }.count
        let per = goal / 7
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Cap(t: "这周目标")
                    Spacer()
                    RoundStep(plus: false) { goal = max(35, goal - 10) }
                    Text("¥\(Fmt.n(goal))").font(.system(size: 20, weight: .light, design: .rounded)).foregroundStyle(.white).frame(width: 70).monospacedDigit()
                    RoundStep(plus: true) { goal = min(700, goal + 10) }
                }
                HStack(alignment: .firstTextBaseline) {
                    LightNum(text: "¥" + Fmt.n(spent), size: 46)
                    Text("/ ¥\(Fmt.n(goal))").font(.system(size: 15)).foregroundStyle(PS.ink3)
                    Spacer()
                    Text("蛋白够 \(okDays) 天").font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.pro)
                }
                Text(spent <= per * Double(week.count) ? "照这个节奏，挑战能成。" : "有点超了，接下来几天选省钱版就能追回来。")
                    .font(.system(size: 13)).foregroundStyle(spent <= per * Double(week.count) ? PS.ink2 : orange)
            }
            .padding(18).glassCard(cornerRadius: 24)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<7, id: \.self) { i in
                    let r: DayRecord? = i < week.count ? week[i] : nil
                    let c = r?.e.cost ?? 0
                    VStack(spacing: 6) {
                        ZStack(alignment: .bottom) {
                            Capsule().fill(Color.white.opacity(0.05)).frame(width: 22, height: 110)
                            if r != nil {
                                Capsule().fill(LinearGradient(colors: [blue, blue.opacity(0.4)], startPoint: .top, endPoint: .bottom)).frame(width: 22, height: max(4, min(110, 110 * c / max(1, per * 1.6))))
                                    .shadow(color: blue.opacity(0.6), radius: 4)
                                    .overlay(alignment: .top) {
                                        if c > per { Circle().fill(orange).frame(width: 7, height: 7).shadow(color: orange, radius: 3).offset(y: -12) }
                                    }
                            }
                            Rectangle().fill(Color.white.opacity(0.35)).frame(width: 30, height: 0.75).offset(y: -110 / 1.6)
                        }
                        Circle().fill(r.map { Days5.ok($0) } == true ? PS.pro : Color.white.opacity(0.1)).frame(width: 6, height: 6)
                        Text(["一", "二", "三", "四", "五", "六", "日"][i]).font(.system(size: 11)).foregroundStyle(PS.ink3)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            Text("横线是每天 ¥\(Fmt.yuan(per))；红点是那天蛋白吃够了。挑战失败不记录，下周重新来。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .task { days = await Days5.load(model, 7) }
    }
}

// MARK: ESFP 省下的钱换奶茶

struct TeaFundView: View {
    let h: HomeVM
    @AppStorage("fp.teaFund.price") private var price = 15.0
    @State private var fill: CGFloat = 0

    var body: some View {
        let m = h.money
        let saved = max(0, (m?.avg ?? 0) * (m?.elapsed ?? 0) - (m?.spent ?? 0))
        let cups = Int(saved / max(1, price))
        let part = saved.truncatingRemainder(dividingBy: max(1, price)) / max(1, price)
        VStack(alignment: .leading, spacing: 12) {
            if let m, m.month > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    Cap(t: "这个月比计划省下")
                    LightNum(text: "¥" + Fmt.yuan(saved), size: 48)
                    Text(cups > 0 ? "够奖励自己 \(cups) 杯奶茶了，挑一杯少糖的吧" : saved > 0 ? "再省 ¥\(Fmt.yuan(price - saved)) 就够一杯" : "这个月还没省下来，没关系，开心最重要")
                        .font(.system(size: 14)).foregroundStyle(PS.ink2)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
                HStack(spacing: 14) {
                    ForEach(0..<max(3, min(6, cups + 1)), id: \.self) { i in
                        Cup(level: i < cups ? 1 : i == cups ? part : 0, show: fill)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .glassCard(cornerRadius: 22)
                HStack {
                    Cap(t: "一杯按")
                    Spacer()
                    RoundStep(plus: false) { price = max(5, price - 1) }
                    Text("¥\(Fmt.n(price))").font(.system(size: 18, weight: .light, design: .rounded)).frame(width: 52).monospacedDigit()
                    RoundStep(plus: true) { price = min(40, price + 1) }
                }
                .padding(16).glassCard(cornerRadius: 20)
            } else {
                Text("先设一下每月饭钱，才知道省了多少。").font(.system(size: 14)).foregroundStyle(PS.ink2).padding(16).glassCard(cornerRadius: 20)
            }
        }
        .onAppear { withAnimation(.spring(response: 1.2, dampingFraction: 0.8).delay(0.3)) { fill = 1 } }
    }
}

/// 一只玻璃杯，里面的钱蓝的光按比例升上来
private struct Cup: View {
    let level: Double
    let show: CGFloat
    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 4, style: .continuous)
        ZStack(alignment: .bottom) {
            shape.fill(Color.white.opacity(0.04))
            shape.fill(LinearGradient(colors: [blue.opacity(0.95), blue.opacity(0.45)], startPoint: .top, endPoint: .bottom))
                .frame(height: 62 * CGFloat(level) * show)
                .shadow(color: blue.opacity(0.8), radius: 8)
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        }
        .frame(width: 36, height: 62)
        .clipShape(shape)
        .overlay(alignment: .top) { Capsule().fill(Color.white.opacity(0.5)).frame(width: 2, height: 22).offset(x: 8, y: -16).rotationEffect(.degrees(8)) }
    }
}

// MARK: INTJ 约束下最便宜

struct CheapestView: View {
    @Environment(AppModel.self) private var model
    struct VM: Decodable, Sendable {
        struct Cur: Decodable, Sendable { var cash: Double, p: Double, kcal: Double }
        var best: PlanDay
        var cur: Cur
        var protein: Double
    }
    struct PlanDay: Decodable, Sendable { var meals: [PlanMeal]; var kcal: Double; var p: Double; var cash: Double }
    @State private var vm: VM?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let v = vm {
                HStack(spacing: 10) {
                    col("现在的计划", v.cur.cash, v.cur.p, hi: false)
                    col("最便宜", v.best.cash, v.best.p, hi: true)
                }
                let save = v.cur.cash - v.best.cash
                Text(save > 0.5 ? "蛋白目标 \(Fmt.n(v.protein))g 照样够，今天最多能少花 ¥\(Fmt.yuan(save))。" : "现在的计划已经接近最便宜了。")
                    .font(.system(size: 14)).foregroundStyle(PS.ink2)
                VStack(alignment: .leading, spacing: 10) {
                    Cap(t: "最便宜的一天")
                    ForEach(v.best.meals) { m in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(m.name).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(.white).frame(width: 40, alignment: .leading)
                            Text(m.items.map { "\($0.n) \($0.qtyText)\(unit6($0.u))" }.joined(separator: "、")).font(.system(size: 13)).foregroundStyle(PS.ink2)
                            Spacer(minLength: 4)
                            Text("¥\(Fmt.yuan(m.cash))").font(.system(size: 13, design: .rounded)).foregroundStyle(blue).monospacedDigit()
                        }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                Text("算法：已经吃了的不动，剩下几顿把预算压到最低试 3 次，挑蛋白够（≥95%）里最便宜的。柜子里已经买了的东西不再算钱，所以用得多的那天会很便宜。只看，不改你的计划。")
                    .font(.system(size: 12)).foregroundStyle(PS.ink3)
            } else {
                ProgressView().tint(.white).frame(maxWidth: .infinity).padding(.vertical, 40)
            }
            TiButton(t: busy ? "在算…" : "再算一次") { Task { await load() } }.disabled(busy)
        }
        .task { await load() }
    }
    private func load() async {
        busy = true; defer { busy = false }
        if let r = try? await model.engine.call("cheapest", [.raw(model.state), .str(AppModel.today)], as: StateWith<VM>.self) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { vm = r.v }
        }
    }
    private func col(_ t: String, _ c: Double, _ p: Double, hi: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Cap(t: t)
            LightNum(text: "¥" + Fmt.yuan(c), color: hi ? .white : PS.ink2, glow: hi ? blue : .clear, size: 34)
            Text("蛋白 \(Fmt.n(p))g").font(.system(size: 12.5, weight: .medium)).foregroundStyle(PS.pro)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 22, tint: hi ? blue.opacity(0.08) : nil)
    }
}

// MARK: INFJ 每月一个小改变

struct MonthHabitView: View {
    private var month: String { String(AppModel.today.prefix(7)) }
    @State private var text = ""
    @State private var marks: Set<String> = []
    private let ideas = ["早饭加一个蛋", "晚上 9 点后不喝奶茶", "每顿先吃蔬菜", "每天喝够水", "吃饭不看手机"]

    var body: some View {
        let d0 = Days5.date(month + "-01") ?? Date()
        let n = Calendar.current.range(of: .day, in: .month, for: d0)?.count ?? 30
        let today = AppModel.today
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Cap(t: "这个月只改这一件事")
                TextField("比如：早饭加一个蛋", text: $text, axis: .vertical)
                    .font(.system(size: 22, weight: .light)).foregroundStyle(.white)
                    .onChange(of: text) { _, v in UserDefaults.standard.set(v, forKey: "fp.habit.\(month)") }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(ideas, id: \.self) { s in
                            Button { text = s } label: {
                                Text(s).font(.system(size: 12.5)).foregroundStyle(PS.ink2).padding(.horizontal, 10).frame(height: 30)
                                    .background(Capsule().fill(Color.white.opacity(0.06)))
                            }
                        }
                    }
                }
            }
            .padding(18).glassCard(cornerRadius: 24)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Cap(t: "做到的日子")
                    Spacer()
                    Text("\(marks.count) 天").font(.system(size: 15, weight: .light, design: .rounded)).foregroundStyle(.white)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                    ForEach(1...n, id: \.self) { i in
                        let d = month + String(format: "-%02d", i)
                        let on = marks.contains(d), fut = d > today
                        Button {
                            guard !fut else { return }
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { if on { marks.remove(d) } else { marks.insert(d) } }
                            UserDefaults.standard.set(Array(marks), forKey: "fp.habitDays.\(month)")
                        } label: {
                            Circle().fill(on ? Color.white : Color.white.opacity(fut ? 0.03 : 0.08))
                                .overlay(Text("\(i)").font(.system(size: 11, weight: on ? .semibold : .regular)).foregroundStyle(on ? .black : PS.ink3))
                                .overlay(Circle().strokeBorder(d == today ? Color.white.opacity(0.7) : .clear, lineWidth: 1))
                                .shadow(color: on ? .white.opacity(0.5) : .clear, radius: 5)
                                .frame(height: 34)
                        }
                        .buttonStyle(.press(0.9))
                    }
                }
                .sensoryFeedback(.selection, trigger: marks.count)
                Text("做不到也没关系，一个月里做到一半就已经在变好。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            .padding(16).glassCard(cornerRadius: 22)
        }
        .onAppear {
            text = UserDefaults.standard.string(forKey: "fp.habit.\(month)") ?? (LaunchArgs.has("-fpMBTI") ? "早饭加一个蛋" : "")
            marks = Set(UserDefaults.standard.stringArray(forKey: "fp.habitDays.\(month)") ?? (LaunchArgs.has("-fpMBTI") ? (1...12).filter { $0 % 4 != 0 }.map { month + String(format: "-%02d", $0) } : []))
        }
    }
}

// MARK: ENTJ 预算优化建议

struct BudgetTipView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var vals: [ValueItem] = []

    struct Tip: Identifiable { let id: String; let from: String; let to: String; let p: Double; let save: Double }

    var body: some View {
        let tips = make()
        let week = tips.reduce(0) { $0 + $1.save } * 7
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Cap(t: tips.isEmpty ? "今天的计划" : "照这几条换，一周大约能省")
                LightNum(text: tips.isEmpty ? "已经很省了" : "¥" + Fmt.n(week), size: tips.isEmpty ? 30 : 48)
                Text("蛋白不变，只换成每块钱蛋白更多的。").font(.system(size: 13)).foregroundStyle(PS.ink2)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            ForEach(Array(tips.enumerated()), id: \.element.id) { i, t in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(t.from).font(.system(size: 15, weight: .medium)).foregroundStyle(PS.ink2).strikethrough(color: PS.ink3)
                        Image(systemName: "arrow.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                        Text(t.to).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    }
                    Text("同样 \(Fmt.n(t.p))g 蛋白，每天少花 ¥\(Fmt.yuan(t.save))").font(.system(size: 13)).foregroundStyle(blue)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
                .appear(i + 1)
            }
            Text("按你食物库里打开的东西算；想换就在「换一个」里挑。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .task { vals = await model.values() }
    }

    private func make() -> [Tip] {
        guard !vals.isEmpty else { return [] }
        let best = vals.filter { $0.p >= 5 }.sorted { $0.gpy > $1.gpy }
        var out: [Tip] = []
        var seen = Set<String>()
        for m in h.meals { for it in m.items where it.cost > 0.5 && it.p >= 10 && !seen.contains(it.id) {
            seen.insert(it.id)
            let gpy = it.p / it.cost
            guard let alt = best.first(where: { $0.id != it.id && $0.gpy > gpy * 1.4 }) else { continue }
            let cost2 = it.p / alt.gpy
            if it.cost - cost2 >= 0.5 { out.append(Tip(id: it.id, from: it.n, to: alt.n, p: it.p, save: it.cost - cost2)) }
        } }
        return Array(out.sorted { $0.save > $1.save }.prefix(3))
    }
}

// MARK: ENFJ 温柔的提醒措辞

struct GentleWordsView: View {
    @State private var cat = 0
    @State private var copied: String?
    private let cats = ["提醒吃饭", "好久没记", "吃多了", "一起去吃"]
    private let words: [[String]] = [
        ["饭点到啦，先吃饭，事情吃完再做也来得及", "今天忙吗？忙也记得吃口热的", "我去食堂了，给你带点什么吗？"],
        ["好几天没见你记饭了，最近还好吗？", "不用补以前的，从今天这一顿开始就好", "想你啦，今天吃了什么好吃的？"],
        ["偶尔吃多一顿完全没关系，明天照常就好", "开心地吃了一顿，也是在照顾自己", "身体按一周算账，不按一顿"],
        ["中午一起去二食堂吗？", "今晚想吃点热乎的，一起吗？", "发现一家好吃又不贵的，带你去"],
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EdgeChips(items: cats, pick: $cat)
            ForEach(words[cat], id: \.self) { w in
                Button {
                    UIPasteboard.general.string = w
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { copied = w }
                } label: {
                    HStack(alignment: .top) {
                        Text(w).font(.system(size: 15.5)).foregroundStyle(.white).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Image(systemName: copied == w ? "checkmark" : "doc.on.doc").font(.system(size: 13, weight: .semibold)).foregroundStyle(copied == w ? PS.done : PS.ink3)
                    }
                    .padding(16).glassCard(cornerRadius: 20, interactive: true)
                }
                .buttonStyle(.press(0.97))
            }
            .id(cat)
            Text("都是不会让人有压力的话：不说「你又没…」，不提体重。点一下就复制，发给朋友。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .sensoryFeedback(.success, trigger: copied)
    }
}

// MARK: INTP 数据沙盒

struct SandboxView: View {
    let h: HomeVM
    @State private var month = 900.0
    @State private var spent = 400.0
    @State private var left = 16.0
    @State private var protein = 120.0
    @State private var gpy = 4.0

    var body: some View {
        let can = max(0, (month - min(spent, month)) / max(1, left))
        let need = protein / max(0.5, gpy)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                out("今天能花", "¥" + Fmt.yuan(can), blue)
                out("吃够蛋白要", "¥" + Fmt.yuan(need), need > can ? orange : PS.pro)
            }
            Text(need > can ? "钱不够买够蛋白：要么每块钱多买点蛋白（鸡蛋、豆制品），要么目标低一点。" : "钱够，多出来的 ¥\(Fmt.yuan(can - need)) 能花在主食、蔬菜上。")
                .font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 14) {
                slider("这个月饭钱", $month, 300...2000, 50, "¥")
                slider("已经花了", $spent, 0...2000, 10, "¥")
                slider("离发生活费", $left, 1...31, 1, "天")
                slider("蛋白目标", $protein, 40...200, 5, "g")
                slider("每块钱买到的蛋白", $gpy, 1...10, 0.5, "g")
            }
            .padding(16).glassCard(cornerRadius: 22)
            Button("换回我的真实数字") { reset() }.font(.system(size: 14, weight: .medium)).foregroundStyle(PS.ink2).frame(maxWidth: .infinity)
            Text("这里随便改，不会动你的真实记录。公式：今天能花 =（饭钱 − 已花）÷ 天数；吃够蛋白要 = 蛋白目标 ÷ 每块钱买到的蛋白。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .onAppear { reset() }
    }
    private func reset() {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
            if let m = h.money, m.month > 0 { month = m.month; spent = m.spent; left = m.left }
            protein = h.T.protein
            if h.planned.cost > 0 { gpy = min(10, max(1, (h.planned.p / h.planned.cost * 2).rounded() / 2)) }
        }
    }
    private func out(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Cap(t: t)
            Text(v).font(.system(size: 32, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().contentTransition(.numericText())
                .shadow(color: c.opacity(0.6), radius: 12)
            Capsule().fill(c).frame(width: 22, height: 3).shadow(color: c, radius: 4)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
    }
    private func slider(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double>, _ step: Double, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(t).font(.system(size: 13.5)).foregroundStyle(PS.ink2)
                Spacer()
                Text(unit == "¥" ? "¥\(Fmt.n(v.wrappedValue))" : "\(Fmt.one(v.wrappedValue)) \(unit)").font(.system(size: 14, design: .rounded)).foregroundStyle(.white).monospacedDigit()
            }
            Slider(value: v, in: r, step: step).tint(Color(hex: 0xc7c7cc))
        }
    }
}

// MARK: INFP 最小方案

struct TinyMealView: View {
    @Environment(AppModel.self) private var model
    @State private var pick: (String, String)?
    @State private var done = false
    private let fallback: [(String, String)] = [("一盒牛奶", "温一下再喝，胃会舒服一点"), ("一根香蕉", "剥开就能吃"), ("一个鸡蛋", "有就吃，没有也没关系"), ("一杯热豆浆", "暖暖的就好")]

    var body: some View {
        VStack(spacing: 18) {
            if let p = pick {
                VStack(spacing: 12) {
                    Text("现在只要").font(.system(size: 14)).foregroundStyle(PS.ink2)
                    Text(p.0).font(.system(size: 36, weight: .light)).foregroundStyle(.white)
                        .shadow(color: .white.opacity(0.35), radius: 16)
                    Text(p.1).font(.system(size: 14)).foregroundStyle(PS.ink2)
                }
                .padding(.vertical, 40).frame(maxWidth: .infinity)
                .glassCard(cornerRadius: 30)
                if done {
                    Text("很好。今天就算做到了。").font(.system(size: 15)).foregroundStyle(.white).transition(.opacity)
                } else {
                    TiButton(t: "吃了") { withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { done = true } }
                }
                Text("不想吃饭的时候，不用吃一整顿。吃一点点，也是在照顾自己。").font(.system(size: 12.5)).foregroundStyle(PS.ink3).multilineTextAlignment(.center)
            }
        }
        .sensoryFeedback(.success, trigger: done)
        .task {
            // 柜子里有现成的就先用柜子里的（不另花钱）
            let st = (await model.stock())?.items ?? []
            let easy = ["milk": "柜子里就有，温一下再喝", "egg": "柜子里就有一个", "soymilk": "柜子里就有", "banana": "剥开就能吃", "yogurt": "柜子里就有，直接吃", "bread": "柜子里就有"]
            if let s = st.first(where: { easy[$0.id] != nil && $0.left >= 1 }) {
                pick = ("一\(unit6(s.u))\(s.n)", easy[s.id] ?? "")
            } else {
                pick = fallback[Calendar.current.component(.day, from: Date()) % fallback.count]
            }
        }
    }
}

// MARK: ENTP 头脑风暴菜单

struct BrainstormView: View {
    @Environment(AppModel.self) private var model
    @State private var foods: [Food] = []
    @State private var seed = 0
    @State private var kept: Set<Int> = []

    var body: some View {
        let ideas = make()
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(ideas.enumerated()), id: \.offset) { i, x in
                Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { if kept.contains(i) { kept.remove(i) } else { kept.insert(i) } } } label: {
                    HStack(spacing: 12) {
                        Text("\(i + 1)").font(.system(size: 13, weight: .light, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 20)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(x.0.map(\.n).joined(separator: " + ")).font(.system(size: 14.5, weight: .medium)).foregroundStyle(.white).multilineTextAlignment(.leading)
                            HStack(spacing: 10) {
                                Text("蛋白 \(Fmt.n(x.1))g").foregroundStyle(PS.pro)
                                Text("¥\(Fmt.yuan(x.2))").foregroundStyle(blue)
                            }
                            .font(.system(size: 12, weight: .medium)).monospacedDigit()
                        }
                        Spacer(minLength: 4)
                        Image(systemName: kept.contains(i) ? "star.fill" : "star").font(.system(size: 14)).foregroundStyle(kept.contains(i) ? PS.done : PS.ink3)
                    }
                    .padding(12).glassCard(cornerRadius: 18, interactive: true)
                }
                .buttonStyle(.press(0.97))
                .transition(.asymmetric(insertion: .offset(y: 14).combined(with: .opacity), removal: .opacity))
            }
            .id(seed)
            TiButton(t: "再来 10 个") { withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { seed += 1; kept = [] } }
            Text("从你食物库里随便拼 2–3 样，蛋白 20g 以上才算一个点子。点星星留着，截图发给自己。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .task { foods = ((await model.foods())?.foods ?? []).filter { $0.on && $0.price > 0 } }
    }
    private func make() -> [([Food], Double, Double)] {
        guard foods.count >= 3 else { return [] }
        var g = SeededGen(seed: UInt64(seed + 1) &* 2654435761 &+ UInt64(AppModel.today.count))
        var out: [([Food], Double, Double)] = []
        var tries = 0
        while out.count < 10 && tries < 400 {
            tries += 1
            let n = 2 + Int(g.next() % 2)
            var pick: [Food] = []
            while pick.count < n { let f = foods[Int(g.next() % UInt64(foods.count))]; if !pick.contains(where: { $0.id == f.id }) { pick.append(f) } }
            let p = pick.reduce(0) { $0 + $1.p }, c = pick.reduce(0) { $0 + $1.price }
            if p >= 20 && !out.contains(where: { Set($0.0.map(\.id)) == Set(pick.map(\.id)) }) { out.append((pick, p, c)) }
        }
        return out
    }
}

struct SeededGen {
    var s: UInt64
    init(seed: UInt64) { s = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
}

// MARK: ENFP 惊喜成就

struct SecretBadgesView: View {
    @Environment(AppModel.self) private var model
    @State private var days: [DayRecord] = []
    @State private var shown = false

    private struct B { let icon: String; let name: String; let how: String; let ok: Bool }

    var body: some View {
        let bs = badges()
        let got = bs.filter(\.ok).count
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                LightNum(text: "\(got)", unit: "/ \(bs.count) 个", glow: .white, size: 48)
                Spacer()
                Text("没点亮的，做到了才知道是什么").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            .padding(18).glassCard(cornerRadius: 24)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(bs.enumerated()), id: \.offset) { i, b in
                    VStack(spacing: 8) {
                        ZStack {
                            Circle().fill(b.ok ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xf2f2f7), Color(hex: 0x8e8e93)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Color.white.opacity(0.05)))
                            Circle().strokeBorder(Color.white.opacity(b.ok ? 0.8 : 0.1), lineWidth: 1)
                            Image(systemName: b.ok ? b.icon : "questionmark").font(.system(size: 20, weight: .medium)).foregroundStyle(b.ok ? Color.black.opacity(0.75) : PS.ink3)
                        }
                        .frame(width: 54, height: 54)
                        .shadow(color: b.ok ? .white.opacity(0.45) : .clear, radius: 10)
                        .rotation3DEffect(.degrees(shown ? 0 : 90), axis: (x: 0, y: 1, z: 0))
                        .animation(.spring(response: 0.6, dampingFraction: 0.7).delay(Double(i) * 0.06), value: shown)
                        Text(b.ok ? b.name : "？？？").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(b.ok ? .white : PS.ink3)
                        Text(b.ok ? b.how : "还没发现").font(.system(size: 11.5)).foregroundStyle(PS.ink3).multilineTextAlignment(.center).lineLimit(2)
                    }
                    .padding(14).frame(maxWidth: .infinity).glassCard(cornerRadius: 20)
                }
            }
        }
        .task { days = await Days5.load(model, 30); shown = true }
    }

    private func badges() -> [B] {
        let logged = days.filter(Days5.logged)
        let ok = days.filter(Days5.ok)
        var run = 0, best = 0
        for d in days { if Days5.logged(d) { run += 1; best = max(best, run) } else { run = 0 } }
        let cheapOk = ok.contains { $0.e.cost > 0 && $0.e.cost < 20 }
        let water = days.contains { ($0.x?.w ?? 0) >= ($0.x?.wg ?? 9999) && ($0.x?.wg ?? 0) > 0 }
        let weekend = logged.contains { ["六", "日"].contains(Days5.wd($0.d)) }
        return [
            B(icon: "sparkles", name: "第一口", how: "第一次记了一顿", ok: !logged.isEmpty),
            B(icon: "bolt.heart", name: "蛋白满格", how: "第一次一天吃够蛋白", ok: !ok.isEmpty),
            B(icon: "yensign", name: "精打细算", how: "花不到 ¥20 还吃够了蛋白", ok: cheapOk),
            B(icon: "drop", name: "水润的一天", how: "一天喝够了水", ok: water),
            B(icon: "sun.max", name: "周末也在", how: "周末也记了饭", ok: weekend),
            B(icon: "flame", name: "三连", how: "连着 3 天都记了", ok: best >= 3),
            B(icon: "calendar", name: "满一周", how: "连着 7 天都记了", ok: best >= 7),
            B(icon: "crown", name: "十全十美", how: "一个月里 10 天吃够蛋白", ok: ok.count >= 10),
        ]
    }
}
