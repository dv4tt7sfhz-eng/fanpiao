import SwiftUI
import Charts

// MARK: - 6.4 每型专属功能 · 第五批（每型再加 1 个；都只在手机上算，从「MBTI 方案」每型 30 项里挑的）
//
// ISTJ 对账单式周报     ISFJ 温柔的周日小结   ESTJ 年度目标        ESFJ 按桌估热量
// ISTP 原始数据表       ISFP 小店收藏         ESTP 突击补蛋白      ESFP 猜热量（6.5）
// INTJ 蛋白成本趋势     INFJ 我在乎什么       ENTJ 自己的历史排名  ENFJ 带饭清单
// INTP 为什么是这个数   INFP 小确幸罐子       ENTP 随机挑战生成器  ENFP 冒险地图

enum Days5 {
    static let f: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func date(_ s: String) -> Date? { f.date(from: s) }
    static func md(_ s: String) -> String { String(s.suffix(5)).replacingOccurrences(of: "-", with: "/") }
    static let wk = ["日", "一", "二", "三", "四", "五", "六"]
    static func wd(_ s: String) -> String {
        guard let d = date(s) else { return "" }
        return wk[Calendar.current.component(.weekday, from: d) - 1]
    }
    static func ok(_ r: DayRecord) -> Bool { r.T.protein > 0 && r.e.p >= r.T.protein * 0.95 }
    static func logged(_ r: DayRecord) -> Bool { r.e.kcal > 1 }
    @MainActor static func load(_ model: AppModel, _ n: Int) async -> [DayRecord] {
        let today = AppModel.today
        let all = (await model.records(n))?.days ?? []
        return all.filter { $0.d <= today }.sorted { $0.d < $1.d }
    }
}

/// 有厚度的金色图标：几层往后错开叠出侧面，整体慢慢左右转
struct ExtrudedSymbol: View {
    let name: String
    let size: CGFloat
    var depth = 7
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let a = sin(t * 0.9) * 26
            let dx = CGFloat(sin(a * .pi / 180)) * 1.4
            ZStack {
                ForEach(0..<depth, id: \.self) { k in
                    Image(systemName: name).font(.system(size: size, weight: .black))
                        .foregroundStyle(hx(k % 2 == 0 ? 0x8a5e00 : 0x9a6a00))
                        .offset(x: -dx * CGFloat(depth - k), y: CGFloat(depth - k) * 0.7)
                }
                Image(systemName: name).font(.system(size: size, weight: .black))
                    .foregroundStyle(LinearGradient(colors: [hx(0xffd34d), hx(0xfec500), hx(0xc88e00)], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .rotation3DEffect(.degrees(a), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        }
    }
}

/// 一排小按钮从屏幕边到屏幕边（第五批统一用）
struct EdgeChips: View {
    let items: [String]
    @Binding var pick: Int
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { i, s in
                    Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { pick = i } } label: {
                        Text(s).font(.system(size: 14, weight: .bold))
                            .foregroundStyle(pick == i ? PS.onRed : .white)
                            .padding(.horizontal, 14).frame(height: 36)
                            .background(pick == i ? AnyShapeStyle(PS.red) : AnyShapeStyle(hx(0x2c2c2e)), in: Capsule())
                    }
                    .buttonStyle(.press(0.95))
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.horizontal, -16)
    }
}

/// 圆形的加减按钮
struct RoundStep: View {
    let plus: Bool
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Image(systemName: plus ? "plus" : "minus").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                .frame(width: 36, height: 36).background(hx(0x2c2c2e), in: Circle())
        }
        .buttonStyle(.press(0.9))
    }
}

// MARK: ISTJ 对账单式周报

struct StatementView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var days: [DayRecord] = []
    @State private var printed = 0
    @State private var stamp = false
    @State private var loaded = false

    private var budget: Double { max(0, h.budget) }
    private var balances: [Double] {
        var run = 0.0
        return days.map { r in
            run += budget - r.e.cost
            return run
        }
    }
    private var spent: Double { days.reduce(0) { $0 + $1.e.cost } }
    private var okDays: Int { days.filter(Days5.ok).count }

    var body: some View {
        VStack(spacing: 0) {
            slot
            paper
                // 6.9.2 评审：静止时纸要横平竖直（以前一直斜 9°，每一列都是歪的）
                .rotation3DEffect(.degrees(Look.ti ? 0 : 9), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
                .padding(.horizontal, 10)
            Text(budget > 0 ? "每天预算 ¥\(Fmt.n(budget))，结余是一天天累计的" : "在「我的」里设了每天预算，这里会算结余")
                .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3)
                .padding(.top, 14)
        }
        .task { await load() }
        .sensoryFeedback(.impact(weight: .light), trigger: printed)
        .sensoryFeedback(.impact(weight: .heavy), trigger: stamp)
    }

    private var slot: some View {
        Capsule()
            .fill(LinearGradient(colors: [hx(0x3a3a3c), hx(0x111111)], startPoint: .top, endPoint: .bottom))
            .frame(height: 18)
            .overlay(Capsule().fill(Color.black).frame(height: 5).padding(.horizontal, 18))
            .overlay(Capsule().strokeBorder(hx(0xfec500).opacity(0.55), lineWidth: 1))
            .zIndex(1)
    }

    private var paper: some View {
        VStack(alignment: .leading, spacing: 9) {
            head
            Dashes()
            cols
            ForEach(Array(days.prefix(printed).enumerated()), id: \.element.d) { i, r in
                row(r, balances[i]).transition(.move(edge: .top).combined(with: .opacity))
            }
            if loaded && days.isEmpty {
                Text("这 7 天还没有记录，记一顿就会出现在这里").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            }
            if printed >= days.count && !days.isEmpty {
                Dashes()
                foot
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(hx(0x1c1c1e), in: UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14, style: .continuous))
        // 6.5.1 章盖在右上角（以前盖在底下的合计上，把「支出」挡住了）
        .overlay(alignment: .topTrailing) { stampView.padding(.trailing, 14).padding(.top, 12) }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("饭票银行 · 周对账单").font(.system(size: 15, weight: .heavy, design: .monospaced)).foregroundStyle(.white)
            Text(days.isEmpty ? "账户：我的饭钱" : "账户：我的饭钱    \(Days5.md(days.first!.d)) — \(Days5.md(days.last!.d))")
                .font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(PS.ink3)
        }
    }

    private var cols: some View {
        HStack(spacing: 0) {
            Text("日期").frame(width: 66, alignment: .leading)
            Text("千卡").frame(width: 50, alignment: .trailing)
            Text("蛋白").frame(width: 50, alignment: .trailing)
            Text("支出").frame(width: 62, alignment: .trailing)
            Text("结余").frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 11.5, weight: .heavy, design: .monospaced)).foregroundStyle(PS.ink3)
    }

    private func row(_ r: DayRecord, _ bal: Double) -> some View {
        HStack(spacing: 0) {
            Text("\(Days5.md(r.d)) \(Days5.wd(r.d))").frame(width: 66, alignment: .leading)
            Text(Fmt.n(r.e.kcal)).frame(width: 50, alignment: .trailing)
            (Text(Fmt.n(r.e.p)).foregroundStyle(Days5.ok(r) ? PS.pro : .white) + Text(Days5.ok(r) ? "✓" : " ").foregroundStyle(PS.done))
                .frame(width: 50, alignment: .trailing)
            Text("-\(Fmt.yuan(r.e.cost))").frame(width: 62, alignment: .trailing)
            Text(budget > 0 ? (bal >= 0 ? "+" : "") + Fmt.yuan(bal) : "—")
                .foregroundStyle(budget > 0 ? (bal >= 0 ? PS.red : PS.warn) : PS.ink3)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("合计 \(days.count) 天 · 吃够蛋白 \(okDays) 天")
                Spacer()
                Text("支出 ¥\(Fmt.yuan(spent))")
            }
            if budget > 0 {
                let bal = budget * Double(days.count) - spent
                HStack {
                    Text("本周结余")
                    Spacer()
                    Text("\(bal >= 0 ? "+" : "−")¥\(Fmt.yuan(abs(bal)))").foregroundStyle(bal >= 0 ? PS.red : PS.warn)
                }
                .font(.system(size: 15, weight: .heavy, design: .monospaced))
            }
        }
        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
        .foregroundStyle(.white)
    }

    private var stampView: some View {
        Text("已核对")
            .font(.system(size: 17, weight: .black))
            .foregroundStyle(PS.red)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(PS.red, lineWidth: 2.5))
            .rotationEffect(.degrees(-14))
            .scaleEffect(stamp ? 1 : 2.2)
            .opacity(stamp ? 0.92 : 0)
            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: stamp)
    }

    private func load() async {
        let all = await Days5.load(model, 7)
        days = Array(all.suffix(7))
        loaded = true
        printed = 0
        for i in 0..<days.count {
            try? await Task.sleep(for: .milliseconds(160))
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) { printed = i + 1 }
        }
        try? await Task.sleep(for: .milliseconds(280))
        if !days.isEmpty { stamp = true }
    }
}

// MARK: ISFJ 温柔的周日小结

struct GentleWeekView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var lines: [(String, String)] = []
    @State private var shown = false

    var body: some View {
        VStack(spacing: 14) {
            ExtrudedSymbol(name: "heart.fill", size: 70).frame(height: 110)
            Text(lines.count <= 1 ? "这周刚开始" : "这周你做得好的地方")
                .font(.system(size: 21, weight: .heavy)).foregroundStyle(.white)
            VStack(spacing: 10) {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: l.0).font(.system(size: 17, weight: .bold)).foregroundStyle(PS.red).frame(width: 24)
                        Text(l.1).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 16)
                    .modifier(FlipIn(i: i, on: shown))
                }
            }
            Text("只说好的。没做到的，下周慢慢来。").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink3)
        }
        .task { await load() }
    }

    private func load() async {
        let week = Array(await Days5.load(model, 7).suffix(7)).filter(Days5.logged)
        var out: [(String, String)] = []
        if !week.isEmpty { out.append(("checkmark.seal.fill", "这周记了 \(week.count) 天，每一天都算数")) }
        let ok = week.filter(Days5.ok).count
        if ok > 0 { out.append(("bolt.heart.fill", "有 \(ok) 天蛋白吃够了")) }
        if let best = week.max(by: { $0.e.p / max(1, $0.T.protein) < $1.e.p / max(1, $1.T.protein) }), best.T.protein > 0, best.e.p > 0 {
            out.append(("star.fill", "最好的一天是周\(Days5.wd(best.d))，蛋白吃到了目标的 \(Fmt.n(best.e.p / best.T.protein * 100))%"))
        }
        let water = week.filter { ($0.x?.wg ?? 0) > 0 && ($0.x?.w ?? 0) >= ($0.x?.wg ?? 0) }.count
        if water > 0 { out.append(("drop.fill", "喝够水 \(water) 天")) }
        if h.budget > 0 {
            let b = week.filter { $0.e.cost > 0 && $0.e.cost <= h.budget + 0.05 }.count
            if b > 0 { out.append(("yensign.circle.fill", "\(b) 天没超预算")) }
        }
        let mood = week.filter { ($0.x?.m ?? 0) > 0 }.count
        if mood > 0 { out.append(("face.smiling.inverse", "有 \(mood) 天记下了自己的心情")) }
        if out.isEmpty { out.append(("leaf.fill", "先好好吃下一顿，就已经在照顾自己了")) }
        lines = out
        try? await Task.sleep(for: .milliseconds(120))
        shown = true
    }
}

// MARK: ESTJ 年度目标

/// 有厚度的进度环（往下错开几层当侧面，再整体往后倒）
struct Ring3D: View, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        ZStack {
            ForEach(0..<7, id: \.self) { k in
                layer(dark: true, track: k == 0)
                    .rotation3DEffect(.degrees(54), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
                    .offset(y: CGFloat(7 - k) * 1.6)
            }
            layer(dark: false, track: true)
                .rotation3DEffect(.degrees(54), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        }
    }

    private func layer(dark: Bool, track: Bool) -> some View {
        ZStack {
            if track { Circle().stroke(dark ? hx(0x1c1c1e) : hx(0x2c2c2e), lineWidth: 22) }
            Circle()
                .trim(from: 0, to: progress < 0.004 ? 0 : progress)
                .stroke(dark ? AnyShapeStyle(Look.ti ? hx(0x7a1428) : hx(0x7a5400))
                             : AnyShapeStyle(AngularGradient(colors: Look.ti ? [hx(0xb81f40), PS.pro, hx(0xff6a86)] : [hx(0xb98200), hx(0xfec500), hx(0xffd34d)], center: .center, startAngle: .degrees(0), endAngle: .degrees(360))),
                        style: StrokeStyle(lineWidth: 22, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

struct YearGoalView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("fp.yearGoal") private var goal = 250
    @State private var done = 0
    @State private var elapsed = 1
    @State private var total = 365
    @State private var shown = false

    private var frac: Double { min(1, Double(done) / Double(max(1, goal))) }
    private var pace: Int { Int((Double(done) / Double(max(1, elapsed)) * Double(total)).rounded()) }
    private var perWeek: Double {
        let left = max(0, goal - done)
        let weeks = max(1, Double(total - elapsed) / 7)
        return Double(left) / weeks
    }

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Ring3D(progress: shown ? frac : 0).frame(width: 230, height: 230)
                VStack(spacing: 0) {
                    Text("\(done)").font(.system(size: 50, weight: .black, design: .rounded)).foregroundStyle(.white)
                        .contentTransition(.numericText(value: Double(done)))
                    Text("/ \(goal) 天").font(.system(size: 14, weight: .heavy)).foregroundStyle(PS.ink2)
                }
                .offset(y: -4)
            }
            .frame(height: 190)
            HStack(spacing: 14) {
                RoundStep(plus: false) { withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { goal = max(30, goal - 10) } }
                Text("今年吃够蛋白 \(goal) 天").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                    .contentTransition(.numericText(value: Double(goal)))
                RoundStep(plus: true) { withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { goal = min(366, goal + 10) } }
            }
            info
        }
        .task { await load() }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 10) {
            line("calendar", "今年已经过了 \(elapsed) 天，吃够蛋白 \(done) 天", .white)
            line("chart.line.uptrend.xyaxis", "按现在的速度，年底能到 \(pace) 天", pace >= goal ? PS.red : .white)
            line("flag.checkered", done >= goal ? "今年的目标已经完成了" : "还差 \(goal - done) 天：每周吃够 \(Fmt.one(min(7, perWeek))) 天就能完成", .white)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
    }

    private func line(_ icon: String, _ s: String, _ c: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(PS.red).frame(width: 20)
            Text(s).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(c).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func load() async {
        let cal = Calendar.current
        let now = Date()
        elapsed = cal.ordinality(of: .day, in: .year, for: now) ?? 1
        total = cal.range(of: .day, in: .year, for: now)?.count ?? 365
        let pre = String(cal.component(.year, from: now)) + "-"
        let all = await Days5.load(model, elapsed + 1)
        let n = all.filter { $0.d.hasPrefix(pre) && Days5.ok($0) }.count
        try? await Task.sleep(for: .milliseconds(200))
        withAnimation(.spring(response: 1.3, dampingFraction: 0.85)) {
            done = n
            shown = true
        }
    }
}

// MARK: ESFJ 按桌估热量

struct TableEstimateView: View {
    static let dishes: [(String, Double, Double)] = [
        ("红烧肉", 1100, 35), ("宫保鸡丁", 700, 48), ("水煮鱼", 900, 75), ("糖醋排骨", 950, 45),
        ("麻婆豆腐", 480, 26), ("番茄炒蛋", 380, 22), ("可乐鸡翅", 760, 55), ("干锅花菜", 420, 10),
        ("清炒时蔬", 180, 6), ("凉拌黄瓜", 90, 3), ("米饭（一碗）", 230, 5), ("啤酒（一瓶）", 220, 2),
    ]
    @State private var counts = Array(repeating: 0, count: 12)
    @State private var people = 4
    @State private var share = 1

    private var plates: Int { counts.reduce(0, +) }
    private var factor: Double { [0.75, 1.0, 1.3][share] }
    private var totK: Double {
        var s = 0.0
        for (i, c) in counts.enumerated() { s += Double(c) * Self.dishes[i].1 }
        return s
    }
    private var totP: Double {
        var s = 0.0
        for (i, c) in counts.enumerated() { s += Double(c) * Self.dishes[i].2 }
        return s
    }
    private var myK: Double { totK / Double(max(1, people)) * factor }
    private var myP: Double { totP / Double(max(1, people)) * factor }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Table3D(plates: plates).frame(height: 190)
            result
            HStack {
                Text("几个人一起吃").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                Spacer()
                RoundStep(plus: false) { people = max(1, people - 1) }
                Text("\(people) 人").font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(.white).frame(width: 52)
                    .contentTransition(.numericText(value: Double(people)))
                RoundStep(plus: true) { people = min(30, people + 1) }
            }
            EdgeChips(items: ["我吃得少一点", "和大家差不多", "我吃得多"], pick: $share)
            VStack(spacing: 0) {
                ForEach(0..<Self.dishes.count, id: \.self) { i in
                    dishRow(i)
                    if i < Self.dishes.count - 1 { Divider().overlay(Color.white.opacity(0.06)).padding(.leading, 14) }
                }
            }
            .glassCard(cornerRadius: 18)
            Text("按一般饭店一盘的份量估的，只是个大概。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: plates)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: plates)
        .task {
            guard LaunchArgs.has("-fpPerk") else { return }
            for i in [1, 4, 8, 0, 10, 10, 10, 10] {
                try? await Task.sleep(for: .milliseconds(450))
                counts[i] += 1
            }
        }
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(plates == 0 ? "点了什么菜？在下面加上" : "你大概吃了").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text("\(Fmt.n(myK))").font(.system(size: 40, weight: .black, design: .rounded)).foregroundStyle(.white)
                    .contentTransition(.numericText(value: myK))
                Text("千卡").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                Spacer()
                Text("蛋白 \(Fmt.n(myP))g").font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundStyle(PS.red)
                    .contentTransition(.numericText(value: myP))
            }
            Text("整桌 \(plates) 盘 · \(Fmt.n(totK)) 千卡，\(people) 个人分").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3)
        }
        .padding(16)
        .glassCard(cornerRadius: 18)
        .depthTilt(4, shine: true, radius: 18)
    }

    private func dishRow(_ i: Int) -> some View {
        let d = Self.dishes[i]
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(d.0).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                Text("一盘约 \(Fmt.n(d.1)) 千卡 · 蛋白 \(Fmt.n(d.2))g").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(PS.ink3)
            }
            Spacer()
            if counts[i] > 0 {
                RoundStep(plus: false) { counts[i] -= 1 }
                Text("\(counts[i])").font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(PS.red).frame(width: 22)
            }
            RoundStep(plus: true) { counts[i] = min(9, counts[i] + 1) }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
    }
}

// MARK: ISTP 原始数据表

struct RawTableView: View {
    @Environment(AppModel.self) private var model
    @State private var rows: [DayRecord] = []
    @State private var key = 0
    @State private var asc = false
    @State private var filter = 0
    @State private var copied = 0
    @State private var shown = false

    private var list: [DayRecord] {
        let f = rows.filter { filter == 0 ? true : (filter == 1 ? Days5.ok($0) : !Days5.ok($0)) }
        return f.sorted { a, b in
            let x = Self.val(a, key), y = Self.val(b, key)
            if x == y { return a.d > b.d }
            return asc ? x < y : x > y
        }
    }

    static func val(_ r: DayRecord, _ k: Int) -> Double {
        switch k {
        case 1: return r.e.kcal
        case 2: return r.e.p
        case 3: return r.e.cost
        default: return Double(r.d.replacingOccurrences(of: "-", with: "")) ?? 0
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EdgeChips(items: ["全部 \(rows.count) 天", "吃够蛋白", "没吃够"], pick: $filter)
            VStack(spacing: 0) {
                header
                ForEach(Array(list.enumerated()), id: \.element.d) { i, r in
                    line(r)
                        .background(i % 2 == 0 ? Color.white.opacity(0.035) : Color.clear)
                        .modifier(FlipIn(i: min(i, 12), on: shown))
                }
                if rows.isEmpty {
                    Text("还没有记录").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink3).padding(20)
                }
            }
            .glassCard(cornerRadius: 16)
            .animation(.spring(response: 0.5, dampingFraction: 0.84), value: key)
            .animation(.spring(response: 0.5, dampingFraction: 0.84), value: asc)
            .animation(.spring(response: 0.5, dampingFraction: 0.84), value: filter)
            GoldButton(title: copied > 0 ? "已复制 \(list.count) 行，可以粘到表格里" : "复制成表格（CSV）", icon: copied > 0 ? "checkmark" : "doc.on.doc") { copy() }
            Text("最近 60 天里记过的日子。点表头按那一列排，再点一次反过来。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .task {
            rows = await Days5.load(model, 60).filter(Days5.logged)
            try? await Task.sleep(for: .milliseconds(100))
            shown = true
        }
        .sensoryFeedback(.selection, trigger: key)
        .sensoryFeedback(.success, trigger: copied)
    }

    private var header: some View {
        HStack(spacing: 0) {
            head("日期", 0).frame(width: 84, alignment: .leading)
            head("千卡", 1).frame(width: 64, alignment: .trailing)
            head("蛋白", 2).frame(width: 64, alignment: .trailing)
            head("¥", 3).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 14).frame(height: 40)
        .background(hx(0x2c2c2e))
    }

    private func head(_ s: String, _ k: Int) -> some View {
        Button {
            if key == k { asc.toggle() } else { key = k; asc = false }
        } label: {
            HStack(spacing: 3) {
                Text(s)
                if key == k { Image(systemName: asc ? "chevron.up" : "chevron.down").font(.system(size: 9, weight: .black)) }
            }
            .font(.system(size: 12.5, weight: .heavy))
            .foregroundStyle(key == k ? PS.red : PS.ink2)
        }
        .buttonStyle(.plain)
    }

    private func line(_ r: DayRecord) -> some View {
        HStack(spacing: 0) {
            Text("\(Days5.md(r.d)) \(Days5.wd(r.d))").frame(width: 84, alignment: .leading).foregroundStyle(PS.ink2)
            Text(Fmt.n(r.e.kcal)).frame(width: 64, alignment: .trailing)
            Text("\(Fmt.n(r.e.p))g").frame(width: 64, alignment: .trailing).foregroundStyle(Days5.ok(r) ? PS.pro : .white)
            Text(Fmt.yuan(r.e.cost)).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 13, weight: .semibold, design: .monospaced))
        .foregroundStyle(.white)
        .padding(.horizontal, 14).frame(height: 36)
    }

    private func copy() {
        var out = ["日期,千卡,蛋白g,脂肪g,碳水g,花费元"]
        for r in list { out.append("\(r.d),\(Fmt.n(r.e.kcal)),\(Fmt.one(r.e.p)),\(Fmt.one(r.e.f)),\(Fmt.one(r.e.cb)),\(Fmt.yuan(r.e.cost))") }
        UIPasteboard.general.string = out.joined(separator: "\n")
        copied += 1
    }
}

// MARK: ISFP 小店收藏

struct ShopsView: View {
    private let book = LineBook(key: "fp.shops")
    @State private var rows: [[String]] = []
    @State private var name = ""
    @State private var good = ""
    @State private var tone = 0
    static let tones: [(UInt32, UInt32, Bool)] = [(0xffd34d, 0xc99400, true), (0x48484a, 0x1c1c1e, false), (0xfec500, 0x7a5400, true), (0xa1a1a6, 0x48484a, false), (0xfff1b0, 0xd9a400, true)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            carousel
            VStack(alignment: .leading, spacing: 10) {
                TextField("店名，比如 二食堂麻辣烫", text: $name).shopField()
                TextField("招牌是什么，比如 番茄锅底加蛋", text: $good).shopField()
                HStack(spacing: 12) {
                    Text("卡片颜色").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink2)
                    ForEach(0..<Self.tones.count, id: \.self) { i in
                        Circle()
                            .fill(LinearGradient(colors: [hx(Self.tones[i].0), hx(Self.tones[i].1)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(.white, lineWidth: tone == i ? 2.5 : 0))
                            .scaleEffect(tone == i ? 1.12 : 1)
                            .onTapGesture { withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { tone = i } }
                    }
                }
                GoldButton(title: "收藏这家店", icon: "heart.fill") { add() }
                    .opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
            }
            Text("左右滑看卡片，长按一张可以删掉。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .onAppear {
            if LaunchArgs.has("-fpPerk") && book.rows.isEmpty {
                book.add(["二食堂麻辣烫", "番茄锅底加蛋，蛋白够", "0"])
                book.add(["东门肠粉", "鸡蛋瘦肉肠，便宜又饱", "1"])
                book.add(["后街烧腊", "叉烧双拼饭", "2"])
            }
            rows = book.rows
        }
    }

    private var carousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 14) {
                if rows.isEmpty {
                    empty
                } else {
                    ForEach(Array(rows.enumerated()).reversed(), id: \.offset) { i, r in
                        card(r)
                            .scrollTransition(axis: .horizontal) { c, phase in
                                c.rotation3DEffect(.degrees(phase.value * -40), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                                    .scaleEffect(1 - abs(phase.value) * 0.12)
                                    .opacity(1 - abs(phase.value) * 0.4)
                            }
                            .contextMenu {
                                Button(role: .destructive) { book.remove(i); withAnimation { rows = book.rows } } label: { Label("删掉这家", systemImage: "trash") }
                            }
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 40)
        }
        .scrollTargetBehavior(.viewAligned)
        .padding(.horizontal, -16)
        .frame(height: 270)
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Image(systemName: "cup.and.saucer.fill").font(.system(size: 34, weight: .bold)).foregroundStyle(PS.ink3)
            Text("还没有收藏的小店").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
        }
        .frame(width: 230, height: 250)
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
    }

    private func card(_ r: [String]) -> some View {
        let t = Self.tones[min(Self.tones.count - 1, Int(r.count > 2 ? r[2] : "0") ?? 0)]
        let ink: Color = t.2 ? .black : .white
        return VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "cup.and.saucer.fill").font(.system(size: 28, weight: .bold)).foregroundStyle(ink.opacity(0.85))
            Spacer()
            Text(r.first ?? "").font(.system(size: 23, weight: .heavy)).foregroundStyle(ink).lineLimit(2)
            Text(r.count > 1 && !r[1].isEmpty ? r[1] : "招牌还没写").font(.system(size: 14, weight: .semibold)).foregroundStyle(ink.opacity(0.7)).lineLimit(3)
        }
        .padding(20)
        .frame(width: 230, height: 250, alignment: .leading)
        .background(LinearGradient(colors: [hx(t.0), hx(t.1)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.5), radius: 14, y: 8)
    }

    private func add() {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        book.add([n, good.trimmingCharacters(in: .whitespaces), String(tone)])
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { rows = book.rows }
        name = ""
        good = ""
    }
}

private extension View {
    func shopField() -> some View {
        self.font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 14).frame(height: 46)
            .background(hx(0x1c1c1e), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: ESTP 突击补蛋白

struct ProteinRushView: View {
    let h: HomeVM
    @State private var lit = 0
    @State private var charged = false
    @State private var busy = false
    static let foods: [(String, Double, Double)] = [
        ("鸡蛋 1 个", 6.5, 1.2), ("牛奶 250ml", 8, 3), ("豆浆 1 杯", 6, 2), ("卤蛋 1 个", 7, 2), ("鸡胸 100g", 24, 6),
        ("希腊酸奶 1 杯", 10, 6), ("卤牛肉 100g", 31, 12), ("豆腐干 100g", 16, 3), ("蛋白粉 1 勺", 24, 4), ("金枪鱼罐头", 20, 9),
    ]

    private var left: Double { max(0, h.T.protein - h.eaten.p) }
    private var now: Int { Int((min(1, h.eaten.p / max(1, h.T.protein)) * 10).rounded(.down)) }
    private var plan: [(Int, Int)] { Self.best(left) }
    private var planP: Double { plan.reduce(0) { $0 + Self.foods[$1.0].1 * Double($1.1) } }
    private var planC: Double { plan.reduce(0) { $0 + Self.foods[$1.0].2 * Double($1.1) } }

    /// 最多 3 种、每种最多 3 份，挑能补满、最便宜的（一样便宜就挑份数少的）
    static func best(_ need: Double) -> [(Int, Int)] {
        guard need > 0.5 else { return [] }
        let n = foods.count
        var best: [(Int, Int)] = []
        var bestCost = Double.infinity
        var bestK = Int.max
        func consider(_ pick: [(Int, Int)]) {
            var p = 0.0, c = 0.0, k = 0
            for (i, q) in pick {
                p += foods[i].1 * Double(q)
                c += foods[i].2 * Double(q)
                k += q
            }
            guard p >= need else { return }
            if c < bestCost - 0.01 || (abs(c - bestCost) < 0.01 && k < bestK) {
                bestCost = c
                bestK = k
                best = pick
            }
        }
        for a in 0..<n {
            for qa in 1...3 {
                consider([(a, qa)])
                for b in (a + 1)..<n {
                    for qb in 1...3 {
                        consider([(a, qa), (b, qb)])
                        for c in (b + 1)..<n {
                            for qc in 1...3 { consider([(a, qa), (b, qb), (c, qc)]) }
                        }
                    }
                }
            }
        }
        return best
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(left > 0.5 ? "还差" : "今天蛋白").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                Text(left > 0.5 ? "\(Fmt.n(left))g" : "满了").font(.system(size: 44, weight: .black, design: .rounded)).foregroundStyle(.white)
                Spacer()
                Text("\(Fmt.n(h.eaten.p)) / \(Fmt.n(h.T.protein))g").font(.system(size: 13, weight: .heavy, design: .monospaced)).foregroundStyle(PS.ink3)
            }
            battery.padding(.trailing, 10)
            if left > 0.5 { planCard } else {
                Text("今天的蛋白已经吃够了，下一顿正常吃就好。").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            }
        }
        .onAppear { lit = now }
        .task {
            guard LaunchArgs.has("-fpPerk") else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            run()
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: lit)
        .sensoryFeedback(.success, trigger: charged)
    }

    private var battery: some View {
        HStack(spacing: 5) {
            ForEach(0..<10, id: \.self) { i in
                let on = i < lit
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(on ? AnyShapeStyle(Look.ti ? LinearGradient(colors: [hx(0xff6a86), PS.pro, hx(0xb81f40)], startPoint: .top, endPoint: .bottom)
                                                     : LinearGradient(colors: [hx(0xffd34d), hx(0xfec500), hx(0xb98200)], startPoint: .top, endPoint: .bottom))
                               : AnyShapeStyle(Color.white.opacity(0.07)))
                    .frame(height: 58)
                    .rotation3DEffect(.degrees(on ? 0 : 72), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
                    .animation(.spring(response: 0.34, dampingFraction: 0.6), value: on)
            }
        }
        .padding(8)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.4), lineWidth: 2.5))
        .overlay(alignment: .trailing) { Capsule().fill(Color.white.opacity(0.4)).frame(width: 7, height: 26).offset(x: 10) }
        .rotation3DEffect(.degrees(14), axis: (x: 1, y: -0.35, z: 0), perspective: 0.5)
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(plan.isEmpty ? "差得比较多" : "最便宜的补法").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink2)
            if plan.isEmpty {
                Text("下一顿正餐加一份肉或豆腐，再配一杯牛奶，能补上一大半。").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            } else {
                ForEach(Array(plan.enumerated()), id: \.offset) { _, it in
                    let f = Self.foods[it.0]
                    HStack {
                        Text(f.0).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                        Text("× \(it.1)").font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(PS.red)
                        Spacer()
                        Text("+\(Fmt.n(f.1 * Double(it.1)))g · ¥\(Fmt.yuan(f.2 * Double(it.1)))").font(.system(size: 13.5, weight: .semibold, design: .monospaced)).foregroundStyle(PS.ink2)
                    }
                }
                Divider().overlay(Color.white.opacity(0.08))
                HStack {
                    Text(charged ? "这样吃完，今天就满电了" : "合计").font(.system(size: 14, weight: .bold)).foregroundStyle(charged ? PS.red : PS.ink2)
                    Spacer()
                    Text("+\(Fmt.n(planP))g · ¥\(Fmt.yuan(planC))").font(.system(size: 15, weight: .heavy, design: .monospaced)).foregroundStyle(.white)
                }
                GoldButton(title: charged ? "再看一次" : "按这个补满", icon: "bolt.fill") { run() }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 18)
    }

    private func run() {
        guard !busy else { return }
        busy = true
        charged = false
        lit = now
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            while lit < 10 {
                try? await Task.sleep(for: .milliseconds(90))
                lit += 1
            }
            charged = true
            busy = false
        }
    }
}

// MARK: ESFP 猜热量（6.5 代替「管饭猫跳舞」）

struct GuessKcalView: View {
    static let foods: [(String, Double, String)] = [
        ("一碗米饭", 230, "fork.knife"), ("一个卤鸡腿", 260, "flame.fill"), ("一杯全糖奶茶（中杯）", 350, "cup.and.saucer.fill"),
        ("一个肉包", 220, "circle.grid.2x2.fill"), ("一碗牛肉面", 550, "takeoutbag.and.cup.and.straw.fill"), ("6 块炸鸡块", 290, "flame.fill"),
        ("一根香蕉", 105, "leaf.fill"), ("一个煎饼果子", 450, "square.stack.fill"), ("一份中份麻辣烫", 600, "flame.fill"),
        ("一个苹果", 95, "leaf.circle.fill"), ("一罐可乐", 140, "drop.fill"), ("一个水煮蛋", 75, "oval.fill"),
        ("一份中薯条", 340, "rectangle.split.3x1.fill"), ("一碗小米粥", 90, "drop.fill"), ("一个汉堡", 500, "square.stack.3d.up.fill"),
    ]
    @State private var order: [Int] = Array(0..<15).shuffled()
    @State private var at = 0
    @State private var guess = 300.0
    @State private var shown = false
    @State private var score = 0
    @State private var streak = 0
    @State private var last = 0

    private var food: (String, Double, String) { Self.foods[order[at % order.count]] }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                stat("\(score)", "总分")
                stat("\(streak)", "连着猜准")
                stat("\(at % order.count + 1)/\(order.count)", "第几题")
            }
            card
            VStack(spacing: 6) {
                Text("我猜 \(Int(guess)) 千卡").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                    .contentTransition(.numericText(value: guess))
                Slider(value: $guess, in: 20...1000, step: 10).tint(PS.kcal).disabled(shown)
            }
            GoldButton(title: shown ? "下一题" : "揭晓", icon: shown ? "arrow.right" : "eye.fill") { shown ? next() : reveal() }
            Text("热量按常见的一份估的，不同店会差一些。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .sensoryFeedback(.success, trigger: score)
    }

    private func stat(_ v: String, _ k: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(size: 22, weight: .black, design: .rounded)).foregroundStyle(.white).contentTransition(.numericText())
            Text(k).font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity)
    }

    private var card: some View {
        ZStack {
            VStack(spacing: 14) {
                Image(systemName: food.2).font(.system(size: 46, weight: .bold)).foregroundStyle(.white.opacity(0.9))
                Text(food.0).font(.system(size: 24, weight: .heavy)).foregroundStyle(.white).multilineTextAlignment(.center)
                Text("它有多少千卡？").font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
            }
            .frame(maxWidth: .infinity).frame(height: 220)
            .glassCard(cornerRadius: 24)
            .modifier(FlipFace(back: false))
            VStack(spacing: 8) {
                Text(food.0).font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                Text("\(Int(food.1))").font(.system(size: 64, weight: .black, design: .rounded)).foregroundStyle(PS.kcal)
                Text("千卡 · 你猜 \(Int(guess))").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                Text(last >= 90 ? "神准！+\(last)" : (last >= 60 ? "挺接近 +\(last)" : "差得有点远 +\(last)"))
                    .font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity).frame(height: 220)
            .glassCard(cornerRadius: 24)
            .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            .modifier(FlipFace(back: true))
        }
        .modifier(FlipRotate(angle: shown ? 180 : 0))
        .animation(.spring(response: 0.6, dampingFraction: 0.78), value: shown)
    }

    private func reveal() {
        let real = food.1
        last = max(0, Int((100 - abs(guess - real) / real * 100).rounded()))
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            score += last
            streak = last >= 70 ? streak + 1 : 0
            shown = true
        }
    }

    private func next() {
        shown = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            at += 1
            if at % order.count == 0 { order.shuffle() }
            guess = 300
        }
    }
}

// MARK: INFP 写给自己的话（6.5 代替「管饭猫抱抱」）

struct NoteSelfView: View {
    private let book = LineBook(key: "fp.notes")
    @State private var rows: [[String]] = []
    @State private var text = ""
    @State private var top = 0
    @State private var flying = false

    var body: some View {
        VStack(spacing: 16) {
            deck.frame(height: 230)
            Text(rows.isEmpty ? "还没有写过" : "一共 \(rows.count) 张 · 点最上面那张换下一张")
                .font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
            TextField("写给难过时的自己，比如：你已经很努力了", text: $text, axis: .vertical)
                .lineLimit(2...4)
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .padding(14)
                .background(hx(0x1c1c1e), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            GoldButton(title: "收好这张", icon: "tray.and.arrow.down.fill") { add() }
                .opacity(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
        }
        .onAppear {
            if LaunchArgs.has("-fpPerk") && book.rows.isEmpty {
                book.add([AppModel.today, "你已经很努力了，今天先好好吃一顿饭。"])
                book.add([AppModel.today, "慢一点没关系，你不用跟任何人比。"])
                book.add([AppModel.today, "累了就休息，明天会好一点。"])
            }
            rows = book.rows
        }
        .sensoryFeedback(.impact(weight: .light), trigger: top)
    }

    /// 一叠立体的卡片：最上面一张完整，后面的往后退、变小、变暗
    private var deck: some View {
        ZStack {
            if rows.isEmpty {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    .overlay(Text("写下第一张").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink3))
            } else {
                ForEach((0..<min(4, rows.count)).reversed(), id: \.self) { k in
                    let r = rows[(top + k) % rows.count]
                    note(r)
                        .scaleEffect(1 - CGFloat(k) * 0.06)
                        .offset(y: CGFloat(k) * -16)
                        .brightness(Double(k) * -0.08)
                        .rotation3DEffect(.degrees(k == 0 && flying ? -70 : 0), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
                        .opacity(k == 0 && flying ? 0 : 1)
                        .zIndex(Double(10 - k))
                        .onTapGesture { if k == 0 { flip() } }
                }
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.82), value: top)
    }

    private func note(_ r: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(r.first.map { Days5.md($0) } ?? "").font(.system(size: 12, weight: .heavy, design: .monospaced)).foregroundStyle(PS.ink3)
            Text(r.count > 1 ? r[1] : "").font(.system(size: 20, weight: .heavy)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack { Spacer(); Text("—— 写给自己").font(.system(size: 12.5, weight: .bold)).foregroundStyle(PS.ink2) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(cornerRadius: 24)
    }

    private func flip() {
        guard rows.count > 1, !flying else { return }
        withAnimation(.easeIn(duration: 0.22)) { flying = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(230))
            top = (top + 1) % rows.count
            flying = false
        }
    }

    private func add() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        book.add([AppModel.today, t])
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            rows = book.rows
            top = rows.count - 1
        }
        text = ""
    }
}

// MARK: INTJ 每克蛋白成本趋势

struct CostTrendView: View {
    @Environment(AppModel.self) private var model
    @State private var pts: [Pt] = []
    @State private var reveal = 0.0
    @State private var loaded = false

    struct Pt: Identifiable {
        let id: String
        let date: Date
        let v: Double
    }

    private var avg: Double { pts.isEmpty ? 0 : pts.reduce(0) { $0 + $1.v } / Double(pts.count) }
    private var best: Pt? { pts.min { $0.v < $1.v } }
    private var slope: Double {
        let n = Double(pts.count)
        guard n >= 3 else { return 0 }
        var sx = 0.0, sy = 0.0, sxy = 0.0, sxx = 0.0
        for (i, p) in pts.enumerated() {
            let x = Double(i)
            sx += x; sy += p.v; sxy += x * p.v; sxx += x * x
        }
        let den = n * sxx - sx * sx
        return den == 0 ? 0 : (n * sxy - sx * sy) / den
    }
    private var trend: String {
        if pts.count < 3 { return "数据还少" }
        if slope < -0.015 { return "在变便宜" }
        if slope > 0.015 { return "在变贵" }
        return "差不多"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if loaded && pts.count < 2 {
                Text("记满两天带价钱的饭，这里就会画出来。").font(.system(size: 15, weight: .semibold)).foregroundStyle(PS.ink2)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 18)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("每 10 克蛋白花多少钱").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink2)
                    chart
                }
                .padding(16)
                .glassCard(cornerRadius: 18)
                .depthTilt(4, shine: true, radius: 18)
                HStack(spacing: 10) {
                    tile("平均", "¥\(Fmt.one(avg))")
                    tile("最划算", best.map { "\(Days5.md($0.id)) ¥\(Fmt.one($0.v))" } ?? "—")
                    tile("趋势", trend)
                }
            }
            Text("每天的饭钱 ÷ 吃到的蛋白，再乘 10。越低越划算。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .task { await load() }
    }

    private var chart: some View {
        Chart {
            ForEach(pts) { p in
                AreaMark(x: .value("日期", p.date), y: .value("元", p.v))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("日期", p.date), y: .value("元", p.v))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Look.ti ? PS.money : hx(0xfec500))
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            RuleMark(y: .value("平均", avg))
                .foregroundStyle(Color.white.opacity(0.35))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            if let b = best {
                PointMark(x: .value("日期", b.date), y: .value("元", b.v))
                    .symbolSize(80)
                    .foregroundStyle(Color.white)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { v in
                AxisGridLine().foregroundStyle(Color.white.opacity(0.08))
                AxisValueLabel {
                    if let d = v.as(Double.self) { Text("¥\(Fmt.one(d))").font(.system(size: 10, weight: .semibold)).foregroundStyle(PS.ink3) }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                AxisValueLabel(format: .dateTime.month(.defaultDigits).day()).foregroundStyle(PS.ink3)
            }
        }
        .frame(height: 200)
        .mask(alignment: .leading) {
            GeometryReader { g in Rectangle().frame(width: g.size.width * reveal) }
        }
    }

    private func tile(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(k).font(.system(size: 12, weight: .bold)).foregroundStyle(PS.ink3)
            Text(v).font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 14)
    }

    private func load() async {
        let all = await Days5.load(model, 30)
        pts = all.filter { $0.e.p >= 5 && $0.e.cost > 0 }.compactMap { r in
            guard let d = Days5.date(r.d) else { return nil }
            return Pt(id: r.d, date: d, v: r.e.cost / r.e.p * 10)
        }
        loaded = true
        try? await Task.sleep(for: .milliseconds(150))
        withAnimation(.easeInOut(duration: 1.3)) { reveal = 1 }
    }
}

// MARK: INFJ 我在乎什么

struct ValuesView: View {
    @AppStorage("fp.values") private var raw = ""
    @State private var spin = 0.0
    static let all: [(String, String)] = [
        ("健康", "heart.fill"), ("省钱", "yensign.circle.fill"), ("不浪费", "leaf.fill"), ("家人", "house.fill"),
        ("慢下来", "tortoise.fill"), ("睡好觉", "moon.fill"), ("运动", "figure.run"), ("好看", "sparkles"),
        ("环保", "globe.asia.australia.fill"), ("朋友", "person.2.fill"), ("自由", "bird.fill"), ("安心", "lock.shield.fill"),
    ]

    private var picked: [String] { raw.split(separator: ",").map(String.init).filter { n in Self.all.contains { $0.0 == n } } }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                ForEach(0..<3, id: \.self) { i in slot(i) }
            }
            .frame(height: 112)
            Text(picked.isEmpty ? "挑 3 个你最在乎的" : "你最在乎：\(picked.joined(separator: "、"))")
                .font(.system(size: 18, weight: .heavy)).foregroundStyle(.white).multilineTextAlignment(.center)
            Text(picked.isEmpty ? "不用想太久，第一感觉就好。" : "吃饭这件小事，也是在照顾这些。")
                .font(.system(size: 13.5, weight: .semibold)).foregroundStyle(PS.ink2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Self.all, id: \.0) { v in chip(v) }
            }
        }
        .sensoryFeedback(.selection, trigger: raw)
        .task {
            guard LaunchArgs.has("-fpPerk"), raw.isEmpty else { return }
            for v in ["健康", "省钱", "睡好觉"] {
                try? await Task.sleep(for: .milliseconds(600))
                toggle(v)
            }
        }
    }

    private func slot(_ i: Int) -> some View {
        Group {
            if i < picked.count, let v = Self.all.first(where: { $0.0 == picked[i] }) {
                Coin3D(angle: spin, size: 96, thickness: 10, lit: true) {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [hx(0xffd34d), hx(0xfec500), hx(0xb98200)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Circle().strokeBorder(hx(0xfff1b0), lineWidth: 2.5).padding(5)
                        VStack(spacing: 3) {
                            Image(systemName: v.1).font(.system(size: 24, weight: .bold))
                            Text(v.0).font(.system(size: 13.5, weight: .heavy))
                        }
                        .foregroundStyle(.black)
                    }
                }
                .shadow(color: hx(0xfec500).opacity(0.35), radius: 10)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
            } else {
                Circle().strokeBorder(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                    .frame(width: 96, height: 96)
                    .overlay(Text("\(i + 1)").font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(PS.ink3))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func chip(_ v: (String, String)) -> some View {
        let on = picked.contains(v.0)
        return Button { toggle(v.0) } label: {
            VStack(spacing: 6) {
                Image(systemName: v.1).font(.system(size: 19, weight: .bold))
                Text(v.0).font(.system(size: 13.5, weight: .bold))
            }
            .foregroundStyle(on ? PS.onRed : .white)
            .frame(maxWidth: .infinity).frame(height: 70)
            .background(on ? AnyShapeStyle(PS.red) : AnyShapeStyle(hx(0x1c1c1e)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.press(0.94))
    }

    private func toggle(_ n: String) {
        var p = picked
        if let i = p.firstIndex(of: n) { p.remove(at: i) } else {
            if p.count >= 3 { p.removeFirst() }
            p.append(n)
        }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { raw = p.joined(separator: ",") }
        withAnimation(.spring(response: 1.1, dampingFraction: 0.72)) { spin += 360 }
    }
}

// MARK: ENTJ 自己的历史排名

struct RankView: View {
    @Environment(AppModel.self) private var model
    @State private var weeks: [Wk] = []
    @State private var token = 0
    @State private var loaded = false

    struct Wk {
        let mon: String
        let ok: Int
        let logged: Int
        let mine: Bool
    }

    private var ranked: [Wk] {
        weeks.sorted { a, b in
            if a.ok != b.ok { return a.ok > b.ok }
            if a.logged != b.logged { return a.logged > b.logged }
            return a.mon > b.mon
        }
    }
    private var myRank: Int { ranked.firstIndex { $0.mine } ?? -1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Podium3D(crown: myRank >= 0 && myRank < 3 ? myRank : -1, token: token).frame(height: 220)
            podiumLabels
            headline
            if !ranked.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(ranked.prefix(12).enumerated()), id: \.offset) { i, w in row(i, w) }
                }
                .glassCard(cornerRadius: 16)
            }
        }
        .task { await load() }
    }

    private var podiumLabels: some View {
        HStack(spacing: 0) {
            ForEach([1, 0, 2], id: \.self) { place in
                VStack(spacing: 2) {
                    if place < ranked.count {
                        Text(ranked[place].mine ? "这周" : "\(Days5.md(ranked[place].mon)) 那周").font(.system(size: 12.5, weight: .heavy)).foregroundStyle(ranked[place].mine ? PS.red : .white)
                        Text("\(ranked[place].ok) 天").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(PS.ink3)
                    } else {
                        Text("—").font(.system(size: 12.5, weight: .heavy)).foregroundStyle(PS.ink3)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, -6)
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !loaded {
                Text(" ").font(.system(size: 20, weight: .heavy))
            } else if weeks.count < 2 || myRank < 0 {
                Text(myRank < 0 ? "这周还没开始记" : "再记一周，就能和自己比了").font(.system(size: 20, weight: .heavy)).foregroundStyle(.white)
                Text("每周按「吃够蛋白的天数」排，只和你自己比。").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            } else {
                Text(myRank == 0 ? "这周是你最近 \(weeks.count) 周里最好的一周" : "这周排第 \(myRank + 1) 名（最近 \(weeks.count) 周）")
                    .font(.system(size: 20, weight: .heavy)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                Text(myRank == 0 ? "保持住，下周还是你自己的对手。" : "第一名那周吃够 \(ranked[0].ok) 天，这周 \(ranked[myRank].ok) 天，还差 \(ranked[0].ok - ranked[myRank].ok) 天追平。")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ i: Int, _ w: Wk) -> some View {
        HStack(spacing: 12) {
            Text("\(i + 1)").font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundStyle(i < 3 ? PS.onRed : .white)
                .frame(width: 30, height: 30)
                .background(i == 0 ? AnyShapeStyle(PS.red) : (i < 3 ? AnyShapeStyle(i == 1 ? hx(0xc7c7cc) : hx(0xbd7a3a)) : AnyShapeStyle(hx(0x2c2c2e))), in: Circle())
            Text(w.mine ? "这周" : "\(Days5.md(w.mon)) 那周").font(.system(size: 15, weight: .bold)).foregroundStyle(w.mine ? PS.red : .white)
            Spacer()
            Text("吃够 \(w.ok) 天 · 记了 \(w.logged) 天").font(.system(size: 13, weight: .semibold, design: .monospaced)).foregroundStyle(PS.ink2)
        }
        .padding(.horizontal, 14).frame(height: 48)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(w.mine ? PS.red : .clear, lineWidth: 1.5).padding(3))
    }

    private func load() async {
        let all = await Days5.load(model, 84)
        let cal = Calendar(identifier: .iso8601)
        var map: [String: (Int, Int)] = [:]
        for r in all where Days5.logged(r) {
            guard let d = Days5.date(r.d), let mon = cal.dateInterval(of: .weekOfYear, for: d)?.start else { continue }
            let k = Days5.f.string(from: mon)
            var v = map[k] ?? (0, 0)
            if Days5.ok(r) { v.0 += 1 }
            v.1 += 1
            map[k] = v
        }
        let today = Days5.date(AppModel.today) ?? Date()
        let thisMon = cal.dateInterval(of: .weekOfYear, for: today).map { Days5.f.string(from: $0.start) } ?? ""
        weeks = map.map { Wk(mon: $0.key, ok: $0.value.0, logged: $0.value.1, mine: $0.key == thisMon) }
        loaded = true
        token += 1
    }
}

// MARK: ENFJ 带饭清单

extension LineBook {
    /// 整个换掉（改某一行的时候用）
    func set(_ rows: [[String]]) {
        let lines = rows.map { $0.map { $0.replacingOccurrences(of: "|", with: " ").replacingOccurrences(of: "\n", with: " ") }.joined(separator: "|") }
        UserDefaults.standard.set(lines.joined(separator: "\n"), forKey: key)
    }
}

struct CarryListView: View {
    private let book = LineBook(key: "fp.carry")
    @State private var rows: [[String]] = []
    @State private var who = ""
    @State private var what = ""
    @State private var price = ""
    @State private var copied = 0

    private func money(_ r: [String]) -> Double { Double(r.count > 2 ? r[2] : "") ?? 0 }
    private func paid(_ r: [String]) -> Bool { r.count > 3 && r[3] == "1" }
    private var total: Double { rows.reduce(0) { $0 + money($1) } }
    private var unpaid: Double { rows.filter { !paid($0) }.reduce(0) { $0 + money($1) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            summary
            if rows.isEmpty {
                Text("帮大家带饭前，把谁要什么记下来，就不会买错、忘收钱。").font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 16)
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, r in item(i, r) }
                }
            }
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    TextField("谁", text: $who).carryField().frame(width: 92)
                    TextField("要什么，比如 鸡腿饭加蛋", text: $what).carryField()
                }
                HStack(spacing: 10) {
                    TextField("多少钱", text: $price).keyboardType(.decimalPad).carryField().frame(width: 120)
                    GoldButton(title: "加一份", icon: "plus") { add() }
                        .opacity(who.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
                }
            }
            if !rows.isEmpty {
                HStack(spacing: 10) {
                    Button { copy() } label: {
                        Label(copied > 0 ? "复制好了" : "复制清单发群里", systemImage: copied > 0 ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 14.5, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 44).background(hx(0x2c2c2e), in: Capsule())
                    }
                    .buttonStyle(.press(0.96))
                    Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { book.set([]); rows = [] } } label: {
                        Label("清空", systemImage: "trash").font(.system(size: 14.5, weight: .bold)).foregroundStyle(PS.ink2)
                            .padding(.horizontal, 18).frame(height: 44).background(hx(0x1c1c1e), in: Capsule())
                    }
                    .buttonStyle(.press(0.96))
                }
            }
            Text("点右边的圆圈＝收到钱了，卡片会翻过来。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .onAppear {
            if LaunchArgs.has("-fpPerk") && book.rows.isEmpty {
                book.add(["小王", "鸡腿饭加蛋", "16", "1"])
                book.add(["阿杰", "牛肉面", "14", "0"])
                book.add(["小林", "麻辣香锅（微辣）", "22", "0"])
            }
            rows = book.rows
        }
        .sensoryFeedback(.success, trigger: copied)
        .sensoryFeedback(.impact(weight: .light), trigger: rows.count)
    }

    private var summary: some View {
        HStack(spacing: 0) {
            stat("\(rows.count)", "份")
            Divider().frame(height: 34).overlay(Color.white.opacity(0.1))
            stat("¥\(Fmt.yuan(total))", "一共")
            Divider().frame(height: 34).overlay(Color.white.opacity(0.1))
            stat("¥\(Fmt.yuan(unpaid))", "还没收", gold: unpaid > 0)
        }
        .padding(.vertical, 14)
        .glassCard(cornerRadius: 18)
        .depthTilt(4, shine: true, radius: 18)
    }

    private func stat(_ v: String, _ k: String, gold: Bool = false) -> some View {
        VStack(spacing: 3) {
            Text(v).font(.system(size: 22, weight: .black, design: .rounded)).foregroundStyle(gold ? PS.red : .white)
                .contentTransition(.numericText())
            Text(k).font(.system(size: 12, weight: .bold)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity)
    }

    private func item(_ i: Int, _ r: [String]) -> some View {
        let on = paid(r)
        return ZStack {
            HStack(spacing: 12) {
                Text(r.first ?? "").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(width: 44, height: 44).background(PS.red, in: Circle()).lineLimit(1).minimumScaleFactor(0.5)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.count > 1 && !r[1].isEmpty ? r[1] : "还没写要什么").font(.system(size: 15.5, weight: .bold)).foregroundStyle(.white)
                    Text("¥\(Fmt.yuan(money(r)))").font(.system(size: 13, weight: .semibold, design: .monospaced)).foregroundStyle(PS.ink2)
                }
                Spacer()
                check(i, on: false)
            }
            .padding(12)
            .background(hx(0x1c1c1e), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .modifier(FlipFace(back: false))
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 22, weight: .bold))
                Text("\(r.first ?? "") 的钱收到了 · ¥\(Fmt.yuan(money(r)))").font(.system(size: 15.5, weight: .heavy))
                Spacer()
                check(i, on: true)
            }
            .foregroundStyle(PS.onRed)
            .padding(12)
            .frame(maxHeight: .infinity)
            .background(PS.red, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .rotation3DEffect(.degrees(180), axis: (x: 1, y: 0, z: 0))
            .modifier(FlipFace(back: true))
        }
        .modifier(FlipRotate(angle: on ? 180 : 0, axis: (x: 1, y: 0, z: 0)))
        .animation(.spring(response: 0.55, dampingFraction: 0.78), value: on)
        .contextMenu {
            Button(role: .destructive) { book.remove(i); withAnimation { rows = book.rows } } label: { Label("删掉这一份", systemImage: "trash") }
        }
    }

    private func check(_ i: Int, on: Bool) -> some View {
        Button { toggle(i) } label: {
            Image(systemName: on ? "arrow.uturn.backward.circle.fill" : "circle")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(on ? PS.onRed : PS.ink2)
        }
        .buttonStyle(.press(0.9))
    }

    private func toggle(_ i: Int) {
        var all = rows
        guard all.indices.contains(i) else { return }
        while all[i].count < 4 { all[i].append("") }
        all[i][3] = all[i][3] == "1" ? "0" : "1"
        book.set(all)
        rows = all
    }

    private func add() {
        let w = who.trimmingCharacters(in: .whitespaces)
        guard !w.isEmpty else { return }
        let p = Double(price.replacingOccurrences(of: "¥", with: "")) ?? 0
        book.add([w, what.trimmingCharacters(in: .whitespaces), Fmt.yuan(p), "0"])
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { rows = book.rows }
        who = ""
        what = ""
        price = ""
    }

    private func copy() {
        var out = ["带饭清单（\(rows.count) 份，一共 ¥\(Fmt.yuan(total))）"]
        for (i, r) in rows.enumerated() {
            out.append("\(i + 1). \(r.first ?? "") \(r.count > 1 ? r[1] : "") ¥\(Fmt.yuan(money(r)))\(paid(r) ? " 已收" : "")")
        }
        UIPasteboard.general.string = out.joined(separator: "\n")
        copied += 1
    }
}

private extension View {
    func carryField() -> some View {
        self.font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 14).frame(height: 48)
            .background(hx(0x1c1c1e), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: INTP 为什么是这个数

struct WhyNumberView: View {
    let h: HomeVM
    @State private var shown = false

    private var w: Double { h.profile?.weight ?? 0 }
    private var ppk: Double { w > 0 ? h.T.protein / w : 0 }
    private var female: Bool { h.profile?.sex == "f" }
    private var bmr: Double? {
        guard let p = h.profile, let wt = p.weight, let ht = p.height, let age = p.age, wt > 0, ht > 0, age > 0 else { return nil }
        let base = 10 * wt + 6.25 * ht - 5 * age
        return female ? base - 161 : base + 5
    }
    private var fromMacros: Double { h.T.protein * 4 + h.T.fat * 9 + h.T.carb * 4 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ExtrudedSymbol(name: "function", size: 46).frame(width: 70, height: 70)
                Text("你的每个目标数字，都是这样一步步算出来的。").font(.system(size: 15, weight: .semibold)).foregroundStyle(PS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            step(0, "蛋白 \(Fmt.n(h.T.protein)) g", proteinBody)
            step(1, "热量 \(Fmt.n(h.T.kcal)) 千卡", kcalBody)
            step(2, "三大营养加起来", macroBody)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(150))
            shown = true
        }
    }

    private func step<C: View>(_ i: Int, _ title: String, _ content: C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("\(i + 1)").font(.system(size: 14, weight: .black, design: .rounded)).foregroundStyle(PS.onRed)
                    .frame(width: 26, height: 26).background(PS.red, in: Circle())
                Text(title).font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
        .modifier(FlipIn(i: i, on: shown))
    }

    private var proteinBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            if w > 0 {
                eq("体重 \(Fmt.one(w)) kg × 每公斤 \(Fmt.one(ppk)) g = \(Fmt.n(h.T.protein)) g")
                rangeBar
                Text("一般：保持 1.2–1.6，增肌 1.6–2.2，减脂 1.8–2.2（克 / 每公斤体重）。在「我的」里能自己改。")
                    .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("在「我的」里填了体重，这里会算给你看。").font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
            }
        }
    }

    private var rangeBar: some View {
        GeometryReader { g in
            let lo = 1.0, hi = 2.4
            let x = CGFloat((min(hi, max(lo, ppk)) - lo) / (hi - lo)) * g.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(hx(0x2c2c2e)).frame(height: 10)
                Capsule().fill(LinearGradient(colors: [hx(0x6e4c00), hx(0xfec500)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: g.size.width * CGFloat((2.2 - 1.2) / (hi - lo)), height: 10)
                    .offset(x: g.size.width * CGFloat((1.2 - lo) / (hi - lo)))
                Circle().fill(.white).frame(width: 20, height: 20)
                    .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                    .offset(x: (shown ? x : 0) - 10)
                    .animation(.spring(response: 0.9, dampingFraction: 0.7).delay(0.3), value: shown)
            }
            .frame(height: 22)
        }
        .frame(height: 22)
    }

    private var kcalBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let b = bmr {
                eq("基础代谢 = 10×\(Fmt.one(w)) + 6.25×\(Fmt.n(h.profile?.height ?? 0)) − 5×\(Fmt.n(h.profile?.age ?? 0)) \(female ? "− 161" : "+ 5") ≈ \(Fmt.n(b))")
                eq("目标 = 基础代谢 × \(String(format: "%.2f", h.T.kcal / b)) = \(Fmt.n(h.T.kcal))")
                Text("基础代谢是躺着不动一天要的热量（Mifflin-St Jeor 公式）。乘上的数包含了活动量和你的目标（增肌多一点、减脂少一点）。")
                    .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("在「我的」里填了身高、体重、年龄和性别，这里会把公式算给你看。").font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var macroBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            eq("蛋白 \(Fmt.n(h.T.protein)) g × 4 = \(Fmt.n(h.T.protein * 4))")
            eq("脂肪 \(Fmt.n(h.T.fat)) g × 9 = \(Fmt.n(h.T.fat * 9))")
            eq("碳水 \(Fmt.n(h.T.carb)) g × 4 = \(Fmt.n(h.T.carb * 4))")
            Divider().overlay(Color.white.opacity(0.1))
            eq("合计 ≈ \(Fmt.n(fromMacros)) 千卡（目标 \(Fmt.n(h.T.kcal))）")
            Text("1 克蛋白和碳水各有 4 千卡，1 克脂肪有 9 千卡。").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3)
        }
    }

    private func eq(_ s: String) -> some View {
        Text(s).font(.system(size: 14, weight: .semibold, design: .monospaced)).foregroundStyle(.white)
            .lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: INFP 小确幸罐子

struct JoyJarView: View {
    private let book = LineBook(key: "fp.joys")
    @State private var rows: [[String]] = []
    @State private var text = ""
    @State private var drop = 0
    @State private var shake = 0
    @State private var pick: [String]?
    @State private var flip = 0.0

    var body: some View {
        VStack(spacing: 14) {
            JoyJar3D(count: rows.count, drop: drop, shake: shake)
                .frame(height: 280)
                .contentShape(Rectangle())
                .onTapGesture { draw() }
            Text(rows.isEmpty ? "罐子还是空的" : "罐子里有 \(rows.count) 件开心的小事 · 点罐子抽一张")
                .font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink2)
            if let p = pick { note(p) }
            HStack(spacing: 10) {
                TextField("今天有什么小开心？比如 食堂阿姨多给了一勺", text: $text)
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(height: 48)
                    .background(hx(0x1c1c1e), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .submitLabel(.done)
                    .onSubmit { add() }
            }
            GoldButton(title: "放进罐子", icon: "star.fill", disabled: text.trimmingCharacters(in: .whitespaces).isEmpty) { add() }
                .padding(.bottom, Look.ti ? 20 : 0)
        }
        .onAppear {
            if LaunchArgs.has("-fpPerk") && book.rows.isEmpty {
                for t in ["食堂阿姨多给了一勺肉", "晚风很舒服", "跑完步喝到冰豆浆", "室友帮我带了早饭", "考试比想的简单", "下雨前赶到了宿舍", "楼下的桂花开了", "找到一家便宜的肠粉", "今天蛋白吃够了", "妈妈打电话来", "图书馆抢到靠窗的位", "做了一顿电锅饭"] {
                    book.add([AppModel.today, t])
                }
            }
            rows = book.rows
        }
        .task {
            guard LaunchArgs.has("-fpPerk") else { return }
            try? await Task.sleep(for: .seconds(3))
            text = "今天的番茄炒蛋很好吃"
            add()
            try? await Task.sleep(for: .seconds(2))
            draw()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: drop)
        .sensoryFeedback(.impact(weight: .medium), trigger: shake)
    }

    private func note(_ p: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(p.first.map { Days5.md($0) } ?? "").font(.system(size: 12, weight: .heavy, design: .monospaced)).foregroundStyle(Look.ti ? Color.white.opacity(0.55) : PS.onRed.opacity(0.6))
            Text(p.count > 1 ? p[1] : "").font(.system(size: 17, weight: .heavy)).foregroundStyle(Look.ti ? Color.white : PS.onRed).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(JoyNoteBG())
        .modifier(FlipRotate(angle: flip, axis: (x: 1, y: 0, z: 0)))
    }

    private func add() {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        book.add([AppModel.today, t])
        rows = book.rows
        text = ""
        drop += 1
    }

    private func draw() {
        guard !rows.isEmpty else { return }
        shake += 1
        let next = rows.randomElement()
        flip = 0
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { pick = nil }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            flip = -90
            pick = next
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) { flip = 0 }
        }
    }
}

// MARK: ENTP 随机挑战生成器

/// 一个转轮：字排在一个圆筒上，转到哪个停哪个
struct ReelView: View, Animatable {
    var pos: Double
    let items: [String]
    var animatableData: Double {
        get { pos }
        set { pos = newValue }
    }

    static func wrap(_ x: Double, _ n: Int) -> Double {
        let m = Double(n)
        var r = x.truncatingRemainder(dividingBy: m)
        if r < -m / 2 { r += m }
        if r >= m / 2 { r -= m }
        return r
    }

    var body: some View {
        ZStack {
            ForEach(0..<items.count, id: \.self) { i in
                let a = Self.wrap(Double(i) - pos, items.count) * 34
                Text(items[i])
                    .font(.system(size: 14.5, weight: .heavy))
                    .foregroundStyle(abs(a) < 12 ? Color.white : PS.ink2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .rotation3DEffect(.degrees(-a), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
                    .offset(y: CGFloat(sin(a * .pi / 180)) * 52)
                    .opacity(abs(a) < 86 ? cos(a * .pi / 180) : 0)
            }
        }
        .frame(height: 120)
        .clipped()
    }
}

struct ChallengeSlotView: View {
    static let reels: [[String]] = [
        ["今天午饭", "今天晚饭", "明天早饭", "这个周末", "下一顿"],
        ["只花 15 块吃够 30g 蛋白", "换一个没去过的窗口", "吃一样没吃过的蔬菜", "不喝饮料", "一顿里有三种颜色", "用电锅做一道菜", "主食换成粗粮"],
        ["拍照发给室友", "给这顿打个分", "叫上一个人一起", "记下来就算赢", "先猜热量再记"],
    ]
    private let book = LineBook(key: "fp.challenges")
    @State private var pos: [Double] = [0, 0, 0]
    @State private var lever = false
    @State private var spinning = false
    @State private var taken = 0
    @State private var accepted = false

    private func idx(_ k: Int) -> Int {
        let n = Self.reels[k].count
        return ((Int(pos[k].rounded()) % n) + n) % n
    }
    private var result: String { "\(Self.reels[0][idx(0)])：\(Self.reels[1][idx(1)])，再\(Self.reels[2][idx(2)])" }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                machine
                leverView
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(spinning ? "转呀转……" : "今天的挑战").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink2)
                Text(spinning ? " " : result).font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                GoldButton(title: accepted ? "接了！做完记一笔就算赢" : "接受挑战", icon: accepted ? "checkmark" : "flag.fill") { accept() }
                    .disabled(spinning || accepted)
                    .opacity(spinning ? 0.5 : 1)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 18)
            Text(taken > 0 ? "一共接过 \(taken) 个挑战。拉一下右边的拉杆，换一个。" : "拉一下右边的拉杆，三个转轮拼出今天的挑战。")
                .font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .onAppear {
            taken = book.rows.count
            pos = [Double.random(in: 0..<5).rounded(), Double.random(in: 0..<7).rounded(), Double.random(in: 0..<5).rounded()]
        }
        .task {
            guard LaunchArgs.has("-fpPerk") else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            pull()
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: lever)
        .sensoryFeedback(.success, trigger: accepted)
    }

    private var machine: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { k in
                ReelView(pos: pos[k], items: Self.reels[k])
                    .padding(.horizontal, 6)
                    .background(LinearGradient(colors: [hx(0x0a0a0a), hx(0x2c2c2e), hx(0x0a0a0a)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .frame(maxWidth: k == 1 ? .infinity : 86)
            }
        }
        .padding(8)
        .overlay(alignment: .center) {
            RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(PS.red, lineWidth: 2).frame(height: 44).padding(.horizontal, 4)
        }
        .background(hx(0x1c1c1e), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(PS.red.opacity(0.5), lineWidth: 1))
    }

    private var leverView: some View {
        VStack(spacing: 0) {
            Circle().fill(LinearGradient(colors: [hx(0xffd34d), hx(0xb98200)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 26, height: 26)
            Capsule().fill(LinearGradient(colors: [hx(0xd1d1d6), hx(0x8e8e93)], startPoint: .leading, endPoint: .trailing)).frame(width: 7, height: 70)
            RoundedRectangle(cornerRadius: 6).fill(hx(0x2c2c2e)).frame(width: 22, height: 26)
        }
        .rotation3DEffect(.degrees(lever ? 62 : 0), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
        .animation(.spring(response: 0.32, dampingFraction: 0.55), value: lever)
        .frame(width: 34)
        .contentShape(Rectangle())
        .onTapGesture { pull() }
    }

    private func pull() {
        guard !spinning else { return }
        spinning = true
        accepted = false
        lever = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            lever = false
        }
        for k in 0..<3 {
            let n = Self.reels[k].count
            let target = Int.random(in: 0..<n)
            let cur = idx(k)
            let delta = Double(n * (3 + k) + ((target - cur) % n + n) % n)
            withAnimation(.timingCurve(0.12, 0.9, 0.22, 1, duration: 1.5 + Double(k) * 0.45)) { pos[k] += delta }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(2450))
            spinning = false
        }
    }

    private func accept() {
        book.add([AppModel.today, result])
        taken = book.rows.count
        accepted = true
    }
}

// MARK: ENFP 冒险地图

struct AdventureMapView: View {
    @Environment(AppModel.self) private var model
    @State private var at = 0
    static let stages: [(String, Int, String)] = [
        ("新手村", 7, "house.fill"), ("食堂森林", 14, "tree.fill"), ("蛋白山", 30, "mountain.2.fill"),
        ("自律海", 60, "water.waves"), ("饭票城堡", 100, "building.columns.fill"), ("传说之地", 200, "crown.fill"),
    ]

    private var days: Int { Int(model.stats?.days ?? 0) }
    /// 现在在第几关（从 0 开始）、这一关从第几天开始、这一关一共几步
    private var stage: (Int, Int, Int) {
        var start = 0
        for (i, s) in Self.stages.enumerated() {
            if days < start + s.1 || i == Self.stages.count - 1 { return (i, start, s.1) }
            start += s.1
        }
        return (0, 0, 7)
    }
    private var nodes: Int { min(stage.2, 14) }
    private var perNode: Double { Double(stage.2) / Double(nodes) }
    private var target: Int { min(nodes, Int(Double(days - stage.1) / perNode)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("第 \(stage.0 + 1) 关 · \(Self.stages[stage.0].0)").font(.system(size: 22, weight: .heavy)).foregroundStyle(.white)
                Text("一共记了 \(days) 天 · 这一关走了 \(min(stage.2, days - stage.1)) / \(stage.2) 步").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(PS.ink2)
            }
            map.frame(height: 360)
            if stage.0 + 1 < Self.stages.count {
                HStack(spacing: 10) {
                    Image(systemName: Self.stages[stage.0 + 1].2).font(.system(size: 18, weight: .bold)).foregroundStyle(PS.red)
                    Text("再记 \(max(0, stage.1 + stage.2 - days)) 天，到「\(Self.stages[stage.0 + 1].0)」").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                    Spacer()
                }
                .padding(14)
                .glassCard(cornerRadius: 16)
            }
            Text("每记一天走一步。断了也不会退回去。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .task {
            at = 0
            try? await Task.sleep(for: .milliseconds(500))
            while at < target {
                try? await Task.sleep(for: .milliseconds(150))
                withAnimation(.spring(response: 0.32, dampingFraction: 0.62)) { at += 1 }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: at)
    }

    private func point(_ i: Int, _ size: CGSize) -> CGPoint {
        let t = Double(i) / Double(max(1, nodes))
        let x = size.width * (0.5 + 0.36 * CGFloat(sin(t * .pi * 3)))
        let y = size.height * (0.94 - 0.86 * CGFloat(t))
        return CGPoint(x: x, y: y)
    }

    private var map: some View {
        GeometryReader { g in
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(hx(0x1c1c1e))
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(PS.red.opacity(0.35), lineWidth: 1))
                Path { p in
                    p.move(to: point(0, g.size))
                    for i in 1...nodes { p.addLine(to: point(i, g.size)) }
                }
                .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round, dash: [1, 14]))
                Path { p in
                    p.move(to: point(0, g.size))
                    if at > 0 { for i in 1...at { p.addLine(to: point(i, g.size)) } }
                }
                .stroke(PS.red, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                ForEach(0...nodes, id: \.self) { i in
                    Circle()
                        .fill(i <= at ? PS.red : hx(0x3a3a3c))
                        .frame(width: i == nodes ? 30 : 16, height: i == nodes ? 30 : 16)
                        .overlay {
                            if i == nodes {
                                Image(systemName: Self.stages[stage.0].2).font(.system(size: 13, weight: .black)).foregroundStyle(i <= at ? PS.onRed : PS.ink2)
                            }
                        }
                        .position(point(i, g.size))
                }
            }
            .rotation3DEffect(.degrees(46), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.6)
            .overlay {
                pin.position(pinSpot(g.size))
            }
        }
    }

    /// 地图往后倒以后，图钉要站在倒下去的那个点上：按透视把点换算到屏幕上
    private func pinSpot(_ size: CGSize) -> CGPoint {
        let p = point(at, size)
        let a = 46.0 * .pi / 180
        let dy = Double(size.height - p.y)
        let z = dy * sin(a)
        let k = 1 / (1 + z / (Double(max(size.width, size.height)) / 0.6) )
        let y = Double(size.height) - dy * cos(a) * k
        let x = Double(size.width) / 2 + Double(p.x - size.width / 2) * k
        return CGPoint(x: x, y: y - 26)
    }

    private var pin: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle().fill(LinearGradient(colors: [hx(0xffd34d), hx(0xb98200)], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 40, height: 40)
                Image(systemName: "fork.knife").font(.system(size: 17, weight: .black)).foregroundStyle(.black)
            }
            PinTip().fill(hx(0xb98200)).frame(width: 14, height: 12)
        }
        .shadow(color: .black.opacity(0.6), radius: 6, y: 4)
    }
}

private struct PinTip: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// 6.9.2 小确幸抽到的那张：钛与光里是玻璃卡 + 白字（以前是一整块亮色，把黑夜打断了）
private struct JoyNoteBG: ViewModifier {
    func body(content: Content) -> some View {
        if Look.ti { content.glassCard(cornerRadius: 16) }
        else { content.background(LinearGradient(colors: [hx(0xffd34d), hx(0xfec500)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 16, style: .continuous)) }
    }
}
