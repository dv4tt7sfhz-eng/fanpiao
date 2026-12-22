import SwiftUI
import TipKit

// MARK: - 5.4 每天的小事
//
// 喝水、咖啡因、补剂（蛋白粉一勺直接算进今天的蛋白）、管饭猫说一句、心情、习惯打卡、导出全部数据、第一次用时的提示。
// 数据都存在引擎的状态里（S.days[日期]），备份、恢复、导出都会带上。

extension AppModel {
    /// 现在几点（"14:05"），截图时按 -fpHour
    var hhmm: String {
        let h = hour
        var H = Int(h), M = Int(((h - Double(Int(h))) * 60).rounded())
        if M >= 60 { H += 1; M = 0 }
        return String(format: "%02d:%02d", H % 24, M)
    }

    private static func json(_ o: Any) -> String {
        guard JSONSerialization.isValidJSONObject(o), let d = try? JSONSerialization.data(withJSONObject: o) else { return "null" }
        return String(data: d, encoding: .utf8) ?? "null"
    }

    /// 喝了多少毫升（负数 = 撤销最后一次）
    func waterAdd(_ ml: Double) async {
        await homeCall("waterAdd", [.raw(state), .str(day), .num(ml), .str(hhmm)])
    }
    /// 记一杯含咖啡因的；food 不为空（拿铁、奶茶、可乐）就同时记到加餐里，热量也算上
    func cafAdd(_ n: String, mg: Double, food: String? = nil) async {
        await homeCall("cafAdd", [.raw(state), .str(day), .str(n), .num(mg), .str(hhmm), .str(food ?? ""), .str(food == nil ? "" : "s")])
    }
    func cafDel(_ i: Int) async { await homeCall("cafDel", [.raw(state), .str(day), .num(Double(i))]) }
    /// 蛋白粉：一勺直接算进今天的蛋白（负数 = 撤销一勺）
    func wheyAdd(_ q: Double) async { await homeCall("wheyAdd", [.raw(state), .str(day), .num(q)]) }
    func suppTick(_ id: String) async { await homeCall("suppTick", [.raw(state), .str(day), .str(id)]) }
    /// 今天的心情（0 = 清掉）
    func moodSet(_ v: Int, tags: [String]) async {
        await homeCall("moodSet", [.raw(state), .str(day), .num(Double(v)), .raw(Self.json(tags))])
    }
    func habitTick(_ id: String) async { await homeCall("habitTick", [.raw(state), .str(day), .str(id)]) }
    /// 喝水目标、杯子大小、咖啡因上限、几点睡、补剂清单、习惯清单
    func dailySet(_ p: [String: Any]) async {
        await homeCall("dailySet", [.raw(state), .str(day), .raw(Self.json(p))])
    }
    /// Apple 健康：今天手表上的活动千卡（nil = 不用，按平时活动量算）
    func setActive(_ kcal: Double?) async {
        await homeCall("setActive", [.raw(state), .str(Self.today), kcal.map { Engine.Arg.num($0) } ?? Engine.Arg.raw("null")])
    }
    /// 导出全部数据：一张表
    func exportCSV() -> String? { try? engine.callSync("exportCSV", [.raw(state)], as: String.self) }
}

// MARK: - 管饭猫说一句

enum CatTalk {
    struct Line: Hashable {
        let text: String
        /// 带一个小按钮：1 去「这周」记心情，2 喝一杯水
        var go: Int? = nil
        var goText: String = ""
    }

    /// 按现在的情况挑几句话（最要紧的放前面），点一下换下一句
    static func lines(_ d: DayPlan, hour: Double) -> [Line] {
        let h = d.h
        let nonum = h.nonum
        let next = d.focus?.name
        var out: [Line] = []
        let tone = Persona.tone
        // 5.6 F 型晚上第一句先说做得好的
        if Persona.goodFirst, hour >= 19 {
            let done = h.meals.filter { $0.items.contains(where: \.done) }.count
            if done > 0 { out.append(Line(text: "今天好好吃了 \(done) 顿，你把自己照顾得很好")) }
        }
        if d.focus == nil, !d.meals.isEmpty {
            out.append(Line(text: tone == .data ? "今天的计划全部完成。" : tone == .punchy ? "今天全部拿下！" : tone == .playful ? "今天的饭全吃完了，它们很满意" : "今天都吃完啦，辛苦了～"))
        }
        if let x = h.x {
            if x.caf.max > 0, x.caf.mg >= x.caf.max {
                out.append(Line(text: nonum ? "咖啡因今天喝到上限啦，后面换白水吧" : "咖啡因今天 \(Fmt.n(x.caf.mg)) 毫克，到上限啦，后面换白水吧"))
            } else if x.caf.late {
                out.append(Line(text: "过了 \(x.caf.cut) 还喝了咖啡因，今晚早点放下手机哦"))
            }
        }
        if d.proteinLeft > 0 {
            if h.eaten.p < 1 && hour < 10.5 {
                out.append(Line(text: nonum ? "早呀～今天也好好吃饭，\(next ?? "早饭")先开个好头" : "早呀～今天要吃够 \(Fmt.n(h.T.protein))g 蛋白，\(next ?? "早饭")先开个好头"))
            } else if hour >= 14 && d.proteinFrac < 0.45 {
                out.append(Line(text: nonum ? "蛋白还差不少，\(next ?? "下一顿")多吃点肉蛋奶" : "蛋白质才 \(Fmt.n(h.eaten.p))g，还差 \(Fmt.n(d.proteinLeft))g，\(next ?? "下一顿")多吃点肉蛋奶"))
            } else if let next {
                let g = Fmt.n(d.proteinLeft)
                switch (tone, nonum) {
                case (.data, false): out.append(Line(text: "还差 \(g)g 蛋白：\(next)照计划吃 = 补齐"))
                case (.punchy, false): out.append(Line(text: "还差 \(g)g，\(next)拿下！"))
                case (.hot, false): out.append(Line(text: "冲呀！还差 \(g)g 蛋白，\(next)吃完就搞定～"))
                case (.playful, false): out.append(Line(text: "蛋白还差 \(g)g，它说它在\(next)里等你"))
                default: out.append(Line(text: nonum ? "\(next)照着吃，蛋白就差不多啦" : "还差 \(g)g 蛋白，\(next)照着吃就补上了"))
                }
            } else {
                out.append(Line(text: nonum ? "蛋白还差一点，冲一勺蛋白粉也行" : "还差 \(Fmt.n(d.proteinLeft))g 蛋白，冲一勺蛋白粉也行"))
            }
        } else {
            out.append(Line(text: tone == .data ? "蛋白已达标。" : tone == .punchy ? "蛋白达标，搞定！" : tone == .playful ? "蛋白吃够了，肌肉表示很满意" : "蛋白吃够啦，今天很棒～"))
        }
        if let x = h.x {
            let goal = max(1, x.water.goal)
            let should = goal * min(1, max(0, (hour - 8) / 14))
            if x.water.ml >= goal {
                out.append(Line(text: "水也喝够了，真乖～"))
            } else if x.water.ml + 300 < should {
                out.append(Line(text: nonum ? "今天水喝得有点少，起来接杯水吧" : "水才喝了 \(Fmt.n(x.water.ml)) 毫升，起来接杯水吧", go: 2, goText: "喝了一杯"))
            }
            if let k = x.act.kcal, k >= 300 {
                out.append(Line(text: nonum ? "今天动得挺多，记得多吃点主食补回来" : "今天动了 \(Fmt.n(k)) 千卡，记得多吃点主食补回来"))
            }
            if hour >= 19, x.mood == nil { out.append(Line(text: "今天心情怎么样？", go: 1, goText: "记一下")) }
        }
        if h.budget > 0, h.eaten.cost > h.budget + 0.5 { out.append(Line(text: "今天花得有点多，下一顿挑个省钱的吧")) }
        if out.isEmpty { out.append(Line(text: "饿了就看看下一顿吃什么～")) }
        // 6.1 INTP 冷笑话管饭猫：便签里插一句冷笑话（点一下换下一句时会轮到）
        if Perk.jokes.on { out.insert(Line(text: Fun.jokes[Fun.dayIndex(Fun.jokes.count)]), at: min(1, out.count)) }
        return out
    }
}

/// 说话的气泡：尾巴朝右，指着坐在卡片上的管饭猫
struct SpeechBubble: Shape {
    var radius: CGFloat = 14
    var tail: CGFloat = 7
    func path(in r: CGRect) -> Path {
        let x0 = r.minX, y0 = r.minY, x1 = r.maxX - tail, y1 = r.maxY
        let rr = max(4, min(radius, r.height / 2 - 8))
        let ty = (y0 + y1) / 2
        var p = Path()
        p.move(to: CGPoint(x: x0 + rr, y: y0))
        p.addLine(to: CGPoint(x: x1 - rr, y: y0))
        p.addQuadCurve(to: CGPoint(x: x1, y: y0 + rr), control: CGPoint(x: x1, y: y0))
        p.addLine(to: CGPoint(x: x1, y: max(y0 + rr, ty - 6)))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: ty + 2), control: CGPoint(x: x1 + tail * 0.35, y: ty - 1))
        p.addQuadCurve(to: CGPoint(x: x1, y: min(y1 - rr, ty + 6)), control: CGPoint(x: x1 + tail * 0.25, y: ty + 5))
        p.addLine(to: CGPoint(x: x1, y: y1 - rr))
        p.addQuadCurve(to: CGPoint(x: x1 - rr, y: y1), control: CGPoint(x: x1, y: y1))
        p.addLine(to: CGPoint(x: x0 + rr, y: y1))
        p.addQuadCurve(to: CGPoint(x: x0, y: y1 - rr), control: CGPoint(x: x0, y: y1))
        p.addLine(to: CGPoint(x: x0, y: y0 + rr))
        p.addQuadCurve(to: CGPoint(x: x0 + rr, y: y0), control: CGPoint(x: x0, y: y0))
        p.closeSubpath()
        return p
    }
}

/// 管饭猫说一句（首页顶上左边一栏，尾巴指着右边坐着的猫）。点一下换一句
struct CatLine: View {
    let lines: [CatTalk.Line]
    var act: (Int) -> Void
    @State private var i = 0

    var body: some View {
        let l = lines.isEmpty ? CatTalk.Line(text: "") : lines[i % lines.count]
        HStack(alignment: .center, spacing: 8) {
            Text(l.text)
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink)
                .lineLimit(2).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .id(l.text)
                .transition(.asymmetric(insertion: .offset(y: 8).combined(with: .opacity), removal: .offset(y: -8).combined(with: .opacity)))
            if let g = l.go {
                Button { act(g) } label: {
                    Text(l.goText).font(.system(size: 12.5, weight: .heavy)).foregroundStyle(Color.black)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 10).frame(height: 26)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(.press(0.9))
            }
        }
        .padding(.leading, 12).padding(.trailing, 18).padding(.vertical, 9)
        .background(SpeechBubble().fill(Color.white.opacity(0.085)))
        .overlay(SpeechBubble().stroke(Color.white.opacity(0.14), lineWidth: 0.8))
        .contentShape(Rectangle())
        .onTapGesture {
            CatTip().invalidate(reason: .actionPerformed)
            guard lines.count > 1 else { return }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { i += 1 }
        }
        .sensoryFeedback(.selection, trigger: i)
        .frame(maxWidth: 248, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("饭票说：\(l.text)")
        .accessibilityHint(lines.count > 1 ? "点一下换一句" : "")
    }
}

// MARK: - 首页：喝水、咖啡因、蛋白粉三个小方块

struct DrinksRow: View {
    let x: DailyVM
    let addWater: () -> Void
    let addWhey: () -> Void
    let open: (Int) -> Void

    /// 喝水：钛与光里用青色（和钱的蓝分开）
    static var blue: Color { Warm.tex ? Warm.water : Look.ti ? hx(0x64d2ff) : hx(0x6cb4ff) }
    static var brown: Color { Warm.tex ? Warm.caf : hx(0xe0a46a) }

    var body: some View {
        let s = x.supp
        HStack(spacing: 8) {
            tile(0, icon: "drop.fill", color: Self.blue, title: "喝水", value: x.water.ml, unit: "/ \(Fmt.n(x.water.goal)) 毫升",
                 frac: x.water.ml / max(1, x.water.goal), warn: false, plusLabel: "喝了一杯水", plus: addWater)
            tile(1, icon: "cup.and.saucer.fill", color: Self.brown, title: "咖啡因", value: x.caf.mg, unit: "/ \(Fmt.n(x.caf.max)) 毫克",
                 frac: x.caf.mg / max(1, x.caf.max), warn: x.caf.mg >= x.caf.max, plusLabel: "记一杯咖啡、奶茶", plus: { open(1) })
            if s.items.contains(where: \.protein) {
                tile(2, icon: "bolt.fill", color: PS.pro, title: "蛋白粉", value: s.whey,
                     unit: s.whey > 0 ? "勺 · 蛋白 +\(Fmt.n(s.whey * s.wheyP))g" : "勺 · 一勺 \(Fmt.n(s.wheyP))g",
                     frac: nil, warn: false, plusLabel: "喝了一勺蛋白粉", plus: addWhey)
            } else {
                let done = Double(s.items.filter(\.done).count)
                tile(2, icon: "pills.fill", color: PS.pro, title: "补剂", value: done, unit: "/ \(s.items.count) 样",
                     frac: s.items.isEmpty ? nil : done / Double(s.items.count), warn: false, plusLabel: "记补剂", plus: { open(2) })
            }
        }
        .sensoryFeedback(.increase, trigger: x.water.ml)
        .sensoryFeedback(.increase, trigger: s.whey)
        .sensoryFeedback(.increase, trigger: x.caf.mg)
    }

    private func tile(_ tab: Int, icon: String, color: Color, title: String, value: Double, unit: String,
                      frac: Double?, warn: Bool, plusLabel: String, plus: @escaping () -> Void) -> some View {
        Button { open(tab) } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundStyle(color)
                    Text(title).font(.system(size: 12.5, weight: .bold)).foregroundStyle(PS.ink2)
                }
                Text(Fmt.one(value))
                    .font(.system(size: 23, weight: .black)).foregroundStyle(warn ? PS.warn : PS.ink)
                    .contentTransition(.numericText(value: value))
                    .padding(.top, 2)
                Text(unit).font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                    .lineLimit(1).minimumScaleFactor(0.75)
                Group {
                    if let frac { Bar(frac: min(1, max(0, frac)), color: warn ? PS.warn : color, h: 5) } else { Color.clear.frame(height: 5) }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.top, 11).padding(.bottom, 12)
            .solidCard(18)
            .animation(.spring(response: 0.5, dampingFraction: 0.84), value: value)
        }
        .buttonStyle(.press(0.95))
        .zoomSource(id: Route.drinks(tab).id, radius: 18)
        .overlay(alignment: .topTrailing) {
            Button(action: plus) {
                Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.black)
                    .frame(width: 28, height: 28).background(color, in: Circle())
            }
            .buttonStyle(.press(0.82))
            .padding(8)
            .accessibilityLabel(plusLabel)
        }
    }
}

// MARK: - 喝的和补剂（首页小方块点开）

struct DrinksSheet: View {
    @Environment(AppModel.self) private var model
    @State var tab: Int
    @State private var custom = ""
    @State private var customMg = ""
    @State private var editing = false
    @State private var newSupp = ""
    @State private var sleepAt = Date()
    @State private var sleepReady = false
    @State private var tapped = 0

    /// 常见的含咖啡因饮料：每杯大约多少毫克（不同店差很多，可以自己填）；带食物 id 的热量也一起记上
    struct Drink: Hashable {
        let n: String; let mg: Double; let food: String?; let sub: String
        /// 小图：有食物 id 的用它自己的；美式、浓缩用咖啡那张；茶、红牛、预锻炼粉没有合适的图，用刻字的小木牌
        var art: String { food ?? (n == "美式" || n == "浓缩" ? "x_coffee" : "") }
    }
    struct Idea: Hashable { let id: String; let n: String; var auto: String = "" }
    static let drinks: [Drink] = [
        Drink(n: "美式", mg: 150, food: nil, sub: "中杯 · 约 150 毫克"), Drink(n: "拿铁", mg: 150, food: "o_latte", sub: "中杯 · 热量也记上"),
        Drink(n: "奶茶", mg: 100, food: "o_milktea", sub: "一杯 · 热量也记上"), Drink(n: "茶", mg: 40, food: nil, sub: "一杯 · 约 40 毫克"),
        Drink(n: "可乐", mg: 35, food: "o_cola", sub: "一罐 · 热量也记上"), Drink(n: "红牛", mg: 50, food: nil, sub: "一罐 · 约 50 毫克"),
        Drink(n: "浓缩", mg: 65, food: nil, sub: "一份 · 约 65 毫克"), Drink(n: "预锻炼粉", mg: 200, food: nil, sub: "一份 · 看包装")
    ]
    static let suppIdeas: [Idea] = [Idea(id: "whey", n: "蛋白粉"), Idea(id: "creatine", n: "肌酸"), Idea(id: "fishoil", n: "鱼油"), Idea(id: "vit", n: "维生素"),
                                    Idea(id: "vitd", n: "维生素 D"), Idea(id: "calcium", n: "钙片"), Idea(id: "iron", n: "铁"), Idea(id: "electrolyte", n: "电解质")]

    private var x: DailyVM? { model.home?.x }

    var body: some View {
        SheetFrame(title: "喝的和补剂", bg: "bg_drinks", tex: "tx_reeded") {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "水", height: 150)
            Picker("", selection: $tab) {
                Text("喝水").tag(0)
                Text("咖啡因").tag(1)
                Text("补剂").tag(2)
            }
            .pickerStyle(.segmented)
            if let x {
                switch tab {
                case 0: water(x.water)
                case 1: caffeine(x.caf)
                default: supps(x.supp)
                }
            } else {
                Text("先在「今天」排好今天的饭，这里就能记了。").font(.footnote).foregroundStyle(Palette.ink2)
            }
        }
        .sensoryFeedback(.increase, trigger: tapped)
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: tab)
        .onAppear {
            DrinkTip().invalidate(reason: .actionPerformed)
            if let s = x?.caf.sleep { sleepAt = Self.date(s) }
            Task { @MainActor in sleepReady = true }
        }
    }

    // ---------- 喝水 ----------

    @ViewBuilder
    private func water(_ w: WaterVM) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("今天喝了").font(.caption).foregroundStyle(Palette.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.n(w.ml)).font(.system(size: 44, weight: .black)).monospacedDigit()
                    .contentTransition(.numericText(value: w.ml))
                Text("/ \(Fmt.n(w.goal)) 毫升").font(.headline).foregroundStyle(Palette.ink2)
            }
            Bar(frac: min(1, w.ml / max(1, w.goal)), color: DrinksRow.blue, h: 10)
            Text(w.ml >= w.goal ? "今天的水喝够了" : "还差 \(Fmt.n(w.goal - w.ml)) 毫升，大约 \(Int(((w.goal - w.ml) / max(50, w.cup)).rounded(.up))) 杯")
                .font(.subheadline.weight(.semibold)).foregroundStyle(w.ml >= w.goal ? PS.pro : Palette.ink2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 22)
        .animation(Motion.quick, value: w.ml)

        HStack(spacing: 8) {
            addButton("一杯", "\(Fmt.n(w.cup)) 毫升", DrinksRow.blue) { addWater(w.cup) }
            addButton("一瓶", "550 毫升", DrinksRow.blue) { addWater(550) }
            addButton("几口", "100 毫升", DrinksRow.blue) { addWater(100) }
        }

        if !w.log.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(Array(w.log.enumerated()).reversed()), id: \.offset) { _, l in
                    HStack {
                        Text(l.t.isEmpty ? "—" : l.t).monospacedDigit().foregroundStyle(Palette.ink2)
                        Spacer()
                        Text("\(Fmt.n(l.ml)) 毫升").fontWeight(.semibold)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                }
            }
            .glassCard(cornerRadius: 18)
            Button { Task { await model.waterAdd(-1) } } label: {
                Label("撤销最后一次", systemImage: "arrow.uturn.backward").font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.ink2)
        }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("每天喝水目标").font(.subheadline.weight(.bold))
                Spacer()
                Stepper("\(Fmt.n(w.goal)) 毫升", value: Binding(get: { w.goal }, set: { v in Task { await model.dailySet(["water": v]) } }), in: 800...4000, step: 100)
                    .fixedSize()
            }
            Text("中国居民膳食指南（2022）建议：成年男性每天喝水 1700 毫升，女性 1500 毫升；练得多、天热要多喝一点。")
                .font(.caption).foregroundStyle(Palette.ink2)
            if !w.auto {
                Button("改回按指南") { Task { await model.dailySet(["water": 0]) } }
                    .font(.caption.weight(.semibold))
            }
            Divider().overlay(.white.opacity(0.08))
            HStack {
                Text("一杯是多少").font(.subheadline.weight(.bold))
                Spacer()
                Stepper("\(Fmt.n(w.cup)) 毫升", value: Binding(get: { w.cup }, set: { v in Task { await model.dailySet(["cup": v]) } }), in: 100...1000, step: 50)
                    .fixedSize()
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private func addWater(_ ml: Double) {
        tapped += 1
        Task { await model.waterAdd(ml) }
    }

    // ---------- 咖啡因 ----------

    @ViewBuilder
    private func caffeine(_ c: CafVM) -> some View {
        let over = c.mg >= c.max
        VStack(alignment: .leading, spacing: 6) {
            Text("今天的咖啡因").font(.caption).foregroundStyle(Palette.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.n(c.mg)).font(.system(size: 44, weight: .black)).monospacedDigit()
                    .foregroundStyle(over ? PS.warn : .white)
                    .contentTransition(.numericText(value: c.mg))
                Text("/ \(Fmt.n(c.max)) 毫克").font(.headline).foregroundStyle(Palette.ink2)
            }
            Bar(frac: min(1, c.mg / max(1, c.max)), color: over ? PS.warn : DrinksRow.brown, h: 10)
            Label("最好 \(c.cut) 前喝完（睡前 8 小时）", systemImage: "moon.zzz.fill")
                .font(.subheadline.weight(.semibold)).foregroundStyle(c.late ? PS.warn : Palette.ink2)
                .padding(.top, 2)
            if c.mg > 0 {
                Text("睡觉时体内大约还剩 \(Fmt.n(c.atBed)) 毫克（按半衰期 5 小时估）")
                    .font(.caption).foregroundStyle(Palette.ink3)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 22)
        .animation(Motion.quick, value: c.mg)

        Text("喝了什么？").font(.subheadline.weight(.bold))
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(Self.drinks, id: \.self) { d in
                Button {
                    tapped += 1
                    Task {
                        await model.cafAdd(d.n, mg: d.mg, food: d.food)
                        if d.food != nil { model.say("记上了：\(d.n)，热量也算进了加餐") }
                    }
                } label: {
                    HStack(spacing: 10) {
                        // 6.35 每种喝的前面放小图（没有专门图的用咖啡、可乐、奶茶那几张）
                        if Warm.tex { FoodThumb(id: d.art, name: d.n, size: 34) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(d.n).font(.system(size: 16, weight: .bold)).foregroundStyle(PS.ink)
                            Text(d.sub).font(.system(size: 11.5)).foregroundStyle(PS.ink2).lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.vertical, 11)
                    .solidCard(14)
                }
                .buttonStyle(.press(0.95))
            }
        }
        HStack(spacing: 8) {
            TextField("别的，比如 冷萃", text: $custom)
                .padding(.horizontal, 14).frame(height: 42).glassCapsule(interactive: false)
            TextField("毫克", text: $customMg).keyboardType(.numberPad)
                .frame(width: 64)
                .padding(.horizontal, 12).frame(height: 42).glassCapsule(interactive: false)
            Button("记上") {
                let mg = Double(customMg) ?? 0
                let n = custom.trimmingCharacters(in: .whitespaces)
                guard mg > 0 else { return }
                tapped += 1
                custom = ""; customMg = ""
                Task { await model.cafAdd(n.isEmpty ? "咖啡因" : n, mg: mg) }
            }
            .glassProminentButton()
            .disabled((Double(customMg) ?? 0) <= 0)
        }

        if !c.log.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(c.log.enumerated()), id: \.offset) { i, l in
                    HStack(spacing: 10) {
                        Text(l.t.isEmpty ? "—" : l.t).monospacedDigit().foregroundStyle(Palette.ink2)
                        Text(l.n).fontWeight(.semibold)
                        Spacer()
                        Text("\(Fmt.n(l.mg)) 毫克").foregroundStyle(Palette.ink2)
                        Button { Task { await model.cafDel(i) } } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(Palette.ink3)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("删掉这一杯")
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                }
            }
            .glassCard(cornerRadius: 18)
        }

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("每天上限").font(.subheadline.weight(.bold))
                Spacer()
                Stepper("\(Fmt.n(c.max)) 毫克", value: Binding(get: { c.max }, set: { v in Task { await model.dailySet(["cafMax": v]) } }), in: 100...600, step: 50)
                    .fixedSize()
            }
            DatePicker(selection: $sleepAt, displayedComponents: .hourAndMinute) {
                Text("一般几点睡").font(.subheadline.weight(.bold))
            }
            .onChange(of: sleepAt) { _, v in
                guard sleepReady else { return }
                let f = DateFormatter(); f.dateFormat = "HH:mm"; f.locale = Locale(identifier: "en_US_POSIX")
                Task { await model.dailySet(["sleep": f.string(from: v)]) }
            }
            Text("健康的成年人每天咖啡因最好不超过 400 毫克（美国 FDA 的建议）。每杯的数字是大概的，不同店、不同杯差很多，可以自己填。睡前 8 小时以后再喝，容易睡不好。")
                .font(.caption).foregroundStyle(Palette.ink2)
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    static func date(_ hm: String) -> Date {
        let p = hm.split(separator: ":").compactMap { Int($0) }
        var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        c.hour = p.first ?? 23; c.minute = p.count > 1 ? p[1] : 30
        return Calendar.current.date(from: c) ?? Date()
    }

    // ---------- 补剂 ----------

    @ViewBuilder
    private func supps(_ s: SuppVM) -> some View {
        Text("每天吃的补剂，吃了打个勾；蛋白粉一勺直接算进今天的蛋白（记在加餐里）。")
            .font(.footnote).foregroundStyle(Palette.ink2)
        VStack(spacing: 0) {
            ForEach(s.items) { it in
                HStack(spacing: 12) {
                    if editing {
                        Button { saveSupps(s.items.filter { $0.id != it.id }) } label: {
                            Image(systemName: "minus.circle.fill").font(.system(size: 20)).foregroundStyle(PS.warn)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("从清单里去掉\(it.n)")
                    }
                    if it.protein {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(it.n).font(.system(size: 16, weight: .bold))
                            Text("一勺蛋白 \(Fmt.n(s.wheyP))g · 今天 \(Fmt.one(s.whey)) 勺").font(.caption).foregroundStyle(Palette.ink2)
                                .contentTransition(.numericText(value: s.whey))
                        }
                        Spacer()
                        if !editing {
                            Button { Task { await model.wheyAdd(-1) } } label: {
                                Image(systemName: "minus").font(.system(size: 14, weight: .heavy)).frame(width: 34, height: 34)
                                    .background(Color.white.opacity(0.08), in: Circle())
                            }
                            .buttonStyle(.press(0.85))
                            .disabled(s.whey <= 0)
                            .accessibilityLabel("少一勺")
                            Button { tapped += 1; Task { await model.wheyAdd(1) } } label: {
                                Image(systemName: "plus").font(.system(size: 14, weight: .heavy)).foregroundStyle(Color.black)
                                    .frame(width: 34, height: 34).background(PS.pro, in: Circle())
                            }
                            .buttonStyle(.press(0.85))
                            .accessibilityLabel("喝了一勺")
                        }
                    } else {
                        Button {
                            guard !editing else { return }
                            tapped += 1
                            Task { await model.suppTick(it.id) }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: it.done ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22)).foregroundStyle(it.done ? PS.pro : Palette.ink3)
                                    .contentTransition(.symbolEffect(.replace))
                                Text(it.n).font(.system(size: 16, weight: .bold))
                                Spacer()
                                if it.done { Text("今天吃了").font(.caption).foregroundStyle(PS.pro) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(0.97))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
            if s.items.isEmpty {
                Text("清单是空的，点下面「编辑清单」加几样").font(.footnote).foregroundStyle(Palette.ink2).padding(16)
            }
        }
        .glassCard(cornerRadius: 20)
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: s.items.map(\.id))

        Button(editing ? "好了" : "编辑清单") { withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { editing.toggle() } }
            .font(.subheadline.weight(.semibold))
        if editing {
            let have = Set(s.items.map(\.id))
            ChipFlow {
                ForEach(Self.suppIdeas.filter { !have.contains($0.id) }, id: \.self) { idea in
                    Button { saveSupps(s.items + [SuppItem(id: idea.id, n: idea.n, protein: idea.id == "whey", done: false)]) } label: {
                        Label(idea.n, systemImage: "plus").font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 12).frame(height: 32)
                            .background(Color.white.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.press(0.92))
                }
            }
            HStack(spacing: 8) {
                TextField("自己加，比如 锌", text: $newSupp)
                    .padding(.horizontal, 14).frame(height: 42).glassCapsule(interactive: false)
                Button("加上") {
                    let n = newSupp.trimmingCharacters(in: .whitespaces)
                    guard !n.isEmpty else { return }
                    newSupp = ""
                    saveSupps(s.items + [SuppItem(id: "s" + String(Int(Date().timeIntervalSince1970), radix: 36), n: String(n.prefix(12)), protein: false, done: false)])
                }
                .glassProminentButton()
                .disabled(newSupp.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .transition(.opacity)
        }
        Text("补剂只是帮你记着吃了没有。吃什么、吃多少，最好问医生或营养师。").font(.caption).foregroundStyle(Palette.ink3)
    }

    private func saveSupps(_ items: [SuppItem]) {
        let list: [[String: Any]] = items.map { ["id": $0.id, "n": $0.n] }
        Task { await model.dailySet(["supps": list]) }
    }

    private func addButton(_ t: String, _ s: String, _ c: Color, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            VStack(spacing: 2) {
                Text("+ \(t)").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                Text(s).font(.system(size: 11.5)).foregroundStyle(Palette.ink2)
            }
            .frame(maxWidth: .infinity).frame(height: 58)
            .background {
                let s = RoundedRectangle(cornerRadius: 16, style: .continuous)
                if Warm.tex { WarmTexFill(name: "tx_reeded").brightness(0.05).clipShape(s) } else { s.fill(c.opacity(0.18)) }
            }
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(c.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.press(0.94))
    }
}

/// 自动换行的一排小胶囊
struct ChipFlow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > maxW { x = 0; y += rowH + spacing; rowH = 0 }
            x += s.width + spacing
            rowH = max(rowH, s.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}

// MARK: - 「这周」顶上：今天的心情、打卡

struct TodayCheckCard: View {
    @Environment(AppModel.self) private var model
    @State private var editHabits = false
    @Environment(\.warmUI) private var warm
    private var C: WarmInk { WarmInk(on: warm) }
    /// 选中的那颗光点：暖色页是琥珀灯，老页面是白光
    private var lamp: Color { warm ? Warm.amber : .white }
    static let faces = ["😫", "🙁", "😐", "🙂", "😄"]
    static let names = ["很差", "不太好", "一般", "不错", "很好"]
    static let tags = ["精神好", "有点累", "压力大", "没睡好", "练了", "不舒服"]

    var body: some View {
        if let h = model.home, let x = h.x {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("今天").font(.system(size: 20, weight: .heavy)).foregroundStyle(C.ink)
                    Spacer()
                    Text(x.mood.map { "心情\($0.n)" } ?? "今天心情怎么样？")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(C.ink2)
                        .contentTransition(.interpolate)
                }
                HStack(spacing: 8) {
                    ForEach(1...5, id: \.self) { v in
                        let on = x.mood?.v == v
                        Button {
                            Task { await model.moodSet(on ? 0 : v, tags: on ? [] : (x.mood?.tags ?? [])) }
                        } label: {
                            if Look.ti {
                                // 6.9.2 光点刻度：越往右越亮一点；选中的是满亮的白点 + 柔光，放大一下
                                VStack(spacing: 10) {
                                    Circle()
                                        .fill((on ? lamp : C.ink).opacity(on ? 1 : 0.18 + 0.05 * Double(v)))
                                        .frame(width: on ? 15 : 11, height: on ? 15 : 11)
                                        .shadow(color: lamp.opacity(on ? 0.85 : 0), radius: on ? 8 : 0)
                                        .frame(height: 22)
                                    Text(Self.names[v - 1]).font(.system(size: 11, weight: on ? .bold : .medium))
                                        .foregroundStyle(C.ink.opacity(on ? 1 : 0.62))
                                }
                                .frame(maxWidth: .infinity).frame(height: 58)
                                .contentShape(Rectangle())
                            } else {
                            VStack(spacing: 3) {
                                Text(Self.faces[v - 1]).font(.system(size: on ? 30 : 25))
                                Text(Self.names[v - 1]).font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(on ? C.ink : C.ink3)
                            }
                            .frame(maxWidth: .infinity).frame(height: 62)
                            .background(on ? Color.white.opacity(0.15) : Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? Color.white.opacity(0.3) : .clear, lineWidth: 1))
                            .opacity(x.mood == nil || on ? 1 : 0.55)
                            }
                        }
                        .buttonStyle(.press(0.9))
                        .accessibilityLabel("心情\(Self.names[v - 1])")
                    }
                }
                // 光点刻度底下那条细线
                .background(alignment: .top) {
                    if Look.ti { Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1).padding(.horizontal, 34).offset(y: 11) }
                }
                .sensoryFeedback(.selection, trigger: x.mood?.v)
                .animation(.spring(response: 0.38, dampingFraction: 0.7), value: x.mood?.v)
                if let m = x.mood {
                    ChipFlow {
                        ForEach(Self.tags, id: \.self) { t in
                            let on = m.tags.contains(t)
                            Button {
                                let next = on ? m.tags.filter { $0 != t } : m.tags + [t]
                                Task { await model.moodSet(m.v, tags: next) }
                            } label: {
                                Text(t).font(.system(size: 13, weight: on ? .bold : .medium))
                                    .foregroundStyle(on ? Color.black : C.ink)
                                    .padding(.horizontal, 12).frame(height: 30)
                                    .background(on ? (warm ? Warm.water : Color.white) : Color.white.opacity(0.07), in: Capsule())
                            }
                            .buttonStyle(.press(0.92))
                        }
                    }
                    .transition(.opacity.combined(with: .offset(y: -6)))
                }
                Rectangle().fill(C.line).frame(height: 1)
                HStack {
                    Text("打卡").font(.system(size: 15, weight: .heavy)).foregroundStyle(C.ink2)
                    Spacer()
                    Button("改一改") { editHabits = true }
                        .font(.system(size: 13, weight: .semibold))
                }
                VStack(spacing: 12) {
                    ForEach(x.habits) { hb in habitRow(hb, h: h, x: x) }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: x.habits.map(\.done))
            }
            .padding(16)
            .solidCard(22)
            .animation(.spring(response: 0.42, dampingFraction: 0.86), value: x.mood == nil)
            .sheet(isPresented: $editHabits) { HabitsSheet() }
        }
    }

    private func habitRow(_ hb: HabitVM, h: HomeVM, x: DailyVM) -> some View {
        Button {
            guard hb.auto.isEmpty else { return }
            Task { await model.habitTick(hb.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: hb.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 23)).foregroundStyle(hb.done ? C.done : C.ink3)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    Text(hb.n).font(.system(size: 16, weight: .bold)).foregroundStyle(C.ink)
                    Text(sub(hb, h: h, x: x)).font(.system(size: 12)).foregroundStyle(C.ink2)
                }
                Spacer(minLength: 8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(0.97))
        .sensoryFeedback(.success, trigger: hb.done) { old, new in !old && new }
    }

    private func sub(_ hb: HabitVM, h: HomeVM, x: DailyVM) -> String {
        switch hb.auto {
        case "water": return "自动打勾 · 喝了 \(Fmt.n(x.water.ml)) / \(Fmt.n(x.water.goal)) 毫升"
        case "protein": return "自动打勾 · 蛋白 \(Fmt.n(h.eaten.p)) / \(Fmt.n(h.T.protein))g"
        default: return hb.done ? "今天做到了" : "做到了点一下"
        }
    }
}

/// 改要打卡的事
struct HabitsSheet: View {
    @Environment(AppModel.self) private var model
    @State private var list: [HabitVM] = []
    @State private var name = ""
    static let ideas: [DrinksSheet.Idea] = [DrinksSheet.Idea(id: "water", n: "喝够水", auto: "water"), DrinksSheet.Idea(id: "protein", n: "吃够蛋白", auto: "protein"),
                                            DrinksSheet.Idea(id: "train", n: "练了"), DrinksSheet.Idea(id: "sleep", n: "早睡"), DrinksSheet.Idea(id: "breakfast", n: "吃早饭"),
                                            DrinksSheet.Idea(id: "notea", n: "不喝奶茶"), DrinksSheet.Idea(id: "steps", n: "走一万步"),
                                            DrinksSheet.Idea(id: "stretch", n: "拉伸"), DrinksSheet.Idea(id: "fruit", n: "吃水果")]

    var body: some View {
        SheetFrame(title: "要打卡的") {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "卡", height: 150)
            Text("「喝够水」「吃够蛋白」会自动打勾；别的每天做到了自己点一下。连着做到几天，旁边就写连续几天。")
                .font(.footnote).foregroundStyle(Palette.ink2)
            VStack(spacing: 0) {
                ForEach(list) { h in
                    HStack(spacing: 12) {
                        Text(h.n).font(.system(size: 16, weight: .bold))
                        if !h.auto.isEmpty {
                            Text("自动").font(.caption.weight(.semibold)).foregroundStyle(Palette.ink3)
                        }
                        Spacer()
                        Button {
                            list.removeAll { $0.id == h.id }
                            save()
                        } label: {
                            Image(systemName: "minus.circle.fill").font(.system(size: 20)).foregroundStyle(PS.warn)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("不打卡\(h.n)了")
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                }
                if list.isEmpty {
                    Text("还没有要打卡的，从下面挑几个").font(.footnote).foregroundStyle(Palette.ink2).padding(16)
                }
            }
            .glassCard(cornerRadius: 20)
            .animation(.spring(response: 0.4, dampingFraction: 0.86), value: list.map(\.id))

            Text("加一个").font(.subheadline.weight(.bold)).padding(.top, 4)
            let have = Set(list.map(\.id))
            ChipFlow {
                ForEach(Self.ideas.filter { !have.contains($0.id) }, id: \.self) { idea in
                    Button {
                        list.append(HabitVM(id: idea.id, n: idea.n, auto: idea.auto, done: false, streak: 0))
                        save()
                    } label: {
                        Label(idea.n, systemImage: "plus").font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 12).frame(height: 32)
                            .background(Color.white.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.press(0.92))
                }
            }
            HStack(spacing: 8) {
                TextField("自己写一个，比如 背单词", text: $name)
                    .padding(.horizontal, 14).frame(height: 42).glassCapsule(interactive: false)
                Button("加上") {
                    let n = name.trimmingCharacters(in: .whitespaces)
                    guard !n.isEmpty else { return }
                    name = ""
                    list.append(HabitVM(id: "h" + String(Int(Date().timeIntervalSince1970), radix: 36), n: String(n.prefix(12)), auto: "", done: false, streak: 0))
                    save()
                }
                .glassProminentButton()
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear { list = model.home?.x?.habits ?? [] }
    }

    private func save() {
        let out: [[String: Any]] = list.map { h in
            var d: [String: Any] = ["id": h.id, "n": h.n]
            if !h.auto.isEmpty { d["auto"] = h.auto }
            return d
        }
        Task { await model.dailySet(["habits": out]) }
    }
}

// MARK: - 导出全部数据

struct ExportSheet: View {
    @Environment(AppModel.self) private var model
    @State private var csv: URL?
    @State private var json: URL?

    var body: some View {
        SheetFrame(title: "导出全部数据") {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "CSV", height: 150)
            Text("把饭票里的数据导出来，用 Excel、WPS、Numbers 打开看，或者发给自己存着。")
                .font(.footnote).foregroundStyle(Palette.ink2)
            Text("现在有 \(Int(model.stats?.days ?? 0)) 天的记录").font(.subheadline.weight(.semibold))
            if let csv {
                ShareLink(item: csv) {
                    Label("导出成表格（CSV）", systemImage: "tablecells")
                        .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .glassCard(cornerRadius: 25, tint: hx(0xe5404a).opacity(0.5), interactive: true)
            }
            Text("每一天吃了什么、多少千卡和蛋白、花了多少钱，还有喝水、咖啡因、补剂、心情、打卡、体重，都在一张表里。")
                .font(.caption).foregroundStyle(Palette.ink2)
            if let json {
                ShareLink(item: json) {
                    Label("导出完整备份（JSON）", systemImage: "doc.badge.arrow.up")
                        .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .glassCard(cornerRadius: 25, interactive: true)
                .padding(.top, 6)
            }
            Text("完整备份能在「我的 → 备份和恢复」里恢复到另一台手机上。").font(.caption).foregroundStyle(Palette.ink2)
        }
        .task {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
            let d = f.string(from: Date())
            csv = Self.write(model.exportCSV() ?? "", "饭票数据-\(d).csv")
            json = Self.write(model.state, "饭票备份-\(d).json")
        }
    }

    static func write(_ s: String, _ name: String) -> URL? {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try s.write(to: u, atomically: true, encoding: .utf8); return u } catch { return nil }
    }
}

// MARK: - 第一次用时的提示（TipKit）

struct EatTip: Tip {
    var title: Text { Text("吃完点「吃了」") }
    var message: Text? { Text("这一顿就记上了，后面几顿会按今天还差多少自动调整。吃了别的，点「吃了别的」或底栏的「记一笔」。") }
    var image: Image? { Image(systemName: "checkmark.circle") }
}

struct DrinkTip: Tip {
    var title: Text { Text("喝了水、咖啡，点 + 就记上") }
    var message: Text? { Text("点方块能看今天喝了多少、改目标；蛋白粉一勺直接算进今天的蛋白。") }
    var image: Image? { Image(systemName: "drop.fill") }
}

struct CatTip: Tip {
    var title: Text { Text("饭票会提醒你") }
    var message: Text? { Text("它说的话点一下，换下一句。") }
    var image: Image? { Image(systemName: "pawprint.fill") }
}

enum FPTips {
    static func configure() {
        let d = UserDefaults.standard
        if LaunchArgs.has("-fpTips") || d.bool(forKey: "fp.resetTips") {
            try? Tips.resetDatastore()
            d.set(false, forKey: "fp.resetTips")
        }
        try? Tips.configure([.displayFrequency(.immediate)])
        // 截图时不弹提示（除非 -fpTips）
        if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-fp") }) && !LaunchArgs.has("-fpTips") {
            Tips.hideAllTipsForTesting()
        }
    }
}
