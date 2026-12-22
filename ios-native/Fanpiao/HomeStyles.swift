import SwiftUI
import TipKit

// MARK: - 5.5 首页：四种样式，设置里选（小组件墙 / 一张饭票 / 今日小票 / 三个圆环）
//
// 用户（5.4 之后）：「分享今天」跑到首页上，还和「晚餐吃了吗」一起出现，没从第一性原理出发；重新想首页，学 Msats，要高级，多用液态玻璃。
// 先出了 5 版截图，用户留下 1–4，要在设置里能选。
// 第一性原理：首页只回答三件事——①下一顿吃什么（吃完点一下）②今天还差多少蛋白 ③随手记喝的。
// 一件事只说一次：过了饭点还没记的那一顿，就在主卡片上问「吃了吗」（下一顿也到了，就在主卡片最上面多问一行）；
// 没有下一顿、也没有要问的，才说「今天排的都记好了」。分享、心情、体重都不放首页（分享在「这周」里）。
// 钱只说事实：已经花了多少、全天按计划一共多少、预算多少——不再同时出现「还能花」和「比预算多」。

enum HomeStyle: Int, CaseIterable, Identifiable {
    case bento = 1, ticket, receipt, rings
    /// 5.6.1 第 5 种：此刻场景（原来的旧版界面：打开先看「此刻」场景页，按时间换场景）
    case scene
    static let key = "fp.homeStyle"
    /// 「每天换一个」只在前四种里轮（场景版是整套界面，不适合天天换）
    static let daily: [HomeStyle] = [.bento, .ticket, .receipt, .rings]
    var id: Int { rawValue }
    var name: String {
        switch self {
        case .bento: return "小组件墙"
        case .ticket: return "一张饭票"
        case .receipt: return "今日小票"
        case .rings: return "三个圆环"
        case .scene: return "此刻场景"
        }
    }
    var sub: String {
        switch self {
        case .bento: return "下一顿在上面，下面一块块玻璃小组件"
        case .ticket: return "下一顿是一张票，吃了就撕下票根"
        case .receipt: return "一天是一张小票，吃了的打勾"
        case .rings: return "三个圆环：蛋白、热量、喝水"
        case .scene: return "按时间换场景，打开先看现在该做什么"
        }
    }
}

/// 四种样式共用的数据（一份算好，每种样式只管怎么摆）
struct HSData {
    let h: HomeVM
    /// 跳过了「吃了吗」那一顿的 DayPlan（focus 是下一顿）
    let d: DayPlan
    let hour: Double
    /// 过了饭点 2 小时还没记的那一顿
    var missed: Meal? = nil
    /// 正在记的那一顿（按了「吃了」，按钮先变成绿色的勾）
    var eating: String? = nil
    /// 刚记好的那一顿（下面出一条「记好了」）
    var ateSlot: String? = nil
    /// 早上还没选今天吃哪一档
    var tier: TiersVM? = nil
    var eatTip: EatTip? = nil
    var drinkTip: DrinkTip? = nil
    var catTip: CatTip? = nil
    /// 5.6 管饭猫「安静」：便签上只写数字，不说话
    var quiet = false
    /// 5.6 F 型：超预算不用红字
    var gentle = false

    var x: DailyVM? { h.x }
    var overWarn: Bool { over && !gentle }
    var quietLine: String {
        let done = h.meals.filter { $0.items.contains(where: \.done) }.count
        let all = h.meals.filter { !$0.items.isEmpty && !$0.skip }.count
        return h.nonum ? "已吃 \(done)/\(all) 顿" : "已吃 \(done)/\(all) 顿 · 蛋白 \(Fmt.n(h.eaten.p))/\(Fmt.n(h.T.protein))g"
    }
    var missedM: DayPlan.M? { missed.map { DayPlan.M(meal: $0, time: DayPlan.timeOf($0.slot)) } }
    /// 主卡片上的那一顿：下一顿；没有下一顿时就是过了饭点没记的那一顿
    var f: DayPlan.M? { d.focus ?? missedM }
    /// 主卡片已经是下一顿时，还要在它上面问一句的那一顿
    var strip: Meal? { d.focus != nil ? missed : nil }
    /// 主卡片这一顿已经过了饭点（按钮换成「吃了 / 吃了别的 / 没吃」）
    var late: Bool {
        guard let f else { return false }
        return f.id == missed?.slot || hour > f.time + 1.5
    }
    var head: String {
        guard let f else { return "今天" }
        if late { return "过了饭点 · \(f.name)吃了吗？" }
        if abs(hour - f.time) < 1.5 { return "现在吃这个" }
        if f.time > hour { return f.time - hour > 3 ? "下一顿" : "下一顿 · \(Fmt.one(f.time - hour)) 小时后" }
        return "下一顿"
    }
    /// 主卡片这一顿还没吃的几样加起来
    var left: Totals {
        var t = Totals()
        for it in f?.left ?? [] { t.kcal += it.kcal; t.p += it.p; t.cost += it.cost }
        return t
    }
    var lines: [CatTalk.Line] { CatTalk.lines(DayPlan(h, hour: hour), hour: hour) }
    var waterFrac: Double { guard let x else { return 0 }; return min(1, x.water.ml / max(1, x.water.goal)) }
    var kcalFrac: Double { min(1, h.eaten.kcal / max(1, h.T.kcal)) }
    var ate: DayPlan.M? { ateSlot.flatMap { s in d.meals.first(where: { $0.id == s }) } }
    var tierOn: Bool { !(tier?.tiers.isEmpty ?? true) }
    /// 钱：已经花了、全天按计划一共、预算（0 = 不限）
    var spent: Double { h.eaten.cost }
    /// 6.7 今天的饭钱用了多少（0…1，三环最里面那道）
    var moneyFrac: Double { h.budget > 0 ? min(1, spent / h.budget) : 0 }
    var planCost: Double { h.planned.cost }
    var over: Bool { h.budget > 0 && planCost > h.budget + 0.05 }
    var moneyLine: String {
        h.budget > 0 ? "全天 ¥\(Fmt.yuan(planCost)) / 预算 ¥\(Fmt.n(h.budget))" : "全天 ¥\(Fmt.yuan(planCost))"
    }

    enum Mark { case done, cur, missed, later }
    /// 小票、时间线上每一顿的状态
    func mark(_ m: DayPlan.M) -> Mark {
        if m.done { return .done }
        if m.id == f?.id { return .cur }
        if m.id == missed?.slot { return .missed }
        return .later
    }
}

/// 四种样式共用的操作
struct HSAct {
    var eat: (String) -> Void
    var other: (String) -> Void
    var skip: (String) -> Void
    var change: (String) -> Void
    var more: (String) -> Void
    var water: () -> Void
    var whey: () -> Void
    var drinks: (Int) -> Void
    var week: () -> Void
    var style: () -> Void
    var cat: (Int) -> Void
}

/// 5.5 首页（「今天」标签）：按设置里选的样式摆
struct HomeStyled: View {
    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui
    @AppStorage(HomeStyle.key) private var stored = HomeStyle.bento.rawValue
    // 5.6 饭票人格：这几样一变首页马上跟着变
    @AppStorage(Persona.key) private var mbti = ""
    @AppStorage(Persona.rotateKey) private var rotate = false
    @AppStorage(Persona.offsetKey) private var offset = 0
    @AppStorage(Persona.catKey) private var catLvl = -1
    @AppStorage(Persona.toneKey) private var toneRaw = ""
    @AppStorage("fp.lastOpenTs") private var lastOpen = 0.0
    @State private var welcome = LaunchArgs.has("-fpWelcome")
    /// 5.8 动画触发放在全局（首页被重建时不会丢）
    @State private var fx = FXBus.shared
    @State private var boot = Boot.shared
    @State private var blind = false
    @State private var shownAt = Date()
    @AppStorage("fp.blindDay") private var blindDay = ""
    private var doneCount: Int { model.home?.meals.filter { m in !m.items.isEmpty && m.items.allSatisfy(\.done) }.count ?? 0 }
    private var allDone: Bool {
        guard let ms = model.home?.meals.filter({ !$0.skip && !$0.items.isEmpty }), !ms.isEmpty else { return false }
        return ms.allSatisfy { $0.items.allSatisfy(\.done) }
    }
    @State private var change: SlotPick?
    @State private var detail: SlotPick?
    @State private var tiers: TiersVM?
    @State private var justAte: String? = LaunchArgs.value("-fpJustAte")
    @State private var eating: String?
    @State private var pos = ScrollPosition(edge: .top)
    @State private var shown = false
    /// 第一次用时的提示：先「吃了」，再喝的，再管饭猫说的话（一次只弹一个）
    @State private var tips = TipGroup(.ordered) {
        EatTip()
        DrinkTip()
        CatTip()
    }

    /// 截图用 -fpHomeV 1…4 指定样式；平时用设置里选的
    private var style: HomeStyle {
        if let v = Int(LaunchArgs.value("-fpHomeV") ?? ""), let s = HomeStyle(rawValue: v) { return s }
        _ = mbti + toneRaw; _ = catLvl
        if Persona.rotate { return Persona.rotated(offset: offset) }
        if LaunchArgs.has("-fpMBTI"), let t = Persona.type { return t.style }
        return HomeStyle(rawValue: stored) ?? .bento
    }

    /// 6.26 首页暖色：只给首页的内容和底打开（弹出来的页面不受影响）。单独拆出来，整条修饰太长编译器算不过来
    private var scroller: some View {
        ScrollView {
            if let h = model.home, model.hasProfile {
                content(h)
            }
        }
        .scrollPosition($pos)
        .scrollIndicators(.hidden)
        .softEdges()
        .background(HSBackground(style: style))
        .overlay { if Warm.on { WarmTopFade() } }
        .environment(\.warmUI, Warm.on)
    }

    var body: some View {
        scroller
        // 6.1 ISFP 夜晚暖光：晚上 9 点以后整页偏暖、不刺眼
        .overlay {
            if Perk.warmNight.on, model.hour >= 21 || model.hour < 5 {
                Color(hex: 0xff9a3c).opacity(0.09).blendMode(.overlay).ignoresSafeArea().allowsHitTesting(false)
            }
        }
        // 5.8 动画：吃了炸米粒、全部吃完放烟花 + 管饭猫跳舞、ENTP 翻牌
        // 5.9 立体：吃了 → 3D 的碗和菜；全部吃完 → 3D 烟花（管饭猫在卡片上跳舞）；关了立体就是平面的
        .overlay {
            if Depth.on { if boot.introDone { EatStage3D(trigger: fx.burst).ignoresSafeArea().allowsHitTesting(false) } }
            else { Burst(trigger: fx.burst, origin: .init(x: 0.5, y: 0.45)).ignoresSafeArea() }
        }
        .overlay {
            if Depth.on { if boot.introDone { Fireworks3D(trigger: fx.fireworks).ignoresSafeArea().allowsHitTesting(false) } }
            else { Fireworks(trigger: fx.fireworks).ignoresSafeArea() }
        }
        .overlay(alignment: .center) { if !Depth.on { CatDance(trigger: fx.fireworks).offset(y: 60) } }
        .overlay {
            if blind, let _ = model.home {
                BlindBox(style: style) { withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { blind = false; blindDay = AppModel.today } }
                    .transition(.opacity)
            }
        }
        .onChange(of: doneCount) { old, new in
            // 刚打开时数据加载进来也会让「吃了几顿」变多，那不是用户按的，不放动画（6.1.1：只认用户刚按过的）
            guard new > old, !Perk.quiet.on, fx.armed, Date().timeIntervalSince(fx.burstAt) > 4 else { return }
            fx.burst += 1
            // 6.1 ESTP 记录音效：叮
            if Perk.sound.on { Ding.play() }
            if allDone { Task { try? await Task.sleep(for: .milliseconds(500)); FXBus.shared.fireworks += 1 } }
        }
        .task(id: ui.ready) {
            guard ui.ready, Perk.blindbox.on || LaunchArgs.has("-fpBlindBox"), Persona.rotate || LaunchArgs.has("-fpBlindBox") else { return }
            if blindDay != AppModel.today || LaunchArgs.has("-fpBlindBox") { try? await Task.sleep(for: .milliseconds(600)); withAnimation { blind = true } }
        }

        .sensoryFeedback(.success, trigger: eating) { _, new in new != nil }
        .sheet(item: $detail) { p in MealSheet.make(p.slot) }
        .onChange(of: ui.mealDetail) { _, v in if let v { detail = v; ui.mealDetail = nil } }
        .sheet(item: $change) { p in ChangeSheet.make(p.slot) }
        .task(id: model.now?.key) {
            if let k = model.now?.key, k == "plan" || k == "early" {
                // 早上一打开就摆好选档卡片
                let t = await model.tiers()
                // 6.1 ISTP / ISTJ 固定档位：早上不用选，直接按定好的那一档排
                if let k = UserDefaults.standard.string(forKey: "fp.fixedTier"), !k.isEmpty,
                   t?.tiers.contains(where: { $0.key == k }) == true || (k == "same" && t?.same != nil) {
                    await model.pickTier(k)
                    tiers = nil
                    return
                }
                withTransaction(\.disablesAnimations, true) { tiers = t }
            } else {
                tiers = nil
            }
        }
        // 第一次有内容时（开场动画淡出的同时）内容浮上来
        .task(id: model.home != nil) {
            guard model.home != nil, !shown else { return }
            try? await Task.sleep(for: .milliseconds(ui.bootShow ? 360 : 80))
            shown = true
        }
        .task { await demo() }
        // 5.6 好几天没打开：说一句欢迎回来，不追问之前漏记的
        .task {
            let now = Date().timeIntervalSince1970
            if lastOpen > 0, now - lastOpen > 2 * 86400, !LaunchArgs.has("-fpDemo") { welcome = true }
            lastOpen = now
        }
        // 桌面小组件上点了「吃了」：等首页准备好，和点卡片上的「吃了」一样记上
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

    /// ENTP 每天换一种首页
    private var rotateInfo: HomeRotate? {
        guard Persona.rotate, LaunchArgs.value("-fpHomeV") == nil else { return nil }
        return HomeRotate(name: style.name, keep: keepStyle, next: { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { offset += 1 } })
    }

    @ViewBuilder
    private func content(_ h: HomeVM) -> some View {
        let missed = missedSlot(h)
        let d = DayPlan(h, hour: model.hour, skip: missed.map { Set([$0]) } ?? [])
        let D = HSData(h: h, d: d, hour: model.hour,
                       missed: missed.flatMap { s in h.meals.first(where: { $0.slot == s }) },
                       eating: eating, ateSlot: justAte, tier: tiers,
                       eatTip: tips.currentTip as? EatTip, drinkTip: tips.currentTip as? DrinkTip, catTip: tips.currentTip as? CatTip,
                       quiet: catLvl >= -1 && Persona.cat == .quiet, gentle: Persona.gentle || model.now?.sick == true || PerkStore.happyToday)
        // 这几样一变（选好档、记了一顿、换下一顿、换样式……），整页一起用同一个弹簧动起来
        let key = "\(D.tierOn)|\(D.missed?.slot ?? "")|\(D.f?.id ?? "-")|\(justAte ?? "")|\(d.doneMeals.count)|\(d.later.count)|\(style.rawValue)"
        VStack(spacing: 12) {
            if welcome { HSWelcome { withAnimation { welcome = false } } }
            if !Warm.on, let r = rotateInfo { HSRotateBar(style: style, keep: r.keep, next: r.next) }
            // 6.28 暖色首页：最上面只有一行日期，下面一条「今天能花」，然后就是下一顿（「吃了」在第一屏）；
            // 音乐、专属功能、今天不一样挪到下一顿后面
            if Warm.on && style != .ticket && style != .receipt { WarmHeader(h: h) }
            // 6.29 最上面几行单独拆出来（这一整串太长，编译器算不过来）
            HSTopRows(h: h, d: d, rotate: rotateInfo)
            // 6.33 AI 正在排的时候的提示：暖色首页写在「今天能花」那一行里，不另外占一行
            if !Warm.on { AIBusyStrip() }
        Group {
            switch style {
            case .ticket: HSTicketHome(D: D, act: act)
            case .receipt: HSReceiptHome(D: D, act: act)
            case .rings: HSRingsHome(D: D, act: act)
            case .scene: HSBentoHome(D: D, act: act)
            case .bento: HSBentoHome(D: D, act: act)
            }
        }
        // 6.9.2 钛与光里整页不转（会动的只有光；卡片上边静止时也是平的）；只有极简首页打开时才裁掉（以前一直裁，光球的光晕、卡片的影子被切成方边）
        .modifier(PageTiltUnlessTi())
        .opacity(Perk.minimal.on ? 0 : 1).frame(height: Perk.minimal.on ? 0 : nil).modifier(ClipIf(on: Perk.minimal.on))
        if Perk.minimal.on { HSMinimal(D: D, act: act) }
        }
        .background(alignment: .top) { if Perk.season.on { SeasonGlow().offset(y: 120) } }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 40)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : 22)
        .animation(.spring(response: 0.62, dampingFraction: 0.86), value: shown)
        .animation(.spring(response: 0.5, dampingFraction: 0.84), value: key)
        .animation(.spring(response: 0.5, dampingFraction: 0.84), value: h)
    }

    private var act: HSAct {
        HSAct(eat: { s in eat(s) },
              other: { s in ui.record = SlotPick(slot: s, from: "rec-card") },
              skip: { s in Task { await model.skipMeal(s) } },
              change: { s in change = SlotPick(slot: s) },
              more: { s in detail = SlotPick(slot: s) },
              water: {
                  DrinkTip().invalidate(reason: .actionPerformed)
                  Task { await model.waterAdd(model.home?.x?.water.cup ?? 250) }
              },
              whey: {
                  DrinkTip().invalidate(reason: .actionPerformed)
                  let p = model.home?.x?.supp.wheyP ?? 0
                  Task {
                      await model.wheyAdd(1)
                      model.say("蛋白粉 +1 勺 · 蛋白 +\(Fmt.n(p))g")
                  }
              },
              drinks: { t in model.route = .drinks(t) },
              week: { ui.tab = 1 },
              style: { model.route = .homeStyle },
              cat: { g in
                  CatTip().invalidate(reason: .actionPerformed)
                  if g == 1 { ui.tab = 1 } else if g == 2, let x = model.home?.x { Task { await model.waterAdd(x.water.cup) } }
              })
    }

    /// 按了「吃了」：按钮先变成绿色的勾、手机震一下，停一下让人看清，再记上、换成下一顿
    private func eat(_ slot: String) {
        guard eating == nil else { return }
        EatTip().invalidate(reason: .actionPerformed)
        // 6.7 光球先变成这顿最多的那种颜色（光先动），卡片、三环后动
        if let h = model.home, let m = h.meals.first(where: { $0.slot == slot }) { OrbBus.shared.ate(m.sum, h.T, budget: h.budget) }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.66)) { eating = slot }
        // 6.3 按下就在这张卡上庆祝（以前等引擎算完、卡已经换成下一顿了才放）
        if !Perk.quiet.on {
            fx.arm()
            fx.burstAt = Date()
            if Perk.sound.on { Ding.play() }
            // 6.3.4 先让人看到按钮翻成「记好了」（0.32 秒），碗再出来
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { fx.burst += 1 }
        }
        Task {
            try? await Task.sleep(for: .milliseconds(460))
            await model.eatSlot(slot)
            model.toast = nil
            justAte = slot
            eating = nil
        }
    }

    /// 「每天换一个」时点了「留着」：以后固定用今天这一种
    private func keepStyle() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            stored = style.rawValue
            rotate = false
        }
        model.say("以后就用「\(style.name)」了")
    }

    /// 过了饭点 2 小时还没记的那一顿（加餐不问）；好几天没打开回来时不追问
    private func missedSlot(_ h: HomeVM) -> String? {
        if welcome { return nil }
        let hour = model.hour
        let cands = h.meals.filter { m in
            !m.skip && !m.items.isEmpty && !m.items.contains(where: \.done) && DayPlan.timeOf(m.slot) < hour - 2 && m.slot != "s"
        }
        return cands.map(\.slot).sorted { DayPlan.timeOf($0) < DayPlan.timeOf($1) }.last
    }

    /// 主卡片上现在是哪一顿
    private func focusNow() -> String? {
        guard let h = model.home else { return nil }
        let m = missedSlot(h)
        return DayPlan(h, hour: model.hour, skip: m.map { Set([$0]) } ?? []).focus?.id ?? m
    }

    /// 截图 / 录屏用
    private func demo() async {
        if let t = Persona.type, LaunchArgs.has("-fpMBTI"), t.nonum != (model.home?.nonum ?? false) {
            await model.herSet(["nonum": t.nonum])
        }
        if ["-fpEatDemo", "-fpScrollDemo", "-fpSheetDemo", "-fpMissedDemo", "-fpDrinkDemo", "-fpHomeScroll"].contains(where: { LaunchArgs.has($0) }) {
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
            if let s = focusNow() { eat(s) }
        }
        if LaunchArgs.has("-fpMissedDemo") {
            try? await Task.sleep(for: .milliseconds(3500))
            if let h = model.home, let s = missedSlot(h) { eat(s) }
        }
        // 喝两杯水、一勺蛋白粉（数字滚过去），再打开咖啡因记一杯拿铁
        if LaunchArgs.has("-fpDrinkDemo") {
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
        // 慢慢滑下去再滑回来
        if LaunchArgs.has("-fpScrollDemo") {
            for (ms, y) in [(2200, 260.0), (1500, 640.0), (1700, 260.0), (1300, 0.0)] {
                try? await Task.sleep(for: .milliseconds(ms))
                withAnimation(.smooth(duration: 1.1)) { pos.scrollTo(y: y) }
            }
        }
        // 打开一顿的详细再关上、换一个、记一笔
        if LaunchArgs.has("-fpSheetDemo") {
            try? await Task.sleep(for: .milliseconds(2000))
            detail = SlotPick(slot: focusNow() ?? "l")
            try? await Task.sleep(for: .milliseconds(2600))
            detail = nil
            try? await Task.sleep(for: .milliseconds(1600))
            if let s = focusNow() { change = SlotPick(slot: s) }
            try? await Task.sleep(for: .milliseconds(2800))
            change = nil
            try? await Task.sleep(for: .milliseconds(1600))
            ui.record = SlotPick(slot: focusNow() ?? "l")
            try? await Task.sleep(for: .milliseconds(2800))
            ui.record = nil
        }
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

/// 首页最上面几行：此刻、今天不一样、今天能花、女生模式那条、音乐那排
struct HSTopRows: View {
    let h: HomeVM
    let d: DayPlan
    var rotate: HomeRotate? = nil
    var body: some View {
        if Warm.on {
            // 6.33.2 固定 3 行
            WarmTopBlock(h: h, d: d, rotate: rotate)
        } else {
            // 5.7 场景回来了：此刻是什么场景、今天不一样
            HSSceneCard()
            if !Warm.on { HSDiffButton() }
            // 6.9 钱的场景：今天能花多少
            HSMoneyStrip()
            // 6.10 女生模式：这几天（周期第几天、体重和上个周期同一天比）
            HSHerStrip()
            // 5.8 饭点音乐 + 每型专属功能
            if !Warm.on { HSPerks(h: h, d: d) }
        }
    }
}

/// 首页的底：暖色首页是暖近黑，否则是原来的
struct HSBackground: View {
    let style: HomeStyle
    var body: some View {
        if Warm.on { WarmBG() } else { HSBG(style: style).depthParallax(18) }
    }
}

/// 背景：黑底上几团很淡的颜色（液态玻璃要有东西折射才好看），每种样式颜色不一样
struct HSBG: View {
    let style: HomeStyle
    var body: some View {
        let c: [Color] = {
            // 黑金：几乎纯黑，只留很淡的金和灰（Msats 那种干净的黑底）
            if Look.gold { return [hx(0x3a3a3c).opacity(0.55), .clear, hx(0x2c2c2e).opacity(0.5)] }
            switch style {
            case .ticket: return [hx(0xe8434c), hx(0xffb04a), hx(0x7a2cff)]
            case .receipt: return [hx(0xd9a066), hx(0x3a6bff), hx(0xe8434c)]
            case .rings: return [hx(0x58d68d), hx(0xe8434c), hx(0x3aa0ff)]
            case .bento, .scene: return [hx(0xe8434c), hx(0xff9a3c), hx(0x5a3cff)]
            }
        }()
        if Look.ti {
            Backdrop(accent: Accent.of(""))
        } else {
        ZStack {
            Color.black
            Circle().fill(c[0].opacity(0.42)).frame(width: 440, height: 440).blur(radius: 110).offset(x: -130, y: -330)
            Circle().fill(c[1].opacity(0.24)).frame(width: 360, height: 360).blur(radius: 110).offset(x: 170, y: -40)
            Circle().fill(c[2].opacity(0.2)).frame(width: 440, height: 440).blur(radius: 130).offset(x: -70, y: 400)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.5), value: style)
        }
    }
}

/// 顶上一条（学 Msats）：玻璃分段「今天 · 这周」、连续天数、管饭猫头像
struct HSTop: View {
    let h: HomeVM
    let act: HSAct
    @Environment(\.warmUI) private var warm
    var body: some View {
        // 6.28 暖色首页：日期那一行挪到最上面（WarmHeader），这里不再画
        if warm { EmptyView() } else { bar }
    }
    private var bar: some View {
        HStack(spacing: 8) {
            if Look.ti {
                // 6.9.2 「这周」底栏里有了，这里只写今天是几号
                Text(PF.date(h.date)).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.white.opacity(0.7))
                    .padding(.leading, 2)
            } else {
            HStack(spacing: 2) {
                seg("今天", true) {}
                seg("这周", false) { act.week() }
            }
            .padding(4)
            .glassCapsule(interactive: false)
            }
            Spacer(minLength: 0)
            // 6.6 文档说不做「断了就清零」的火焰连续打卡：只说这周记了几天（周一重新数，不会因为漏一天清零）
            if let w = h.week, w > 0 {
                Label("这周记了 \(Fmt.n(w)) 天", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .heavy)).foregroundStyle(warm ? Warm.ink : PS.done)
                    .labelStyle(WarmIconLabel(color: warm ? Warm.amber : nil))
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.horizontal, 12).frame(height: 40)
                    .glassCapsule(interactive: false)
            }
            // 6.5 原来的猫头像换成钛金属光球；6.7 它会呼吸、吃了变色弹一下、完成放光波、提醒闪、晚上变暖、点它说一句
            LiveOrb(h: h, size: 30)
        }
        // 点光球冒出来的那句话要盖在下面的卡片上面
        .zIndex(5)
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
struct HSRing: View {
    let frac: Double
    var color: Color
    var line: CGFloat = 10
    var body: some View {
        let f = max(0.015, min(1, frac))
        ZStack {
            Circle().stroke(Look.ti ? Color.white.opacity(0.07) : color.opacity(0.16), lineWidth: line)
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
struct HSSemi: View {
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
struct HSCafLine: View {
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
    @Environment(\.onPaper) private var paper
    var body: some View {
        HLine().stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(paper ? Paper.ink.opacity(0.42) : color).frame(height: 1)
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

/// 一块玻璃小组件（学 Msats：左上角小图标 + 名字，右上角 +）
struct HSTile<C: View>: View {
    let icon: String
    let title: String
    let color: Color
    var plus: (() -> Void)? = nil
    var height: CGFloat = 172
    var art: String? = nil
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
        .cardArt(art, r: 26)
        .glassCard(cornerRadius: 26)
        .overlay(alignment: .topTrailing) {
            if let plus {
                Button(action: plus) {
                    if Look.ti {
                        // 6.9.2 钛与光：玻璃圆 + 白色加号（颜色只留给数字和进度弧）
                        Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.white.opacity(0.92))
                            .frame(width: 32, height: 32)
                            .background(Color.white.opacity(0.1), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                    } else {
                        Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.black)
                            .frame(width: 30, height: 30).background(color, in: Circle())
                    }
                }
                .buttonStyle(.press(0.85))
                .padding(10)
            }
        }
    }
}

/// 玻璃小胶囊：上面一行小字说是什么，下面一行是数（喝的点右边的 + 就记上）
struct HSChip: View {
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

/// 一排三个玻璃小胶囊（随手记喝的）
struct HSDrinkChips: View {
    let D: HSData
    let act: HSAct
    /// 第一格放「还差蛋白」（饭票那一版上面没有蛋白的数）
    var protein = false
    var body: some View {
        if let x = D.x {
            GlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    if protein {
                        HSChip(icon: "bolt.fill", color: PS.pro, label: "还差蛋白", value: D.d.proteinLeft > 0 ? "\(Fmt.n(D.d.proteinLeft))g" : "够了", plus: false, tap: {})
                    }
                    HSChip(icon: "drop.fill", color: DrinksRow.blue, label: "喝水", value: Fmt.n(x.water.ml), suffix: "/\(Fmt.n(x.water.goal))", tap: act.water)
                        .popoverTip(D.drinkTip)
                    HSChip(icon: "cup.and.saucer.fill", color: DrinksRow.brown, label: "咖啡因", value: Fmt.n(x.caf.mg), suffix: "/\(Fmt.n(x.caf.max))", tap: { act.drinks(1) })
                    if !protein {
                        HSChip(icon: "bolt.heart.fill", color: PS.pro, label: "蛋白粉", value: Fmt.one(x.supp.whey), suffix: "勺", tap: act.whey)
                    }
                }
            }
        }
    }
}

/// 管饭猫的便签（学 Msats 的 AI 便签：牛皮纸 + 一条胶带），点一下换一句；有的话带一个小按钮（去记心情、喝一杯水）
struct HSNote: View {
    let D: HSData
    let act: HSAct
    var height: CGFloat = 172
    @State private var i = 0
    @Environment(\.warmUI) private var warm
    var body: some View {
        let ls = D.quiet ? [CatTalk.Line(text: D.quietLine)] : D.lines
        let l: CatTalk.Line? = ls.isEmpty ? nil : ls[i % ls.count]
        if warm { warmNote(l) } else if Look.ti { tiNote(l) } else { paperNote(l) }
    }

    /// 6.26 暖色首页：台灯下摊开的本子（整张照片），一句话写在下面暗的地方
    private func warmNote(_ l: CatTalk.Line?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(Warm.amber).frame(width: 6, height: 6).shadow(color: Warm.amber.opacity(0.8), radius: 4)
                Text("饭票说").font(.system(size: 12.5, weight: .heavy)).foregroundStyle(Warm.ink)
            }
            .shadow(color: .black.opacity(0.6), radius: 6)
            .frame(height: 22)
            Spacer(minLength: 0)
            Text(l?.text ?? "").font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Warm.ink)
                .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                .shadow(color: .black.opacity(0.5), radius: 6)
                .id(l?.text ?? "")
                .transition(.opacity.combined(with: .offset(y: 6)))
            HStack(spacing: 6) {
                if let l, let g = l.go, !l.goText.isEmpty {
                    Button { act.cat(g) } label: {
                        Text(l.goText).font(.system(size: 12, weight: .heavy)).foregroundStyle(Warm.onAmber)
                            .padding(.horizontal, 10).frame(height: 26)
                            .background(Warm.amber, in: Capsule())
                    }
                    .buttonStyle(.press(0.92))
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 11, weight: .bold)).foregroundStyle(Warm.ink3)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
        .warmPhoto("hm_note", r: 26, alignment: .top, dark: 0.92)
        .glassCard(cornerRadius: 26)
        .contentShape(Rectangle())
        .onTapGesture {
            CatTip().invalidate(reason: .actionPerformed)
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { i += 1 }
        }
        .sensoryFeedback(.selection, trigger: i)
        .popoverTip(D.catTip)
    }

    /// 6.5.4 钛与光：一张玻璃便签（白字，左上一点光球），不再是牛皮纸
    private func tiNote(_ l: CatTalk.Line?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                OrbView(size: 14, halo: false).frame(width: 20, height: 20)
                Text("饭票说").font(.system(size: 12, weight: .heavy)).foregroundStyle(PS.ink3)
            }
            Text(l?.text ?? "").font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.white)
                .lineLimit(5).fixedSize(horizontal: false, vertical: true)
                .id(l?.text ?? "")
                .transition(.opacity.combined(with: .offset(y: 6)))
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                if let l, let g = l.go, !l.goText.isEmpty {
                    Button { act.cat(g) } label: {
                        Text(l.goText).font(.system(size: 12, weight: .heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 10).frame(height: 26)
                            .background(hx(0x3a3a3c), in: Capsule())
                    }
                    .buttonStyle(.press(0.92))
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 11, weight: .bold)).foregroundStyle(PS.ink3)
            }
        }
        .padding(16)
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 26)
        .contentShape(Rectangle())
        .onTapGesture {
            CatTip().invalidate(reason: .actionPerformed)
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { i += 1 }
        }
        .sensoryFeedback(.selection, trigger: i)
        .popoverTip(D.catTip)
    }

    private func paperNote(_ l: CatTalk.Line?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(l?.text ?? "").font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(hx(0xfbeed8))
                .lineLimit(5).fixedSize(horizontal: false, vertical: true)
                .id(l?.text ?? "")
                .transition(.opacity.combined(with: .offset(y: 6)))
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                if let l, let g = l.go, !l.goText.isEmpty {
                    Button { act.cat(g) } label: {
                        Text(l.goText).font(.system(size: 12, weight: .heavy)).foregroundStyle(hx(0x3d2513))
                            .padding(.horizontal, 10).frame(height: 26)
                            .background(hx(0xfbeed8), in: Capsule())
                    }
                    .buttonStyle(.press(0.92))
                } else {
                    Text("—— 饭票").font(.system(size: 11.5, weight: .heavy)).foregroundStyle(hx(0xe0c39a))
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 11, weight: .bold)).foregroundStyle(hx(0xe0c39a))
            }
        }
        .padding(16).padding(.top, 6)
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardArt("card_note", r: 8, strength: 0.7)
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
        .popoverTip(D.catTip)
    }
}

/// 白色的「吃了」：按下去先变成绿色的勾「记好了」
struct HSEatButton: View {
    let on: Bool
    var title = "吃了"
    var height: CGFloat = 54
    var size: CGFloat = 18
    let tap: () -> Void
    @Environment(\.warmUI) private var warm
    var body: some View {
        // 6.26 暖色首页：「吃了」是琥珀黄，记好了翻成鼠尾草绿
        let front = warm ? Warm.amber : Color.white
        let frontInk = warm ? Warm.onAmber : hx(0x1a0608)
        let back = warm ? Warm.done : PS.done
        let backInk = warm ? Warm.onDone : (Look.gold ? Color.black : hx(0x10260a))
        Button(action: tap) {
            if Depth.on {
                // 6.1.3 立体：按下「吃了」，按钮像一张票翻过去，背面是金色的「记好了」，翻过来的时候亮一下
                ZStack {
                    front3(title, front, frontInk, done: false).modifier(FlipFace(back: false))
                    front3("记好了", back, backInk, done: true)
                        .rotation3DEffect(.degrees(180), axis: (x: 1, y: 0, z: 0))
                        .modifier(FlipFace(back: true))
                }
                .modifier(FlipRotate(angle: on ? 180 : 0, axis: (1, 0, 0), perspective: 0.55))
                .shadow(color: on ? back.opacity(0.45) : .clear, radius: on ? 16 : 0)
                .animation(.spring(response: 0.42, dampingFraction: 0.72), value: on)
            } else {
                Label(on ? "记好了" : title, systemImage: "checkmark")
                    .font(.system(size: size, weight: .heavy))
                    .foregroundStyle(on ? backInk : frontInk)
                    .lineLimit(1)
                    .contentTransition(.interpolate)
                    .frame(maxWidth: .infinity).frame(height: height)
                    .background(on ? back : front, in: Capsule())
            }
        }
        .buttonStyle(.press(0.95))
    }

    /// 6.34 暖色首页：琥珀搪瓷按钮（按下去往里沉），翻过来是鼠尾草绿的搪瓷
    @ViewBuilder
    private func front3(_ t: String, _ bg: Color, _ fg: Color, done: Bool) -> some View {
        if warm { EnamelFace(title: t, height: height, size: size, done: done) } else { face(t, bg, fg) }
    }

    private func face(_ t: String, _ bg: Color, _ fg: Color) -> some View {
        Label(t, systemImage: "checkmark")
            .font(.system(size: size, weight: .heavy))
            .foregroundStyle(fg)
            .lineLimit(1)
            .frame(maxWidth: .infinity).frame(height: height)
            .background(bg, in: Capsule())
    }
}

/// 玻璃圆按钮
struct HSRound: View {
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

/// 玻璃小按钮（文字）
struct HSPill: View {
    let t: String
    var height: CGFloat = 48
    var size: CGFloat = 14.5
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(t).font(.system(size: size, weight: .bold)).foregroundStyle(.white).lineLimit(1)
                .padding(.horizontal, 14).frame(height: height)
                .glassIn(Capsule(), interactive: true)
        }
        .buttonStyle(.press(0.94))
    }
}

/// 主卡片下面那排按钮：平时「吃了 · 换一个 · 详细」；过了饭点「吃了 · 吃了别的 · 没吃」
struct HSMealButtons: View {
    let D: HSData
    let f: DayPlan.M
    let act: HSAct
    var height: CGFloat = 54
    var eatTitle = "吃了"
    var body: some View {
        HStack(spacing: 10) {
            HSEatButton(on: D.eating == f.id, title: D.late ? "吃了" : eatTitle, height: height) { act.eat(f.id) }
                .popoverTip(D.eatTip)
            if D.late {
                HSPill(t: "吃了别的", height: height) { act.other(f.id) }
                HSPill(t: "没吃", height: height) { act.skip(f.id) }
            } else {
                HSRound(icon: "arrow.triangle.2.circlepath", size: height) { act.change(f.id) }
                HSRound(icon: "ellipsis", size: height) { act.more(f.id) }
            }
        }
    }
}

/// 主卡片最上面多问一行：下一顿到了，前面那顿还没记
struct HSMissedStrip: View {
    let m: Meal
    let D: HSData
    let act: HSAct
    /// 6.29 暖色首页：单独一张卡（不再压在下一顿的照片上）
    var standalone = false
    var body: some View {
        if standalone { card } else { inner }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "questionmark.circle.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(Warm.amber)
                Text("\(m.name)（\(PF.time(DayPlan.timeOf(m.slot)))）还没记，吃了吗？").font(.system(size: 14.5, weight: .heavy)).foregroundStyle(Warm.ink).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                HSEatButton(on: D.eating == m.slot, title: "照计划吃了", height: 38, size: 14) { act.eat(m.slot) }
                HSPill(t: "吃了别的", height: 38, size: 13.5) { act.other(m.slot) }
                HSPill(t: "没吃", height: 38, size: 13.5) { act.skip(m.slot) }
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 22)
    }

    private var inner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "questionmark.circle.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(hx(0xffd27a))
                Text("\(m.name)（\(PF.time(DayPlan.timeOf(m.slot)))）还没记，吃了吗？").font(.system(size: 14.5, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                HSEatButton(on: D.eating == m.slot, title: "照计划吃了", height: 38, size: 14) { act.eat(m.slot) }
                HSPill(t: "吃了别的", height: 38, size: 13.5) { act.other(m.slot) }
                HSPill(t: "没吃", height: 38, size: 13.5) { act.skip(m.slot) }
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(Color.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.6))
    }
}

/// 下一顿（玻璃大卡片，带饭票红）。过了饭点就直接问「吃了吗」
struct HSHero: View {
    let D: HSData
    let act: HSAct
    var compact = false
    @Environment(\.warmUI) private var warm
    var body: some View {
        if warm, let f = D.f {
            // 6.29 「还没记，吃了吗」不再压在照片上：单独一张卡放在下一顿上面
            VStack(spacing: 12) {
                if let m = D.strip { HSMissedStrip(m: m, D: D, act: act, standalone: true) }
                warmCard(f)
            }
        } else if let f = D.f {
            VStack(alignment: .leading, spacing: 0) {
                if let m = D.strip {
                    HSMissedStrip(m: m, D: D, act: act).padding(.bottom, 16)
                }
                HStack {
                    Text(D.head).font(.system(size: 13.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                    Spacer(minLength: 8)
                    if let m = PF.mode(f.meal.mode) {
                        Text(m).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 10).frame(height: 26)
                            .glassCapsule(interactive: false)
                    }
                }
                Button { act.more(f.id) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(f.name).font(.system(size: compact ? 28 : 34, weight: .black))
                        Text(PF.time(f.time)).font(.num(compact ? 19 : 23)).foregroundStyle(.white.opacity(0.75))
                    }
                }
                .buttonStyle(.press(0.97))
                .padding(.top, 2)
                VStack(spacing: compact ? 8 : 11) {
                    ForEach(f.left.prefix(compact ? 3 : 4), id: \.rowID) { it in
                        HStack(alignment: .center, spacing: 10) {
                            FoodIcon(id: it.id, size: compact ? 30 : 36)
                            Text(it.n).font(.system(size: compact ? 15.5 : 17, weight: .bold)).lineLimit(1)
                            Spacer(minLength: 8)
                            Text(PF.amount(it).0).font(.system(size: compact ? 14.5 : 16, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                        }
                    }
                    if f.left.count > (compact ? 3 : 4) {
                        Text("还有 \(f.left.count - (compact ? 3 : 4)) 样").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, compact ? 12 : 16)
                MealSums(s: D.left).padding(.top, compact ? 12 : 16)
                HSMealButtons(D: D, f: f, act: act, height: compact ? 48 : 54)
                    .padding(.top, compact ? 14 : 18)
            }
            .foregroundStyle(.white)
            .padding(compact ? 18 : 20)
            .mealScene(f.meal, left: f.left, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .glassCard(cornerRadius: 32, tint: PS.hero.opacity(0.55))
            .id(f.id)
            .transition(.cardSwap)
        } else {
            HSDone(D: D)
        }
    }

    /// 6.26 暖色首页：整张照片铺满卡片（菜在照片上面，下面是暗下去的桌面），
    /// 标题放在菜下面，字都压在暗的桌面上，照片不裁主体
    private func warmCard(_ f: DayPlan.M) -> some View {
        let n = compact ? 3 : 4
        return VStack(alignment: .leading, spacing: 0) {
            // 6.34 碗在右上角，字全在左边和下面的暗木桌上；「去食堂」那颗小胶囊也挪到左上，不压碗
            HStack {
                if let m = PF.mode(f.meal.mode) {
                    Text(m).font(.system(size: 12, weight: .bold)).foregroundStyle(Warm.ink)
                        .padding(.horizontal, 10).frame(height: 26)
                        .glassCapsule(interactive: false)
                }
                Spacer(minLength: 8)
            }
            .frame(height: 26)
            .shadow(color: .black.opacity(0.55), radius: 8)
            // 照片上的菜整个露出来
            // 6.33 菜多、有菜名的时候照片少留一点，「吃了」不被底栏挡住
            Color.clear.frame(height: compact ? 40 : (f.left.count >= 4 || !(f.meal.title ?? "").isEmpty) ? 34 : 56)
            Text(D.head).font(.system(size: 13.5, weight: .bold)).foregroundStyle(Warm.ink.opacity(0.88))
                .shadow(color: .black.opacity(0.8), radius: 8)
                .padding(.bottom, 2)
            Button { act.more(f.id) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(f.name).font(.system(size: compact ? 30 : 36, weight: .black))
                    Text(PF.time(f.time)).font(.system(size: compact ? 18 : 21, weight: .medium, design: .rounded)).foregroundStyle(Warm.ink.opacity(0.82))
                        .monospacedDigit()
                }
                .shadow(color: .black.opacity(0.85), radius: 14)
                .shadow(color: .black.opacity(0.5), radius: 3)
            }
            .buttonStyle(.press(0.97))
            // 6.33 AI 写的菜名
            if let t = f.meal.title, !t.isEmpty {
                Text(t).font(.system(size: compact ? 16 : 18, weight: .heavy)).foregroundStyle(Warm.amber).lineLimit(1).minimumScaleFactor(0.8)
                    .shadow(color: .black.opacity(0.85), radius: 8).padding(.top, 2)
            }
            VStack(spacing: compact ? 6 : 7) {
                ForEach(f.left.prefix(n), id: \.rowID) { it in
                    HStack(alignment: .center, spacing: 10) {
                        FoodIcon(id: it.id, size: compact ? 26 : 28)
                        Text(it.n).font(.system(size: compact ? 15.5 : 16, weight: .bold)).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(PF.amount(it).0).font(.system(size: compact ? 14.5 : 15.5, weight: .semibold)).foregroundStyle(Warm.ink.opacity(0.78))
                    }
                    .shadow(color: .black.opacity(0.8), radius: 8)
                }
                if f.left.count > n {
                    Text("还有 \(f.left.count - n) 样").font(.system(size: 13, weight: .semibold)).foregroundStyle(Warm.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.top, compact ? 8 : 10)
            MealSums(s: D.left).padding(.top, 10)
            HSMealButtons(D: D, f: f, act: act, height: compact ? 48 : 54)
                .padding(.top, 12)
        }
        .foregroundStyle(Warm.ink)
        .padding(compact ? 18 : 20)
        .warmPhoto(Warm.table(f.meal.slot), r: 32, alignment: .top, scrim: .table, dark: 0.5)
        .glassCard(cornerRadius: 32)
        .id(f.id)
        .transition(.cardSwap)
    }
}

/// 今天排的都记好了（没有分享按钮：分享在「这周」里）
struct HSDone: View {
    let D: HSData
    @Environment(\.warmUI) private var warm
    var body: some View {
        if warm { warmDone } else { plain }
    }

    /// 6.26 暖色：吃干净的空碗（整张照片铺满，字在左边暗的地方）
    private var warmDone: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 0)
            Label("今天排的都记好了", systemImage: "checkmark.seal.fill").font(.system(size: 22, weight: .black)).foregroundStyle(Warm.ink)
                .labelStyle(WarmIconLabel(color: Warm.done))
            Text(D.d.proteinLeft > 0 ? "蛋白还差 \(Fmt.n(D.d.proteinLeft))g，睡前可以来杯牛奶" : "蛋白也够了，辛苦啦，明天见")
                .font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Warm.ink2)
                .frame(maxWidth: 230, alignment: .leading)
            MealSums(s: D.h.eaten).padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .leading)
        .warmPhoto("hm_done", r: 30, alignment: .center, scrim: .leading, dark: 0.85)
        .glassCard(cornerRadius: 30)
    }

    private var plain: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("今天排的都记好了", systemImage: "checkmark.seal.fill").font(.system(size: 22, weight: .black)).foregroundStyle(.white)
            Text(D.d.proteinLeft > 0 ? "蛋白还差 \(Fmt.n(D.d.proteinLeft))g，睡前可以来杯牛奶" : "蛋白也够了，辛苦啦，明天见")
                .font(.system(size: 14.5, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
            MealSums(s: D.h.eaten).padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardArt("card_done", r: 30)
        .glassCard(cornerRadius: 30, tint: PS.done.opacity(0.2))
    }
}

/// 早上还没选今天吃哪一档：先选档（选好就收起来）
struct HSTier: View {
    let D: HSData
    var body: some View {
        if let t = D.tier, D.tierOn {
            PickTierCard.make(t).transition(.cardDone)
        }
    }
}

/// 刚记好的那一顿：「记好了 · 蛋白 +xx g」，5 秒后收起来
struct HSAte: View {
    let D: HSData
    var body: some View {
        if let m = D.ate {
            AteBanner(m: m, left: D.d.proteinLeft)
                .transition(.asymmetric(
                    insertion: AnyTransition.offset(y: -20).combined(with: .opacity).combined(with: .scale(scale: 0.96, anchor: .top))
                        .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(0.3)),
                    // 6.3.4 收起来时很快淡掉（0.16 秒），下面的卡往上补位时不会和它叠在一起
                    removal: AnyTransition.opacity.combined(with: .scale(scale: 0.9, anchor: .top)).animation(.easeOut(duration: 0.16))))
        }
    }
}

/// 要提醒的一句（比如按计划会超预算）
struct HSIssues: View {
    let D: HSData
    @Environment(\.warmUI) private var warm
    var body: some View {
        if let s0 = D.h.issues.first {
            let soft = D.gentle && (s0.contains("预算") || s0.contains("今天能花"))
            // 6.9.2 一行的提示不带句号
            let s = soft ? "比预算多一点，明天帮你调回来" : (s0.hasSuffix("。") ? String(s0.dropLast()) : s0)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: soft ? "heart.fill" : "exclamationmark.circle.fill")
                Text(s).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .font(.system(size: 13, weight: .bold)).foregroundStyle(soft ? (warm ? Warm.ink2 : PS.ink2) : (warm ? Warm.warn : PS.warn))
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardArt("card_tip", r: 18)
            .glassCard(cornerRadius: 18, tint: (warm ? Warm.warn : PS.warn).opacity(0.1))
        }
    }
}

/// 最下面：换个首页样式（四种，设置里也能换）
struct HSStylePill: View {
    let act: HSAct
    var body: some View {
        Button(action: act.style) {
            Label("换个首页样式", systemImage: "square.grid.2x2")
                .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                .padding(.horizontal, 18).frame(height: 44)
                .glassCapsule()
        }
        .buttonStyle(.press(0.95))
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}

/// 小票上每一顿前面的记号：吃了 ✓、正要吃 ▸、没记 ?、还没到 ·
struct HSMarkGlyph: View {
    let k: HSData.Mark
    @Environment(\.onPaper) private var paper
    var body: some View {
        switch k {
        case .done: Text("✓").foregroundStyle(paper ? Paper.kcal : PS.done)
        case .cur: Text("▸").foregroundStyle(paper ? Paper.pro : PS.red)
        case .missed: Text("?").foregroundStyle(paper ? Paper.warn : hx(0xffd27a))
        case .later: Text("·").foregroundStyle(paper ? Paper.ink3 : PS.ink3)
        }
    }
}

/// 今日小票（小）：吃过的打勾、正在等的那顿是红箭头；点一行看这一顿的详细
struct HSReceiptMini: View {
    let D: HSData
    let act: HSAct
    @Environment(\.warmUI) private var warm
    /// 6.35 真的旧小票纸，字是深褐色的墨
    private var paper: Bool { warm && Paper.on }
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("饭票食堂 · 今日小票").font(.system(size: 13, weight: .heavy, design: .monospaced))
                Spacer()
                Text(String(D.h.date.suffix(5)).replacingOccurrences(of: "-", with: "/"))
                    .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(paper ? Paper.ink3 : PS.ink3)
            }
            Dashes()
            ForEach(D.d.meals) { m in
                let k = D.mark(m)
                Button { act.more(m.id) } label: {
                    HStack(spacing: 8) {
                        HSMarkGlyph(k: k).frame(width: 12)
                        Text(m.name)
                        Text(PF.time(m.time)).foregroundStyle(paper ? Paper.ink3 : PS.ink3)
                        Spacer()
                        Text("¥\(Fmt.yuan(m.done ? m.eaten.cost : m.meal.sum.cost))")
                    }
                    .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(paper ? (k == .later ? Paper.ink3 : Paper.ink) : (k == .later ? PS.ink3 : Color.white))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(0.98))
            }
            Dashes()
            line("已花", "¥\(Fmt.yuan(D.spent))", paper ? Paper.money : warm ? Warm.money : (Look.ti ? PS.money : .white))
            line(D.h.budget > 0 ? "全天 / 预算" : "全天", D.h.budget > 0 ? "¥\(Fmt.yuan(D.planCost)) / ¥\(Fmt.n(D.h.budget))" : "¥\(Fmt.yuan(D.planCost))",
                 paper ? (D.overWarn ? Paper.warn : Paper.money) : D.overWarn ? (warm ? Warm.warn : PS.warn) : (warm ? Warm.money : PS.money))
        }
        .foregroundStyle(paper ? Paper.ink : .white)
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 24)
        .background {
            if paper { PaperReceiptBG() } else {
                Zigzag().fill(LinearGradient(colors: warm ? [Color(hex: 0x221c16), Color(hex: 0x15110d)] : [hx(0x1d1d20), hx(0x121214)], startPoint: .top, endPoint: .bottom))
                    .overlay(Zigzag().stroke(Color.white.opacity(0.09), lineWidth: 1))
            }
        }
        .environment(\.onPaper, paper)
        .shadow(color: .black.opacity(paper ? 0.6 : 0.4), radius: 12, x: paper ? -2 : 0, y: 6)
    }

    private func line(_ k: String, _ v: String, _ c: Color) -> some View {
        HStack {
            Text(k)
            Spacer()
            Text(v).foregroundStyle(c)
        }
        .font(.system(size: 14, weight: .heavy, design: .monospaced))
    }
}

/// 蛋白粉罐子
struct HSJar: View {
    var fill: Double = 0.55
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.white.opacity(0.06)
            LinearGradient(colors: Look.ti ? [Color.white.opacity(0.42), Color.white.opacity(0.14)] : [PS.pro.opacity(0.95), PS.pro.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                .frame(height: 60 * max(0.08, min(1, fill)))
                .overlay(alignment: .top) { if Look.ti { Rectangle().fill(PS.pro).frame(height: 2).shadow(color: PS.pro.opacity(0.8), radius: 3) } }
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
struct HSCalendar: View {
    let h: HomeVM
    var height: CGFloat = 172
    var body: some View {
        let p = h.date.split(separator: "-").compactMap { Int($0) }
        let month = p.count == 3 ? p[1] : 1
        let day = p.count == 3 ? p[2] : 1
        if Look.ti {
            // 6.9.2 钛与光：一块普通的玻璃卡，上面一行小字、中间一个大数字（不要金头和卡通的日历夹子）
            VStack(spacing: 2) {
                Text("\(month)月 · \(String(PF.date(h.date).suffix(2)))").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Color.white.opacity(0.55))
                Text("\(day)").font(.system(size: 60, weight: .thin, design: .rounded)).foregroundStyle(.white)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(height: height)
            .glassCard(cornerRadius: 24)
        } else {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: Look.gold ? [hx(0xfec500), hx(0xd9a600)] : [hx(0xf0505a), hx(0xc92f3b)], startPoint: .top, endPoint: .bottom)
                Text("\(month) 月").font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.onRed)
            }
            .frame(height: 32)
            VStack(spacing: 0) {
                Text(String(PF.date(h.date).suffix(2))).font(.system(size: 12, weight: .bold)).foregroundStyle(PS.red)
                Text("\(day)").font(.num(54, .black)).foregroundStyle(.white)
                Text("这周记了 \(Fmt.n(h.week ?? 0)) 天").font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink2)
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
}

// MARK: - 样式 1：小组件墙（最像 Msats）

struct HSBentoHome: View {
    let D: HSData
    let act: HSAct
    @Environment(\.warmUI) private var warm
    var body: some View {
        VStack(spacing: 12) {
            HSTop(h: D.h, act: act)
            HSTier(D: D)
            HSHero(D: D, act: act).padding(.top, 4)
            HSAte(D: D)
            HSIssues(D: D)
            if warm {
                WarmTiles(D: D, act: act).padding(.top, 2)
                HSReceiptMini(D: D, act: act).padding(.top, 4)
                HStack(spacing: 12) {
                    if let x = D.x {
                        WarmTile(icon: "bolt.heart.fill", title: "蛋白粉", color: Warm.pro, photo: "hm_whey",
                                 value: Fmt.one(x.supp.whey), numeric: x.supp.whey, unit: "勺",
                                 sub: "蛋白 +\(Fmt.n(x.supp.whey * x.supp.wheyP))g", plus: act.whey)
                            .contentShape(Rectangle())
                            .onTapGesture { act.drinks(2) }
                    }
                    WarmWeekTile(h: D.h, act: act)
                }
                .padding(.top, 4)
                HSStylePill(act: act)
            } else {
            HStack(spacing: 12) {
                HSTile(icon: "bolt.fill", title: "蛋白", color: PS.pro, art: "card_protein") {
                    ZStack {
                        HSRing(frac: D.d.proteinFrac, color: PS.pro, line: 10)
                        VStack(spacing: -2) {
                            Text("还差").font(.system(size: 10, weight: .bold)).foregroundStyle(PS.ink2)
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text(Fmt.n(D.d.proteinLeft)).font(.num(28, .black))
                                    .contentTransition(.numericText(value: D.d.proteinLeft))
                                Text("g").font(.num(13, .bold)).foregroundStyle(PS.ink2)
                            }
                        }
                    }
                    .frame(width: 86, height: 86)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    Text("\(Fmt.n(D.h.eaten.p)) / \(Fmt.n(D.h.T.protein))g")
                        .font(.num(14, .bold)).foregroundStyle(PS.ink2)
                        .frame(maxWidth: .infinity).padding(.top, 8)
                }
                if let x = D.x {
                    HSTile(icon: "drop.fill", title: "喝水", color: DrinksRow.blue, plus: act.water, art: "card_water") {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(Fmt.n(x.water.ml)).font(.num(30, .black))
                                .contentTransition(.numericText(value: x.water.ml))
                            Text("/\(Fmt.n(x.water.goal))").font(.num(14, .bold)).foregroundStyle(PS.ink3)
                        }
                        .padding(.top, 4)
                        Text("毫升").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                        HSSemi(frac: D.waterFrac, color: DrinksRow.blue, line: 10)
                            .frame(width: 116, height: 116)
                            .frame(height: 62, alignment: .top)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }
                    .popoverTip(D.drinkTip)
                }
            }
            HStack(spacing: 12) {
                HSNote(D: D, act: act)
                if let x = D.x {
                    HSTile(icon: "cup.and.saucer.fill", title: "咖啡因", color: DrinksRow.brown, plus: { act.drinks(1) }, art: "card_caffeine") {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(Fmt.n(x.caf.mg)).font(.num(30, .black)).foregroundStyle(x.caf.mg >= x.caf.max ? PS.warn : Color.white)
                                .contentTransition(.numericText(value: x.caf.mg))
                            Text("/\(Fmt.n(x.caf.max))").font(.num(14, .bold)).foregroundStyle(PS.ink3)
                        }
                        .padding(.top, 4)
                        Text("毫克").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                        HSCafLine(c: x.caf).padding(.top, 16)
                        Text("\(x.caf.cut) 前喝完").font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink2).padding(.top, 2)
                    }
                    .onTapGesture { act.drinks(1) }
                }
            }
            .padding(.top, 2)
            HSReceiptMini(D: D, act: act).padding(.top, 4)
            HStack(spacing: 12) {
                if let x = D.x {
                    HSTile(icon: "bolt.heart.fill", title: "蛋白粉", color: PS.pro, plus: act.whey) {
                        HStack(alignment: .bottom, spacing: 12) {
                            HSJar(fill: x.supp.whey > 0 ? 0.35 : 0.75)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(Fmt.one(x.supp.whey)).font(.num(30, .black))
                                    .contentTransition(.numericText(value: x.supp.whey))
                                Text("勺 · 蛋白 +\(Fmt.n(x.supp.whey * x.supp.wheyP))g").font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink3)
                            }
                        }
                        .padding(.top, 16)
                    }
                    .onTapGesture { act.drinks(2) }
                }
                HSCalendar(h: D.h)
            }
            .padding(.top, 4)
            HSStylePill(act: act)
            }
        }
    }
}

// MARK: - 样式 2：一张饭票（下一顿就是一张票，吃了就撕下票根；后面几顿的票叠在后面）

struct HSTicket: View {
    @Environment(\.warmUI) private var warm
    let D: HSData
    let act: HSAct
    private var stub: CGFloat { 132 }
    private var paper: Bool { warm && Paper.on }

    var body: some View {
        if let f = D.f {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    if let m = D.strip {
                        HSMissedStrip(m: m, D: D, act: act).padding(.bottom, 16)
                    }
                    HStack {
                        Text("饭票 · \(f.name)").font(.system(size: 13, weight: .heavy))
                        Spacer()
                        Text("No.\(String(D.h.date.replacingOccurrences(of: "-", with: "").suffix(4)))\(f.id.uppercased())")
                            .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
                    }
                    Text(D.head).font(.system(size: 12.5, weight: .bold)).foregroundStyle(.white.opacity(0.72)).padding(.top, 14)
                    Button { act.more(f.id) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(PF.time(f.time)).font(.num(46, .black))
                            if let m = PF.mode(f.meal.mode) {
                                Text(m).font(.system(size: 15, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                            }
                        }
                    }
                    .buttonStyle(.press(0.97))
                    // 6.33 AI 写的菜名
                    if let t = f.meal.title, !t.isEmpty {
                        Text(t).font(.system(size: 19, weight: .heavy)).foregroundStyle(warm ? Warm.amber : .white).lineLimit(1).minimumScaleFactor(0.8)
                            .shadow(color: .black.opacity(0.8), radius: 8)
                    }
                    VStack(spacing: 10) {
                        ForEach(f.left.prefix(4), id: \.rowID) { it in
                            HStack(alignment: .center, spacing: 10) {
                                FoodIcon(id: it.id, size: 36)
                                Text(it.n).font(.system(size: 17, weight: .bold)).lineLimit(1)
                                Spacer(minLength: 8)
                                Text(PF.amount(it).0).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                            }
                        }
                        if f.left.count > 4 {
                            Text("还有 \(f.left.count - 4) 样").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                                .frame(maxWidth: .infinity, alignment: .leading)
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
                    MealSums(s: D.left)
                    HSMealButtons(D: D, f: f, act: act, height: 52, eatTitle: "吃了 · 撕下票根")
                }
                .padding(.horizontal, 20).padding(.top, 16)
                .frame(height: stub, alignment: .top)
                // 6.35 票根是真的旧纸，沿着虚线撕下来
                .background {
                    if paper {
                        ZStack {
                            WarmTexFill(name: "tx_receipt")
                            LinearGradient(colors: [Color(hex: 0x3a2208).opacity(0.30), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.16))
                            LinearGradient(colors: [.clear, Color(hex: 0x3a2208).opacity(0.26)], startPoint: .topTrailing, endPoint: .bottomLeading)
                        }
                    }
                }
                .environment(\.onPaper, paper)
            }
            .foregroundStyle(.white)
            .modifier(TicketClip(on: paper, stub: stub))
            .overlay(alignment: .top) {
                // 票面上一道烫金的亮边
                Capsule().fill(LinearGradient(colors: Look.gold ? [hx(0xb98200), hx(0xffe680), hx(0xb98200)] : [hx(0xffd27a), hx(0xff8a90), hx(0xb48cff)], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 2).padding(.horizontal, 40).padding(.top, 1).opacity(0.7)
            }
            .mealScene(f.meal, left: f.left, in: TicketShape(radius: 30, notchFromBottom: stub))
            .glassIn(TicketShape(radius: 30, notchFromBottom: stub), tint: PS.hero.opacity(0.55))
            .id(f.id)
            .transition(.cardSwap)
        } else {
            HSDone(D: D)
        }
    }
}

/// 票根铺了纸以后，纸也要跟着票的形状（两边的半圆缺口、圆角）裁
private struct TicketClip: ViewModifier {
    let on: Bool
    let stub: CGFloat
    func body(content: Content) -> some View {
        if on { content.clipShape(TicketShape(radius: 30, notchFromBottom: stub)) } else { content }
    }
}

struct HSTicketHome: View {
    let D: HSData
    let act: HSAct
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("饭票").font(.system(size: 34, weight: .black))
                    Text(PF.date(D.h.date)).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                }
                Spacer()
            }
            .foregroundStyle(.white)
            HSTier(D: D)
            // 票夹：后面几顿的票从上面露出一截（点一下看那一顿）
            ZStack(alignment: .top) {
                ForEach(Array(Array(D.d.later.prefix(2).enumerated()).reversed()), id: \.offset) { i, m in
                    Button { act.more(m.id) } label: {
                        HStack(spacing: 8) {
                            Text("饭票 · \(m.name)").font(.system(size: 12.5, weight: .heavy))
                            Text(PF.time(m.time)).font(.num(13, .bold)).foregroundStyle(.white.opacity(0.55))
                            Spacer()
                        }
                        // 6.9.2 越远越暗越模糊：第二张字白 45%，第三张白 28%（钛与光）
                        .foregroundStyle(.white.opacity(Look.ti ? (i == 0 ? 0.45 : 0.28) : 0.8))
                        .blur(radius: Look.ti ? (i == 0 ? 0.6 : 1.4) : 0)
                        .padding(.horizontal, 22).padding(.top, 5)
                        .frame(height: 140, alignment: .top)
                        .frame(maxWidth: .infinity)
                        .background {
                            RoundedRectangle(cornerRadius: 30, style: .continuous)
                                .fill(LinearGradient(colors: Warm.tex ? [Color(hex: i == 0 ? 0x3a2c1f : 0x2a2018), Color(hex: 0x14100c)] : Look.gold ? [hx(i == 0 ? 0x2c2c2e : 0x232325), hx(0x111113)] : [hx(i == 0 ? 0x4a161c : 0x33100f), hx(0x1c0709)], startPoint: .top, endPoint: .bottom))
                                .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.6))
                        }
                    }
                    .buttonStyle(.press(0.98))
                    .scaleEffect(1 - 0.05 * Double(i + 1), anchor: .top)
                    .offset(y: -22 * Double(i + 1))
                }
                HSTicket(D: D, act: act)
                    .modifier(CatSeat(on: D.f != nil))
            }
            .padding(.top, D.d.later.isEmpty ? 30 : 48)
            HSAte(D: D)
            HSIssues(D: D)
            HSDrinkChips(D: D, act: act, protein: true)
            HStack(spacing: 6) {
                Image(systemName: "yensign.circle.fill").foregroundStyle(hx(0xffd27a))
                Text("已花 ¥\(Fmt.yuan(D.spent)) · \(D.moneyLine)").foregroundStyle(D.overWarn ? PS.warn : PS.ink2)
                Spacer()
                if let w = D.h.week, w > 0 {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(PS.done)
                    Text("这周记了 \(Fmt.n(w)) 天")
                }
            }
            .font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 4)
            HSStylePill(act: act)
        }
    }
}

// MARK: - 样式 3：今日小票（一天就是一张小票：吃了的打勾，正要吃的那一行直接点「吃了」）

struct HSReceiptHome: View {
    let D: HSData
    let act: HSAct
    @Environment(\.warmUI) private var warm
    private var paper: Bool { warm && Paper.on }
    private var pi: Color { paper ? Paper.ink : .white }
    private var pi2: Color { paper ? Paper.ink2 : PS.ink2 }
    private var pi3: Color { paper ? Paper.ink3 : PS.ink3 }
    var body: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("今日小票").font(.system(size: 32, weight: .black))
                    Text(PF.date(D.h.date)).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: -2) {
                    Text(D.d.proteinLeft > 0 ? "\(Fmt.n(D.d.proteinLeft))g" : "够了").font(.num(30, .black)).foregroundStyle(PS.pro)
                        .contentTransition(.numericText(value: D.d.proteinLeft))
                    Text("还差蛋白").font(.system(size: 11, weight: .bold)).foregroundStyle(PS.ink3)
                }
                .padding(.horizontal, 16).frame(height: 62)
                .glassCard(cornerRadius: 22)
            }
            .foregroundStyle(.white)
            HSTier(D: D)
            HSAte(D: D)
            HSIssues(D: D)
            // 出小票的口子（玻璃），小票从里面吐出来
            ZStack(alignment: .top) {
                receipt.padding(.horizontal, 12).padding(.top, 22)
                Capsule().fill(Color.black.opacity(0.75)).frame(height: 7).padding(.horizontal, 26)
                    .frame(height: 36).frame(maxWidth: .infinity)
                    .glassCard(cornerRadius: 18)
            }
            HSDrinkChips(D: D, act: act)
            HSStylePill(act: act)
        }
    }

    private var receipt: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("饭票食堂").font(.system(size: 17, weight: .heavy, design: .monospaced))
                Spacer()
                Text("No.\(String(D.h.date.replacingOccurrences(of: "-", with: "").suffix(4)))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(pi3)
            }
            .padding(.top, 8)
            Dashes()
            if D.d.meals.isEmpty {
                Text("今天还没排饭").font(.system(size: 14, weight: .semibold, design: .monospaced)).foregroundStyle(pi2)
            }
            ForEach(D.d.meals) { m in
                row(m, D.mark(m))
            }
            Dashes()
            line("蛋白", "\(Fmt.n(D.h.eaten.p)) / \(Fmt.n(D.h.T.protein)) g")
            line("热量", "\(Fmt.k(D.h.eaten.kcal)) / \(Fmt.k(D.h.T.kcal))")
            line("已花", "¥\(Fmt.yuan(D.spent))")
            line(D.h.budget > 0 ? "全天 / 预算" : "全天", D.h.budget > 0 ? "¥\(Fmt.yuan(D.planCost)) / ¥\(Fmt.n(D.h.budget))" : "¥\(Fmt.yuan(D.planCost))", paper ? (D.overWarn ? Paper.warn : Paper.money) : D.overWarn ? PS.warn : PS.money)
            Dashes()
            if let x = D.x {
                Text("喝水 \(Fmt.n(x.water.ml)) 毫升 · 咖啡因 \(Fmt.n(x.caf.mg)) 毫克 · 蛋白粉 \(Fmt.one(x.supp.whey)) 勺")
                    .font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(pi2)
            }
            HStack(spacing: 2) {
                ForEach(0..<34, id: \.self) { i in
                    Rectangle().fill(pi.opacity(0.8)).frame(width: CGFloat([1, 2, 1, 3, 1, 2][i % 6]), height: 26)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            Text("谢谢惠顾 · 饭票").font(.system(size: 11.5, weight: .bold, design: .monospaced)).foregroundStyle(pi3)
                .frame(maxWidth: .infinity)
        }
        .foregroundStyle(pi)
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 26)
        .background {
            if paper { PaperReceiptBG() } else {
                Zigzag().fill(LinearGradient(colors: [hx(0x1f1f22), hx(0x131315)], startPoint: .top, endPoint: .bottom))
                    .overlay(Zigzag().stroke(Color.white.opacity(0.09), lineWidth: 1))
            }
        }
        .environment(\.onPaper, paper)
        .shadow(color: .black.opacity(0.5), radius: 16, y: 8)
    }

    /// 小票上的一行：正要吃的、没记的那一行展开，带按钮；别的点一下看详细
    @ViewBuilder
    private func row(_ m: DayPlan.M, _ k: HSData.Mark) -> some View {
        let open = k == .cur || k == .missed
        let late = k == .missed || (k == .cur && D.late)
        VStack(alignment: .leading, spacing: 5) {
            Button { act.more(m.id) } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        HSMarkGlyph(k: k).frame(width: 12)
                        Text(m.name).fontWeight(.heavy)
                        Text(PF.time(m.time)).foregroundStyle(pi3)
                        if open {
                            Text(late ? "还没记，吃了吗？" : (PF.mode(m.meal.mode) ?? "")).foregroundStyle(late ? (paper ? Paper.warn : Look.ti ? PS.warn : hx(0xffd27a)) : pi2)
                        }
                        Spacer()
                        Text("¥\(Fmt.yuan(m.done ? m.eaten.cost : m.meal.sum.cost))")
                    }
                    .font(.system(size: 14.5, weight: .semibold, design: .monospaced))
                    if open, let t = m.meal.title, !t.isEmpty {
                        Text(t).font(.system(size: 14, weight: .heavy)).foregroundStyle(paper ? Paper.money : Warm.amber).lineLimit(1).padding(.leading, 20)
                    }
                    Text((m.done ? m.meal.items.filter(\.done) : m.left).map { "\($0.n)\u{00A0}\(PF.amount($0).0.replacingOccurrences(of: " ", with: "\u{00A0}"))" }.joined(separator: "、"))
                        .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(open ? pi.opacity(0.85) : pi3)
                        .lineLimit(open ? 3 : 1)
                        .padding(.leading, 20)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(0.98))
            if open {
                HStack(spacing: 8) {
                    HSEatButton(on: D.eating == m.id, title: late && k == .missed ? "照计划吃了" : "吃了", height: 42, size: 15) { act.eat(m.id) }
                        .popoverTip(k == .cur ? D.eatTip : nil)
                    if late {
                        HSPill(t: "吃了别的", height: 42, size: 14) { act.other(m.id) }
                        HSPill(t: "没吃", height: 42, size: 14) { act.skip(m.id) }
                    } else {
                        HSPill(t: "换一个", height: 42, size: 14) { act.change(m.id) }
                        HSPill(t: "吃了别的", height: 42, size: 14) { act.other(m.id) }
                    }
                }
                .padding(.leading, 20).padding(.top, 4)
            }
        }
        .foregroundStyle(k == .later ? pi2 : pi)
        .padding(.vertical, open ? 10 : 2)
        .padding(.horizontal, open && !Look.ti ? 8 : 0)
        .background {
            if open {
                // 6.1.3 黑金：现在这顿用浅一档的灰底（金色透明叠在深灰上会发橄榄色），左边一道金
                // 6.9.2 钛与光：底色往外扩 10pt（里面的字、价钱和别的行对齐），左边一根缩进去的银白小竖条
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(paper ? Paper.ink.opacity(0.10) : Look.gold ? Color(hex: 0x2c2c2e) : (late ? hx(0xffd27a) : PS.red).opacity(late ? 0.1 : 0.16))
                    .overlay(alignment: .leading) {
                        if Look.gold {
                            Capsule().fill(paper ? (late ? Paper.warn : Paper.pro) : Look.ti ? (late ? PS.warn : PS.done) : (late ? hx(0xffd27a) : PS.red))
                                .frame(width: 3).padding(.vertical, 12).padding(.leading, Look.ti ? 4 : 0)
                        }
                    }
                    .padding(.horizontal, Look.ti ? -10 : 0)
            }
        }
    }

    private func line(_ k: String, _ v: String, _ c: Color? = nil) -> some View {
        HStack {
            Text(k).foregroundStyle(pi2)
            Spacer()
            Text(v).foregroundStyle(c ?? pi)
        }
        .font(.system(size: 14, weight: .bold, design: .monospaced))
    }
}

// MARK: - 样式 4：三个圆环（外圈蛋白、中间热量、里圈喝水；下面一条线是今天的几顿）

struct HSTimeline: View {
    let D: HSData
    let act: HSAct
    var body: some View {
        HStack(spacing: 0) {
            ForEach(D.d.meals) { m in
                let k = D.mark(m)
                Button { act.more(m.id) } label: {
                    VStack(spacing: 5) {
                        ZStack {
                            Circle().fill(dot(k))
                                .frame(width: k == .cur ? 30 : 24, height: k == .cur ? 30 : 24)
                                .shadow(color: k == .cur ? PS.red.opacity(0.75) : .clear, radius: 8)
                            Image(systemName: icon(k))
                                .font(.system(size: k == .later ? 5 : 12, weight: .heavy))
                                .foregroundStyle(k == .done || k == .missed || (k == .cur && Look.gold) ? Color.black : Color.white)
                        }
                        .frame(height: 32)
                        Text(m.name).font(.system(size: 13, weight: k == .cur ? .heavy : .semibold)).foregroundStyle(k == .cur ? Color.white : PS.ink2)
                        Text(PF.time(m.time)).font(.num(12.5, .bold)).foregroundStyle(PS.ink3)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(0.94))
            }
        }
        .background(alignment: .top) {
            GeometryReader { g in
                let n = CGFloat(max(1, D.d.meals.count))
                let w = g.size.width / n
                Rectangle().fill(Color.white.opacity(0.15))
                    .frame(width: max(0, g.size.width - w), height: 2)
                    .offset(x: w / 2, y: 15)
            }
        }
        .padding(.vertical, 14).padding(.horizontal, 6)
        .glassCard(cornerRadius: 26)
    }

    private func dot(_ k: HSData.Mark) -> Color {
        switch k {
        case .done: return PS.done
        case .cur: return PS.red
        case .missed: return hx(0xffd27a)
        case .later: return Color.white.opacity(0.14)
        }
    }

    private func icon(_ k: HSData.Mark) -> String {
        switch k {
        case .done: return "checkmark"
        case .cur: return "fork.knife"
        case .missed: return "questionmark"
        case .later: return "circle.fill"
        }
    }
}

struct HSRingsHome: View {
    let D: HSData
    let act: HSAct
    var body: some View {
        VStack(spacing: 14) {
            HSTop(h: D.h, act: act)
            HSTier(D: D)
            ZStack {
                if Look.ti {
                    // 6.7 钛与光：一块圆的玻璃上浮着三道钛金属环，里面亮着蛋白红、热量绿、钱蓝三条光
                    Color.clear.frame(width: 280, height: 280).glassCard(cornerRadius: 140)
                    Rings3D(pro: D.d.proteinFrac, kcal: D.kcalFrac, money: D.moneyFrac, over: D.spent > D.h.budget + 0.05 && D.h.budget > 0, size: 280)
                } else {
                    Color.clear.frame(width: 280, height: 280).glassIn(Circle())
                    HSRing(frac: D.d.proteinFrac, color: PS.pro, line: 16).frame(width: 244, height: 244)
                    HSRing(frac: D.kcalFrac, color: PS.kcal, line: 16).frame(width: 202, height: 202)
                    HSRing(frac: D.waterFrac, color: DrinksRow.blue, line: 16).frame(width: 160, height: 160)
                }
                VStack(spacing: -2) {
                    Text("还差").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
                    Text(D.d.proteinLeft > 0 ? "\(Fmt.n(D.d.proteinLeft))g" : "够了").font(.num(Look.ti ? 34 : 40, .black)).foregroundStyle(.white)
                        .contentTransition(.numericText(value: D.d.proteinLeft))
                    Text("蛋白").font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.pro)
                }
                .allowsHitTesting(false)
            }
            .padding(.top, 6)
            HStack(spacing: 8) {
                legend("蛋白", Look.ti ? "\(Fmt.n(D.h.eaten.p)) / \(Fmt.n(D.h.T.protein)) g" : "\(Fmt.n(D.h.eaten.p))/\(Fmt.n(D.h.T.protein))g", PS.pro)
                legend("热量", Look.ti ? "\(Fmt.k(D.h.eaten.kcal)) / \(Fmt.k(D.h.T.kcal))" : "\(Fmt.k(D.h.eaten.kcal))/\(Fmt.k(D.h.T.kcal))", PS.kcal)
                if Look.ti {
                    legend("饭钱", "¥\(Fmt.n(D.spent)) / \(Fmt.n(D.h.budget))", PS.money)
                } else {
                    legend("喝水", "\(Fmt.n(D.x?.water.ml ?? 0))/\(Fmt.n(D.x?.water.goal ?? 0))", DrinksRow.blue)
                }
            }
            HSTimeline(D: D, act: act)
            HSHero(D: D, act: act, compact: true)
            HSAte(D: D)
            HSIssues(D: D)
            HSDrinkChips(D: D, act: act)
            HSStylePill(act: act)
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

// MARK: - 设置里选样式

/// 四种样式的小图（设置里用）
struct HomeStyleThumb: View {
    let style: HomeStyle
    var body: some View {
        switch style {
        case .bento:
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(LinearGradient(colors: [PS.heroHi, PS.heroLo], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(height: 28)
                HStack(spacing: 4) { tile(PS.pro); tile(DrinksRow.blue) }
                HStack(spacing: 4) { tile(hx(0xc8935a)); tile(DrinksRow.brown) }
            }
            .frame(width: 66)
        case .ticket:
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Look.gold ? hx(0x2c2c2e) : hx(0x4a161c))
                    .frame(width: 66, height: 60)
                    .scaleEffect(0.9, anchor: .top)
                    .offset(y: -8)
                TicketShape(radius: 9, notchFromBottom: 22, notchR: 5)
                    .fill(LinearGradient(colors: [PS.heroHi, PS.heroLo], startPoint: .top, endPoint: .bottom))
                    .frame(width: 66, height: 74)
                    .overlay(alignment: .bottom) {
                        HLine().stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3])).foregroundStyle(Color.white.opacity(0.55))
                            .frame(height: 1).padding(.horizontal, 8).padding(.bottom, 22)
                    }
            }
            .padding(.top, 8)
        case .receipt:
            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule().fill(i == 2 ? PS.red : Color.white.opacity(0.35)).frame(width: CGFloat([40, 34, 44, 30, 38][i]), height: 4)
                }
            }
            .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 16)
            .frame(width: 66, alignment: .leading)
            .background(Zigzag(tooth: 6, depth: 4).fill(hx(0x2a2a2e)))
        case .rings:
            ZStack {
                HSRing(frac: 0.62, color: PS.pro, line: 6).frame(width: 72, height: 72)
                HSRing(frac: 0.4, color: PS.kcal, line: 6).frame(width: 54, height: 54)
                HSRing(frac: 0.75, color: DrinksRow.blue, line: 6).frame(width: 36, height: 36)
            }
        case .scene:
            // 一张「此刻」场景卡，下面是底栏玻璃浮窗（它就是从浮窗里长出来的）
            VStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: [PS.heroHi, PS.heroLo], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 62, height: 52)
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 4) {
                            Capsule().fill(Color.white.opacity(0.9)).frame(width: 26, height: 4)
                            Capsule().fill(Color.white.opacity(0.45)).frame(width: 38, height: 4)
                            Capsule().fill(Color.white.opacity(0.45)).frame(width: 30, height: 4)
                        }
                        .padding(8)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        Text("此刻").font(.system(size: 9, weight: .heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Color.white.opacity(0.22), in: Capsule()).padding(6)
                    }
                Capsule().fill(Color.white.opacity(0.22)).frame(width: 50, height: 12)
            }
        }
    }

    private func tile(_ c: Color) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.white.opacity(0.13))
            .overlay(alignment: .topLeading) { Circle().fill(c).frame(width: 7, height: 7).padding(4) }
            .frame(height: 22)
    }
}

/// 首页样式：四选一，点了马上换（设置里和「换个首页样式」都用这个）
struct HomeStylePicker: View {
    @AppStorage(HomeStyle.key) private var stored = HomeStyle.bento.rawValue
    @AppStorage(Persona.rotateKey) private var rotate = false
    /// 第 5 种「此刻场景」就是原来的旧版界面（整套换掉，不只是首页）
    @AppStorage(UIMode.key) private var legacy = false
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(HomeStyle.allCases) { s in
                let isLegacy = legacy || LaunchArgs.has("-fpLegacy")
                let on = s == .scene ? isLegacy : (!isLegacy && stored == s.rawValue)
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        if s == .scene { legacy = true; rotate = false }
                        else { legacy = false; stored = s.rawValue }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HomeStyleThumb(style: s)
                            .frame(height: 96).frame(maxWidth: .infinity)
                            .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        HStack(spacing: 6) {
                            Text(s.name).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                            Spacer(minLength: 0)
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 17, weight: .semibold)).foregroundStyle(on ? PS.red : PS.ink3)
                        }
                        Text(s.sub).font(.system(size: 11.5, weight: .medium)).foregroundStyle(PS.ink2)
                            .lineLimit(2, reservesSpace: true)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(10)
                    .glassCard(cornerRadius: 20, tint: on && !Look.gold ? PS.red.opacity(0.28) : nil, interactive: true)
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(on ? PS.red.opacity(0.9) : Color.clear, lineWidth: 1.5)
                    }
                }
                .buttonStyle(.press(0.96))
            }
        }
        .sensoryFeedback(.selection, trigger: stored)
        .sensoryFeedback(.selection, trigger: legacy)
        Toggle(isOn: Binding(get: { rotate }, set: { v in withAnimation { rotate = v; if v { legacy = false } } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("每天换一个").font(.system(size: 15, weight: .bold))
                Text("四种轮着来，连着两天不会一样；喜欢哪天的可以点「留着」").font(.system(size: 12)).foregroundStyle(PS.ink2)
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 18)
        DepthToggle()
        LookPicker()
    }
}

/// 首页最下面「换个首页样式」点开的页面
struct HomeStyleSheet: View {
    var body: some View {
        SheetFrame(title: "首页样式") {
            EmblemHeader(kind: .style)
            Text("选一个，首页马上换成这个样子。第 5 种「此刻场景」会按时间换：早上选档、饭点吃什么、过了饭点补记、晚上排明天。不管选哪种，吃了什么、计划都是同一份，随时能换回来。")
                .font(.system(size: 14)).foregroundStyle(PS.ink2)
            HomeStylePicker()
        }
    }
}


/// 5.6 好几天没打开：欢迎回来（不提断了几天，也不追问漏记的）
struct HSWelcome: View {
    let close: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            OrbView(size: 36).frame(width: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text("欢迎回来").font(.system(size: 17, weight: .heavy)).foregroundStyle(.white)
                Text("从现在这一顿开始就好，之前的不用补。").font(.system(size: 13)).foregroundStyle(PS.ink2)
            }
            Spacer(minLength: 0)
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink3) }
        }
        .padding(14)
        .glassCard(cornerRadius: 22, tint: PS.red.opacity(0.18))
        .transition(.depthDrop)
    }
}

/// 5.6 「每天换一个」：今天是哪一种，留着 / 换一个
struct HSRotateBar: View {
    let style: HomeStyle
    let keep: () -> Void
    let next: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "shuffle").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.red)
            Text("今天的首页：\(style.name)").font(.system(size: 13, weight: .bold)).foregroundStyle(.white).contentTransition(.opacity)
            Spacer(minLength: 0)
            Button("留着", action: keep).font(.system(size: 13, weight: .heavy)).foregroundStyle(.white)
                .padding(.horizontal, 12).frame(height: 30).glassCapsule()
            Button("换一个", action: next).font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.onRed)
                .padding(.horizontal, 12).frame(height: 30).background(PS.red, in: Capsule())
        }
        .buttonStyle(.press(0.94))
        .padding(.horizontal, 14).padding(.vertical, 8)
        .glassCard(cornerRadius: 20)
    }
}

/// 6.9.2 钛与光里整页不跟着手机转（会动的只有光）；别的配色照旧轻轻转
struct PageTiltUnlessTi: ViewModifier {
    func body(content: Content) -> some View {
        if Look.ti { content } else { content.depthTilt(2.2) }
    }
}

/// 只在 on 的时候裁掉超出去的部分
struct ClipIf: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.clipped() } else { content }
    }
}
