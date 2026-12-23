import SwiftUI
import TipKit

// MARK: - 5.2 首页：从第一性原理重做
//
// 用户每天只做两件事：饭前问「这顿吃什么」，饭后告诉 App「我吃了什么」。
// 首页只把这两件事做到最大：一张大卡片写清楚下一顿吃什么、吃多少、多少钱，下面一个大大的「吃了」；
// 底栏上面一直有一条「记一笔」，吃了什么都能随手记。
// 早上还没定今天吃哪一档 → 先给三档选；有一顿过了饭点还没记 → 先问一句「吃了吗」。
// 学堂、囤货柜、身体数据这些都挪进「我的」，一周的情况在「这周」。

struct SlotPick: Identifiable, Hashable {
    let slot: String
    /// 5.3：从哪个框点开的（页面从那里放大出来）：rec-bar 底栏的记一笔、rec-card 卡片上的吃了别的……
    var from: String = "rec-bar"
    var id: String { slot }
}

/// 配色。6.5 默认「钛与光」：纯黑底、玻璃卡片、钛金属银，彩色只给数据（蛋白红、热量绿、钱蓝）。
/// 设置里还能换「黑金」（6.0，照着 Msats）和「饭票红」（最早的）。
enum Look {
    static let key = "fp.look"
    /// "ti" 真材料（6.36 前叫钛与光）、"gold" 黑金、"red" 饭票红
    static var mode: String {
        if let v = LaunchArgs.value("-fpLook") { return v }
        _ = migrated
        return UserDefaults.standard.string(forKey: key) ?? "ti"
    }
    /// 6.5 升级时把以前默认的黑金一起换成钛金属（只换这一次，之后设置里选什么就是什么）
    private static let migrated: Bool = {
        let d = UserDefaults.standard
        if !d.bool(forKey: "fp.look65") {
            if d.string(forKey: key) != "red" { d.set("ti", forKey: key) }
            d.set(true, forKey: "fp.look65")
        }
        // 6.36 新贴图只在 "ti" 这套里有：之前选了黑金、饭票红的，升级时换过来一次；之后设置里选什么就是什么
        if let v = LaunchArgs.value("-fpOldLook") { d.set(v, forKey: key); d.removeObject(forKey: "fp.look636") } // 截图用：装作以前选过
        if !d.bool(forKey: "fp.look636") {
            d.set("ti", forKey: key)
            d.set(true, forKey: "fp.look636")
        }
        return true
    }()
    /// 黑底苹果风这一套（钛金属和黑金都算）
    static var gold: Bool { mode != "red" }
    static var ti: Bool { mode == "ti" }
    /// hx() 每画一次颜色都要问，存一份；设置里换配色时更新
    static var tiNow: Bool = Look.ti
}

/// 6.5 钛与光：以前写死的金色，在钛金属配色里一律换成对应深浅的钛银（hx() 里换，不用一处处改）
enum Ti {
    static let map: [UInt32: UInt32] = [
        0xfff1b0: 0xf5f5f7, 0xffe9a8: 0xf2f2f5, 0xffe680: 0xf2f2f5, 0xfbeed8: 0xf2f2f5, 0xf3e3c3: 0xebebef,
        0xffd34d: 0xf2f2f5, 0xffd27a: 0xebebef, 0xffc65c: 0xe5e5ea, 0xe8cf8f: 0xe0e0e5,
        0xfec500: 0xd9dade, 0xffb83c: 0xd9dade, 0xe0a800: 0xc7c8cc, 0xd9c38a: 0xc7c8cc, 0xe0c39a: 0xc7c8cc,
        0xd9a400: 0xb4b5ba, 0xc99400: 0xb4b5ba, 0xc88e00: 0xaeafb4, 0xb98200: 0x9c9da2,
        0x9a6a00: 0x7e7f84, 0x8a5e00: 0x6c6d72, 0x7a5400: 0x5c5d62, 0x6e4c00: 0x4c4d52, 0xbd7a3a: 0x636366,
        // 6.8 截图里还漏着的：日历卡的金头、翻面卡背面的暗金、这周蛋白没够那几天的橙条、咖啡因的琥珀色、「赶早八」的橙
        0xd9a600: 0xb4b5ba, 0x9a7400: 0x7e7f84, 0xf0a25a: 0x8e8e93, 0xe0a46a: 0xc4c4c9, 0xff9a3c: 0xc7c8cc,
        // 6.9.6 此刻卡、今天不一样的紫、粉、绿（截图里「排明天」是紫色按钮）
        0x7a5cff: 0xc7c8cc, 0x5a6cff: 0xc7c8cc, 0xff6a8a: 0xd1d1d6, 0xff8a90: 0xd1d1d6, 0x58d68d: 0xc7c8cc,
    ]
    /// 钛金属（3D 用）：正面、侧面、倒角
    static let front = UIColor(red: 0.80, green: 0.81, blue: 0.83, alpha: 1)
    static let side = UIColor(red: 0.40, green: 0.41, blue: 0.44, alpha: 1)
    static let bevel = UIColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1)
    /// 三种数据的光
    static let proUI = UIColor(red: 1, green: 0.216, blue: 0.373, alpha: 1)
    static let kcalUI = UIColor(red: 0.188, green: 0.82, blue: 0.345, alpha: 1)
    static let moneyUI = UIColor(red: 0.039, green: 0.518, blue: 1, alpha: 1)
}

enum PS {
    static var bg: Color { Warm.tex ? Warm.bg : Look.gold ? hx(0x000000) : hx(0x0c0a0b) }
    /// 苹果深色模式的二级底色（systemGray6）
    static var card: Color { Warm.tex ? Color(hex: 0x1d1813) : Look.gold ? hx(0x1c1c1e) : hx(0x161112) }
    static var card2: Color { Warm.tex ? Color(hex: 0x2a221a) : Look.gold ? hx(0x2c2c2e) : hx(0x1e1618) }
    static let line = Color.white.opacity(0.08)
    /// 强调色：钛与光是银白（主按钮银白底黑字），黑金是 Msats 的金黄，饭票红是原来的红
    /// 6.35 全部页换成暖色真材料：强调色是旧黄铜（按钮、图标、勾），不再是银白
    static var red: Color { Warm.tex ? Color(hex: 0xe6c48a) : Look.ti ? hx(0xe8e8ed) : (Look.gold ? hx(0xfec500) : hx(0xe8434c)) }
    /// 放在强调色上面的字：金黄底用黑字才看得清
    static var onRed: Color { Look.gold ? .black : .white }
    /// 主卡片的玻璃底色：黑金是深灰（像 Msats 的卡片），饭票红是红
    static var hero: Color { Look.gold ? hx(0x3a3a3c) : hx(0xe8434c) }
    static var heroHi: Color { Look.gold ? hx(0x3a3a3c) : hx(0xd8424c) }
    static var heroLo: Color { Look.gold ? hx(0x1c1c1e) : hx(0x8e1d27) }
    static let ink = Color.white.opacity(0.95)
    /// 苹果的 secondaryLabel / tertiaryLabel
    static let ink2 = Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.6)
    /// 6.1.2 三级字调亮到黑底上对比度 4.5:1 以上（原来 0.3 只有 2.5:1，看不清）
    static let ink3 = Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.5)
    /// 蛋白：钛与光是红（像健身圆环），黑金里是金黄，饭票红里是绿
    static var pro: Color { Warm.tex ? Warm.pro : Look.ti ? hx(0xff375f) : (Look.gold ? hx(0xfec500) : hx(0xa9d38f)) }
    /// 热量：钛与光是绿，黑金里用白，饭票红里还是红
    static var kcal: Color { Warm.tex ? Warm.kcal : Look.ti ? hx(0x30d158) : (Look.gold ? Color.white.opacity(0.92) : hx(0xe8434c)) }
    /// 钱：钛与光是蓝，其他配色跟强调色一样
    static var money: Color { Warm.tex ? Warm.money : Look.ti ? hx(0x0a84ff) : red }
    /// 「做完了 / 记好了 / 打勾」：钛与光里用银白（红色的勾会让人以为出错了），其他配色跟蛋白色一样
    static var done: Color { Warm.tex ? Warm.done : Look.ti ? hx(0xe8e8ed) : pro }
    /// 提醒（比预算多等）：黑金里用苹果的橙色，不用红
    static var warn: Color { Look.gold ? hx(0xff9f0a) : hx(0xff6b72) }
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
    /// 5.3 往下滑过了大标题：顶上换成一条玻璃小胶囊
    @State private var folded = false
    /// 5.3 一打开时，内容一块一块浮上来
    @State private var shown = false
    /// 5.3 正在记的那一顿：按了「吃了」先变成绿色的勾，停一下再换成下一顿
    @State private var eating: String?
    /// 管饭猫从一张卡片跳到另一张卡片上
    @Namespace private var catNS
    /// 5.4 第一次用时的提示：先「吃了」，再喝的，再管饭猫说的话（一次只弹一个）
    @State private var tips = TipGroup(.ordered) {
        EatTip()
        DrinkTip()
        CatTip()
    }

    var body: some View {
        ScrollView {
            if let h = model.home, model.hasProfile {
                content(h)
            }
        }
        .scrollPosition($pos)
        .scrollIndicators(.hidden)
        .softEdges()
        // 只在越过大标题的那一下才更新，滑动时不会一直重画整页
        .onScrollGeometryChange(for: Bool.self) { g in
            g.contentOffset.y + g.contentInsets.top > 150
        } action: { _, v in
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) { folded = v }
        }
        .background(alignment: .top) {
            RadialGradient(colors: [(Look.gold ? hx(0x3a3a3c) : hx(0x5a1018)).opacity(0.5), .clear], center: .top, startRadius: 0, endRadius: 420)
                .frame(height: 520).ignoresSafeArea()
        }
        .background(PS.bg.ignoresSafeArea())
        // 内容滑到状态栏下面时淡出去，不和时间叠在一起；出现小胶囊时淡出的区域跟着变高
        .overlay(alignment: .top) {
            GeometryReader { g in
                LinearGradient(stops: [
                    .init(color: PS.bg, location: 0),
                    .init(color: PS.bg.opacity(0.9), location: 0.62),
                    .init(color: PS.bg.opacity(0), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                .frame(height: g.safeAreaInsets.top + (folded ? 60 : 10))
                .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .top) {
            if folded, let h = model.home, model.hasProfile {
                HomePill(d: plan(h)) {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.9)) { pos.scrollTo(edge: .top) }
                }
                .padding(.top, 2)
                .transition(.offset(y: -18).combined(with: .opacity).combined(with: .scale(scale: 0.86, anchor: .top)))
            }
        }
        .sensoryFeedback(.success, trigger: eating) { _, new in new != nil }
        .sheet(item: $detail) { p in MealSheet(slot: p.slot).zoomFrom("m-\(p.slot)") }
        .onChange(of: ui.mealDetail) { _, v in if let v { detail = v; ui.mealDetail = nil } }
        .sheet(item: $change) { p in ChangeSheet(slot: p.slot).zoomFrom("c-\(p.slot)") }
        .task(id: model.now?.key) {
            if let k = model.now?.key, k == "plan" || k == "early" {
                // 早上一打开就摆好选档卡片（不动画，猫也不会从别的卡片飞过来）
                let t = await model.tiers()
                withTransaction(\.disablesAnimations, true) { tiers = t }
            } else {
                // 选好档：选档卡片收起来，猫跳到下一顿的卡片上（这个要动画）
                tiers = nil
            }
        }
        // 第一次有内容时（开场动画淡出的同时）内容依次浮上来
        .task(id: model.home != nil) {
            guard model.home != nil, !shown else { return }
            try? await Task.sleep(for: .milliseconds(ui.bootShow ? 360 : 80))
            shown = true
        }
        .task {
            // 截图 / 录屏用
            if LaunchArgs.has("-fpEatDemo") || LaunchArgs.has("-fpScrollDemo") || LaunchArgs.has("-fpSheetDemo") {
                while !ui.ready { try? await Task.sleep(for: .milliseconds(100)) }
            }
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
                if let h = model.home, let f = plan(h).focus { eat(f.id) }
            }
            // 5.4 录屏用：喝两杯水、一勺蛋白粉（数字滚过去），再打开咖啡因记一杯拿铁
            if LaunchArgs.has("-fpDrinkDemo") {
                while !ui.ready { try? await Task.sleep(for: .milliseconds(100)) }
                try? await Task.sleep(for: .milliseconds(2500))
                withAnimation(.smooth(duration: 0.9)) { pos.scrollTo(y: 300) }
                try? await Task.sleep(for: .milliseconds(1500))
                for _ in 0..<2 {
                    if let x = model.home?.x { await model.waterAdd(x.water.cup) }
                    try? await Task.sleep(for: .milliseconds(1400))
                }
                await model.wheyAdd(1)
                try? await Task.sleep(for: .milliseconds(1800))
                model.route = .drinks(1)
                try? await Task.sleep(for: .milliseconds(2200))
                await model.cafAdd("拿铁", mg: 150, food: "o_latte")
                try? await Task.sleep(for: .milliseconds(2400))
                model.route = nil
            }
            // 录屏用：慢慢滑下去再滑回来，看大标题收成小胶囊
            if LaunchArgs.has("-fpScrollDemo") {
                for (ms, y) in [(2200, 260.0), (1500, 640.0), (1700, 260.0), (1300, 0.0)] {
                    try? await Task.sleep(for: .milliseconds(ms))
                    withAnimation(.smooth(duration: 1.1)) { pos.scrollTo(y: y) }
                }
            }
            // 录屏用：打开一顿的详细再关上，看它从那一行放大出来、缩回去
            if LaunchArgs.has("-fpSheetDemo") {
                // 从卡片右下角的「⋯」放大出这一顿的详细
                try? await Task.sleep(for: .milliseconds(2000))
                detail = SlotPick(slot: model.home.flatMap { plan($0).focus?.id } ?? "l")
                try? await Task.sleep(for: .milliseconds(2600))
                detail = nil
                try? await Task.sleep(for: .milliseconds(1600))
                if let h = model.home, let f = plan(h).focus { change = SlotPick(slot: f.id) }
                try? await Task.sleep(for: .milliseconds(2800))
                change = nil
                try? await Task.sleep(for: .milliseconds(1600))
                ui.record = SlotPick(slot: model.home.flatMap { plan($0).focus?.id } ?? "l")
                try? await Task.sleep(for: .milliseconds(2800))
                ui.record = nil
            }
        }
        // 5.4 桌面小组件上点了「吃了」：等首页准备好，和点卡片上的「吃了」一样记上
        .task(id: ui.eatRequest) {
            guard let s = ui.eatRequest else { return }
            while !ui.ready { try? await Task.sleep(for: .milliseconds(100)) }
            try? await Task.sleep(for: .milliseconds(450))
            eat(s)
            ui.eatRequest = nil
        }
        .onChange(of: justAte) { _, v in
            guard v != nil, !LaunchArgs.has("-fpJustAte") else { return }
            Task { try? await Task.sleep(for: .seconds(5)); withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { justAte = nil } }
        }
    }

    private func plan(_ h: HomeVM) -> DayPlan {
        DayPlan(h, hour: model.hour, skip: missedSlot(h).map { Set([$0]) } ?? [])
    }

    /// 按了「吃了」：按钮先变成绿色的勾、手机震一下，停一下让人看清，再记上、换成下一顿
    private func eat(_ slot: String) {
        guard eating == nil else { return }
        EatTip().invalidate(reason: .actionPerformed)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.66)) { eating = slot }
        Task {
            try? await Task.sleep(for: .milliseconds(460))
            await model.eatSlot(slot)
            model.toast = nil
            justAte = slot
            eating = nil
        }
    }

    @ViewBuilder
    private func content(_ h: HomeVM) -> some View {
        let missed = missedSlot(h)
        let d = DayPlan(h, hour: model.hour, skip: missed.map { Set([$0]) } ?? [])
        let tierOn = !(tiers?.tiers.isEmpty ?? true)
        let missedMeal = missed.flatMap { s in h.meals.first(where: { $0.slot == s }) }
        // 这几样一变（选好档、记了一顿、换下一顿……），整页一起用同一个弹簧动起来
        let key = "\(tierOn)|\(missedMeal?.slot ?? "")|\(d.focus?.id ?? "-")|\(justAte ?? "")|\(d.doneMeals.count)|\(d.later.count)"
        VStack(alignment: .leading, spacing: 16) {
            HomeHeader(d: d, issues: Array(h.issues.prefix(2)), cat: CatTalk.lines(DayPlan(h, hour: model.hour), hour: model.hour),
                       onCat: { g in catAct(g, h) }, catTip: tips.currentTip as? CatTip)
                .headerFold()
                .rise(shown, 0)
            // 管饭猫坐在最上面那张卡片的上沿（选档 → 吃了吗 → 下一顿，谁在最上面坐谁）；上面那张做完了，它跳到下一张上
            if let t = tiers, tierOn {
                PickTierCard(t: t)
                    .modifier(CatSeat(on: true, ns: catNS))
                    .padding(.top, 4)
                    .transition(.cardDone)
                    .rise(shown, 1)
            }
            if let meal = missedMeal {
                MissedCard(meal: meal, record: { ui.record = SlotPick(slot: meal.slot, from: "rec-missed") }, onAte: { justAte = meal.slot })
                    .modifier(CatSeat(on: !tierOn, ns: catNS))
                    .padding(.top, tierOn ? 0 : 4)
                    .transition(.cardDone)
                    .rise(shown, 1)
            }
            // 下一顿的大卡片：记好一顿，旧卡片收起来，下一顿从下面浮上来
            ZStack(alignment: .top) {
                if let f = d.focus {
                    NextMealCard(m: f, d: d, checked: eating == f.id, tip: tips.currentTip as? EatTip,
                                 onAte: { eat(f.id) },
                                 onOther: { ui.record = SlotPick(slot: f.id, from: "rec-card") },
                                 onChange: { change = SlotPick(slot: f.id) },
                                 onMore: { detail = SlotPick(slot: f.id) })
                        .id(f.id)
                        .transition(.cardSwap)
                } else if missedMeal == nil {
                    // 5.4.1 还有一顿在问「吃了吗」时，不说「今天的饭都吃完了」（以前两张卡片一起出现，前后矛盾）
                    DayDoneCard(d: d)
                        .transition(.cardSwap)
                }
            }
            .modifier(CatSeat(on: !tierOn && missedMeal == nil, ns: catNS))
            .padding(.top, tierOn || missedMeal != nil ? 0 : 4)
            .rise(shown, 1.5)
            // 刚记好的那一顿：就在「吃了」按钮下面告诉他
            if let s = justAte, let m = d.meals.first(where: { $0.id == s }) {
                AteBanner(m: m, left: d.proteinLeft)
                    .transition(.asymmetric(
                        // 等下一顿的卡片落稳了再冒出来
                        insertion: AnyTransition.offset(y: -20).combined(with: .opacity).combined(with: .scale(scale: 0.96, anchor: .top))
                            .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(0.3)),
                        removal: .opacity.combined(with: .scale(scale: 0.96, anchor: .top))))
            }
            // 5.4 喝水、咖啡因、蛋白粉：点 + 就记上，点方块看详细
            if let x = h.x {
                DrinksRow(x: x,
                          addWater: {
                              DrinkTip().invalidate(reason: .actionPerformed)
                              Task { await model.waterAdd(x.water.cup) }
                          },
                          addWhey: {
                              DrinkTip().invalidate(reason: .actionPerformed)
                              Task {
                                  await model.wheyAdd(1)
                                  model.say("蛋白粉 +1 勺 · 蛋白 +\(Fmt.n(x.supp.wheyP))g")
                              }
                          },
                          open: { t in model.route = .drinks(t) })
                    .popoverTip(tips.currentTip as? DrinkTip)
                    .rise(shown, 2)
            }
            if !d.later.isEmpty {
                section("接下来").rise(shown, 2.5)
                VStack(spacing: 8) {
                    ForEach(d.later) { m in
                        Button { detail = SlotPick(slot: m.id) } label: { LaterRow(m: m) }
                            .buttonStyle(.press)
                            .zoomSource(id: "m-\(m.id)")
                            .edgeFade()
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    }
                }
                .rise(shown, 2.5)
            }
            if !d.doneMeals.isEmpty {
                section("已经吃了").rise(shown, 3)
                VStack(spacing: 8) {
                    ForEach(d.doneMeals) { m in
                        Button { detail = SlotPick(slot: m.id) } label: { DoneRow(m: m) }
                            .buttonStyle(.press)
                            .zoomSource(id: "m-\(m.id)")
                            .edgeFade()
                            .transition(.offset(y: -10).combined(with: .opacity).combined(with: .scale(scale: 0.95)))
                    }
                }
                .rise(shown, 3)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 40)
        .animation(.spring(response: 0.5, dampingFraction: 0.84), value: key)
    }

    /// 管饭猫那句话上的小按钮：1 去「这周」记心情，2 喝了一杯水
    private func catAct(_ g: Int, _ h: HomeVM) {
        CatTip().invalidate(reason: .actionPerformed)
        if g == 1 { ui.tab = 1 }
        else if g == 2, let x = h.x { Task { await model.waterAdd(x.water.cup) } }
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
    /// 5.4 管饭猫说一句
    var cat: [CatTalk.Line] = []
    var onCat: (Int) -> Void = { _ in }
    var catTip: CatTip? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(PF.date(d.h.date)).font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
                if let w = d.h.week, w > 0 {
                    Label("这周记了 \(Fmt.n(w)) 天", systemImage: "checkmark.circle.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.done)
                }
            }
            if d.proteinLeft > 0 {
                Text("今天还差").font(.system(size: 17, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 2)
                // 5.3 吃完一顿，这个数是一位一位滚下去的
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(Fmt.n(d.proteinLeft)).foregroundStyle(PS.pro)
                        .contentTransition(.numericText(value: d.proteinLeft))
                    Text("g 蛋白").foregroundStyle(PS.ink)
                }
                .font(.system(size: 38, weight: .black))
                .transition(.opacity)
            } else {
                Text("今天").font(.system(size: 17, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 2)
                Text("蛋白够了").font(.system(size: 38, weight: .black)).foregroundStyle(PS.pro)
                    .transition(.scale(scale: 0.8, anchor: .leading).combined(with: .opacity))
            }
            Bar(frac: d.proteinFrac, color: PS.pro, h: 9).frame(width: 214)
            VStack(alignment: .leading, spacing: 3) {
                Text("蛋白 \(Fmt.n(d.h.eaten.p)) / \(Fmt.n(d.h.T.protein))g · 热量 \(Fmt.k(d.h.eaten.kcal)) / \(Fmt.k(d.h.T.kcal))")
                    .contentTransition(.numericText())
                Text("已花 ¥\(Fmt.yuan(d.h.eaten.cost)) · 今天预算 ¥\(Fmt.n(d.h.budget))")
                    .contentTransition(.numericText())
            }
            .font(.system(size: 13, weight: .medium)).foregroundStyle(PS.ink2)
            // 超标的红字（比预算多、钠超了……），只占左边一栏，右边是猫
            ForEach(issues, id: \.self) { s in
                Label(s, systemImage: "exclamationmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.warn)
                    .lineLimit(2)
                    .frame(maxWidth: 226, alignment: .leading)
            }
            if !cat.isEmpty {
                CatLine(lines: cat, act: onCat)
                    .popoverTip(catTip)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
        .animation(.spring(response: 0.7, dampingFraction: 0.86), value: d.h.eaten.p)
    }
}

/// 管饭猫坐在这张卡片的上沿。5.3：上面那张卡片做完了，它跳到下一张卡片上（同一只猫滑过去，不是消失再出现）
struct CatSeat: ViewModifier {
    let on: Bool
    var ns: Namespace.ID? = nil
    func body(content: Content) -> some View {
        // 6.5 不要管饭猫了：卡片上沿不再坐猫（光球在右上角）
        content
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

    @State private var fx = FXBus.shared
    @State private var boot = Boot.shared

    var body: some View {
        if Depth.on && boot.introDone {
            // 5.9 真 3D 的管饭猫：视图比原来大一圈（跳起来、转身不被切掉），脚底对准卡片顶边
            let H = height * 1.55
            let base = (H - height * (1 - Self.ledge)) / H
            Cat3DView(catFrac: Float(height * 0.74 / H), baseFrac: Float(base), hop: fx.hop, dance: fx.fireworks)
                .frame(width: height * 1.25, height: H)
                // 6.1.2 脚底下一小片影子，像真的坐在卡片上
                .background(alignment: .top) {
                    Ellipse().fill(.black.opacity(0.6))
                        .frame(width: height * 0.5, height: height * 0.09)
                        .blur(radius: 5)
                        .offset(y: base * H - height * 0.055)
                        .allowsHitTesting(false)
                }
                .offset(x: height * 0.12, y: -(H - height) + height * 0.0)
                .accessibilityLabel("饭票，点一下会跳，拖着能转")
        } else {
            flat
        }
    }

    private var flat: some View {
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
            .accessibilityLabel("饭票")
    }
}

/// 下一顿：大卡片
struct NextMealCard: View {
    @Environment(AppModel.self) private var model
    let m: DayPlan.M
    let d: DayPlan
    /// 5.3 刚按了「吃了」：按钮变成绿色的勾（首页停一下再换成下一顿）
    var checked = false
    /// 5.4 第一次用时提示「吃完点这里」
    var tip: EatTip? = nil
    let onAte: () -> Void
    let onOther: () -> Void
    let onChange: () -> Void
    let onMore: () -> Void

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
            // 5.3 按下去缩一下；松手马上变成绿色的勾、手机震一下，然后这张卡片收起来、下一顿浮上来
            Button {
                guard !checked else { return }
                onAte()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: checked ? "checkmark.circle.fill" : "checkmark")
                        .contentTransition(.symbolEffect(.replace))
                    Text(checked ? "记好了" : "吃了")
                        .contentTransition(.interpolate)
                }
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(checked ? hx(0x10260a) : hx(0x1a0608))
                .frame(maxWidth: .infinity).frame(height: 58)
                .background(checked ? PS.done : Color.white, in: Capsule())
                .scaleEffect(checked ? 1.03 : 1)
                .animation(.spring(response: 0.34, dampingFraction: 0.58), value: checked)
            }
            .buttonStyle(.press(0.95))
            .popoverTip(tip)
            .padding(.top, 18)
            HStack(spacing: 8) {
                small("pencil", "吃了别的", onOther).zoomSource(id: "rec-card", radius: 22)
                small("camera.fill", "拍一下") { model.route = .snap }
                small("arrow.triangle.2.circlepath", "换一个", onChange).zoomSource(id: "c-\(m.id)", radius: 22)
                Button(action: onMore) {
                    Image(systemName: "ellipsis").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                        .frame(width: 44, height: 44).background(Color.black.opacity(0.24), in: Circle())
                }
                .buttonStyle(.press(0.9))
                .zoomSource(id: "m-\(m.id)", radius: 22)
                .accessibilityLabel("调整这一顿")
            }
            .padding(.top, 10)
        }
        .padding(20)
        .mealScene(m.meal, left: m.left, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        // 5.3 影子只算卡片的外形（以前是整张卡片连字一起算，滑动时费劲）
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(stops: [
                    .init(color: Look.gold ? hx(0x3a3a3c) : hx(0xf0505a), location: 0),
                    .init(color: Look.gold ? hx(0x2c2c2e) : hx(0xc92f3b), location: 0.45),
                    .init(color: Look.gold ? hx(0x1c1c1e) : hx(0x7c1520), location: 1)
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: PS.red.opacity(0.32), radius: 24, y: 10)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
        }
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
        .buttonStyle(.press(0.94))
    }
}

/// 一样菜：名字（+ 食堂怎么打），右边写吃多少
struct FoodLine: View {
    let it: MealItem
    var big = true
    var body: some View {
        let a = PF.amount(it)
        HStack(alignment: .center, spacing: 10) {
            FoodIcon(id: it.id, size: big ? 40 : 32)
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
    @Environment(\.warmUI) private var warm
    @Environment(\.onPaper) private var paper
    var body: some View {
        HStack(spacing: 14) {
            if paper {
                sum("¥", Fmt.yuan(s.cost), "", Paper.money)
                sum("", Fmt.n(s.kcal), " 千卡", Paper.kcal)
                sum("蛋白 ", Fmt.n(s.p), "g", Paper.pro)
            } else if warm {
                // 6.26 暖色首页：钱琥珀、热量鼠尾草绿、蛋白珊瑚
                sum("¥", Fmt.yuan(s.cost), "", Warm.money)
                sum("", Fmt.n(s.kcal), " 千卡", Warm.kcal)
                sum("蛋白 ", Fmt.n(s.p), "g", Warm.pro)
            } else {
            // 6.5 钛与光：钱蓝、热量绿、蛋白红
            sum("¥", Fmt.yuan(s.cost), "", Look.ti ? PS.money : .white)
            sum("", Fmt.n(s.kcal), " 千卡", Look.ti ? PS.kcal : .white)
            sum("蛋白 ", Fmt.n(s.p), "g", Look.ti ? PS.pro : .white)
            }
            Spacer(minLength: 0)
        }
    }
    private func sum(_ a: String, _ v: String, _ b: String, _ c: Color) -> Text {
        let sub: Color = paper ? Paper.ink2 : warm ? Warm.ink2 : .white.opacity(0.7)
        return Text(a).font(.system(size: 13, weight: .semibold)).foregroundColor(sub)
            + Text(v).font(.system(size: 17, weight: .heavy)).foregroundColor(c)
            + Text(b).font(.system(size: 13, weight: .semibold)).foregroundColor(sub)
    }
}

/// 刚记好一顿：绿色的小条
struct AteBanner: View {
    let m: DayPlan.M
    let left: Double
    @Environment(\.warmUI) private var warm
    var body: some View {
        let done = warm ? Warm.done : PS.done
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(done)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(m.name)记好了 · 蛋白 +\(Fmt.n(m.eaten.p))g").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink)
                Text(left > 0 ? "今天还差 \(Fmt.n(left))g 蛋白，下面这顿接着补" : "今天的蛋白已经够了")
                    .font(.system(size: 12.5)).foregroundStyle(PS.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .glassCard(cornerRadius: 18, tint: done.opacity(0.14))
    }
}

/// 早上：今天吃哪一档
struct PickTierCard: View {
    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui
    let t: TiersVM
    @Environment(\.warmUI) private var warm
    /// 5.3 点了哪一档：马上亮起来打个勾，排好以后这张卡片收起来
    @State private var picked: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("今天吃哪一档？").font(.system(size: 20, weight: .heavy)).foregroundStyle(PS.ink)
            // 6.9 三档都按「今天能花」排：75% / 100% / 130%
            if (t.month ?? 0) > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("今天能花").font(.system(size: 13)).foregroundStyle(PS.ink2)
                    Text("¥\(Fmt.yuan(t.can))").font(.system(size: 15, weight: .regular, design: .rounded)).foregroundStyle(warm ? Warm.money : (Look.ti ? PS.money : PS.ink))
                    Text("· 三档按它的 75% / 100% / 130% 排").font(.system(size: 13)).foregroundStyle(PS.ink2).lineLimit(1).minimumScaleFactor(0.8)
                }
                if let s = t.state, s == "fast" || s == "tight" {
                    HStack(spacing: 5) {
                        Circle().fill(Color(hex: 0xff9f0a)).frame(width: 5, height: 5)
                        Text(s == "tight" ? "钱有点紧，推荐省钱版" : "这个月花得有点快，推荐省钱版")
                            .font(.system(size: 12.5, weight: .medium)).foregroundStyle(Color(hex: 0xff9f0a))
                    }
                }
            } else {
                Text("选好就按这个排一天，之后吃了别的也会跟着改").font(.system(size: 13)).foregroundStyle(PS.ink2)
            }
            HStack(spacing: 8) {
                ForEach(t.tiers.prefix(3)) { x in
                    let on = picked == x.key
                    let rec = (t.rec ?? "even") == x.key && (t.month ?? 0) > 0
                    Button { pick(x.key) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                Text(x.n).font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.ink).lineLimit(1).minimumScaleFactor(0.8)
                                if on {
                                    Spacer(minLength: 0)
                                    Image(systemName: "checkmark.circle.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(warm ? Warm.done : PS.done)
                                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                                }
                            }
                            Text("¥\(Fmt.yuan(x.cash))").font(Look.ti ? .system(size: 22, weight: .light, design: .rounded) : .system(size: 20, weight: .black)).foregroundStyle(.white).monospacedDigit()
                            Text("蛋白 \(Fmt.n(x.p))g").font(.system(size: 12, weight: .bold)).foregroundStyle(warm ? Warm.pro : PS.pro)
                            if let p = x.pct, (t.month ?? 0) > 0 {
                                // 一行写完：推荐的那档前面一颗钱蓝的光点（以前「推荐 · 100% · 按 ¥29」会折成两行，三张卡高低不齐）
                                HStack(spacing: 4) {
                                    if rec { Circle().fill(warm ? Warm.money : (Look.ti ? PS.money : PS.red)).frame(width: 5, height: 5).shadow(color: warm ? .clear : (Look.ti ? PS.money : PS.red), radius: 2) }
                                    // 6.28 暖色首页：一张卡只留一个价钱（上面的大字），这里只写按今天能花的百分之几排、推荐哪档
                                    Text(warm ? (rec ? "\(Int(p))% · 推荐" : "\(Int(p))%") : "\(Int(p))% · ¥\(Fmt.n(x.budget))").font(.system(size: 11, weight: rec ? .semibold : .regular))
                                        .foregroundStyle(rec ? (warm ? Warm.money : (Look.ti ? PS.money : PS.red)) : (warm ? Warm.ink2 : PS.ink3))
                                        .lineLimit(1).minimumScaleFactor(0.75)
                                }
                                .accessibilityLabel(rec ? "推荐，按今天能花的 \(Int(p))%" : "按今天能花的 \(Int(p))%")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Look.ti ? (on ? Color.white.opacity(0.12) : Color.white.opacity(0.05)) : (on ? hx(0x3a1a1e) : PS.card2), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? (warm ? Warm.amber : PS.red) : (rec && Look.ti ? (warm ? Warm.money : PS.money).opacity(0.55) : Color.white.opacity(0.08)), lineWidth: on ? 1.5 : 1))
                        .opacity(picked == nil || on ? 1 : 0.45)
                    }
                    .buttonStyle(.press(0.95))
                }
            }
            .sensoryFeedback(.selection, trigger: picked)
            // 三档蛋白都够的时候说一句：差别在钱和吃得好不好（省钱版多用鸡蛋、蛋白粉这类便宜的蛋白，克数有时反而更多）
            if t.tiers.prefix(3).allSatisfy({ $0.p >= t.protein * 0.95 }) {
                Text(warm ? "今天还要 \(Fmt.n(t.protein))g 蛋白，三档都够；差别在花多少钱、吃得好不好" : "三档蛋白都够 \(Fmt.n(t.protein))g，差别在花多少钱、吃得好不好。")
                    .font(.system(size: 11.5)).foregroundStyle(PS.ink3)
            }
        }
        .task {
            // 录屏用：-fpTierDemo 过一会儿自己点中间那一档
            if LaunchArgs.has("-fpTierDemo"), t.tiers.count > 1 {
                while !ui.ready { try? await Task.sleep(for: .milliseconds(100)) }
                try? await Task.sleep(for: .milliseconds(3500))
                pick(t.tiers[1].key)
            }
        }
        .padding(16)
        // 5.5 液态玻璃（带一点饭票红）
        .glassCard(cornerRadius: 24, tint: Look.ti ? nil : PS.red.opacity(0.22))
    }

    private func pick(_ key: String) {
        guard picked == nil else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { picked = key }
        Task { await model.pickTier(key); await model.loadNow() }
    }
}

/// 过了饭点还没记的一顿：吃了吗
struct MissedCard: View {
    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui
    let meal: Meal
    let record: () -> Void
    let onAte: () -> Void
    /// 5.3 点了「照计划吃了」：先变成绿色的勾，停一下再收起来
    @State private var done = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "questionmark.circle.fill").font(.system(size: 18)).foregroundStyle(PS.red)
                Text("\(meal.name)吃了吗？").font(.system(size: 19, weight: .heavy)).foregroundStyle(PS.ink)
            }
            Text("计划是：\(PF.list(meal.items))").font(.system(size: 13.5)).foregroundStyle(PS.ink2).lineLimit(2)
            HStack(spacing: 8) {
                Button(action: ate) {
                    HStack(spacing: 5) {
                        if done { Image(systemName: "checkmark").transition(.scale(scale: 0.3).combined(with: .opacity)) }
                        Text(done ? "记好了" : "照计划吃了").contentTransition(.interpolate)
                    }
                    .font(.system(size: 14.5, weight: .heavy)).foregroundStyle(done ? hx(0x10260a) : hx(0x1a0608))
                    .frame(maxWidth: .infinity).frame(height: 42)
                    .background(done ? PS.done : Color.white, in: Capsule())
                }
                .buttonStyle(.press(0.95))
                .sensoryFeedback(.success, trigger: done)
                pill("吃了别的", record).zoomSource(id: "rec-missed", radius: 21)
                pill("没吃") { Task { await model.skipMeal(meal.slot) } }
            }
        }
        .padding(16)
        .background(PS.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .task {
            // 录屏用：-fpMissedDemo 过一会儿自己点「照计划吃了」
            if LaunchArgs.has("-fpMissedDemo") {
                while !ui.ready { try? await Task.sleep(for: .milliseconds(100)) }
                try? await Task.sleep(for: .milliseconds(3500))
                ate()
            }
        }
    }

    private func pill(_ t: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(t).font(.system(size: 14.5, weight: .heavy)).foregroundStyle(PS.ink)
                .frame(maxWidth: .infinity).frame(height: 42)
                .background(PS.card2, in: Capsule())
        }
        .buttonStyle(.press(0.95))
    }

    private func ate() {
        guard !done else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.62)) { done = true }
        Task {
            try? await Task.sleep(for: .milliseconds(420))
            await model.eatSlot(meal.slot); model.toast = nil; onAte()
        }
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
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(colors: [PS.heroHi, PS.heroLo], startPoint: .topLeading, endPoint: .bottomTrailing))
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
            Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(PS.done)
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

/// 5.5 首页四种样式（HomeStyles.swift）里也要打开这几个面板
extension MealSheet { static func make(_ slot: String) -> MealSheet { MealSheet(slot: slot) } }
extension PickTierCard { static func make(_ t: TiersVM) -> PickTierCard { PickTierCard(t: t) } }
extension ChangeSheet { static func make(_ slot: String) -> ChangeSheet { ChangeSheet(slot: slot) } }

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
                            ForEach(meal.items, id: \.rowID) { it in
                                ItemLine(item: it, slot: slot)
                                    .transition(.opacity.combined(with: .offset(y: -8)))
                            }
                        }
                        .padding(.vertical, 6)
                        .background(PS.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: meal.items.map(\.rowID))
                        MealSums(s: meal.sum)
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.5, dampingFraction: 0.86), value: meal.sum.p)
                        Button { add = true } label: {
                            Label("加一样", systemImage: "plus").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 50).background(PS.card2, in: Capsule())
                        }
                        .buttonStyle(.press(0.96))
                        // 5.3 先关上，后面几顿在后台排，排好了首页自己动过去（不用等着）
                        Button {
                            dismiss()
                            Task { await model.rebalance(slot) }
                        } label: {
                            Text("这顿就这样，后面几顿重新排").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                                .frame(maxWidth: .infinity).frame(height: 44)
                        }
                        .buttonStyle(.press(0.96))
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
    @State private var shownOpts = false
    @State private var picked: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(slotName(slot))换一个").font(.system(size: 24, weight: .heavy)).foregroundStyle(PS.ink).padding(.top, 24)
                // 6.33 直接跟 AI 说想吃什么（只重排今天还没吃的）
                if model.aiReady {
                    AISayBar(hint: "想吃什么？跟 AI 说一句") { t in
                        dismiss()
                        Task { if await model.aiPlan(AppModel.today, ask: t) { let a = model.home?.ai?.heard ?? ""; model.say(a.isEmpty ? "AI 按你说的改好了" : a) } else if let e = AIPlanner.shared.error { model.say(e) } }
                    }
                }
                if let o = opts {
                    ForEach(Array(o.opts.enumerated()), id: \.element.id) { i, x in
                        Button {
                            // 5.3 点了马上关上（缩回「换一个」），卡片在后台换好以后自己动过去
                            picked = x.key
                            dismiss()
                            Task { await model.pickOpt(slot, x.key) }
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
                        .buttonStyle(.press)
                        .rise(shownOpts, Double(i))
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
                }
                Button {
                    dismiss()
                    Task { await model.replan() }
                } label: {
                    Text("都不想要，整天重新排").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                        .frame(maxWidth: .infinity).frame(height: 44)
                }
                .buttonStyle(.press(0.96))
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 30)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(hx(0x120d0e))
        .sensoryFeedback(.selection, trigger: picked)
        .task {
            opts = await model.mealOpts(slot)
            try? await Task.sleep(for: .milliseconds(30))
            shownOpts = true
        }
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
    /// 5.3 选中的那一顿：白色的底从一个滑到另一个
    @Namespace private var chipNS
    @State private var tapped = 0
    /// 6.35 记一笔 = 胡桃木桌面
    private var warm: Bool { Warm.tex }
    private var C: WarmInk { WarmInk(on: warm) }

    private var dishes: [Food] {
        let k = q.trimmingCharacters(in: .whitespaces)
        if k.isEmpty { return [] }
        return foods.filter { $0.n.contains(k) }
    }
    private var planned: [MealItem] { model.home?.meals.first(where: { $0.slot == slot })?.items.filter { !$0.done } ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("\(slotName(slot))吃了什么？").font(.system(size: 26, weight: .heavy)).foregroundStyle(C.ink)
                    .padding(.top, 26)
                slotChips
                if !planned.isEmpty {
                    HStack(spacing: 10) {
                        tile("checkmark.circle.fill", "照计划吃了", "一键记上") {
                            let s = slot
                            done { await model.eatSlot(s) }
                        }
                        tile("circle.lefthalf.filled", "吃了一半", "按计划的一半记") {
                            let s = slot
                            done { await model.eatHalf(s) }
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                // 6.20 学 Norg「拍照识别这一餐」：照片从右边进来的大卡
                Button { dismiss(); model.route = .snap } label: {
                    PhotoBleedCard(photo: warm ? "ph_record_w" : "ph_record", height: 168, radius: 22) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("拍一下").font(.system(size: 13, weight: .bold)).foregroundStyle(.white.opacity(0.75))
                            Text("拍照记这一顿").font(.system(size: 24, weight: .black)).foregroundStyle(.white)
                            Text("AI 帮你估算热量和蛋白").font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                            Spacer(minLength: 0)
                            if warm {
                                EnamelFace(title: "拍照", icon: "camera.fill", height: 42, size: 15, wide: false)
                            } else {
                                Label("拍照", systemImage: "camera.fill")
                                    .font(.system(size: 15, weight: .bold)).foregroundStyle(.black)
                                    .padding(.horizontal, 18).padding(.vertical, 10)
                                    .background(.white, in: Capsule())
                            }
                        }
                        .frame(maxWidth: 200, alignment: .leading)
                    }
                }
                .buttonStyle(.press(0.97))
                searchField
                if !q.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(dishes) { f in
                            row(f.n, f.id, "1 \(f.u) · \(Fmt.n(f.k)) 千卡 · 蛋白 \(Fmt.n(f.p))g") {
                                let s = slot
                                done { await model.addFood(s, id: f.id, qty: 1, done: true); await model.rebalance(s) }
                            }
                        }
                        ForEach(hits.prefix(8)) { x in
                            row(x.n, "", "每 100 克 · \(Fmt.n(x.k)) 千卡 · 蛋白 \(Fmt.one(x.p))g") { gram = x }
                        }
                        if dishes.isEmpty && hits.isEmpty {
                            Text("没搜到「\(q)」，换个说法试试，或者拍一下").font(.system(size: 14)).foregroundStyle(C.ink2)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                        }
                    }
                    .background { board(18, PS.card) }
                    .transition(.opacity.combined(with: .offset(y: -6)))
                }
                Text(q.isEmpty ? "常吃的，点一下就记上" : "常吃的").font(.system(size: 14, weight: .bold)).foregroundStyle(C.ink2).padding(.top, 4)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(foods.filter(\.out).prefix(12)) { f in
                        Button {
                            let s = slot
                            done { await model.addFood(s, id: f.id, qty: 1, done: true); await model.rebalance(s) }
                        } label: {
                            HStack(spacing: 8) {
                                if warm { FoodThumb(id: f.id, name: f.n, size: 38) }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.n).font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink).lineLimit(1).minimumScaleFactor(0.8)
                                    Text("\(Fmt.n(f.k)) 千卡 · 蛋白 \(Fmt.n(f.p))g").font(.system(size: 12)).foregroundStyle(C.ink2).lineLimit(1).minimumScaleFactor(0.75)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, warm ? 10 : 14).padding(.vertical, 11)
                            .background { board(14, PS.card) }
                        }
                        .buttonStyle(.press(0.95))
                    }
                }
                .animation(.spring(response: 0.45, dampingFraction: 0.86), value: foods.count)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
            .animation(.spring(response: 0.38, dampingFraction: 0.86), value: q.isEmpty)
            .animation(.spring(response: 0.38, dampingFraction: 0.86), value: planned.isEmpty)
            .animation(.snappy(duration: 0.25), value: hits.map(\.id))
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .presentationDetents([.large])
        .presentationBackground { if warm { WarmBG() } else { hx(0x120d0e) } }
        .environment(\.warmUI, warm)
        .sensoryFeedback(.success, trigger: tapped)
        .sensoryFeedback(.selection, trigger: slot)
        .task {
            foods = (await model.foods())?.foods ?? []
            await runSearch()
        }
        .onChange(of: q) { Task { await runSearch() } }
        .sheet(item: $gram) { x in GramSheet(hit: x, slot: slot, done: { let s = slot; Task { await model.rebalance(s) }; dismiss() }) }
    }

    /// 卡片的底：暖色页是一块胡桃木，老页面还是原来的深灰
    @ViewBuilder
    private func board(_ r: CGFloat, _ c: Color) -> some View {
        if warm { WarmPlank(r: r) } else { RoundedRectangle(cornerRadius: r, style: .continuous).fill(c) }
    }

    /// 5.3 记上：手机震一下、马上关上，记账和重排在后台做完，首页的数字自己滚过去（不用盯着转圈等）
    private func done(_ work: @escaping () async -> Void) {
        tapped += 1
        dismiss()
        Task { await work() }
    }

    private func runSearch() async {
        let k = q.trimmingCharacters(in: .whitespaces)
        hits = k.isEmpty ? [] : await model.search(k)
    }

    private var slotChips: some View {
        HStack(spacing: 8) {
            ForEach(["b", "l", "s", "d"], id: \.self) { s in
                Button {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.8)) { slot = s }
                } label: {
                    Text(slotName(s)).font(.system(size: 15, weight: .bold))
                        .foregroundStyle(slot == s ? (warm ? Warm.onAmber : Color.black) : C.ink)
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .background {
                            // 白色的底是同一块，从这个滑到那个
                            if slot == s {
                                Capsule().fill(warm ? Warm.water : Color.white).matchedGeometryEffect(id: "chip", in: chipNS)
                            } else {
                                Capsule().fill(warm ? Color(hex: 0x2a2018) : PS.card2)
                            }
                        }
                }
                .buttonStyle(.press(0.93))
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .semibold)).foregroundStyle(C.ink3)
            TextField("", text: $q, prompt: Text("吃了别的？搜一搜，比如 黄焖鸡、鸡腿饭").foregroundColor(C.ink3))
                .font(.system(size: 17, weight: .medium)).foregroundStyle(C.ink)
                .submitLabel(.search)
            if !q.isEmpty {
                Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(C.ink3) }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16).frame(height: 52)
        .background { board(16, PS.card2) }
    }

    private func tile(_ icon: String, _ t: String, _ s: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 22, weight: .bold)).foregroundStyle(PS.red)
                VStack(alignment: .leading, spacing: 3) {
                    Text(t).font(.system(size: 16, weight: .heavy)).foregroundStyle(C.ink)
                    Text(s).font(.system(size: 12.5)).foregroundStyle(C.ink2).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background { board(18, PS.card2) }
        }
        .buttonStyle(.press(0.96))
    }

    private func row(_ n: String, _ id: String, _ sub: String, _ add: @escaping () -> Void) -> some View {
        Button(action: add) {
            HStack(spacing: 12) {
                if warm { FoodThumb(id: id, name: n, size: 38) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(n).font(.system(size: 17, weight: .bold)).foregroundStyle(C.ink)
                    Text(sub).font(.system(size: 13)).foregroundStyle(C.ink2)
                }
                Spacer(minLength: 8)
                Image(systemName: "plus.circle.fill").font(.system(size: 26)).foregroundStyle(PS.red)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
            .overlay(alignment: .bottom) { Rectangle().fill(C.line).frame(height: 1).padding(.leading, 16) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(0.98))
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
                            // 6.28 暖色：加号不用亮白（比「吃了」还跳），用暖白
                            Image(systemName: "plus.circle.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(Warm.on ? Warm.ink.opacity(0.85) : PS.red)
                            Text("记一笔").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.ink)
                            Text("吃了什么都能记").font(.system(size: 13, weight: .medium)).foregroundStyle(PS.ink2)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(0.96))
                    Button(action: snap) {
                        Image(systemName: "camera.fill").font(.system(size: 16, weight: .bold)).foregroundStyle(PS.ink2)
                            .frame(width: 40, height: 40).contentShape(Rectangle())
                    }
                    .buttonStyle(.press(0.88))
                    .accessibilityLabel("拍照记")
                }
                .padding(.leading, 16).padding(.trailing, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // 5.3「吃了什么」从这条里放大出来，关的时候缩回这条
                .zoomSource(id: "rec-bar", radius: 26)
            }
            .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content.safeAreaInset(edge: .bottom) {
                Button(action: tap) {
                    Label("记一笔", systemImage: "plus.circle.fill").font(.system(size: 16, weight: .heavy))
                        .frame(maxWidth: .infinity).frame(height: 48)
                        .background(PS.card2, in: Capsule())
                }
                .buttonStyle(.press(0.96))
                .zoomSource(id: "rec-bar", radius: 24)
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
            // 6.5 不要管饭猫了：换成钛金属光球
            GeometryReader { g in
                OrbView(size: min(g.size.width, g.size.height) * 0.42)
                    .position(x: g.size.width * Mascot.center, y: g.size.height * Mascot.ledge - min(g.size.width, g.size.height) * 0.3)
            }
        }
    }
}
