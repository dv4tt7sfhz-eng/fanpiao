import SwiftUI

// MARK: - 6.9 钱的场景
//
// 饭票别人没有的核心：按生活费排饭。
// 今天能花 =（这个月饭钱 − 已经花的）÷ 离下次发生活费还有几天。早上三档按它的 75% / 100% / 130% 排；
// 花得快自动排省钱版，月底钱紧只排最便宜的；记了实际花多少，默认价钱慢慢靠近你常付的；柜子快吃完 / 快过期提醒。
// 钛与光：钱只用钱蓝的光，提醒只用橙色，卡片是玻璃。

enum MoneyWords {
    /// 6.35 暖色界面里钱是琥珀色
    static var blue: Color { Warm.tex ? Warm.money : Color(hex: 0x0a84ff) }
    static let warn = Color(hex: 0xff9f0a)

    /// 一句话说现在的钱是什么状态（没有要说的就是 nil）
    static func state(_ m: MoneyVM, auto: String) -> (String, Bool)? {
        if auto == "cheap" || (m.auto == "cheap" && auto.isEmpty && m.state == "tight") { return ("钱有点紧 · 今天只排了最便宜的", true) }
        if auto == "save" { return ("这个月花得有点快 · 今天自动排了省钱版", true) }
        switch m.state {
        case "tight": return ("钱有点紧 · 每天只剩 ¥\(Fmt.yuan(m.can))", true)
        case "fast": return ("这个月花得有点快 · 比平时多 \(Int(((m.pace ?? 1) - 1) * 100))%", true)
        case "spare": return ("月底还有富余 · 可以吃好一点", false)
        default: return nil
        }
    }

    static func md(_ s: String) -> String {
        let p = s.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? "\(p[1]) 月 \(p[2]) 日" : s
    }
}

// MARK: - 首页：今天能花（一条玻璃）

struct HSMoneyStrip: View {
    @Environment(AppModel.self) private var model
    @State private var peek: TomorrowPeekVM?
    @State private var ai = AIPlanner.shared
    @Environment(\.warmUI) private var warm
    /// 6.29 第 5 版：今天能花的数字做大（不铺卡）
    var big = false
    /// 6.26 暖色首页：钱是琥珀色
    private var mc: Color { warm ? Warm.money : MoneyWords.blue }

    var body: some View {
        if let h = model.home, let m = h.money {
            Button { model.route = .money } label: { row(h, m) }
                .buttonStyle(.press(0.97))
                .zoomSource(.money)
                .task(id: "\(model.hour >= 19.5)-\(AIPlanner.shared.rev)") {
                    // 晚上：把明天的饭先排好，这条上说一声
                    guard model.hour >= 19.5, m.month > 0 else { peek = nil; return }
                    try? await Task.sleep(for: .milliseconds(900))
                    peek = await model.tomorrowPeek()
                    // 6.33 晚上 8 点以后：让 AI 排明天
                    if peek?.ai != true { await model.aiAuto() }
                }
                .accessibilityLabel(m.month > 0 ? "今天能花 \(Fmt.yuan(m.can)) 元，已经花了 \(Fmt.yuan(h.eaten.cost)) 元" : "设每月饭钱")
        }
    }

    @ViewBuilder
    private func row(_ h: HomeVM, _ m: MoneyVM) -> some View {
        let spent = h.eaten.cost
        let frac = m.can > 0 ? spent / m.can : 0
        HStack(spacing: 13) {
            MoneyDial(frac: m.month > 0 ? frac : 0, size: big ? 54 : 40, line: big ? 4 : 3.4, color: warm ? Warm.money : nil)
            VStack(alignment: .leading, spacing: 3) {
                if m.month > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("今天能花").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                        HStack(alignment: .firstTextBaseline, spacing: 1) {
                            Text("¥").font(.system(size: big ? 20 : 14, weight: .regular, design: .rounded)).foregroundStyle(mc)
                            Text(Fmt.yuan(m.can)).font(.system(size: big ? 42 : 24, weight: .light, design: .rounded)).foregroundStyle(warm ? Warm.ink : .white)
                                .monospacedDigit().contentTransition(.numericText(value: m.can))
                        }
                        .shadow(color: mc.opacity(warm ? 0.35 : 0.55), radius: 10)
                    }
                    sub(h, m, spent)
                } else {
                    Text("设一下每月饭钱").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    if ai.busy != nil { busyLine } else { Text("就能算出每天能花多少，排饭按它来").font(.system(size: 12)).foregroundStyle(PS.ink3) }
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(PS.ink3)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardArt("card_budget", r: 22)
        .glassCard(cornerRadius: 22, interactive: true)
    }

    /// 6.33.2 AI 正在排：不另外占一行
    private var busyLine: some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.mini).tint(mc)
            Text(ai.busy == AppModel.today ? "AI 正在排今天剩下的饭…" : "AI 正在排明天的饭…").font(.system(size: 12, weight: .semibold)).foregroundStyle(mc)
        }
        .transition(.opacity)
    }

    @ViewBuilder
    private func sub(_ h: HomeVM, _ m: MoneyVM, _ spent: Double) -> some View {
        if ai.busy != nil {
            busyLine
        } else if let s = MoneyWords.state(m, auto: h.auto ?? ""), s.1 {
            HStack(spacing: 5) {
                Circle().fill(MoneyWords.warn).frame(width: 5, height: 5).shadow(color: MoneyWords.warn, radius: 3)
                Text(s.0).font(.system(size: 12, weight: .medium)).foregroundStyle(MoneyWords.warn.opacity(0.95)).lineLimit(1).minimumScaleFactor(0.85)
            }
        } else if let p = peek, model.hour >= 19.5 {
            Text("\(p.ai == true ? "AI 排好了明天的饭" : "明天的饭排好了") · ¥\(Fmt.yuan(p.cash)) · 蛋白 \(Fmt.n(p.p))g").font(.system(size: 12)).foregroundStyle(PS.ink2).lineLimit(1).minimumScaleFactor(0.85)
        } else {
            let left = max(0, m.can - spent)
            Text("已花 ¥\(Fmt.yuan(spent)) · 还能花 ¥\(Fmt.yuan(left)) · \(Int(m.left)) 天后发生活费")
                .font(.system(size: 12)).foregroundStyle(PS.ink2).lineLimit(1).minimumScaleFactor(0.8)
                .monospacedDigit()
        }
    }
}

/// 一圈钱蓝的光：今天能花的用了多少（超了右上角亮一颗橙色小点）
struct MoneyDial: View {
    let frac: Double
    var size: CGFloat = 40
    var line: CGFloat = 3.4
    var color: Color? = nil
    @State private var shown = 0.0
    var body: some View {
        let over = frac > 1.001
        // 环一直是钱蓝的光；超了只在右上角亮一颗橙色小点（大块橙色看起来像金色）
        let c = color ?? MoneyWords.blue
        ZStack {
            Circle().stroke(Color.white.opacity(0.08), lineWidth: line)
            Circle().trim(from: 0, to: max(0.001, min(1, shown)))
                .stroke(AngularGradient(colors: [c.opacity(0.55), c], center: .center), style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: c.opacity(0.8), radius: 4)
            Text("¥").font(.system(size: size * 0.36, weight: .light, design: .rounded)).foregroundStyle(c.opacity(0.95))
        }
        .frame(width: size, height: size)
        .overlay(alignment: .topTrailing) {
            if over { Circle().fill(MoneyWords.warn).frame(width: 6, height: 6).shadow(color: MoneyWords.warn, radius: 3).offset(x: 1, y: -1) }
        }
        .onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.2)) { shown = frac } }
        .onChange(of: frac) { _, v in withAnimation(.spring(response: 0.7, dampingFraction: 0.85)) { shown = v } }
    }
}

// MARK: - 钱的那一页

struct MoneySheet: View {
    @Environment(AppModel.self) private var model
    @State private var vm: MoneyPageVM?
    @State private var actual: Meal?
    @State private var editMonth = false
    @State private var peek: TomorrowPeekVM?
    @State private var heroShown = false

    var body: some View {
        SheetFrame(title: "饭钱") {
            if let vm, let h = model.home {
                if vm.money.month > 0 {
                    // 截图用：-fpMoneyPart 2 只看下半页
                    if LaunchArgs.value("-fpMoneyPart") != "2" {
                        hero(vm.money, h)
                        MoneyBars(m: vm.money, todaySpent: h.eaten.cost).appear(1)
                        formula(vm.money).appear(2)
                    }
                    paceCard(vm).appear(3)
                    todayCard(h).appear(4)
                    if !vm.learned.isEmpty { learnedCard(vm.learned).appear(5) }
                    if !vm.low.isEmpty { stockCard(vm.low).appear(6) }
                    tomorrowCard(vm).appear(7)
                    switches(vm).appear(8)
                    Button { editMonth = true } label: {
                        Label("改每月饭钱、发生活费的日子", systemImage: "slider.horizontal.3").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(PS.ink2).frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(.press(0.97))
                } else {
                    setup
                }
            } else {
                ProgressView().tint(.white).frame(maxWidth: .infinity).padding(.top, 80)
            }
        }
        .task { await load() }
        .task {
            // 截图用：-fpActual l 直接打开「实际花了多少」
            if let s = LaunchArgs.value("-fpActual") {
                try? await Task.sleep(for: .milliseconds(1800))
                actual = model.home?.meals.first { $0.slot == s }
            }
        }
        .sheet(item: $actual, onDismiss: { Task { await load() } }) { m in ActualCostSheet(meal: m) }
        .sheet(isPresented: $editMonth, onDismiss: { Task { await model.refresh(); await load() } }) { MonthEditSheet() }
    }

    private func load() async {
        let v = await model.moneyPage()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) { vm = v }
    }

    // 最上面：今天能花，大字、钱蓝的光
    private func hero(_ m: MoneyVM, _ h: HomeVM) -> some View {
        VStack(spacing: 6) {
            Text("今天能花").font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("¥").font(.system(size: 30, weight: .ultraLight, design: .rounded)).foregroundStyle(MoneyWords.blue)
                Text(Fmt.yuan(heroShown ? m.can : 0)).font(.system(size: 72, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                    .contentTransition(.numericText(value: heroShown ? m.can : 0))
            }
            .shadow(color: MoneyWords.blue.opacity(heroShown ? 0.6 : 0), radius: 22)
            .task { try? await Task.sleep(for: .milliseconds(450)); withAnimation(.spring(response: 1.1, dampingFraction: 0.9)) { heroShown = true } }
            .background {
                // 数字后面一团很淡的蓝光（光，不是色块）
                Ellipse().fill(RadialGradient(colors: [MoneyWords.blue.opacity(heroShown ? 0.22 : 0), .clear], center: .center, startRadius: 0, endRadius: 140))
                    .frame(width: 280, height: 140).blur(radius: 8)
            }
            Text(h.eaten.cost > 0 ? "已经花了 ¥\(Fmt.yuan(h.eaten.cost)) · 还能花 ¥\(Fmt.yuan(max(0, m.can - h.eaten.cost)))" : "今天还没花钱")
                .font(.system(size: 13)).foregroundStyle(PS.ink3).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8).padding(.bottom, 4)
    }

    // 怎么算出来的：一步一步写出来
    private func formula(_ m: MoneyVM) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("怎么算的").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            HStack(alignment: .center, spacing: 6) {
                term("¥\(Fmt.n(m.month))", "这个月饭钱")
                op("−")
                term("¥\(Fmt.n(m.spent))", "今天以前花的")
                op("÷")
                term("\(Int(m.left)) 天", "到发生活费")
                op("=")
                term("¥\(Fmt.yuan(m.can))", "每天", hi: true)
            }
            .frame(maxWidth: .infinity)
            Text("花多了，后面每天自动少一点；省下来的，后面每天多一点。\(MoneyWords.md(m.end)) 发生活费。")
                .font(.system(size: 12)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }
    private func term(_ v: String, _ l: String, hi: Bool = false) -> some View {
        VStack(spacing: 3) {
            Text(v).font(.system(size: 17, weight: hi ? .regular : .light, design: .rounded)).foregroundStyle(hi ? MoneyWords.blue : .white)
                .lineLimit(1).minimumScaleFactor(0.6).monospacedDigit()
            Text(l).font(.system(size: 10.5)).foregroundStyle(PS.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
    private func op(_ s: String) -> some View {
        Text(s).font(.system(size: 16, weight: .light)).foregroundStyle(PS.ink2).padding(.bottom, 14)
    }

    // 花得快不快、钱能撑到哪天、自动省钱
    private func paceCard(_ vm: MoneyPageVM) -> some View {
        let m = vm.money
        let st = MoneyWords.state(m, auto: model.home?.auto ?? "")
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(st?.1 == true ? MoneyWords.warn : MoneyWords.blue).frame(width: 7, height: 7)
                    .shadow(color: st?.1 == true ? MoneyWords.warn : MoneyWords.blue, radius: 4)
                Text(st?.0 ?? "花得刚刚好").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            }
            Text(paceLine(m)).font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 22)
    }
    private func paceLine(_ m: MoneyVM) -> String {
        let per = m.perDay ?? m.avg
        var s = "这个月平均每天花 ¥\(Fmt.yuan(per))，原本每天 ¥\(Fmt.yuan(m.avg))。"
        if let r = m.runout, !r.isEmpty { s += "照这个速度，钱会在 \(MoneyWords.md(r)) 花完，比发生活费早 \(max(1, daysBetween(r, m.end))) 天。" }
        else { s += "照这个速度，撑得到发生活费那天。" }
        if m.auto == "save" { s += "所以今天先排了省钱版（今天能花的 80%）。" }
        if m.auto == "cheap" { s += "所以今天只排最便宜的（今天能花的 70%），蛋白照样够。" }
        return s
    }
    private func daysBetween(_ a: String, _ b: String) -> Int {
        guard let x = StockWords.date(a), let y = StockWords.date(b) else { return 0 }
        return Int((y.timeIntervalSince(x) / 86400).rounded())
    }

    // 今天：吃了的几顿，每顿能改成实际花的
    private func todayCard(_ h: HomeVM) -> some View {
        let eaten = h.meals.filter { $0.items.contains(where: \.done) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("今天").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                Spacer()
                Text("全天按计划 ¥\(Fmt.yuan(h.planned.cost))").font(.system(size: 12)).foregroundStyle(PS.ink3).monospacedDigit()
            }
            if eaten.isEmpty {
                Text("吃了以后，这里能改成实际花了多少").font(.system(size: 13)).foregroundStyle(PS.ink3)
            }
            ForEach(eaten) { m in
                let cost = m.items.filter(\.done).reduce(0) { $0 + $1.cost }
                let real = m.items.contains { $0.done && $0.actual == true }
                Button { actual = m } label: {
                    HStack(spacing: 10) {
                        Text(m.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        Text(real ? "实际" : "按计划").font(.system(size: 11, weight: .medium)).foregroundStyle(real ? MoneyWords.blue : PS.ink3)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill((real ? MoneyWords.blue : Color.white).opacity(real ? 0.14 : 0.06)))
                        Spacer(minLength: 4)
                        Text("¥\(Fmt.yuan(cost))").font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                        Image(systemName: "pencil").font(.system(size: 12, weight: .semibold)).foregroundStyle(PS.ink3)
                    }
                    .padding(.vertical, 8).padding(.horizontal, 12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.04)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(0.97))
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    // 越用越准：哪几样的价钱按你记的改过
    private func learnedCard(_ list: [MoneyPageVM.Learned]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("价钱越用越准").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            Text("你记了实际花多少，默认价钱就往你常付的挪一点。记得越多越准。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            ForEach(list) { x in
                HStack(spacing: 8) {
                    Text(x.n).font(.system(size: 14, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                    Spacer(minLength: 4)
                    Text("¥\(Fmt.yuan(x.was))").font(.system(size: 13, design: .rounded)).foregroundStyle(PS.ink3).strikethrough(abs(x.was - x.now) >= 0.1, color: PS.ink3)
                    Image(systemName: "arrow.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(PS.ink3)
                    Text("¥\(Fmt.yuan(x.now))").font(.system(size: 15, weight: .regular, design: .rounded)).foregroundStyle(MoneyWords.blue)
                    Text("记了 \(Int(x.times)) 次").font(.system(size: 11)).foregroundStyle(PS.ink3).frame(width: 52, alignment: .trailing)
                }
                .monospacedDigit()
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    // 柜子：快吃完 / 快过期
    private func stockCard(_ low: [LowStock]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("柜子提醒").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            ForEach(low) { x in
                HStack(spacing: 10) {
                    Circle().fill(MoneyWords.warn).frame(width: 6, height: 6).shadow(color: MoneyWords.warn, radius: 3)
                    Text(x.n).font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
                    Spacer(minLength: 4)
                    Text(lowText(x)).font(.system(size: 12.5)).foregroundStyle(MoneyWords.warn.opacity(0.95))
                }
            }
            Text("快过期的，排饭时先用掉（柜子里的不另花钱）。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }
    private func lowText(_ x: LowStock) -> String {
        if let e = x.exp, e <= 3 { return StockWords.exp(e) }
        return x.days < 1 ? "吃完了 · 该补了" : "还够 \(Int(x.days)) 天 · 该补了"
    }

    // 明天
    private func tomorrowCard(_ vm: MoneyPageVM) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("明天").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                Spacer()
                if let t = peek ?? vm.tomorrow.map({ TomorrowPeekVM(d: $0.d, cash: $0.cash, p: $0.p, kcal: $0.kcal, meals: [], brunch: $0.brunch) }) {
                    Text("¥\(Fmt.yuan(t.cash)) · 蛋白 \(Fmt.n(t.p))g").font(.system(size: 13, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                }
            }
            if let p = peek {
                ForEach(p.meals) { m in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(m.slot == "l" && p.brunch ? "早午饭" : m.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).frame(width: 50, alignment: .leading)
                        Text(m.title.flatMap { $0.isEmpty ? nil : $0 } ?? m.items.joined(separator: "、")).font(.system(size: 13)).foregroundStyle(PS.ink2).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("¥\(Fmt.yuan(m.cash))").font(.system(size: 13, design: .rounded)).foregroundStyle(PS.ink2).monospacedDigit()
                    }
                }
            } else {
                Button {
                    Task { let v = await model.tomorrowPeek(); withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { peek = v } }
                } label: {
                    Text(vm.tomorrow == nil ? "先把明天的饭排好" : "看看明天吃什么").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(Capsule().fill(PS.done))
                }
                .buttonStyle(.press(0.97))
                Text("每天晚上饭票会自动把明天排好，周末早午饭合成一顿。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private func switches(_ vm: MoneyPageVM) -> some View {
        VStack(spacing: 4) {
            Toggle(isOn: Binding(get: { vm.autoSave }, set: { v in Task { await model.setPrefs(["autoSave": v]); await load() } })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("花得快时自动省钱").font(.system(size: 15, weight: .semibold))
                    Text("花得快时排省钱版；每天能花的不到原来 7 成时，只排最便宜的").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
            }
            Divider().overlay(Color.white.opacity(0.06)).padding(.vertical, 6)
            Toggle(isOn: Binding(get: { vm.brunch }, set: { v in Task { await model.setPrefs(["brunch": v]); await load() } })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("周末早午饭合一顿").font(.system(size: 15, weight: .semibold))
                    Text("周六、周日睡个懒觉，早饭不排，午饭多一点").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
            }
        }
        .tint(Color(hex: 0xaeaeb2))
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private var setup: some View {
        VStack(spacing: 14) {
            MoneyDial(frac: 0, size: 84, line: 5).padding(.top, 20)
            Text("一个月饭钱有多少？").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
            Text("填了以后，饭票每天算出「今天能花多少」，按它来排三顿；花多了后面自动省一点。")
                .font(.system(size: 14)).foregroundStyle(PS.ink2).multilineTextAlignment(.center)
            Button { editMonth = true } label: {
                Text("填每月饭钱").font(.system(size: 16, weight: .semibold)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: 50).background(Capsule().fill(PS.done))
            }
            .buttonStyle(.press(0.97))
        }
        .padding(20)
        .glassCard(cornerRadius: 26)
    }
}

/// 这个月每天花了多少：一根根蓝色的光柱；虚线是原本每天能花的；今天是一个空心的框（能花多少），里面亮的是已经花的
struct MoneyBars: View {
    let m: MoneyVM
    let todaySpent: Double
    @State private var grow = false

    var body: some View {
        let days = m.days ?? []
        let total = max(1, Int(m.total))
        let top = max(m.avg * 2, (days.map(\.cash).max() ?? 0) * 1.1, m.can * 1.1, 1)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("这个月每天").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                Spacer()
                Text("还剩 ¥\(Fmt.n(max(0, m.month - m.spent - todaySpent))) / ¥\(Fmt.n(m.month))").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3).monospacedDigit()
            }
            GeometryReader { g in
                let w = g.size.width, H = g.size.height
                let step = w / CGFloat(total)
                let bw = max(2, step * 0.56)
                let y = { (v: Double) -> CGFloat in H * CGFloat(min(1, v / top)) }
                ZStack(alignment: .bottomLeading) {
                    // 原本每天能花的那条线
                    Path { p in p.move(to: CGPoint(x: 0, y: H - y(m.avg))); p.addLine(to: CGPoint(x: w, y: H - y(m.avg))) }
                        .stroke(Color.white.opacity(0.22), style: StrokeStyle(lineWidth: 0.75, dash: [3, 4]))
                    ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                        let over = d.cash > m.avg * 1.25
                        Capsule()
                            .fill(LinearGradient(colors: [MoneyWords.blue, MoneyWords.blue.opacity(0.35)], startPoint: .top, endPoint: .bottom))
                            .frame(width: bw, height: grow ? max(2, y(d.cash)) : 2)
                            .shadow(color: MoneyWords.blue.opacity(0.6), radius: 3)
                            // 花多的那天：柱子还是钱蓝，顶上一颗橙色小光点提醒
                            .overlay(alignment: .top) {
                                if over { Circle().fill(MoneyWords.warn).frame(width: bw + 1, height: bw + 1).shadow(color: MoneyWords.warn, radius: 2).offset(y: -(bw + 3)) }
                            }
                            .offset(x: step * CGFloat(i) + (step - bw) / 2)
                            .animation(.spring(response: 0.7, dampingFraction: 0.8).delay(Double(i) * 0.015), value: grow)
                    }
                    // 今天：空心框 = 能花的，里面亮 = 已经花的
                    let ti = CGFloat(days.count)
                    ZStack(alignment: .bottom) {
                        Capsule().strokeBorder(MoneyWords.blue.opacity(0.8), lineWidth: 1)
                            .frame(width: bw + 2, height: max(6, y(m.can)))
                        Capsule().fill(Color.white)
                            .frame(width: max(1, bw - 2), height: grow ? min(max(0, y(todaySpent)), max(6, y(m.can)) - 2) : 0)
                            .shadow(color: .white.opacity(0.7), radius: 4)
                            .padding(.bottom, 1)
                    }
                    .offset(x: step * ti + (step - bw) / 2 - 1)
                    // 以后的日子：小点
                    ForEach(min(total, Int(ti) + 1)..<total, id: \.self) { i in
                        Circle().fill(Color.white.opacity(0.14)).frame(width: 2.5, height: 2.5)
                            .offset(x: step * CGFloat(i) + step / 2 - 1.25, y: -1)
                    }
                }
            }
            .frame(height: 96)
            HStack {
                Text(MoneyWords.md(m.start)).font(.system(size: 10.5)).foregroundStyle(PS.ink3)
                Spacer()
                Text("今天").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(MoneyWords.blue)
                Spacer()
                Text(MoneyWords.md(m.end) + " 发生活费").font(.system(size: 10.5)).foregroundStyle(PS.ink3)
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
        .task { try? await Task.sleep(for: .milliseconds(650)); grow = true }
    }
}

// MARK: - 这一顿实际花了多少

struct ActualCostSheet: View {
    let meal: Meal
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focus: Bool

    private var plan: Double { meal.items.filter(\.done).reduce(0) { $0 + $1.cost } }
    private var value: Double { Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("\(meal.name)实际花了多少？").font(.system(size: 20, weight: .semibold)).foregroundStyle(.white).padding(.top, 8)
                Text("按计划是 ¥\(Fmt.yuan(plan)) · \(meal.items.filter(\.done).map(\.n).prefix(3).joined(separator: "、"))")
                    .font(.system(size: 13)).foregroundStyle(PS.ink3).lineLimit(1).padding(.horizontal, 20)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("¥").font(.system(size: 30, weight: .ultraLight, design: .rounded)).foregroundStyle(MoneyWords.blue)
                    TextField(Fmt.yuan(plan), text: $text).keyboardType(.decimalPad).focused($focus)
                        .font(.system(size: 60, weight: .thin, design: .rounded)).foregroundStyle(.white)
                        .multilineTextAlignment(.center).fixedSize().monospacedDigit()
                }
                .shadow(color: MoneyWords.blue.opacity(0.5), radius: 18)
                HStack(spacing: 8) {
                    ForEach([-2.0, -1, 1, 2, 5], id: \.self) { d in
                        Button { text = Fmt.yuan(max(0, (value > 0 ? value : plan) + d)) } label: {
                            Text(d > 0 ? "+\(Int(d))" : "\(Int(d))").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white)
                                .frame(width: 52, height: 36).glassCard(cornerRadius: 18, interactive: true)
                        }
                        .buttonStyle(.press(0.92))
                    }
                }
                Text("点上面的数字直接输入 · 以后排饭按你常付的价钱算").font(.system(size: 12)).foregroundStyle(PS.ink3)
                Spacer(minLength: 0)
                Button {
                    let v = value > 0 || text == "0" ? value : plan
                    Task { await model.actualCost(meal.slot, v); dismiss() }
                } label: {
                    Text("记好了").font(.system(size: 17, weight: .semibold)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: 52).background(Capsule().fill(PS.done))
                }
                .buttonStyle(.press(0.97))
                .padding(.horizontal, 20).padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("取消") { dismiss() } } }
        }
        .presentationDetents([.medium])
        .presentationBackground(.ultraThinMaterial)
        .tint(PS.red)
        .onAppear { if !LaunchArgs.has("-fpActual") { focus = true } else { text = Fmt.yuan(plan + 1.5) } }
    }
}

/// 改每月饭钱、发生活费的日子
struct MonthEditSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var month = ""
    @State private var payday = 1

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("每月饭钱").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("¥").font(.system(size: 26, weight: .ultraLight, design: .rounded)).foregroundStyle(MoneyWords.blue)
                    TextField("900", text: $month).keyboardType(.numberPad)
                        .font(.system(size: 48, weight: .thin, design: .rounded)).foregroundStyle(.white)
                }
                .padding(.horizontal, 16).padding(.vertical, 6)
                .glassCard(cornerRadius: 20)
                Stepper(value: $payday, in: 1...28) {
                    Text("每月 \(payday) 号发生活费").font(.system(size: 16, weight: .medium))
                }
                .padding(16)
                .glassCard(cornerRadius: 20)
                Text("只算吃饭的钱。柜子里囤的东西，买的那天算一次，吃的时候不再算。").font(.system(size: 12)).foregroundStyle(PS.ink3)
                Spacer()
                Button {
                    Task { await model.setMonth(Double(month) ?? 0, payday: payday); dismiss() }
                } label: {
                    Text("好了").font(.system(size: 17, weight: .semibold)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: 52).background(Capsule().fill(PS.done))
                }
                .buttonStyle(.press(0.97))
            }
            .padding(20)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("饭钱").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("取消") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .tint(PS.red)
        .onAppear {
            let m = model.home?.money
            if let v = m?.month, v > 0 { month = Fmt.n(v) }
            payday = Int(m?.payday ?? 1)
        }
    }
}
