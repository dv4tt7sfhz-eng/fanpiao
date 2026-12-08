import SwiftUI
import TipKit

// MARK: - 5.5 首页五个方案（只做第一页，截图给用户挑）
//
// 用户：「分享今天」跑到首页上，还和「晚餐吃了吗」一起出现，没从第一性原理出发；要重新想首页，出 5 版，学 Msats，要高级，多用液态玻璃。
// 第一性原理：打开首页只回答三件事——①下一顿吃什么（吃完点一下）②今天还差多少蛋白 ③随手记喝的。
// 过了饭点的那一顿不再单独弹一张卡片，就在主卡片上问「吃了吗」；分享、心情、体重都不放首页。
// 截图用 -fpHomeV 1…5：1 小组件墙　2 一张饭票　3 今日小票　4 三个圆环　5 管饭猫陪你吃

/// 五个方案共用的数据
struct LabD {
    let h: HomeVM
    let d: DayPlan
    let hour: Double
    var x: DailyVM? { h.x }
    var f: DayPlan.M? { d.focus }
    /// 下一顿已经过了饭点（直接在主卡片上问「吃了吗」）
    var late: Bool { f.map { hour > $0.time + 1.5 } ?? false }
    var head: String {
        guard let f else { return "今天" }
        if late { return "过了饭点 · \(f.name)吃了吗？" }
        if abs(hour - f.time) < 1.5 { return "现在吃这个" }
        return "下一顿 · \(Fmt.one(f.time - hour)) 小时后"
    }
    /// 下一顿还没吃的几样加起来
    var left: Totals {
        var t = Totals()
        for it in f?.left ?? [] { t.kcal += it.kcal; t.p += it.p; t.cost += it.cost }
        return t
    }
    var canSpend: Double { max(0, h.budget - h.eaten.cost) }
    var lines: [CatTalk.Line] { CatTalk.lines(d, hour: hour) }
    /// 吃完这一顿，今天还差多少蛋白
    var pAfter: Double { max(0, d.proteinLeft - left.p) }
    var greet: String { hour < 10.5 ? "早上好" : hour < 14 ? "中午好" : hour < 18 ? "下午好" : "晚上好" }
    var waterFrac: Double { guard let x else { return 0 }; return min(1, x.water.ml / max(1, x.water.goal)) }
    var kcalFrac: Double { min(1, h.eaten.kcal / max(1, h.T.kcal)) }
}

/// 五个方案共用的操作
struct LabAct {
    var eat: (String) -> Void
    var other: (String) -> Void
    var change: (String) -> Void
    var more: (String) -> Void
    var water: () -> Void
    var whey: () -> Void
    var drinks: (Int) -> Void
    var week: () -> Void
}

struct HomeLab: View {
    let v: Int
    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui
    @State private var change: SlotPick?
    @State private var detail: SlotPick?
    @State private var pos = ScrollPosition(edge: .top)
    @State private var shown = false

    init(v: Int) { self.v = v }

    var body: some View {
        ScrollView {
            if let h = model.home, model.hasProfile {
                let L = LabD(h: h, d: DayPlan(h, hour: model.hour), hour: model.hour)
                Group {
                    switch v {
                    case 2: LabV2(L: L, act: act)
                    case 3: LabV3(L: L, act: act)
                    case 4: LabV4(L: L, act: act)
                    case 5: LabV5(L: L, act: act)
                    default: LabV1(L: L, act: act)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 40)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 22)
                .animation(.spring(response: 0.62, dampingFraction: 0.86), value: shown)
                .animation(.spring(response: 0.5, dampingFraction: 0.84), value: h)
            }
        }
        .scrollPosition($pos)
        .scrollIndicators(.hidden)
        .softEdges()
        .background(LabBG(v: v))
        .sheet(item: $change) { p in ChangeSheet.make(p.slot) }
        .sheet(item: $detail) { p in MealSheet.make(p.slot) }
        .task(id: model.home != nil) {
            guard model.home != nil, !shown else { return }
            try? await Task.sleep(for: .milliseconds(120))
            shown = true
        }
        .task {
            if let y = Double(LaunchArgs.value("-fpHomeScroll") ?? "") {
                try? await Task.sleep(for: .milliseconds(1800))
                withAnimation { pos.scrollTo(y: y) }
            }
        }
    }

    private var act: LabAct {
        LabAct(eat: { s in Task { await model.eatSlot(s) } },
               other: { s in ui.record = SlotPick(slot: s) },
               change: { s in change = SlotPick(slot: s) },
               more: { s in detail = SlotPick(slot: s) },
               water: { Task { await model.waterAdd(model.home?.x?.water.cup ?? 250) } },
               whey: { Task { await model.wheyAdd(1) } },
               drinks: { t in model.route = .drinks(t) },
               week: { ui.tab = 1 })
    }
}

// MARK: - 共用的小零件

extension Font {
    /// Msats 那种窄一点、很粗的数字
    static func num(_ size: CGFloat, _ w: Font.Weight = .heavy) -> Font { .system(size: size, weight: w).width(.condensed) }
}

extension View {
    /// 任意形状的液态玻璃（iOS 26），老系统退回磨砂
    @ViewBuilder
    func glassIn<S: Shape>(_ s: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            let g: Glass = tint.map { Glass.regular.tint($0) } ?? .regular
            self.glassEffect(interactive ? g.interactive() : g, in: s)
        } else {
            self.background {
                ZStack {
                    s.fill(.ultraThinMaterial)
                    if let tint { s.fill(tint.opacity(0.28)) }
                    s.stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                }
            }
        }
    }
}

/// 背景：黑底上几团很淡的颜色（液态玻璃要有东西折射才好看），每一版颜色不一样
struct LabBG: View {
    let v: Int
    var body: some View {
        let c: [Color] = {
            switch v {
            case 2: return [hx(0xe8434c), hx(0xffb04a), hx(0x7a2cff)]
            case 3: return [hx(0xd9a066), hx(0x3a6bff), hx(0xe8434c)]
            case 4: return [hx(0x58d68d), hx(0xe8434c), hx(0x3aa0ff)]
            case 5: return [hx(0xff8a3c), hx(0xe8434c), hx(0xffd27a)]
            default: return [hx(0xe8434c), hx(0xff9a3c), hx(0x5a3cff)]
            }
        }()
        ZStack {
            Color.black
            Circle().fill(c[0].opacity(0.42)).frame(width: 440, height: 440).blur(radius: 110).offset(x: -130, y: -330)
            Circle().fill(c[1].opacity(0.24)).frame(width: 360, height: 360).blur(radius: 110).offset(x: 170, y: -40)
            Circle().fill(c[2].opacity(0.2)).frame(width: 440, height: 440).blur(radius: 130).offset(x: -70, y: 400)
        }
        .ignoresSafeArea()
    }
}

/// 顶上一条（学 Msats）：玻璃分段「今天 · 这周」、日期、连续天数、管饭猫头像（像 Msats 右上角的 AI 按钮）
struct LabTop: View {
    let h: HomeVM
    let act: LabAct
    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                seg("今天", true) {}
                seg("这周", false) { act.week() }
            }
            .padding(4)
            .glassCapsule(interactive: false)
            Spacer(minLength: 0)
            if h.streak > 0 {
                Label("\(Fmt.n(h.streak)) 天", systemImage: "flame.fill")
                    .font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.red)
                    .padding(.horizontal, 12).frame(height: 40)
                    .glassCapsule(interactive: false)
            }
            Image("catAvatar").resizable().scaledToFill()
                .frame(width: 34, height: 34).clipShape(Circle())
                .padding(3)
                .overlay(Circle().strokeBorder(AngularGradient(colors: [PS.red, hx(0xffb27a), hx(0x8fb8e8), PS.red], center: .center), lineWidth: 2))
                .glassIn(Circle())
        }
    }
    private func seg(_ t: String, _ on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(t).font(.system(size: 14, weight: on ? .heavy : .semibold)).foregroundStyle(on ? Color.black : PS.ink2)
                .padding(.horizontal, 14).frame(height: 32)
                .background { if on { Capsule().fill(Color.white) } }
        }
        .buttonStyle(.press(0.94))
    }
}

/// 一圈发光的进度环
struct LabRing: View {
    let frac: Double
    var color: Color
    var line: CGFloat = 10
    var body: some View {
        let f = max(0.015, min(1, frac))
        ZStack {
            Circle().stroke(color.opacity(0.16), lineWidth: line)
            Circle().trim(from: 0, to: f)
                .stroke(AngularGradient(colors: [color.opacity(0.6), color], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * f)),
                        style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.55), radius: 6)
        }
        .animation(.spring(response: 0.8, dampingFraction: 0.84), value: frac)
    }
}

/// 半圆的表（喝水）
struct LabSemi: View {
    let frac: Double
    var color: Color
    var line: CGFloat = 10
    var body: some View {
        ZStack {
            Circle().trim(from: 0.5, to: 1).stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: line, lineCap: .round))
            Circle().trim(from: 0.5, to: 0.5 + 0.5 * max(0.02, min(1, frac)))
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .shadow(color: color.opacity(0.6), radius: 5)
        }
        .animation(.spring(response: 0.8, dampingFraction: 0.84), value: frac)
    }
}

/// 咖啡因的一天：6 点到 24 点，最佳饮用时间（到睡前 8 小时）是亮的，喝过的是小白点，月亮是几点睡
struct LabCafLine: View {
    let c: CafVM
    static func h(_ s: String) -> Double {
        let p = s.split(separator: ":").compactMap { Double($0) }
        guard p.count == 2 else { return 12 }
        let v = p[0] + p[1] / 60
        return v < 4 ? v + 24 : v
    }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let x: (Double) -> CGFloat = { t in CGFloat((min(24, max(6, t)) - 6) / 18) * w }
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.1)).frame(height: 8)
                Capsule().fill(LinearGradient(colors: [DrinksRow.brown.opacity(0.45), DrinksRow.brown], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, x(Self.h(c.cut))), height: 8)
                ForEach(Array(c.log.enumerated()), id: \.offset) { _, l in
                    Circle().fill(Color.white).frame(width: 10, height: 10)
                        .shadow(color: DrinksRow.brown, radius: 3)
                        .offset(x: x(Self.h(l.t)) - 5)
                }
                Image(systemName: "moon.fill").font(.system(size: 11)).foregroundStyle(PS.ink2)
                    .offset(x: min(w - 12, x(min(24, Self.h(c.sleep))) - 6), y: -15)
            }
            .frame(height: 30)
        }
        .frame(height: 30)
    }
}

/// 一条横线
struct HLine: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        return p
    }
}

/// 虚线
struct Dashes: View {
    var color: Color = Color.white.opacity(0.25)
    var body: some View {
        HLine().stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(color).frame(height: 1)
    }
}

/// 小票：下边是撕下来的锯齿
struct Zigzag: Shape {
    var tooth: CGFloat = 12
    var depth: CGFloat = 7
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - depth))
        let n = max(2, Int((r.width / tooth).rounded()))
        let step = r.width / CGFloat(n)
        for i in 0..<n {
            let x = r.maxX - step * CGFloat(i + 1)
            p.addLine(to: CGPoint(x: x + step / 2, y: r.maxY))
            p.addLine(to: CGPoint(x: x, y: r.maxY - depth))
        }
        p.closeSubpath()
        return p
    }
}

/// 饭票的票面：两边各有一个半圆缺口（撕开的地方），离下边 notchFromBottom
struct TicketShape: Shape {
    var radius: CGFloat = 28
    var notchFromBottom: CGFloat = 130
    var notchR: CGFloat = 13
    func path(in r: CGRect) -> Path {
        let ny = min(max(r.minY + radius + notchR, r.maxY - notchFromBottom), r.maxY - radius - notchR)
        let R = notchR
        var p = Path()
        p.move(to: CGPoint(x: r.minX + radius, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - radius, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + radius), control: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: ny - R))
        p.addQuadCurve(to: CGPoint(x: r.maxX - R, y: ny), control: CGPoint(x: r.maxX - R, y: ny - R))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: ny + R), control: CGPoint(x: r.maxX - R, y: ny + R))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        p.addQuadCurve(to: CGPoint(x: r.maxX - radius, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - radius), control: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: ny + R))
        p.addQuadCurve(to: CGPoint(x: r.minX + R, y: ny), control: CGPoint(x: r.minX + R, y: ny + R))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: ny - R), control: CGPoint(x: r.minX + R, y: ny - R))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + radius))
        p.addQuadCurve(to: CGPoint(x: r.minX + radius, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// 说话的气泡：尾巴朝上（现在没用上，留着）
struct BubbleUp: Shape {
    var radius: CGFloat = 28
    var tailX: CGFloat = 0.5
    var tail: CGFloat = 14
    func path(in r: CGRect) -> Path {
        let top = r.minY + tail
        let tx = r.minX + r.width * tailX
        var p = Path()
        p.move(to: CGPoint(x: r.minX + radius, y: top))
        p.addLine(to: CGPoint(x: tx - 14, y: top))
        p.addQuadCurve(to: CGPoint(x: tx, y: r.minY), control: CGPoint(x: tx - 4, y: top))
        p.addQuadCurve(to: CGPoint(x: tx + 14, y: top), control: CGPoint(x: tx + 4, y: top))
        p.addLine(to: CGPoint(x: r.maxX - radius, y: top))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: top + radius), control: CGPoint(x: r.maxX, y: top))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        p.addQuadCurve(to: CGPoint(x: r.maxX - radius, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - radius), control: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: top + radius))
        p.addQuadCurve(to: CGPoint(x: r.minX + radius, y: top), control: CGPoint(x: r.minX, y: top))
        p.closeSubpath()
        return p
    }
}

/// 一块玻璃小组件（学 Msats：左上角小图标 + 名字，右上角 +）
struct LabTile<C: View>: View {
    let icon: String
    let title: String
    let color: Color
    var plus: (() -> Void)? = nil
    var height: CGFloat = 172
    @ViewBuilder var content: C

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundStyle(color)
                Text(title).font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
                Spacer(minLength: 0)
            }
            .frame(height: 22)
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 26)
        .overlay(alignment: .topTrailing) {
            if let plus {
                Button(action: plus) {
                    Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.black)
                        .frame(width: 30, height: 30).background(color, in: Circle())
                }
                .buttonStyle(.press(0.85))
                .padding(10)
            }
        }
    }
}

/// 玻璃小胶囊：上面一行小字说是什么，下面一行是数（随手记喝的点右边的 +）
struct LabChip: View {
    let icon: String
    let color: Color
    let label: String
    let value: String
    var suffix: String = ""
    var plus = true
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(color)
                        Text(label).font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink2)
                    }
                    .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text(value).font(.num(19, .black)).foregroundStyle(.white)
                        if !suffix.isEmpty { Text(suffix).font(.num(11, .bold)).foregroundStyle(PS.ink3) }
                    }
                    .lineLimit(1).minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
                if plus {
                    Image(systemName: "plus").font(.system(size: 12, weight: .heavy)).foregroundStyle(Color.black)
                        .frame(width: 26, height: 26).background(color, in: Circle())
                }
            }
            .padding(.leading, 12).padding(.trailing, 8).frame(height: 56)
            .frame(maxWidth: .infinity)
            .glassCard(cornerRadius: 20, interactive: true)
        }
        .buttonStyle(.press(0.95))
    }
}

/// 管饭猫的便签（学 Msats 的 AI 便签：牛皮纸 + 一条胶带），点一下换一句
struct LabNote: View {
    let lines: [CatTalk.Line]
    var height: CGFloat = 172
    @State private var i = 0
    var body: some View {
        let t = lines.isEmpty ? "" : lines[i % lines.count].text
        VStack(alignment: .leading, spacing: 8) {
            Text(t).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(hx(0xfbeed8))
                .lineLimit(5).fixedSize(horizontal: false, vertical: true)
                .id(t)
                .transition(.opacity.combined(with: .offset(y: 6)))
            Spacer(minLength: 0)
            HStack {
                Text("—— 管饭猫").font(.system(size: 11.5, weight: .heavy)).foregroundStyle(hx(0xe0c39a))
                Spacer(minLength: 4)
                Label("换一条", systemImage: "arrow.triangle.2.circlepath").font(.system(size: 11, weight: .bold)).foregroundStyle(hx(0xe0c39a))
            }
        }
        .padding(16).padding(.top, 6)
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [hx(0x6a4526), hx(0x3d2513)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.22)).frame(width: 56, height: 18)
                .rotationEffect(.degrees(-3)).offset(y: -8)
        }
        .rotationEffect(.degrees(-1.2))
        .shadow(color: .black.opacity(0.45), radius: 10, y: 6)
        .contentShape(Rectangle())
        .onTapGesture {
            CatTip().invalidate(reason: .actionPerformed)
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { i += 1 }
        }
        .sensoryFeedback(.selection, trigger: i)
    }
}

/// 下一顿（玻璃大卡片，带饭票红）。过了饭点就直接问「吃了吗」
struct LabHero: View {
    let L: LabD
    let act: LabAct
    var compact = false
    var body: some View {
        if let f = L.f {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(L.head).font(.system(size: 13.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                    Spacer(minLength: 8)
                    if let m = PF.mode(f.meal.mode) {
                        Text(m).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 10).frame(height: 26)
                            .glassCapsule(interactive: false)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(f.name).font(.system(size: compact ? 28 : 34, weight: .black))
                    Text(PF.time(f.time)).font(.num(compact ? 19 : 23)).foregroundStyle(.white.opacity(0.75))
                }
                .padding(.top, 2)
                VStack(spacing: compact ? 8 : 11) {
                    ForEach(f.left.prefix(compact ? 3 : 4), id: \.rowID) { it in
                        HStack(alignment: .firstTextBaseline) {
                            Text(it.n).font(.system(size: compact ? 15.5 : 17, weight: .bold)).lineLimit(1)
                            Spacer(minLength: 8)
                            Text(PF.amount(it).0).font(.system(size: compact ? 14.5 : 16, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                        }
                    }
                }
                .padding(.top, compact ? 12 : 16)
                MealSums(s: L.left).padding(.top, compact ? 12 : 16)
                HStack(spacing: 10) {
                    Button { act.eat(f.id) } label: {
                        Label("吃了", systemImage: "checkmark")
                            .font(.system(size: 18, weight: .heavy)).foregroundStyle(hx(0x1a0608))
                            .frame(maxWidth: .infinity).frame(height: compact ? 48 : 54)
                            .background(Color.white, in: Capsule())
                    }
                    .buttonStyle(.press(0.95))
                    LabRound(icon: L.late ? "pencil" : "arrow.triangle.2.circlepath", size: compact ? 48 : 54) {
                        if L.late { act.other(f.id) } else { act.change(f.id) }
                    }
                    LabRound(icon: "ellipsis", size: compact ? 48 : 54) { act.more(f.id) }
                }
                .padding(.top, compact ? 14 : 18)
            }
            .foregroundStyle(.white)
            .padding(compact ? 18 : 20)
            .glassCard(cornerRadius: 32, tint: PS.red.opacity(0.55))
        } else {
            LabDone(L: L)
        }
    }
}

/// 玻璃圆按钮
struct LabRound: View {
    let icon: String
    var size: CGFloat = 52
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Image(systemName: icon).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                .frame(width: size, height: size)
                .glassIn(Circle(), interactive: true)
        }
        .buttonStyle(.press(0.9))
    }
}

/// 今天排的都吃完了（没有分享按钮，分享在「这周」里）
struct LabDone: View {
    let L: LabD
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("今天排的都记好了", systemImage: "checkmark.seal.fill").font(.system(size: 22, weight: .black)).foregroundStyle(.white)
            Text(L.d.proteinLeft > 0 ? "蛋白还差 \(Fmt.n(L.d.proteinLeft))g，睡前可以来杯牛奶" : "蛋白也够了，辛苦啦，明天见")
                .font(.system(size: 14.5, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
            MealSums(s: L.h.eaten).padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 30, tint: PS.pro.opacity(0.28))
    }
}

/// 今日小票（小）：吃过的打勾、正在等的那顿是红箭头；合计、今天还能花多少
struct LabReceiptMini: View {
    let L: LabD
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("饭票食堂 · 今日小票").font(.system(size: 13, weight: .heavy, design: .monospaced))
                Spacer()
                Text(String(L.h.date.suffix(5)).replacingOccurrences(of: "-", with: "/"))
                    .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(PS.ink3)
            }
            Dashes()
            ForEach(L.d.meals) { m in
                let cur = m.id == L.f?.id
                HStack(spacing: 8) {
                    Text(m.done ? "✓" : (cur ? "▸" : "·")).foregroundStyle(m.done ? PS.pro : (cur ? PS.red : PS.ink3)).frame(width: 12)
                    Text(m.name)
                    Text(PF.time(m.time)).foregroundStyle(PS.ink3)
                    Spacer()
                    Text("¥\(Fmt.yuan(m.done ? m.eaten.cost : m.meal.sum.cost))")
                }
                .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(m.done || cur ? Color.white : PS.ink3)
            }
            Dashes()
            HStack {
                Text("合计")
                Spacer()
                Text("¥\(Fmt.yuan(L.h.eaten.cost))")
            }
            .font(.system(size: 14, weight: .heavy, design: .monospaced))
            HStack {
                Text("今天还能花")
                Spacer()
                Text("¥\(Fmt.yuan(L.canSpend))").foregroundStyle(PS.pro)
            }
            .font(.system(size: 14, weight: .heavy, design: .monospaced))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 24)
        .background(Zigzag().fill(LinearGradient(colors: [hx(0x1d1d20), hx(0x121214)], startPoint: .top, endPoint: .bottom)))
        .overlay(Zigzag().stroke(Color.white.opacity(0.09), lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
    }
}

/// 蛋白粉罐子
struct LabJar: View {
    var fill: Double = 0.55
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.white.opacity(0.06)
            LinearGradient(colors: [PS.pro.opacity(0.95), PS.pro.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                .frame(height: 60 * max(0.08, min(1, fill)))
        }
        .frame(width: 50, height: 60)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.3), lineWidth: 1.2))
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.white.opacity(0.85)).frame(width: 56, height: 12).offset(y: -9)
        }
        .padding(.top, 9)
    }
}

/// 撕页日历（学 Msats）：几月、星期几、几号、连续记了几天
struct LabCalendar: View {
    let h: HomeVM
    var height: CGFloat = 172
    var body: some View {
        let p = h.date.split(separator: "-").compactMap { Int($0) }
        let month = p.count == 3 ? p[1] : 1
        let day = p.count == 3 ? p[2] : 1
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: [hx(0xf0505a), hx(0xc92f3b)], startPoint: .top, endPoint: .bottom)
                Text("\(month) 月").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white)
            }
            .frame(height: 32)
            VStack(spacing: 0) {
                Text(String(PF.date(h.date).suffix(2))).font(.system(size: 12, weight: .bold)).foregroundStyle(PS.red)
                Text("\(day)").font(.num(54, .black)).foregroundStyle(.white)
                Text("连续记了 \(Fmt.n(h.streak)) 天").font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 24)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .top) {
            HStack(spacing: 50) {
                Capsule().fill(Color.white.opacity(0.85)).frame(width: 8, height: 20)
                Capsule().fill(Color.white.opacity(0.85)).frame(width: 8, height: 20)
            }
            .offset(y: -7)
        }
    }
}

// MARK: - 方案 1：小组件墙（最像 Msats）

struct LabV1: View {
    let L: LabD
    let act: LabAct
    var body: some View {
        VStack(spacing: 12) {
            LabTop(h: L.h, act: act)
            LabHero(L: L, act: act)
                .padding(.top, 4)
            HStack(spacing: 12) {
                LabTile(icon: "bolt.fill", title: "蛋白", color: PS.pro) {
                    ZStack {
                        LabRing(frac: L.d.proteinFrac, color: PS.pro, line: 10)
                        VStack(spacing: -2) {
                            Text("还差").font(.system(size: 10, weight: .bold)).foregroundStyle(PS.ink2)
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text(Fmt.n(L.d.proteinLeft)).font(.num(28, .black))
                                    .contentTransition(.numericText(value: L.d.proteinLeft))
                                Text("g").font(.num(13, .bold)).foregroundStyle(PS.ink2)
                            }
                        }
                    }
                    .frame(width: 86, height: 86)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    Text("\(Fmt.n(L.h.eaten.p)) / \(Fmt.n(L.h.T.protein))g")
                        .font(.num(14, .bold)).foregroundStyle(PS.ink2)
                        .frame(maxWidth: .infinity).padding(.top, 8)
                }
                if let x = L.x {
                    LabTile(icon: "drop.fill", title: "喝水", color: DrinksRow.blue, plus: act.water) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(Fmt.n(x.water.ml)).font(.num(30, .black))
                                .contentTransition(.numericText(value: x.water.ml))
                            Text("/\(Fmt.n(x.water.goal))").font(.num(14, .bold)).foregroundStyle(PS.ink3)
                        }
                        .padding(.top, 4)
                        Text("毫升").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                        LabSemi(frac: L.waterFrac, color: DrinksRow.blue, line: 10)
                            .frame(width: 116, height: 116)
                            .frame(height: 62, alignment: .top)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }
                }
            }
            HStack(spacing: 12) {
                LabNote(lines: L.lines)
                if let x = L.x {
                    LabTile(icon: "cup.and.saucer.fill", title: "咖啡因", color: DrinksRow.brown, plus: { act.drinks(1) }) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(Fmt.n(x.caf.mg)).font(.num(30, .black)).foregroundStyle(x.caf.mg >= x.caf.max ? PS.warn : Color.white)
                                .contentTransition(.numericText(value: x.caf.mg))
                            Text("/\(Fmt.n(x.caf.max))").font(.num(14, .bold)).foregroundStyle(PS.ink3)
                        }
                        .padding(.top, 4)
                        Text("毫克").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                        LabCafLine(c: x.caf).padding(.top, 16)
                        Text("\(x.caf.cut) 前喝完").font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 2)
                    }
                }
            }
            .padding(.top, 2)
            LabReceiptMini(L: L).padding(.top, 4)
            HStack(spacing: 12) {
                if let x = L.x {
                    LabTile(icon: "bolt.heart.fill", title: "蛋白粉", color: PS.pro, plus: act.whey) {
                        HStack(alignment: .bottom, spacing: 12) {
                            LabJar(fill: x.supp.whey > 0 ? 0.35 : 0.75)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(Fmt.one(x.supp.whey)).font(.num(30, .black))
                                    .contentTransition(.numericText(value: x.supp.whey))
                                Text("勺 · 蛋白 +\(Fmt.n(x.supp.whey * x.supp.wheyP))g").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                            }
                        }
                        .padding(.top, 16)
                    }
                }
                LabCalendar(h: L.h)
            }
            .padding(.top, 4)
            Label("编辑首页", systemImage: "plus")
                .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                .padding(.horizontal, 18).frame(height: 44)
                .glassCapsule()
                .padding(.top, 6)
        }
    }
}

// MARK: - 方案 2：一张饭票（下一顿就是一张票，吃了就撕下票根；后面几顿的票叠在后面）

struct LabTicket: View {
    let L: LabD
    let act: LabAct
    private var stub: CGFloat { 132 }

    var body: some View {
        if let f = L.f {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("饭票 · \(f.name)").font(.system(size: 13, weight: .heavy))
                        Spacer()
                        Text("No.\(String(L.h.date.replacingOccurrences(of: "-", with: "").suffix(4)))\(f.id.uppercased())")
                            .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
                    }
                    Text(L.head).font(.system(size: 12.5, weight: .bold)).foregroundStyle(.white.opacity(0.72)).padding(.top, 14)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(PF.time(f.time)).font(.num(46, .black))
                        if let m = PF.mode(f.meal.mode) {
                            Text(m).font(.system(size: 15, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    VStack(spacing: 10) {
                        ForEach(f.left.prefix(4), id: \.rowID) { it in
                            HStack(alignment: .firstTextBaseline) {
                                Text(it.n).font(.system(size: 17, weight: .bold)).lineLimit(1)
                                Spacer(minLength: 8)
                                Text(PF.amount(it).0).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                            }
                        }
                    }
                    .padding(.top, 12)
                }
                .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 18)
                // 撕开的地方
                HLine().stroke(style: StrokeStyle(lineWidth: 1.4, dash: [6, 6])).foregroundStyle(Color.white.opacity(0.38))
                    .frame(height: 1).padding(.horizontal, 20)
                // 票根：多少钱、热量、蛋白，「吃了」就撕下来
                VStack(alignment: .leading, spacing: 14) {
                    MealSums(s: L.left)
                    HStack(spacing: 10) {
                        Button { act.eat(f.id) } label: {
                            Label("吃了 · 撕下票根", systemImage: "checkmark")
                                .font(.system(size: 17, weight: .heavy)).foregroundStyle(hx(0x1a0608))
                                .frame(maxWidth: .infinity).frame(height: 52)
                                .background(Color.white, in: Capsule())
                        }
                        .buttonStyle(.press(0.95))
                        LabRound(icon: "arrow.triangle.2.circlepath") { act.change(f.id) }
                        LabRound(icon: "pencil") { act.other(f.id) }
                    }
                }
                .padding(.horizontal, 20).padding(.top, 16)
                .frame(height: stub, alignment: .top)
            }
            .foregroundStyle(.white)
            .overlay(alignment: .top) {
                // 票面上一道烫金的亮边
                Capsule().fill(LinearGradient(colors: [hx(0xffd27a), hx(0xff8a90), hx(0xb48cff)], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 2).padding(.horizontal, 40).padding(.top, 1).opacity(0.7)
            }
            .glassIn(TicketShape(radius: 30, notchFromBottom: stub), tint: PS.red.opacity(0.55))
        } else {
            LabDone(L: L)
        }
    }
}

struct LabV2: View {
    let L: LabD
    let act: LabAct
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("饭票").font(.system(size: 34, weight: .black))
                    Text(PF.date(L.h.date)).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                }
                Spacer()
            }
            .foregroundStyle(.white)
            // 票夹：后面几顿的票从上面露出一截
            ZStack(alignment: .top) {
                ForEach(Array(Array(L.d.later.prefix(2).enumerated()).reversed()), id: \.offset) { i, m in
                    HStack(spacing: 8) {
                        Text("饭票 · \(m.name)").font(.system(size: 12.5, weight: .heavy))
                        Text(PF.time(m.time)).font(.num(13, .bold)).foregroundStyle(.white.opacity(0.55))
                        Spacer()
                    }
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 22).padding(.top, 5)
                    .frame(height: 140, alignment: .top)
                    .frame(maxWidth: .infinity)
                    .background {
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .fill(LinearGradient(colors: [hx(i == 0 ? 0x4a161c : 0x33100f), hx(0x1c0709)], startPoint: .top, endPoint: .bottom))
                            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.6))
                    }
                    .scaleEffect(1 - 0.05 * Double(i + 1), anchor: .top)
                    .offset(y: -22 * Double(i + 1))
                }
                LabTicket(L: L, act: act)
                    .modifier(CatSeat(on: L.f != nil))
            }
            .padding(.top, L.d.later.isEmpty ? 30 : 48)
            if let x = L.x {
                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        LabChip(icon: "bolt.fill", color: PS.pro, label: "还差蛋白", value: L.d.proteinLeft > 0 ? "\(Fmt.n(L.d.proteinLeft))g" : "够了", plus: false, tap: {})
                        LabChip(icon: "drop.fill", color: DrinksRow.blue, label: "喝水", value: Fmt.n(x.water.ml), suffix: "/\(Fmt.n(x.water.goal))", tap: act.water)
                        LabChip(icon: "cup.and.saucer.fill", color: DrinksRow.brown, label: "咖啡因", value: Fmt.n(x.caf.mg), suffix: "/\(Fmt.n(x.caf.max))", tap: { act.drinks(1) })
                    }
                }
            }
            HStack(spacing: 6) {
                Image(systemName: "yensign.circle.fill").foregroundStyle(hx(0xffd27a))
                Text("今天还能花 ¥\(Fmt.yuan(L.canSpend))")
                Spacer()
                if L.h.streak > 0 {
                    Image(systemName: "flame.fill").foregroundStyle(PS.red)
                    Text("连续 \(Fmt.n(L.h.streak)) 天")
                }
            }
            .font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink2)
            .padding(.horizontal, 4)
        }
    }
}

// MARK: - 方案 3：今日小票（一天就是一张小票：吃了的打勾，正要吃的那一行直接点「吃了」）

struct LabV3: View {
    let L: LabD
    let act: LabAct
    var body: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("今日小票").font(.system(size: 32, weight: .black))
                    Text(PF.date(L.h.date)).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: -2) {
                    Text(L.d.proteinLeft > 0 ? "\(Fmt.n(L.d.proteinLeft))g" : "够了").font(.num(30, .black)).foregroundStyle(PS.pro)
                    Text("还差蛋白").font(.system(size: 11, weight: .bold)).foregroundStyle(PS.ink3)
                }
                .padding(.horizontal, 16).frame(height: 62)
                .glassCard(cornerRadius: 22)
            }
            .foregroundStyle(.white)
            // 出小票的口子（玻璃），小票从里面吐出来
            ZStack(alignment: .top) {
                receipt.padding(.horizontal, 12).padding(.top, 22)
                Capsule().fill(Color.black.opacity(0.75)).frame(height: 7).padding(.horizontal, 26)
                    .frame(height: 36).frame(maxWidth: .infinity)
                    .glassCard(cornerRadius: 18)
            }
            if let x = L.x {
                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        LabChip(icon: "drop.fill", color: DrinksRow.blue, label: "喝水", value: Fmt.n(x.water.ml), suffix: "/\(Fmt.n(x.water.goal))", tap: act.water)
                        LabChip(icon: "cup.and.saucer.fill", color: DrinksRow.brown, label: "咖啡因", value: Fmt.n(x.caf.mg), suffix: "/\(Fmt.n(x.caf.max))", tap: { act.drinks(1) })
                        LabChip(icon: "bolt.fill", color: PS.pro, label: "蛋白粉", value: Fmt.one(x.supp.whey), suffix: "勺", tap: act.whey)
                    }
                }
            }
        }
    }

    private var receipt: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("饭票食堂").font(.system(size: 17, weight: .heavy, design: .monospaced))
                Spacer()
                Text("No.\(String(L.h.date.replacingOccurrences(of: "-", with: "").suffix(4)))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(PS.ink3)
            }
            .padding(.top, 8)
            Dashes()
            ForEach(L.d.meals) { m in
                let cur = m.id == L.f?.id
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(m.done ? "✓" : (cur ? "▸" : "·")).foregroundStyle(m.done ? PS.pro : (cur ? PS.red : PS.ink3)).frame(width: 12)
                        Text(m.name).fontWeight(.heavy)
                        Text(PF.time(m.time)).foregroundStyle(PS.ink3)
                        if cur, let mode = PF.mode(m.meal.mode) { Text(mode).foregroundStyle(PS.ink2) }
                        Spacer()
                        Text("¥\(Fmt.yuan(m.done ? m.eaten.cost : m.meal.sum.cost))")
                    }
                    .font(.system(size: 14.5, weight: .semibold, design: .monospaced))
                    Text((m.done ? m.meal.items.filter(\.done) : m.left).map { "\($0.n) \(PF.amount($0).0)" }.joined(separator: "、"))
                        .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(cur ? Color.white.opacity(0.8) : PS.ink3)
                        .lineLimit(cur ? 3 : 1)
                        .padding(.leading, 20)
                    if cur {
                        HStack(spacing: 8) {
                            Button { act.eat(m.id) } label: {
                                Label("吃了", systemImage: "checkmark")
                                    .font(.system(size: 15, weight: .heavy)).foregroundStyle(hx(0x1a0608))
                                    .frame(maxWidth: .infinity).frame(height: 42)
                                    .background(Color.white, in: Capsule())
                            }
                            .buttonStyle(.press(0.95))
                            Button { act.change(m.id) } label: {
                                Text("换一个").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(height: 42)
                                    .glassIn(Capsule(), interactive: true)
                            }
                            .buttonStyle(.press(0.94))
                            Button { act.other(m.id) } label: {
                                Text("吃了别的").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(height: 42)
                                    .glassIn(Capsule(), interactive: true)
                            }
                            .buttonStyle(.press(0.94))
                        }
                        .padding(.leading, 20).padding(.top, 4)
                    }
                }
                .foregroundStyle(m.done || cur ? Color.white : PS.ink2)
                .padding(.vertical, cur ? 10 : 2)
                .padding(.horizontal, cur ? 8 : 0)
                .background { if cur { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(PS.red.opacity(0.16)) } }
            }
            Dashes()
            line("蛋白", "\(Fmt.n(L.h.eaten.p)) / \(Fmt.n(L.h.T.protein)) g")
            line("热量", "\(Fmt.k(L.h.eaten.kcal)) / \(Fmt.k(L.h.T.kcal))")
            line("合计", "¥\(Fmt.yuan(L.h.eaten.cost))  预算 ¥\(Fmt.n(L.h.budget))")
            line("还能花", "¥\(Fmt.yuan(L.canSpend))", PS.pro)
            Dashes()
            if let x = L.x {
                Text("喝水 \(Fmt.n(x.water.ml)) 毫升 · 咖啡因 \(Fmt.n(x.caf.mg)) 毫克 · 蛋白粉 \(Fmt.one(x.supp.whey)) 勺")
                    .font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(PS.ink2)
            }
            HStack(spacing: 2) {
                ForEach(0..<34, id: \.self) { i in
                    Rectangle().fill(Color.white.opacity(0.75)).frame(width: CGFloat([1, 2, 1, 3, 1, 2][i % 6]), height: 26)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            Text("谢谢惠顾 · 管饭猫").font(.system(size: 11.5, weight: .bold, design: .monospaced)).foregroundStyle(PS.ink3)
                .frame(maxWidth: .infinity)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 26)
        .background(Zigzag().fill(LinearGradient(colors: [hx(0x1f1f22), hx(0x131315)], startPoint: .top, endPoint: .bottom)))
        .overlay(Zigzag().stroke(Color.white.opacity(0.09), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 16, y: 8)
    }

    private func line(_ k: String, _ v: String, _ c: Color = .white) -> some View {
        HStack {
            Text(k).foregroundStyle(PS.ink2)
            Spacer()
            Text(v).foregroundStyle(c)
        }
        .font(.system(size: 14, weight: .bold, design: .monospaced))
    }
}

// MARK: - 方案 4：三个圆环（外圈蛋白、中间热量、里圈喝水；下面一条线是今天的四顿）

struct LabTimeline: View {
    let L: LabD
    var body: some View {
        HStack(spacing: 0) {
            ForEach(L.d.meals) { m in
                let cur = m.id == L.f?.id
                VStack(spacing: 5) {
                    ZStack {
                        Circle().fill(m.done ? PS.pro : (cur ? PS.red : Color.white.opacity(0.14)))
                            .frame(width: cur ? 30 : 24, height: cur ? 30 : 24)
                            .shadow(color: cur ? PS.red.opacity(0.75) : .clear, radius: 8)
                        Image(systemName: m.done ? "checkmark" : (cur ? "fork.knife" : "circle.fill"))
                            .font(.system(size: m.done || cur ? 12 : 5, weight: .heavy))
                            .foregroundStyle(m.done ? Color.black : .white)
                    }
                    .frame(height: 32)
                    Text(m.name).font(.system(size: 13, weight: cur ? .heavy : .semibold)).foregroundStyle(cur ? Color.white : PS.ink2)
                    Text(PF.time(m.time)).font(.num(12.5, .bold)).foregroundStyle(PS.ink3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) {
            GeometryReader { g in
                let n = CGFloat(max(1, L.d.meals.count))
                let w = g.size.width / n
                Rectangle().fill(Color.white.opacity(0.15))
                    .frame(width: max(0, g.size.width - w), height: 2)
                    .offset(x: w / 2, y: 15)
            }
        }
        .padding(.vertical, 14).padding(.horizontal, 6)
        .glassCard(cornerRadius: 26)
    }
}

struct LabV4: View {
    let L: LabD
    let act: LabAct
    var body: some View {
        VStack(spacing: 14) {
            LabTop(h: L.h, act: act)
            ZStack {
                Color.clear.frame(width: 280, height: 280).glassIn(Circle())
                LabRing(frac: L.d.proteinFrac, color: PS.pro, line: 16).frame(width: 244, height: 244)
                LabRing(frac: L.kcalFrac, color: PS.red, line: 16).frame(width: 202, height: 202)
                LabRing(frac: L.waterFrac, color: DrinksRow.blue, line: 16).frame(width: 160, height: 160)
                VStack(spacing: -2) {
                    Text("还差").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
                    Text(L.d.proteinLeft > 0 ? "\(Fmt.n(L.d.proteinLeft))g" : "够了").font(.num(40, .black)).foregroundStyle(.white)
                        .contentTransition(.numericText(value: L.d.proteinLeft))
                    Text("蛋白").font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.pro)
                }
            }
            .padding(.top, 6)
            HStack(spacing: 8) {
                legend("蛋白", "\(Fmt.n(L.h.eaten.p))/\(Fmt.n(L.h.T.protein))g", PS.pro)
                legend("热量", "\(Fmt.k(L.h.eaten.kcal))/\(Fmt.k(L.h.T.kcal))", PS.red)
                legend("喝水", "\(Fmt.n(L.x?.water.ml ?? 0))/\(Fmt.n(L.x?.water.goal ?? 0))", DrinksRow.blue)
            }
            LabTimeline(L: L)
            LabHero(L: L, act: act, compact: true)
            if let x = L.x {
                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        LabChip(icon: "drop.fill", color: DrinksRow.blue, label: "喝一杯水", value: "+\(Fmt.n(x.water.cup))", suffix: "毫升", tap: act.water)
                        LabChip(icon: "cup.and.saucer.fill", color: DrinksRow.brown, label: "咖啡因", value: Fmt.n(x.caf.mg), suffix: "/\(Fmt.n(x.caf.max))", tap: { act.drinks(1) })
                        LabChip(icon: "bolt.fill", color: PS.pro, label: "蛋白粉", value: Fmt.one(x.supp.whey), suffix: "勺", tap: act.whey)
                    }
                }
            }
        }
    }

    private func legend(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                Circle().fill(c).frame(width: 7, height: 7)
                Text(t).font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink2)
            }
            Text(v).font(.num(15, .black)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
    }
}

// MARK: - 方案 5：管饭猫陪你吃（猫站在玻璃台子上跟你说话，回一句「吃了」就记上）

struct LabV5: View {
    let L: LabD
    let act: LabAct
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L.greet).font(.system(size: 30, weight: .black))
                    Text(PF.date(L.h.date)).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                }
                Spacer()
                if L.h.streak > 0 {
                    Label("\(Fmt.n(L.h.streak)) 天", systemImage: "flame.fill")
                        .font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.red)
                        .padding(.horizontal, 12).frame(height: 40)
                        .glassCapsule(interactive: false)
                }
            }
            .foregroundStyle(.white)
            // 管饭猫坐在卡片上沿，身后一团暖光
            Color.clear.frame(height: 136)
                .frame(maxWidth: .infinity)
                .background {
                    Circle().fill(RadialGradient(colors: [hx(0xff8a3c).opacity(0.42), .clear], center: .center, startRadius: 0, endRadius: 170))
                        .frame(width: 340, height: 340).offset(y: 40)
                }
            // 它说的话
            VStack(alignment: .leading, spacing: 12) {
                if let f = L.f {
                    Text(L.late ? "\(f.name)吃了吗？" : say(f)).font(.system(size: 22, weight: .heavy))
                        .fixedSize(horizontal: false, vertical: true)
                    ChipFlow {
                        ForEach(f.left.prefix(5), id: \.rowID) { it in
                            Text("\(it.n) \(PF.amount(it).0)").font(.system(size: 14, weight: .bold))
                                .padding(.horizontal, 12).frame(height: 34)
                                .glassCapsule(interactive: false)
                        }
                    }
                    Text(L.pAfter > 0 ? "\(MealSumsText.of(L.left))；吃完今天的蛋白还差 \(Fmt.n(L.pAfter))g" : "\(MealSumsText.of(L.left))；吃完今天的蛋白就够啦")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                    HStack(spacing: 8) {
                        Button { act.eat(f.id) } label: {
                            Label("吃了", systemImage: "checkmark")
                                .font(.system(size: 16, weight: .heavy)).foregroundStyle(hx(0x1a0608))
                                .frame(maxWidth: .infinity).frame(height: 48)
                                .background(Color.white, in: Capsule())
                        }
                        .buttonStyle(.press(0.95))
                        reply("换一个") { act.change(f.id) }
                        reply("吃了别的") { act.other(f.id) }
                    }
                    .padding(.top, 2)
                } else {
                    Text("今天排的都记好啦，辛苦了！").font(.system(size: 22, weight: .heavy))
                    Text(L.d.proteinLeft > 0 ? "蛋白还差 \(Fmt.n(L.d.proteinLeft))g，睡前可以来杯牛奶" : "蛋白也够了，明天见～")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20).padding(.bottom, 20).padding(.top, 52)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 32)
            .overlay(alignment: .top) {
                CatOnCard(height: 172).offset(y: -172 * CatOnCard.ledge)
            }
            // 小数字：还差多少蛋白、喝水、还能花多少
            if let x = L.x {
                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        LabChip(icon: "bolt.fill", color: PS.pro, label: "还差蛋白", value: L.d.proteinLeft > 0 ? "\(Fmt.n(L.d.proteinLeft))g" : "够了", plus: false, tap: {})
                        LabChip(icon: "drop.fill", color: DrinksRow.blue, label: "喝水", value: Fmt.n(x.water.ml), suffix: "/\(Fmt.n(x.water.goal))", tap: act.water)
                        LabChip(icon: "yensign", color: hx(0xffd27a), label: "还能花", value: "¥\(Fmt.yuan(L.canSpend))", plus: false, tap: {})
                    }
                }
                .padding(.top, 14)
            }
            if !L.d.later.isEmpty {
                Text(verbatim: "接下来：\(L.d.later.map { "\($0.name) \(PF.time($0.time))" }.joined(separator: " · "))")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4).padding(.top, 14)
            }
        }
    }

    private func say(_ f: DayPlan.M) -> String {
        switch PF.mode(f.meal.mode) ?? "" {
        case "去食堂": return "\(f.name)去食堂，吃这几样："
        case "自己做": return "\(f.name)自己做，吃这几样："
        case "不用开火": return "\(f.name)不用开火，吃这几样："
        default: return "\(f.name)吃这几样："
        }
    }

    private func reply(_ t: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(t).font(.system(size: 14.5, weight: .bold)).foregroundStyle(.white)
                .padding(.horizontal, 14).frame(height: 48)
                .glassIn(Capsule(), interactive: true)
        }
        .buttonStyle(.press(0.94))
    }
}

/// 「¥13.0 · 944 千卡 · 蛋白 36g」
enum MealSumsText {
    static func of(_ s: Totals) -> String { "¥\(Fmt.yuan(s.cost)) · \(Fmt.k(s.kcal)) 千卡 · 蛋白 \(Fmt.n(s.p))g" }
}
