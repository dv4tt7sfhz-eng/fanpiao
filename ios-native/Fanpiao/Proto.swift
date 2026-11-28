import SwiftUI

// MARK: - 5.2 方案：从第一性原理重做首页（截图用 -fpHome a|b|c）
//
// 用户每天只做两件事：饭前问「这顿吃什么」，饭后告诉 App「我吃了什么」。
// 三个方案都把这两件事放到最大；学堂、囤货柜、身体数据这些往后放。
//   A「下一顿」：一张大卡片只说下一顿，下面一个大大的「吃了」。
//   B「今天一条线」：早中晚按时间排一列，现在这顿展开，右下角一个「记一笔」。
//   C「管饭猫说」：像聊天一样，猫告诉你这顿吃什么；底部一直有输入条，打字或拍照就能记。

enum ProtoKind: String {
    case a, b, c
    static var current: ProtoKind? { LaunchArgs.value("-fpHome").flatMap { ProtoKind(rawValue: $0) } }
}

enum PS {
    static let bg = hx(0x0c0a0b)
    static let card = hx(0x161112)
    static let card2 = hx(0x1e1618)
    static let line = Color.white.opacity(0.08)
    static let red = hx(0xe8434c)
    static let ink = Color.white.opacity(0.95)
    static let ink2 = Color.white.opacity(0.6)
    static let ink3 = Color.white.opacity(0.36)
    static let pro = hx(0xa9d38f)
}

/// 今天：按饭点排好的几顿、现在该看哪一顿
struct DayPlan {
    struct M: Identifiable {
        let meal: Meal
        let time: Double
        var id: String { meal.slot }
        var done: Bool { meal.items.allSatisfy(\.done) }
        var name: String { meal.name }
        var eaten: Totals {
            var t = Totals()
            for it in meal.items where it.done { t.kcal += it.kcal; t.p += it.p; t.cost += it.cost }
            return t
        }
    }
    let h: HomeVM
    let meals: [M]
    let focus: M?
    let hour: Double

    init(_ h: HomeVM, hour: Double) {
        self.h = h
        self.hour = hour
        let t = Route.times
        let tm: [String: Double] = ["b": t.b, "l": t.l, "s": (t.l + t.d) / 2 + 0.5, "d": t.d]
        let ms = h.meals.filter { !$0.skip && !$0.items.isEmpty }
            .map { M(meal: $0, time: tm[$0.slot] ?? 12) }
            .sorted { $0.time < $1.time }
        meals = ms
        let pending = ms.filter { !$0.done }
        focus = pending.first(where: { $0.time >= hour - 2 }) ?? pending.first
    }

    var later: [M] {
        guard let f = focus else { return [] }
        return meals.filter { !$0.done && $0.id != f.id }
    }
    var doneMeals: [M] { meals.filter(\.done) }
    var proteinLeft: Double { max(0, h.T.protein - h.eaten.p) }
    var proteinFrac: Double { h.T.protein > 0 ? min(1, h.eaten.p / h.T.protein) : 0 }
    var kcalFrac: Double { h.T.kcal > 0 ? min(1, h.eaten.kcal / h.T.kcal) : 0 }
    var costFrac: Double { h.budget > 0 ? min(1, h.eaten.cost / h.budget) : 0 }
}

enum PF {
    static func time(_ t: Double) -> String {
        let h = Int(t), m = Int(((t - Double(h)) * 60).rounded())
        return String(format: "%d:%02d", h, m)
    }
    /// 「2 个(100g)」→ ("2 个", "200g")
    static func amount(_ it: MealItem) -> (String, String?) {
        let u = it.u
        if let open = u.firstIndex(of: "("), u.hasSuffix(")") {
            let base = String(u[..<open])
            let inner = String(u[u.index(after: open)..<u.index(before: u.endIndex)])
            let digits = String(inner.prefix { $0.isNumber || $0 == "." })
            let unit = String(inner.dropFirst(digits.count))
            if let g = Double(digits) { return ("\(it.qtyText) \(base)", "约 \(Fmt.n(g * it.qty))\(unit)") }
            return ("\(it.qtyText) \(base)", nil)
        }
        if u == "100g" { return ("\(Fmt.n(it.qty * 100))g", nil) }
        return ("\(it.qtyText) \(u)", nil)
    }
    /// 食堂这种笼统的菜，直接告诉他怎么打
    static func hint(_ n: String) -> String? {
        ["食堂荤菜": "鸡腿、鱼、瘦肉，选一样", "食堂素菜": "绿叶菜优先", "食堂米饭": "米饭一两约 50 克"][n]
    }
    static func mode(_ m: String) -> String? {
        ["外食": "去食堂", "自己做": "自己做", "不开火": "不用开火"][m]
    }
    static func list(_ items: [MealItem]) -> String {
        items.map { "\($0.n) \(amount($0).0)" }.joined(separator: "、")
    }
    static func date(_ day: String) -> String {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return day }
        var c = DateComponents(); c.year = p[0]; c.month = p[1]; c.day = p[2]
        let d = Calendar(identifier: .gregorian).date(from: c) ?? Date()
        let w = L.weekdays[Calendar(identifier: .gregorian).component(.weekday, from: d) - 1]
        return "\(p[1])月\(p[2])日 周\(w)"
    }
}

struct SlotPick: Identifiable { let slot: String; var id: String { slot } }

// MARK: - 外壳：A、B 有底栏；C 没有底栏

struct ProtoRoot: View {
    let kind: ProtoKind
    @Environment(AppModel.self) private var model
    @State private var recordB: SlotPick?

    var body: some View {
        @Bindable var model = model
        Group {
            switch kind {
            case .a, .b:
                TabView {
                    Tab("今天", systemImage: "fork.knife") { home }
                    Tab("这周", systemImage: "chart.bar.fill") { ProtoPlaceholder(title: "这周", text: "每天吃够没有、花了多少钱") }
                    Tab("我的", systemImage: "person.fill") { ProtoPlaceholder(title: "我的", text: "目标、预算、饭点、囤货柜、学堂都放这里") }
                }
                .modifier(RecordAccessory(on: kind == .b) {
                    let s = model.home.flatMap { DayPlan($0, hour: model.hour).focus?.id } ?? Route.guessSlot()
                    recordB = SlotPick(slot: s)
                })
            case .c:
                home
            }
        }
        .tint(PS.red)
        .background(PS.bg.ignoresSafeArea())
        .overlay(alignment: .top) {
            if let t = model.toast {
                ToastView(text: t).transition(.move(edge: .top).combined(with: .opacity)).allowsHitTesting(false)
            }
        }
        .animation(Motion.quick, value: model.toast)
        .sheet(item: $model.route) { r in RouteView(route: r) }
        .task { await setup() }
    }

    @ViewBuilder private var home: some View {
        switch kind {
        case .a: ProtoA()
        case .b: ProtoB(record: $recordB)
        case .c: ProtoC()
        }
    }

    /// 截图用：-fpFresh 换一份干净的示例；-fpEaten b,l 只把这几顿打勾；-fpAte l:o_hmj 午饭吃了别的
    private func setup() async {
        if LaunchArgs.has("-fpFresh") { model.protoReset() }
        await model.refresh()
        if let e = LaunchArgs.value("-fpEaten") {
            let want = Set(e.split(separator: ",").map(String.init))
            for m in model.home?.meals ?? [] {
                for it in m.items where it.done != want.contains(m.slot) { await model.toggle(m.slot, it.i) }
            }
        }
        if let a = LaunchArgs.value("-fpAte") {
            let p = a.split(separator: ":").map(String.init)
            if p.count == 2 {
                await model.addFood(p[0], id: p[1], qty: 1, done: true)
                await model.rebalance(p[0])
            }
        }
        model.moment = nil
        model.toast = nil
    }
}

/// 方案 B：底栏上面一直有一条「记一笔」（系统的液态玻璃浮窗）
struct RecordAccessory: ViewModifier {
    let on: Bool
    let tap: () -> Void
    func body(content: Content) -> some View {
        if on {
            if #available(iOS 26.0, *) {
                content.tabViewBottomAccessory {
                    Button(action: tap) {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(PS.red)
                            Text("记一笔").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.ink)
                            Text("吃了什么都能记").font(.system(size: 13, weight: .medium)).foregroundStyle(PS.ink2)
                            Spacer(minLength: 0)
                            Image(systemName: "camera.fill").font(.system(size: 16, weight: .bold)).foregroundStyle(PS.ink2)
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                content
            }
        } else {
            content
        }
    }
}

struct ProtoPlaceholder: View {
    let title: String
    let text: String
    var body: some View {
        VStack(spacing: 10) {
            Text(title).font(.system(size: 28, weight: .heavy)).foregroundStyle(PS.ink)
            Text(text).font(.system(size: 15)).foregroundStyle(PS.ink2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PS.bg.ignoresSafeArea())
    }
}

// MARK: - 共用的小零件

/// 一样菜：名字（+ 食堂怎么打），右边写吃多少
struct FoodLine: View {
    let it: MealItem
    var big = true
    var body: some View {
        let a = PF.amount(it)
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(it.n).font(.system(size: big ? 19 : 16, weight: .bold)).foregroundStyle(.white)
                if let h = PF.hint(it.n) {
                    Text(h).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white.opacity(0.66))
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
                Text(a.0).font(.system(size: big ? 18 : 15.5, weight: .semibold)).foregroundStyle(.white)
                if let g = a.1 {
                    Text(g).font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.58))
                }
            }
        }
    }
}

/// 一行三个数：这顿多少钱、多少千卡、多少蛋白
struct MealSums: View {
    let s: Totals
    var body: some View {
        HStack(spacing: 14) {
            sum("¥", Fmt.yuan(s.cost), "")
            sum("", Fmt.n(s.kcal), " 千卡")
            sum("蛋白 ", Fmt.n(s.p), "g")
            Spacer(minLength: 0)
        }
    }
    private func sum(_ a: String, _ v: String, _ b: String) -> some View {
        (Text(a).font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.7))
         + Text(v).font(.system(size: 17, weight: .heavy)).foregroundColor(.white)
         + Text(b).font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.7)))
    }
}

/// 一根细进度条
struct Bar: View {
    let frac: Double
    let color: Color
    var h: CGFloat = 8
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.09))
                Capsule().fill(color).frame(width: max(h, g.size.width * frac))
            }
        }
        .frame(height: h)
    }
}

/// 刚记好一顿：绿色的小条
struct AteBanner: View {
    let m: DayPlan.M
    let left: Double
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(PS.pro)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(m.name)记好了 · 蛋白 +\(Fmt.n(m.eaten.p))g").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink)
                Text(left > 0 ? "今天还差 \(Fmt.n(left))g，后面几顿已经按这个重新排好" : "今天的蛋白已经够了").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .glassCard(cornerRadius: 18, tint: PS.pro.opacity(0.14))
    }
}

/// 截图用：-fpRecord 一打开就弹出「吃了什么」
func protoWantsRecord() -> Bool { LaunchArgs.has("-fpRecord") }

// MARK: - 记录：吃了别的（A、B 用同一个）

struct RecordSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var slot: String
    var showSlots = false
    @State private var q: String = LaunchArgs.value("-fpQuery") ?? ""
    @State private var foods: [Food] = []
    @State private var hits: [LibHit] = []

    private var dishes: [Food] {
        let k = q.trimmingCharacters(in: .whitespaces)
        if k.isEmpty { return Array(foods.filter(\.out).prefix(8)) }
        return foods.filter { $0.n.contains(k) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("\(slotName(slot))吃了什么？").font(.system(size: 26, weight: .heavy)).foregroundStyle(PS.ink)
                    .padding(.top, 26)
                if showSlots { slotChips }
                HStack(spacing: 10) {
                    tile("camera.fill", "拍一下", "AI 帮你估算") { dismiss(); model.route = .snap }
                    tile("circle.lefthalf.filled", "照计划吃了一半", "这顿按一半记") {}
                }
                searchField
                if q.isEmpty {
                    Text("常吃的").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                }
                VStack(spacing: 0) {
                    ForEach(dishes) { f in
                        row(f.n, "1 \(f.u) · \(Fmt.n(f.k)) 千卡 · 蛋白 \(Fmt.n(f.p))g") {
                            Task { await model.addFood(slot, id: f.id, qty: 1, done: true); await model.rebalance(slot); dismiss() }
                        }
                    }
                    if !q.isEmpty {
                        ForEach(hits.prefix(6)) { x in
                            row(x.n, "每 100 克 · \(Fmt.n(x.k)) 千卡 · 蛋白 \(Fmt.one(x.p))g") {
                                Task { await model.addLib(x, grams: 100, slot: slot, done: true); await model.rebalance(slot); dismiss() }
                            }
                        }
                    }
                }
                .background(PS.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                if !q.isEmpty {
                    Text("没搜到？常吃的点一下就记上").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 4)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(foods.filter(\.out).prefix(10)) { f in
                            Button {
                                Task { await model.addFood(slot, id: f.id, qty: 1, done: true); await model.rebalance(slot); dismiss() }
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.n).font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink).lineLimit(1)
                                    Text("\(Fmt.n(f.k)) 千卡 · 蛋白 \(Fmt.n(f.p))g").font(.system(size: 12)).foregroundStyle(PS.ink2)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14).padding(.vertical, 11)
                                .background(PS.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.large])
        .presentationBackground(hx(0x120d0e))
        .task {
            foods = (await model.foods())?.foods ?? []
            await runSearch()
        }
        .onChange(of: q) { Task { await runSearch() } }
    }

    private func runSearch() async {
        let k = q.trimmingCharacters(in: .whitespaces)
        hits = k.isEmpty ? [] : await model.search(k)
    }

    private var slotChips: some View {
        HStack(spacing: 8) {
            ForEach(["b", "l", "s", "d"], id: \.self) { s in
                Button { slot = s } label: {
                    Text(slotName(s)).font(.system(size: 15, weight: .bold))
                        .foregroundStyle(slot == s ? Color.black : PS.ink)
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .background(slot == s ? Color.white : PS.card2, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .semibold)).foregroundStyle(PS.ink3)
            TextField("", text: $q, prompt: Text("搜一搜，比如 黄焖鸡、鸡腿饭").foregroundColor(PS.ink3))
                .font(.system(size: 17, weight: .medium)).foregroundStyle(PS.ink)
            if !q.isEmpty {
                Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(PS.ink3) }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16).frame(height: 52)
        .background(PS.card2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func tile(_ icon: String, _ t: String, _ s: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.system(size: 22, weight: .bold)).foregroundStyle(PS.red)
                Text(t).font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.ink)
                Text(s).font(.system(size: 12.5)).foregroundStyle(PS.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(PS.card2, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func row(_ n: String, _ sub: String, _ add: @escaping () -> Void) -> some View {
        Button(action: add) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(n).font(.system(size: 17, weight: .bold)).foregroundStyle(PS.ink)
                    Text(sub).font(.system(size: 13)).foregroundStyle(PS.ink2)
                }
                Spacer(minLength: 8)
                Image(systemName: "plus.circle.fill").font(.system(size: 26)).foregroundStyle(PS.red)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
            .overlay(alignment: .bottom) { Rectangle().fill(PS.line).frame(height: 1).padding(.leading, 16) }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 方案 A「下一顿」

struct ProtoA: View {
    @Environment(AppModel.self) private var model
    @State private var record: SlotPick?
    @State private var justAte: String? = LaunchArgs.value("-fpJustAte")

    var body: some View {
        ScrollView {
            if let h = model.home {
                let d = DayPlan(h, hour: model.hour)
                VStack(alignment: .leading, spacing: 16) {
                    header(d)
                    if let s = justAte, let m = d.meals.first(where: { $0.id == s }) {
                        AteBanner(m: m, left: d.proteinLeft)
                    }
                    if let f = d.focus {
                        nowCard(f, d)
                    }
                    if !d.later.isEmpty {
                        section("接下来")
                        VStack(spacing: 8) { ForEach(d.later) { m in laterRow(m) } }
                    }
                    if !d.doneMeals.isEmpty {
                        section("已经吃了")
                        VStack(spacing: 8) { ForEach(d.doneMeals) { m in doneRow(m) } }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 110)
            }
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) {
            RadialGradient(colors: [hx(0x5a1018).opacity(0.55), .clear], center: .top, startRadius: 0, endRadius: 420)
                .frame(height: 520).ignoresSafeArea()
        }
        .background(PS.bg.ignoresSafeArea())
        .sheet(item: $record) { p in RecordSheet(slot: p.slot) }
        .task {
            guard protoWantsRecord() else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            if let h = model.home, let f = DayPlan(h, hour: model.hour).focus { record = SlotPick(slot: f.id) }
        }
    }

    private func header(_ d: DayPlan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(PF.date(d.h.date)).font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
                Spacer()
                Label("\(Fmt.n(d.h.streak)) 天", systemImage: "flame.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.red)
            }
            (Text(d.proteinLeft > 0 ? "今天还差 " : "今天蛋白够了")
             + Text(d.proteinLeft > 0 ? "\(Fmt.n(d.proteinLeft))g" : "").foregroundColor(PS.pro)
             + Text(d.proteinLeft > 0 ? " 蛋白" : ""))
                .font(.system(size: 30, weight: .heavy)).foregroundStyle(PS.ink)
            Bar(frac: d.proteinFrac, color: PS.pro, h: 9)
            HStack(spacing: 16) {
                Text("蛋白 \(Fmt.n(d.h.eaten.p)) / \(Fmt.n(d.h.T.protein))g")
                Text("热量 \(Fmt.k(d.h.eaten.kcal)) / \(Fmt.k(d.h.T.kcal))")
                Text("已花 ¥\(Fmt.yuan(d.h.eaten.cost))")
            }
            .font(.system(size: 13, weight: .medium)).foregroundStyle(PS.ink2)
        }
        .padding(.top, 4)
    }

    private func nowCard(_ m: DayPlan.M, _ d: DayPlan) -> some View {
        let soon = abs(d.hour - m.time) < 1.5
        let hrs = m.time - d.hour
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(soon ? "现在吃这个" : (hrs > 0 ? "下一顿 · \(Fmt.one(hrs)) 小时后" : "这顿还没记"))
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.75))
                Spacer()
                if let md = PF.mode(m.meal.mode) {
                    Text(md).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 11).padding(.vertical, 5)
                        .background(Color.black.opacity(0.22), in: Capsule())
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(m.name).font(.system(size: 34, weight: .black)).foregroundStyle(.white)
                Text(PF.time(m.time)).font(.system(size: 18, weight: .bold)).foregroundStyle(.white.opacity(0.7))
            }
            .padding(.top, 4)
            VStack(spacing: 14) {
                ForEach(m.meal.items.filter { !$0.done }) { it in FoodLine(it: it) }
            }
            .padding(.vertical, 18)
            .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1) }
            .padding(.top, 14)
            MealSums(s: m.meal.sum).padding(.top, 14)
            Button {
                Task { await model.eatMeal(m.id); justAte = m.id }
            } label: {
                Label("吃了", systemImage: "checkmark").font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(hx(0x1a0608))
                    .frame(maxWidth: .infinity).frame(height: 58)
                    .background(Color.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 18)
            HStack(spacing: 10) {
                small("pencil", "吃了别的") { record = SlotPick(slot: m.id) }
                small("camera.fill", "拍一下") { model.route = .snap }
                small("arrow.triangle.2.circlepath", "换一个") { Task { await model.replan() } }
            }
            .padding(.top, 10)
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(stops: [
                    .init(color: hx(0xf0505a), location: 0),
                    .init(color: hx(0xc92f3b), location: 0.45),
                    .init(color: hx(0x7c1520), location: 1)
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
        }
        .shadow(color: PS.red.opacity(0.35), radius: 26, y: 10)
    }

    private func small(_ icon: String, _ t: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Label(t, systemImage: icon).font(.system(size: 14.5, weight: .bold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(Color.black.opacity(0.24), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func section(_ t: String) -> some View {
        Text(t).font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.ink2).padding(.top, 6)
    }

    private func laterRow(_ m: DayPlan.M) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(m.name).font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.ink)
                    Text(PF.time(m.time)).font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink3)
                }
                Text(PF.list(m.meal.items)).font(.system(size: 13.5)).foregroundStyle(PS.ink2).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text("蛋白 \(Fmt.n(m.meal.sum.p))g").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.pro)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink3)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(PS.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func doneRow(_ m: DayPlan.M) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(PS.pro)
            VStack(alignment: .leading, spacing: 3) {
                Text(m.name).font(.system(size: 16, weight: .bold)).foregroundStyle(PS.ink2)
                Text(PF.list(m.meal.items.filter(\.done))).font(.system(size: 13)).foregroundStyle(PS.ink3).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text("+\(Fmt.n(m.eaten.p))g").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink3)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(PS.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - 方案 B「今天一条线」

struct ProtoB: View {
    @Environment(AppModel.self) private var model
    @Binding var record: SlotPick?
    @State private var justAte: String? = LaunchArgs.value("-fpJustAte")

    private var focusID: String? { model.home.flatMap { DayPlan($0, hour: model.hour).focus?.id } }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if let h = model.home {
                    let d = DayPlan(h, hour: model.hour)
                    VStack(alignment: .leading, spacing: 18) {
                        header(d)
                        if let s = justAte, let m = d.meals.first(where: { $0.id == s }) {
                            AteBanner(m: m, left: d.proteinLeft)
                        }
                        VStack(spacing: 0) {
                            ForEach(Array(d.meals.enumerated()), id: \.element.id) { i, m in
                                node(m, d: d, last: i == d.meals.count - 1).id(m.id)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 130)
                }
            }
            .scrollIndicators(.hidden)
            // 打开就滑到「现在」这一顿，按钮落在底栏上面
            .task(id: focusID) {
                guard let f = focusID else { return }
                try? await Task.sleep(for: .milliseconds(700))
                withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { proxy.scrollTo(f, anchor: UnitPoint(x: 0.5, y: 0.42)) }
            }
        }
        .background(PS.bg.ignoresSafeArea())
        .sheet(item: $record) { p in RecordSheet(slot: p.slot, showSlots: true) }
        .task {
            guard protoWantsRecord() else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            if let h = model.home, let f = DayPlan(h, hour: model.hour).focus { record = SlotPick(slot: f.id) }
        }
    }

    private func header(_ d: DayPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(PF.date(d.h.date)).font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
            Text("今天").font(.system(size: 34, weight: .black)).foregroundStyle(PS.ink)
            HStack(spacing: 0) {
                ring(d.proteinFrac, PS.pro, "\(Fmt.n(d.h.eaten.p))g", "蛋白 / \(Fmt.n(d.h.T.protein))g")
                ring(d.kcalFrac, hx(0xf0a25a), Fmt.k(d.h.eaten.kcal), "千卡 / \(Fmt.k(d.h.T.kcal))")
                ring(d.costFrac, hx(0x8fb8e8), "¥\(Fmt.yuan(d.h.eaten.cost))", "花了 / ¥\(Fmt.n(d.h.budget))")
            }
            .padding(.vertical, 16)
            .background(PS.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func ring(_ f: Double, _ c: Color, _ v: String, _ t: String) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.09), lineWidth: 7)
                Circle().trim(from: 0, to: max(0.02, f)).stroke(c, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                Text(v).font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.ink).minimumScaleFactor(0.7).lineLimit(1).padding(.horizontal, 8)
            }
            .frame(width: 76, height: 76)
            Text(t).font(.system(size: 12, weight: .medium)).foregroundStyle(PS.ink2)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func node(_ m: DayPlan.M, d: DayPlan, last: Bool) -> some View {
        let isNow = d.focus?.id == m.id
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(PF.time(m.time)).font(.system(size: 13, weight: .bold)).foregroundStyle(isNow ? PS.ink : PS.ink3)
                    .frame(height: 22)
                ZStack {
                    if m.done {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundStyle(PS.pro)
                    } else if isNow {
                        Circle().fill(PS.red).frame(width: 14, height: 14)
                            .background(Circle().fill(PS.red.opacity(0.3)).frame(width: 26, height: 26))
                    } else {
                        Circle().strokeBorder(PS.ink3, lineWidth: 2).frame(width: 14, height: 14)
                    }
                }
                .frame(height: 26)
                if !last {
                    Rectangle().fill(PS.line).frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            .frame(width: 44)
            Group {
                if isNow { nowCard(m) } else { smallCard(m) }
            }
            .padding(.bottom, 14)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func smallCard(_ m: DayPlan.M) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(m.name).font(.system(size: 17, weight: .heavy)).foregroundStyle(m.done ? PS.ink2 : PS.ink)
                    if m.done { Text("吃了").font(.system(size: 12.5, weight: .bold)).foregroundStyle(PS.pro) }
                }
                Text(PF.list(m.done ? m.meal.items.filter(\.done) : m.meal.items)).font(.system(size: 13.5)).foregroundStyle(m.done ? PS.ink3 : PS.ink2).lineLimit(2)
            }
            Spacer(minLength: 6)
            Text("蛋白 \(Fmt.n(m.done ? m.eaten.p : m.meal.sum.p))g").font(.system(size: 13, weight: .bold)).foregroundStyle(m.done ? PS.ink3 : PS.pro)
        }
        .padding(.horizontal, 15).padding(.vertical, 13)
        .background(PS.card.opacity(m.done ? 0.55 : 1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func nowCard(_ m: DayPlan.M) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(m.name).font(.system(size: 26, weight: .black)).foregroundStyle(.white)
                Text("现在").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(PS.red, in: Capsule())
                Spacer()
                if let md = PF.mode(m.meal.mode) {
                    Text(md).font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
                }
            }
            VStack(spacing: 13) {
                ForEach(m.meal.items.filter { !$0.done }) { it in FoodLine(it: it, big: false) }
            }
            .padding(.vertical, 16)
            MealSums(s: m.meal.sum)
            HStack(spacing: 10) {
                Button { Task { await model.eatMeal(m.id); justAte = m.id } } label: {
                    Label("吃了", systemImage: "checkmark").font(.system(size: 17, weight: .heavy)).foregroundStyle(hx(0x1a0608))
                        .frame(maxWidth: .infinity).frame(height: 50).background(Color.white, in: Capsule())
                }
                .buttonStyle(.plain)
                Button { record = SlotPick(slot: m.id) } label: {
                    Text("吃了别的").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 50).background(Color.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 16)
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [hx(0x3a1419), hx(0x1c1012)], startPoint: .top, endPoint: .bottom))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(PS.red.opacity(0.7), lineWidth: 1.5)
        }
        .shadow(color: PS.red.opacity(0.25), radius: 18, y: 6)
    }
}

// MARK: - 方案 C「管饭猫说」

struct ProtoC: View {
    @Environment(AppModel.self) private var model
    @State private var q: String = LaunchArgs.value("-fpQuery") ?? ""
    @State private var foods: [Food] = []
    @State private var hits: [LibHit] = []

    var body: some View {
        VStack(spacing: 0) {
            if let h = model.home {
                let d = DayPlan(h, hour: model.hour)
                topBar(d)
                GeometryReader { geo in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            welcome
                            Spacer(minLength: 8)
                            Text(PF.date(h.date)).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3)
                                .frame(maxWidth: .infinity).padding(.top, 10)
                            ForEach(d.doneMeals) { m in doneThread(m) }
                            if let f = d.focus { nowBubble(f, d) }
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 14)
                        .frame(minHeight: geo.size.height, alignment: .top)
                    }
                    .defaultScrollAnchor(.bottom)
                    .scrollIndicators(.hidden)
                }
                bottom(d)
            }
        }
        .background(PS.bg.ignoresSafeArea())
        .task {
            foods = (await model.foods())?.foods ?? []
            await runSearch()
        }
        .onChange(of: q) { Task { await runSearch() } }
    }

    private func runSearch() async {
        let k = q.trimmingCharacters(in: .whitespaces)
        hits = k.isEmpty ? [] : await model.search(k)
    }

    private var welcome: some View {
        VStack(spacing: 10) {
            avatar(96)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                .shadow(color: PS.red.opacity(0.45), radius: 24)
            Text("我是管饭猫").font(.system(size: 20, weight: .heavy)).foregroundStyle(PS.ink)
            Text("每顿吃什么我来安排，吃完告诉我一声就行").font(.system(size: 14)).foregroundStyle(PS.ink2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 26)
    }

    private func avatar(_ d: CGFloat) -> some View {
        Image("catAvatar").resizable().scaledToFill()
            .frame(width: d, height: d)
            .background(hx(0x3a1218))
            .clipShape(Circle())
    }

    private func topBar(_ d: DayPlan) -> some View {
        HStack(spacing: 10) {
            avatar(36)
            VStack(alignment: .leading, spacing: 1) {
                Text("管饭猫").font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.ink)
                Text(d.proteinLeft > 0 ? "今天还差 \(Fmt.n(d.proteinLeft))g 蛋白" : "今天蛋白够了")
                    .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.pro)
            }
            Spacer()
            pill("蛋白", "\(Fmt.n(d.h.eaten.p))/\(Fmt.n(d.h.T.protein))")
            pill("已花", "¥\(Fmt.yuan(d.h.eaten.cost))")
            Image(systemName: "person.crop.circle").font(.system(size: 24)).foregroundStyle(PS.ink2)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(alignment: .bottom) { Rectangle().fill(PS.line).frame(height: 1) }
    }

    private func pill(_ a: String, _ b: String) -> some View {
        VStack(spacing: 0) {
            Text(b).font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.ink)
            Text(a).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(PS.ink3)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(PS.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func catSays<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            avatar(30)
            c()
            Spacer(minLength: 30)
        }
    }

    private func meSays(_ t: String) -> some View {
        HStack {
            Spacer(minLength: 60)
            Text(t).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(PS.red, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func doneThread(_ m: DayPlan.M) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            meSays("\(m.name)：\(PF.list(m.meal.items.filter(\.done)))")
            catSays {
                Text("记好了 ✓ \(m.name)蛋白 \(Fmt.n(m.eaten.p))g")
                    .font(.system(size: 14.5, weight: .medium)).foregroundStyle(PS.ink2)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(PS.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private func nowBubble(_ m: DayPlan.M, _ d: DayPlan) -> some View {
        catSays {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(m.name) \(PF.time(m.time))\(PF.mode(m.meal.mode).map { " · " + $0 } ?? "")")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink3)
                Text(d.doneMeals.isEmpty ? "这顿吃这几样就好：" : "下一顿吃这几样，今天就够了：")
                    .font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.ink).padding(.top, 4)
                VStack(spacing: 12) {
                    ForEach(m.meal.items.filter { !$0.done }) { it in FoodLine(it: it, big: false) }
                }
                .padding(.vertical, 14)
                MealSums(s: m.meal.sum)
                HStack(spacing: 8) {
                    Button { Task { await model.eatMeal(m.id) } } label: {
                        Label("照这个吃了", systemImage: "checkmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(hx(0x1a0608))
                            .frame(maxWidth: .infinity).frame(height: 44).background(Color.white, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    Button { Task { await model.replan() } } label: {
                        Text("换一个").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 18).frame(height: 44).background(Color.white.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 14)
            }
            .padding(16)
            .background(PS.card2, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(PS.red.opacity(0.45), lineWidth: 1))
        }
    }

    private var matches: [(String, String, () -> Void)] {
        let k = q.trimmingCharacters(in: .whitespaces)
        guard !k.isEmpty else { return [] }
        let slot = model.home.flatMap { DayPlan($0, hour: model.hour).focus?.id } ?? Route.guessSlot()
        var out: [(String, String, () -> Void)] = []
        for f in foods where f.n.contains(k) {
            out.append((f.n, "1 \(f.u) · \(Fmt.n(f.k)) 千卡 · 蛋白 \(Fmt.n(f.p))g", {
                Task { await model.addFood(slot, id: f.id, qty: 1, done: true); await model.rebalance(slot); q = "" }
            }))
        }
        for x in hits.prefix(5) {
            out.append((x.n, "每 100 克 · \(Fmt.n(x.k)) 千卡 · 蛋白 \(Fmt.one(x.p))g", {
                Task { await model.addLib(x, grams: 100, slot: slot, done: true); await model.rebalance(slot); q = "" }
            }))
        }
        return out
    }

    private func bottom(_ d: DayPlan) -> some View {
        VStack(spacing: 10) {
            if !q.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(matches.enumerated()), id: \.offset) { _, m in
                        Button(action: m.2) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(m.0).font(.system(size: 16.5, weight: .bold)).foregroundStyle(PS.ink)
                                    Text(m.1).font(.system(size: 12.5)).foregroundStyle(PS.ink2)
                                }
                                Spacer()
                                Text("记上").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(height: 32).background(PS.red, in: Capsule())
                            }
                            .padding(.horizontal, 14).padding(.vertical, 11)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .glassCard(cornerRadius: 22)
                .padding(.horizontal, 12)
            } else if let f = d.focus {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        chip("照计划吃了") { Task { await model.eatMeal(f.id) } }
                        chip("吃了一半") {}
                        chip("这顿不吃了") {}
                        chip("吃了外卖") { q = "饭" }
                    }
                    .padding(.horizontal, 14)
                }
                .scrollIndicators(.hidden)
            }
            HStack(spacing: 10) {
                Button { model.route = .snap } label: {
                    Image(systemName: "camera.fill").font(.system(size: 19, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 48, height: 48).background(PS.red, in: Circle())
                }
                .buttonStyle(.plain)
                HStack {
                    TextField("", text: $q, prompt: Text("吃了什么？打字搜，比如 黄焖鸡").foregroundColor(PS.ink3))
                        .font(.system(size: 16.5, weight: .medium)).foregroundStyle(PS.ink)
                    if !q.isEmpty {
                        Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(PS.ink3) }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).frame(height: 48)
                .glassCard(cornerRadius: 24)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
        .padding(.top, 8)
    }

    private func chip(_ t: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(t).font(.system(size: 14.5, weight: .bold)).foregroundStyle(PS.ink)
                .padding(.horizontal, 14).frame(height: 36)
                .glassCard(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }
}
