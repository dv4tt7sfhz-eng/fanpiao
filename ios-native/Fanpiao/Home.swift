import SwiftUI

// MARK: - 5.2 首页：从第一性原理重做
//
// 用户每天只做两件事：饭前问「这顿吃什么」，饭后告诉 App「我吃了什么」。
// 首页只把这两件事做到最大：一张大卡片写清楚下一顿吃什么、吃多少、多少钱，下面一个大大的「吃了」；
// 底栏上面一直有一条「记一笔」，吃了什么都能随手记。
// 早上还没定今天吃哪一档 → 先给三档选；有一顿过了饭点还没记 → 先问一句「吃了吗」。
// 学堂、囤货柜、身体数据这些都挪进「我的」，一周的情况在「这周」。

struct SlotPick: Identifiable, Hashable { let slot: String; var id: String { slot } }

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
    static let warn = hx(0xff6b72)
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
        var left: [MealItem] { meal.items.filter { !$0.done } }
    }
    let h: HomeVM
    let meals: [M]
    let focus: M?
    let hour: Double

    static func timeOf(_ slot: String) -> Double {
        let t = Route.times
        return ["b": t.b, "l": t.l, "s": (t.l + t.d) / 2 + 0.5, "d": t.d][slot] ?? 12
    }

    init(_ h: HomeVM, hour: Double, skip: Set<String> = []) {
        self.h = h
        self.hour = hour
        let ms = h.meals.filter { !$0.skip && !$0.items.isEmpty }
            .map { M(meal: $0, time: Self.timeOf($0.slot)) }
            .sorted { $0.time < $1.time }
        meals = ms
        let pending = ms.filter { !$0.done && !skip.contains($0.id) }
        focus = pending.first(where: { $0.time >= hour - 2 }) ?? pending.last
    }

    var later: [M] {
        guard let f = focus else { return [] }
        return meals.filter { !$0.done && $0.id != f.id && $0.time > f.time }
    }
    var doneMeals: [M] { meals.filter(\.done) }
    var proteinLeft: Double { max(0, h.T.protein - h.eaten.p) }
    var proteinFrac: Double { h.T.protein > 0 ? min(1, h.eaten.p / h.T.protein) : 0 }
}

enum PF {
    static func time(_ t: Double) -> String {
        let h = Int(t), m = Int(((t - Double(h)) * 60).rounded())
        return String(format: "%d:%02d", h, m)
    }
    /// 「2 个(100g)」→ ("2 个", "约 200g")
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
        ["食堂荤菜": "鸡腿、鱼、瘦肉，选一样", "食堂素菜": "绿叶菜优先", "食堂米饭": "米饭一两约 50 克", "食堂称重肉菜": "称重区挑肉多的"][n]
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

extension AppModel {
    /// 这一顿按计划吃了一半：没打勾的每样减半再打勾，后面几顿重新排
    func eatHalf(_ slot: String) async {
        guard let meal = home?.meals.first(where: { $0.slot == slot }) else { return }
        for it in meal.items where !it.done {
            await setQty(slot, it.i, max(0.5, it.qty.rounded() / 2))
            await toggle(slot, it.i)
        }
        await rebalance(slot)
    }
}

// MARK: - 首页

struct HomePage: View {
    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui
    @State private var detail: SlotPick?
    @State private var change: SlotPick?
    @State private var tiers: TiersVM?
    @State private var justAte: String? = LaunchArgs.value("-fpJustAte")
    @State private var pos = ScrollPosition(edge: .top)

    var body: some View {
        ScrollView {
            if let h = model.home, model.hasProfile {
                content(h)
            }
        }
        .scrollPosition($pos)
        .scrollIndicators(.hidden)
        .background(alignment: .top) {
            RadialGradient(colors: [hx(0x5a1018).opacity(0.5), .clear], center: .top, startRadius: 0, endRadius: 420)
                .frame(height: 520).ignoresSafeArea()
        }
        .background(PS.bg.ignoresSafeArea())
        // 内容滑到状态栏下面时淡出去，不和时间叠在一起
        .overlay(alignment: .top) {
            GeometryReader { g in
                LinearGradient(stops: [
                    .init(color: PS.bg, location: 0),
                    .init(color: PS.bg.opacity(0.92), location: 0.7),
                    .init(color: PS.bg.opacity(0), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                .frame(height: g.safeAreaInsets.top + 10)
                .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        .sheet(item: $detail) { p in MealSheet(slot: p.slot) }
        .onChange(of: ui.mealDetail) { _, v in if let v { detail = v; ui.mealDetail = nil } }
        .sheet(item: $change) { p in ChangeSheet(slot: p.slot) }
        .task(id: model.now?.key) {
            if let k = model.now?.key, k == "plan" || k == "early" { tiers = await model.tiers() } else { tiers = nil }
        }
        .task {
            // 截图 / 录屏用
            if let s = LaunchArgs.value("-fpChange") {
                try? await Task.sleep(for: .milliseconds(1600))
                change = SlotPick(slot: s)
            }
            if let y = Double(LaunchArgs.value("-fpHomeScroll") ?? "") {
                try? await Task.sleep(for: .milliseconds(1600))
                withAnimation { pos.scrollTo(y: y) }
            }
            if LaunchArgs.has("-fpEatDemo") {
                try? await Task.sleep(for: .milliseconds(3500))
                if let h = model.home, let f = DayPlan(h, hour: model.hour).focus {
                    await model.eatSlot(f.id)
                    model.toast = nil
                    justAte = f.id
                }
            }
        }
        .onChange(of: justAte) { _, v in
            guard v != nil, !LaunchArgs.has("-fpJustAte") else { return }
            Task { try? await Task.sleep(for: .seconds(5)); withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { justAte = nil } }
        }
    }

    @ViewBuilder
    private func content(_ h: HomeVM) -> some View {
        let missed = missedSlot(h)
        let d = DayPlan(h, hour: model.hour, skip: missed.map { Set([$0]) } ?? [])
        VStack(alignment: .leading, spacing: 16) {
            HomeHeader(d: d, issues: Array(h.issues.prefix(2)))
            // 管饭猫坐在最上面那张卡片的上沿（选档 → 吃了吗 → 下一顿，谁在最上面坐谁）
            let tierOn = !(tiers?.tiers.isEmpty ?? true)
            let missedMeal = missed.flatMap { s in h.meals.first(where: { $0.slot == s }) }
            if let t = tiers, tierOn {
                PickTierCard(t: t)
                    .modifier(CatSeat(on: true))
                    .padding(.top, 4)
            }
            if let meal = missedMeal {
                MissedCard(meal: meal, record: { ui.record = SlotPick(slot: meal.slot) }, onAte: { justAte = meal.slot })
                    .modifier(CatSeat(on: !tierOn))
                    .padding(.top, tierOn ? 0 : 4)
            }
            if let f = d.focus {
                NextMealCard(m: f, d: d,
                             onAte: { justAte = f.id },
                             onOther: { ui.record = SlotPick(slot: f.id) },
                             onChange: { change = SlotPick(slot: f.id) },
                             onMore: { detail = SlotPick(slot: f.id) })
                    .modifier(CatSeat(on: !tierOn && missedMeal == nil))
                    .padding(.top, tierOn || missedMeal != nil ? 0 : 4)
            } else {
                DayDoneCard(d: d)
                    .modifier(CatSeat(on: !tierOn && missedMeal == nil))
                    .padding(.top, tierOn || missedMeal != nil ? 0 : 4)
            }
            // 刚记好的那一顿：就在「吃了」按钮下面告诉他
            if let s = justAte, let m = d.meals.first(where: { $0.id == s }) {
                AteBanner(m: m, left: d.proteinLeft)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if !d.later.isEmpty {
                section("接下来")
                VStack(spacing: 8) {
                    ForEach(d.later) { m in
                        Button { detail = SlotPick(slot: m.id) } label: { LaterRow(m: m) }.buttonStyle(.plain)
                    }
                }
            }
            if !d.doneMeals.isEmpty {
                section("已经吃了")
                VStack(spacing: 8) {
                    ForEach(d.doneMeals) { m in
                        Button { detail = SlotPick(slot: m.id) } label: { DoneRow(m: m) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 40)
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: d.focus?.id)
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: justAte)
    }

    /// 过了饭点 2 小时还没记的那一顿（问一句「吃了吗」）
    private func missedSlot(_ h: HomeVM) -> String? {
        let hour = model.hour
        let cands = h.meals.filter { m in
            !m.skip && !m.items.isEmpty && !m.items.contains(where: \.done) && DayPlan.timeOf(m.slot) < hour - 2 && m.slot != "s"
        }
        return cands.map(\.slot).sorted { DayPlan.timeOf($0) < DayPlan.timeOf($1) }.last
    }

    private func section(_ t: String) -> some View {
        Text(t).font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.ink2).padding(.top, 6)
    }
}

/// 顶上：今天还差多少蛋白（左边一栏，右边留给坐在卡片上的猫）
struct HomeHeader: View {
    let d: DayPlan
    var issues: [String] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(PF.date(d.h.date)).font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
                if d.h.streak > 0 {
                    Label("\(Fmt.n(d.h.streak)) 天", systemImage: "flame.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.red)
                }
            }
            if d.proteinLeft > 0 {
                Text("今天还差").font(.system(size: 17, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 2)
                (Text(Fmt.n(d.proteinLeft)).foregroundColor(PS.pro) + Text("g 蛋白"))
                    .font(.system(size: 38, weight: .black)).foregroundStyle(PS.ink)
            } else {
                Text("今天").font(.system(size: 17, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 2)
                Text("蛋白够了").font(.system(size: 38, weight: .black)).foregroundStyle(PS.pro)
            }
            Bar(frac: d.proteinFrac, color: PS.pro, h: 9).frame(width: 214)
            VStack(alignment: .leading, spacing: 3) {
                Text("蛋白 \(Fmt.n(d.h.eaten.p)) / \(Fmt.n(d.h.T.protein))g · 热量 \(Fmt.k(d.h.eaten.kcal)) / \(Fmt.k(d.h.T.kcal))")
                Text("已花 ¥\(Fmt.yuan(d.h.eaten.cost)) · 今天预算 ¥\(Fmt.n(d.h.budget))")
            }
            .font(.system(size: 13, weight: .medium)).foregroundStyle(PS.ink2)
            // 超标的红字（比预算多、钠超了……），只占左边一栏，右边是猫
            ForEach(issues, id: \.self) { s in
                Label(s, systemImage: "exclamationmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.warn)
                    .lineLimit(2)
                    .frame(maxWidth: 226, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
}

/// 管饭猫坐在这张卡片的上沿
struct CatSeat: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        content.overlay(alignment: .topTrailing) {
            if on { CatOnCard(height: 124).offset(x: -12, y: -124 * CatOnCard.ledge) }
        }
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

/// 管饭猫坐在卡片上沿：卡片顶边以上是身子，以下是垂下来的小腿和影子。点一下会跳一下
struct CatOnCard: View {
    @Environment(AppModel.self) private var model
    let height: Double
    static let aspect = 0.9009
    static let ledge = 0.7708
    @State private var hop = false

    var body: some View {
        Mascot.Art(home: model.home)
            .frame(width: height * Self.aspect, height: height)
            .offset(y: hop ? -12 : 0)
            .onTapGesture {
                withAnimation(.spring(response: 0.22, dampingFraction: 0.5)) { hop = true }
                Task {
                    try? await Task.sleep(for: .milliseconds(180))
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { hop = false }
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: hop)
            .accessibilityLabel("管饭猫")
    }
}

/// 下一顿：大卡片
struct NextMealCard: View {
    @Environment(AppModel.self) private var model
    let m: DayPlan.M
    let d: DayPlan
    let onAte: () -> Void
    let onOther: () -> Void
    let onChange: () -> Void
    let onMore: () -> Void
    @State private var eating = false

    var body: some View {
        let soon = abs(d.hour - m.time) < 1.5 || d.hour > m.time
        let hrs = m.time - d.hour
        VStack(alignment: .leading, spacing: 0) {
            Text(soon ? "现在吃这个" : "下一顿 · \(Fmt.one(hrs)) 小时后")
                .font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.78))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(m.name).font(.system(size: 34, weight: .black)).foregroundStyle(.white)
                Text(PF.time(m.time) + (PF.mode(m.meal.mode).map { " · " + $0 } ?? ""))
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(.white.opacity(0.72))
            }
            .padding(.top, 4)
            VStack(spacing: 14) {
                ForEach(m.left, id: \.rowID) { it in FoodLine(it: it) }
            }
            .padding(.vertical, 18)
            .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1) }
            .padding(.top, 14)
            MealSums(s: leftSum).padding(.top, 14)
            Button {
                guard !eating else { return }
                eating = true
                Task {
                    await model.eatSlot(m.id)
                    model.toast = nil
                    onAte()
                    eating = false
                }
            } label: {
                Label("吃了", systemImage: "checkmark").font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(hx(0x1a0608))
                    .frame(maxWidth: .infinity).frame(height: 58)
                    .background(Color.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: eating) { _, new in !new }
            .padding(.top, 18)
            HStack(spacing: 8) {
                small("pencil", "吃了别的", onOther)
                small("camera.fill", "拍一下") { model.route = .snap }
                small("arrow.triangle.2.circlepath", "换一个", onChange)
                Button(action: onMore) {
                    Image(systemName: "ellipsis").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                        .frame(width: 44, height: 44).background(Color.black.opacity(0.24), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("调整这一顿")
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

    private var leftSum: Totals {
        var t = Totals()
        for it in m.left { t.kcal += it.kcal; t.p += it.p; t.cost += it.cost }
        return t
    }

    private func small(_ icon: String, _ t: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Label(t, systemImage: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                .labelStyle(.titleAndIcon)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(Color.black.opacity(0.24), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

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
    private func sum(_ a: String, _ v: String, _ b: String) -> Text {
        Text(a).font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.7))
            + Text(v).font(.system(size: 17, weight: .heavy)).foregroundColor(.white)
            + Text(b).font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.7))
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
                Text(left > 0 ? "今天还差 \(Fmt.n(left))g 蛋白，下面这顿接着补" : "今天的蛋白已经够了")
                    .font(.system(size: 12.5)).foregroundStyle(PS.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .glassCard(cornerRadius: 18, tint: PS.pro.opacity(0.14))
    }
}

/// 早上：今天吃哪一档
struct PickTierCard: View {
    @Environment(AppModel.self) private var model
    let t: TiersVM
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("今天吃哪一档？").font(.system(size: 20, weight: .heavy)).foregroundStyle(PS.ink)
            Text("选好就按这个排一天，之后吃了别的也会跟着改").font(.system(size: 13)).foregroundStyle(PS.ink2)
            HStack(spacing: 8) {
                ForEach(t.tiers.prefix(3)) { x in
                    Button {
                        guard !busy else { return }
                        busy = true
                        Task { await model.pickTier(x.key); await model.loadNow(); busy = false }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(x.n).font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.ink).lineLimit(1).minimumScaleFactor(0.8)
                            Text("¥\(Fmt.yuan(x.cash))").font(.system(size: 20, weight: .black)).foregroundStyle(.white)
                            Text("蛋白 \(Fmt.n(x.p))g").font(.system(size: 12, weight: .bold)).foregroundStyle(PS.pro)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(PS.card2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(PS.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(PS.red.opacity(0.5), lineWidth: 1))
    }
}

/// 过了饭点还没记的一顿：吃了吗
struct MissedCard: View {
    @Environment(AppModel.self) private var model
    let meal: Meal
    let record: () -> Void
    let onAte: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "questionmark.circle.fill").font(.system(size: 18)).foregroundStyle(PS.red)
                Text("\(meal.name)吃了吗？").font(.system(size: 19, weight: .heavy)).foregroundStyle(PS.ink)
            }
            Text("计划是：\(PF.list(meal.items))").font(.system(size: 13.5)).foregroundStyle(PS.ink2).lineLimit(2)
            HStack(spacing: 8) {
                pill("照计划吃了", filled: true) { Task { await model.eatSlot(meal.slot); model.toast = nil; onAte() } }
                pill("吃了别的", filled: false, record)
                pill("没吃", filled: false) { Task { await model.skipMeal(meal.slot) } }
            }
        }
        .padding(16)
        .background(PS.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func pill(_ t: String, filled: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(t).font(.system(size: 14.5, weight: .heavy)).foregroundStyle(filled ? hx(0x1a0608) : PS.ink)
                .frame(maxWidth: .infinity).frame(height: 42)
                .background(filled ? Color.white : PS.card2, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// 今天都吃完了
struct DayDoneCard: View {
    @Environment(AppModel.self) private var model
    let d: DayPlan
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今天的饭都吃完了").font(.system(size: 28, weight: .black)).foregroundStyle(.white)
            Text(d.proteinLeft > 0 ? "蛋白还差 \(Fmt.n(d.proteinLeft))g，睡前可以来杯牛奶" : "蛋白 \(Fmt.n(d.h.eaten.p))g，够了，明天继续")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
            MealSums(s: d.h.eaten).padding(.top, 4)
            HStack(spacing: 8) {
                Button { model.route = .shareCard } label: {
                    Label("分享今天", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .heavy)).foregroundStyle(hx(0x1a0608))
                        .frame(maxWidth: .infinity).frame(height: 48).background(Color.white, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 8)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(colors: [hx(0xd8424c), hx(0x6e131d)], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}

struct LaterRow: View {
    let m: DayPlan.M
    var body: some View {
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
        .contentShape(Rectangle())
    }
}

struct DoneRow: View {
    let m: DayPlan.M
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(PS.pro)
            VStack(alignment: .leading, spacing: 3) {
                Text(m.name).font(.system(size: 16, weight: .bold)).foregroundStyle(PS.ink2)
                Text(PF.list(m.meal.items.filter(\.done))).font(.system(size: 13)).foregroundStyle(PS.ink3).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text("蛋白 +\(Fmt.n(m.eaten.p))g").font(.system(size: 13.5, weight: .bold)).foregroundStyle(PS.ink3)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(PS.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(Rectangle())
    }
}

// MARK: - 一顿的详细：一样样打勾、改分量、删掉、加一样、换做法

struct MealSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let slot: String
    @State private var add = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let meal = model.home?.meals.first(where: { $0.slot == slot }) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("点一下打勾，长按改分量或删掉").font(.system(size: 13)).foregroundStyle(PS.ink2)
                            Spacer()
                            Menu {
                                Button(L.modeOut) { Task { await model.setMode(slot, "out") } }
                                Button(L.modeCold) { Task { await model.setMode(slot, "cold") } }
                                Button(L.modeCook) { Task { await model.setMode(slot, "cook") } }
                            } label: {
                                Label(meal.mode.isEmpty ? "怎么吃" : meal.mode, systemImage: "chevron.down")
                                    .font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink)
                                    .padding(.horizontal, 12).frame(height: 32).background(PS.card2, in: Capsule())
                            }
                        }
                        VStack(spacing: 0) {
                            ForEach(meal.items, id: \.rowID) { it in ItemLine(item: it, slot: slot) }
                        }
                        .padding(.vertical, 6)
                        .background(PS.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        MealSums(s: meal.sum)
                        Button { add = true } label: {
                            Label("加一样", systemImage: "plus").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 50).background(PS.card2, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        Button {
                            Task { await model.rebalance(slot); dismiss() }
                        } label: {
                            Text("这顿就这样，后面几顿重新排").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                                .frame(maxWidth: .infinity).frame(height: 44)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(18)
                }
            }
            .background(hx(0x120d0e))
            .navigationTitle(slotName(slot))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("好了") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(hx(0x120d0e))
        .sheet(isPresented: $add) { AddFoodSheet(slot: slot, done: false) }
    }
}

// MARK: - 换一个：这一顿的几个别的选择

struct ChangeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let slot: String
    @State private var opts: OptsVM?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(slotName(slot))换一个").font(.system(size: 24, weight: .heavy)).foregroundStyle(PS.ink).padding(.top, 24)
                if let o = opts {
                    ForEach(o.opts) { x in
                        Button {
                            Task { await model.pickOpt(slot, x.key); dismiss() }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(x.n).font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.ink)
                                    Spacer()
                                    Text("¥\(Fmt.yuan(x.meal.cash)) · 蛋白 \(Fmt.n(x.meal.p))g").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.pro)
                                }
                                Text(x.meal.items.map { "\($0.n) \($0.qtyText)" }.joined(separator: "、"))
                                    .font(.system(size: 13.5)).foregroundStyle(PS.ink2).lineLimit(2)
                                if !x.sub.isEmpty { Text(x.sub).font(.system(size: 12)).foregroundStyle(PS.ink3) }
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(PS.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
                }
                Button {
                    Task { await model.replan(); dismiss() }
                } label: {
                    Text("都不想要，整天重新排").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                        .frame(maxWidth: .infinity).frame(height: 44)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 30)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(hx(0x120d0e))
        .task { opts = await model.mealOpts(slot) }
    }
}

// MARK: - 记一笔：吃了什么（底栏上的「记一笔」、卡片上的「吃了别的」都开它）

struct RecordSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var slot: String
    @State private var q: String = LaunchArgs.value("-fpQuery") ?? ""
    @State private var foods: [Food] = []
    @State private var hits: [LibHit] = []
    @State private var gram: LibHit?

    private var dishes: [Food] {
        let k = q.trimmingCharacters(in: .whitespaces)
        if k.isEmpty { return [] }
        return foods.filter { $0.n.contains(k) }
    }
    private var planned: [MealItem] { model.home?.meals.first(where: { $0.slot == slot })?.items.filter { !$0.done } ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("\(slotName(slot))吃了什么？").font(.system(size: 26, weight: .heavy)).foregroundStyle(PS.ink)
                    .padding(.top, 26)
                slotChips
                if !planned.isEmpty {
                    HStack(spacing: 10) {
                        tile("checkmark.circle.fill", "照计划吃了", "一键记上") {
                            Task { await model.eatSlot(slot); dismiss() }
                        }
                        tile("circle.lefthalf.filled", "吃了一半", "按计划的一半记") {
                            Task { await model.eatHalf(slot); dismiss() }
                        }
                    }
                }
                tile("camera.fill", "拍一下", "拍下这顿饭，AI 帮你估算热量和蛋白") { dismiss(); model.route = .snap }
                searchField
                if !q.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(dishes) { f in
                            row(f.n, "1 \(f.u) · \(Fmt.n(f.k)) 千卡 · 蛋白 \(Fmt.n(f.p))g") {
                                Task { await model.addFood(slot, id: f.id, qty: 1, done: true); await model.rebalance(slot); dismiss() }
                            }
                        }
                        ForEach(hits.prefix(8)) { x in
                            row(x.n, "每 100 克 · \(Fmt.n(x.k)) 千卡 · 蛋白 \(Fmt.one(x.p))g") { gram = x }
                        }
                        if dishes.isEmpty && hits.isEmpty {
                            Text("没搜到「\(q)」，换个说法试试，或者拍一下").font(.system(size: 14)).foregroundStyle(PS.ink2)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                        }
                    }
                    .background(PS.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                Text(q.isEmpty ? "常吃的，点一下就记上" : "常吃的").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 4)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(foods.filter(\.out).prefix(12)) { f in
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
        .sheet(item: $gram) { x in GramSheet(hit: x, slot: slot, done: { Task { await model.rebalance(slot); dismiss() } }) }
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
            TextField("", text: $q, prompt: Text("吃了别的？搜一搜，比如 黄焖鸡、鸡腿饭").foregroundColor(PS.ink3))
                .font(.system(size: 17, weight: .medium)).foregroundStyle(PS.ink)
                .submitLabel(.search)
            if !q.isEmpty {
                Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(PS.ink3) }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16).frame(height: 52)
        .background(PS.card2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func tile(_ icon: String, _ t: String, _ s: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 22, weight: .bold)).foregroundStyle(PS.red)
                VStack(alignment: .leading, spacing: 3) {
                    Text(t).font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.ink)
                    Text(s).font(.system(size: 12.5)).foregroundStyle(PS.ink2).lineLimit(2)
                }
                Spacer(minLength: 0)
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 底栏上面一直有一条「记一笔」（系统的液态玻璃浮窗）
struct RecordBar: ViewModifier {
    let tap: () -> Void
    let snap: () -> Void
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabViewBottomAccessory {
                HStack(spacing: 10) {
                    Button(action: tap) {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(PS.red)
                            Text("记一笔").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.ink)
                            Text("吃了什么都能记").font(.system(size: 13, weight: .medium)).foregroundStyle(PS.ink2)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button(action: snap) {
                        Image(systemName: "camera.fill").font(.system(size: 16, weight: .bold)).foregroundStyle(PS.ink2)
                            .frame(width: 40, height: 40).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("拍照记")
                }
                .padding(.leading, 16).padding(.trailing, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content.safeAreaInset(edge: .bottom) {
                Button(action: tap) {
                    Label("记一笔", systemImage: "plus.circle.fill").font(.system(size: 16, weight: .heavy))
                        .frame(maxWidth: .infinity).frame(height: 48)
                        .background(PS.card2, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16).padding(.bottom, 6)
            }
        }
    }
}

extension Mascot {
    /// 管饭猫的图：四个动作按时间换（早上伸懒腰、白天招手、晚上犯困、今天都吃完了欢呼），一直轻轻呼吸。
    /// 素材 catS_*：坐在卡片上沿，图里 ledge 那条线就是卡片顶边
    struct Art: View {
        let home: HomeVM?
        var body: some View {
            let still = LaunchArgs.has("-fpStill")
            let anchor = UnitPoint(x: Mascot.center, y: Mascot.ledge)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                let b = still ? 0 : sin(t * 2 * .pi / 3.6)
                let name = "catS_" + Mascot.pose(home, date: tl.date)
                if let img = UIImage(named: name) {
                    Image(uiImage: img)
                        .resizable()
                        .scaleEffect(x: 1 - 0.008 * b, y: 1 + 0.014 * b, anchor: anchor)
                        .id(name)
                        .transition(.opacity)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: name)
                }
            }
        }
    }
}
