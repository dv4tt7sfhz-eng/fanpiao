import SwiftUI

// 4.5「此刻」：晚上收尾、深夜饿了、欢迎回来、发生活费、不在学校、这周很忙，和装这些页面的「此刻」页。

// MARK: - 此刻（底栏第一个）

struct NowPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.designK) private var k
    @State private var pos = ScrollPosition(edge: .top)

    var body: some View {
        let key = model.sceneKey
        let slot = model.sceneSlot
        let sky = key == "meal" ? "meal-" + slot : key
        ZStack {
            SceneSky(key: sky)
            ScrollView(.vertical) {
                DesignScaled {
                    VStack(alignment: .leading, spacing: 0) {
                        SceneTopBar()
                        ZStack(alignment: .topLeading) {
                            // 还不知道现在是哪个场景：先不放页面（免得先闪一下别的页）
                            if model.now == nil && model.sceneOverride == nil {
                                SceneLoading(text: "")
                                    .padding(.top, 40)
                            } else {
                            page(key, slot)
                                .id(key + "-" + slot)
                                .transition(.sceneSwap)
                            }
                        }
                        SceneFooter()
                        Color.clear.frame(height: 150)
                    }
                    .padding(.top, 64)
                    .padding(.horizontal, 18)
                    .frame(width: 390, alignment: .topLeading)
                }
            }
            .scrollIndicators(.hidden)
            .scrollPosition($pos)
            .ignoresSafeArea()
        }
        .onChange(of: model.sceneKey + model.sceneSlot) {
            // 换了一套页面：回到最上面
            withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) { pos.scrollTo(edge: .top) }
        }
        .task {
            await model.loadNow()
            // 截图用：-fpNowScroll 500 滑到下面
            if let y = Double(LaunchArgs.value("-fpNowScroll") ?? "") {
                try? await Task.sleep(for: .milliseconds(2600))
                pos.scrollTo(y: y * Double(k))
            }
            // 一分钟看一次钟点，到了下一个场景就换页
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                await model.loadNow()
            }
        }
    }

    @ViewBuilder private func page(_ key: String, _ slot: String) -> some View {
        switch key {
        case "plan": PlanScene(early: false)
        case "early": PlanScene(early: true)
        case "fill": FillScene(slot: slot)
        case "snack": SnackScene()
        case "feast": FeastScene(slot: slot == "l" ? "l" : "d")
        case "wrap": WrapScene()
        case "night": NightScene()
        case "back": BackScene()
        case "payday": PaydayScene()
        case "away": AwayScene()
        case "busy": BusyScene()
        default: MealScene(slot: slot)
        }
    }
}

// MARK: - 晚上收尾

struct WrapScene: View {
    @Environment(AppModel.self) private var model
    @State private var stock: [StockItem] = []

    var body: some View {
        let h = model.home
        let n = model.now
        let pShort = h.map { max(0, $0.T.protein - $0.eaten.p) } ?? 0
        let ratio = h.map { $0.T.kcal > 0 ? $0.eaten.kcal / $0.T.kcal : 1 } ?? 1
        let over = h.map { $0.eaten.kcal > $0.kcalCap } ?? false
        let verdict = over ? (L.scWrapOver, L.scWrapOverSub) : pShort > 8 ? (L.scWrapShort(pShort), L.scWrapShortSub) : ratio < 0.8 ? (L.scWrapLow, L.scWrapLowSub) : (L.scWrapGood, L.scWrapGoodSub)
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerWrap, title: verdict.0, sub: verdict.1)
            if (pShort > 8 || ratio < 0.8) && !over && !stock.isEmpty {
                FoodPickGrid(items: stock.prefix(4).map { ($0.id, $0.n, L.scLeft($0.left, $0.u)) }, slot: "s")
                    .padding(.top, 16)
            }
            if let n, !n.missing.isEmpty {
                SceneSection(title: L.scWrapMissing)
                VStack(spacing: 8) {
                    ForEach(n.missing, id: \.self) { s in QuickFillRow(slot: s) }
                }
            }
            if let h, let n {
                SceneSection(title: L.scWrapBars.joined(separator: " · "))
                VStack(alignment: .leading, spacing: 14) {
                    WrapBar(name: L.scWrapBars[0], v: h.eaten.kcal, t: h.T.kcal, text: "\(Fmt.k(h.eaten.kcal)) / \(Fmt.k(h.T.kcal)) kcal", color: hx(0xff6a5c))
                    WrapBar(name: L.scWrapBars[1], v: h.eaten.p, t: h.T.protein, text: "\(Fmt.n(h.eaten.p)) / \(Fmt.n(h.T.protein)) g", color: hx(0x9ccf5a))
                    WrapBar(name: L.scWrapBars[2], v: n.money.todayCash, t: max(1, n.money.can), text: "¥\(Fmt.yuan(n.money.todayCash)) / ¥\(Fmt.n(n.money.can))", color: hx(0xffc65c))
                    T(L.scWrapMoney(n.money.todayCash, n.money.can), 11.5, .regular, hx(0x9a8e90)).fixedSize(horizontal: false, vertical: true)
                }
                .sceneCard(22)
            }
            // 4.6 今天对皮肤怎么样
            if let sk = h?.skin, !(h?.meals.allSatisfy { $0.items.isEmpty } ?? true) {
                Button { model.route = .skin } label: {
                    HStack(spacing: 14) {
                        SkinRing(title: L.skinAcne, value: sk.eaten.acne, word: L.skinAcneLv[min(2, max(0, sk.eaten.level))], color: sk.eaten.level >= 2 ? hx(0xe5404a) : sk.eaten.level == 1 ? hx(0xd9c38a) : hx(0x8fcaa5), size: 56, nonum: h?.nonum ?? false)
                        SkinRing(title: L.skinInfl, value: sk.eaten.infl, word: L.skinInflLv(sk.eaten.infl), color: sk.eaten.infl > 62 ? hx(0xe5404a) : sk.eaten.infl >= 45 ? hx(0xd9c38a) : hx(0x8fcaa5), size: 56, nonum: h?.nonum ?? false)
                        VStack(alignment: .leading, spacing: 4) {
                            T(L.skinTitle + " · " + L.skinEaten, 13, .heavy)
                            if let s = sk.swap {
                                T(L.skinSwap(s.slot, s.from, s.to, s.save), 11, .regular, hx(0xa8a0a0)).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .sceneCard(22)
                }
                .buttonStyle(PressScale())
                .padding(.top, 14)
            }
            if let n, n.sunday {
                SceneSection(title: L.scWeekTitle)
                VStack(alignment: .leading, spacing: 8) {
                    T(L.scWeekLine(n.weekDays, n.weekCash), 15, .heavy)
                    if !n.stockLow.isEmpty {
                        T(L.scRestock + n.stockLow.map { L.scRestockItem($0.n, $0.days) }.joined(separator: "、"), 12.5, .regular, hx(0xc8bcbc))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .sceneCard(22)
            }
            TomorrowCard()
            HStack(spacing: 18) {
                Spacer()
                SceneLink(title: L.shareToday, icon: "square.and.arrow.up") { ShareCardSheet.startPage = 0; model.route = .shareCard }
                if model.now?.sunday == true {
                    SceneLink(title: L.shareWeekBtn, icon: "chart.bar.fill") { ShareCardSheet.startPage = 1; model.route = .shareCard }
                }
                Spacer()
            }
            .padding(.top, 16)
        }
        .task { stock = (await model.stock()?.items ?? []).filter { $0.left > 0 && $0.p >= 5 } }
    }
}

struct WrapBar: View {
    let name: String
    let v: Double
    let t: Double
    let text: String
    let color: Color
    var body: some View {
        let pct = t > 0 ? min(1, v / t) : 0
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                T(name, 13, .regular, hx(0xc8bcbc))
                Spacer()
                T(text, 13, .bold, v > t * 1.1 ? scRed : hx(0xf2eded)).monospacedDigit()
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(hx(0x2a2426))
                    Capsule().fill(v > t * 1.1 ? scRed : color).frame(width: max(5, g.size.width * pct))
                        .shadow(color: color.opacity(0.5), radius: 4)
                }
            }
            .frame(height: 6)
        }
    }
}

/// 晚上 / 深夜补记一顿：一行三个小按钮
struct QuickFillRow: View {
    let slot: String
    @Environment(AppModel.self) private var model
    var body: some View {
        let meal = model.home?.meals.first { $0.slot == slot }
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                T(slotName(slot), 14.5, .heavy)
                T(meal?.items.map(\.n).joined(separator: "、") ?? "", 11, .regular, hx(0x9a8e90)).lineLimit(1)
            }
            Spacer(minLength: 4)
            small(L.scQuickPlan, hx(0x9ccf5a)) { Task { await model.eatSlot(slot) } }
            small(L.scQuickOther, hx(0xffb0a8)) { model.pickScene("fill:" + slot) }
            small(L.scQuickNone, hx(0x9aa8c8)) { Task { await model.skipMeal(slot) } }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hx(0x1a1617, 0.92)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func small(_ t: String, _ c: Color, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            T(t, 12, .bold, c).padding(.horizontal, 10).frame(height: 30).background(Capsule().fill(c.opacity(0.14)))
        }
        .buttonStyle(PressScale())
    }
}

/// 明天：问一下明天的情况，先排好
struct TomorrowCard: View {
    @Environment(AppModel.self) private var model
    @State private var early = false
    @State private var lift = false
    @State private var feast = false
    @State private var tm: HomeVM?
    @State private var busy = false
    @State private var okd = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SceneSection(title: L.scTomorrow, trailing: tm.map { L.scTomorrowLine($0.planned.cost, $0.planned.p) } ?? "")
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    toggle(L.scTomorrowAsk[0].1, "alarm.fill", $early)
                    toggle(L.scTomorrowAsk[1].1, "dumbbell.fill", $lift)
                    toggle(L.scTomorrowAsk[2].1, "wineglass.fill", $feast)
                }
                if let tm {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(tm.meals.filter { !$0.items.isEmpty }) { m in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: slotIcon(m.slot)).font(.system(size: 11, weight: .bold)).foregroundStyle(scRed).frame(width: 16)
                                T(m.name, 12.5, .heavy, hx(0xe8dede)).frame(width: 32, alignment: .leading)
                                T(m.items.map(\.n).joined(separator: "、"), 12.5, .regular, hx(0xc8bcbc)).lineLimit(2)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(.top, 16)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    SceneButton(title: okd ? L.scTomorrowOk : L.scTomorrowGo, icon: okd ? "moon.zzz.fill" : "checkmark") {
                        guard !okd else { return }
                        Task {
                            await model.okTomorrow(tm.date)
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { okd = true }
                            Gate.done()
                        }
                    }
                    .padding(.top, 18)
                } else {
                    SceneButton(title: L.scTomorrowPlan, icon: "calendar.badge.clock") {
                        Task { await plan() }
                    }
                    .padding(.top, 16)
                    .opacity(busy ? 0.6 : 1)
                }
            }
            .sceneCard(22)
        }
    }

    private func toggle(_ t: String, _ icon: String, _ b: Binding<Bool>) -> some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { b.wrappedValue.toggle() }
            if tm != nil { Task { await plan() } }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .bold))
                T(t, 13, .semibold, b.wrappedValue ? .white : hx(0xc8bcbc))
            }
            .foregroundStyle(b.wrappedValue ? .white : hx(0xc8bcbc))
            .frame(maxWidth: .infinity).frame(height: 36)
            .background(Capsule().fill(b.wrappedValue ? AnyShapeStyle(scRedGrad) : AnyShapeStyle(hx(0x1f1a1c))))
        }
        .buttonStyle(PressScale())
    }

    private func plan() async {
        busy = true
        let flags: [String: Any] = ["early": early, "train": lift ? "lift" : "", "feast": feast ? "d" : ""]
        let v = await model.tomorrow(flags)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) { tm = v; okd = false; busy = false }
    }
}

// MARK: - 深夜

struct NightScene: View {
    @Environment(AppModel.self) private var model
    @State private var stock: [StockItem] = []
    @State private var noodle = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerNight, title: L.scNightTitle, sub: L.scNightSub)
            if let n = model.now, !n.missing.isEmpty {
                SceneSection(title: L.scWrapMissing)
                VStack(spacing: 8) { ForEach(n.missing, id: \.self) { s in QuickFillRow(slot: s) } }
            }
            SceneSection(title: L.scFromStock)
            let picks = nightPicks()
            if picks.isEmpty {
                T(L.scNoStock, 12.5, .regular, hx(0x9a8e90)).fixedSize(horizontal: false, vertical: true)
            } else {
                FoodPickGrid(items: picks, slot: "s")
            }
            SceneSection(title: L.scNightNoodle)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(hx(0x3a5cff, 0.18))
                        Image(systemName: "takeoutbag.and.cup.and.straw.fill").font(.system(size: 18)).foregroundStyle(hx(0x9ab0ff))
                    }
                    .frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        T(L.scNightNoodle, 15, .heavy)
                        T(L.scNightNoodleSub, 12, .regular, hx(0xa8a0a0))
                    }
                }
                SceneLink(title: noodle ? L.scAte : L.scNightNoodleGo, icon: noodle ? "checkmark" : "plus") {
                    guard !noodle else { return }
                    Task {
                        await model.eatFood("s", "inst_noodle")
                        await model.eatFood("s", "egg")
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { noodle = true }
                        Gate.done()
                    }
                }
            }
            .sceneCard(22)
        }
        .task { stock = (await model.stock()?.items ?? []).filter { $0.left > 0 } }
    }

    /// 晚上优先：牛奶、鸡蛋、蛋白粉、酸奶，柜子里有的排前面
    private func nightPicks() -> [(String, String, String)] {
        let pref = ["milk", "egg", "whey", "yogurt", "milk_skim", "tea_egg", "soymilk", "banana"]
        let have = stock.sorted { (pref.firstIndex(of: $0.id) ?? 99) < (pref.firstIndex(of: $1.id) ?? 99) }
        return have.prefix(4).map { ($0.id, $0.n, L.scLeft($0.left, $0.u)) }
    }
}

// MARK: - 欢迎回来

struct BackScene: View {
    @Environment(AppModel.self) private var model
    @State private var stock: [StockItem] = []
    @State private var gone: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerBack, title: L.scBackTitle, sub: L.scBackSub(model.now?.gap ?? 2))
            if !stock.isEmpty {
                SceneSection(title: L.scBackStock, trailing: L.scBackStockSub)
                VStack(spacing: 8) {
                    ForEach(Array(stock.prefix(6).enumerated()), id: \.element.id) { i, s in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                T(s.n, 14.5, .heavy).strikethrough(gone.contains(s.id), color: hx(0x8a8285))
                                T(L.scLeft(s.left, s.u), 11.5, .regular, hx(0x9a8e90))
                            }
                            Spacer()
                            Button {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    if gone.contains(s.id) { gone.remove(s.id) } else { gone.insert(s.id) }
                                }
                            } label: {
                                T(gone.contains(s.id) ? L.scGone : L.scStill, 12.5, .bold, gone.contains(s.id) ? hx(0xffb0a8) : hx(0x9ccf5a))
                                    .padding(.horizontal, 12).frame(height: 30)
                                    .background(Capsule().fill((gone.contains(s.id) ? hx(0xffb0a8) : hx(0x9ccf5a)).opacity(0.14)))
                            }
                            .buttonStyle(PressScale())
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hx(0x1a1617, 0.92)))
                        .appear(i)
                    }
                }
            }
            SceneButton(title: L.scBackGo, icon: "sunrise.fill") {
                Task {
                    for id in gone { await model.setStock(id, 0) }
                    await model.markSeen("back")
                    Gate.done()
                }
            }
            .padding(.top, 24)
        }
        .task { stock = await model.stock()?.items ?? [] }
    }
}

// MARK: - 发生活费

struct PaydayScene: View {
    @Environment(AppModel.self) private var model
    @State private var vm: MonthPlanVM?

    var body: some View {
        let m = model.now?.money
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerPayday, title: L.scPaydayTitle, sub: m.map { L.scPaydaySub($0.month, $0.total, $0.avg) } ?? "")
            if let m, m.month <= 0 { MoneyStrip(money: m).padding(.top, 18) }
            if let vm {
                SceneSection(title: L.scBuyTitle, trailing: L.scBuyTotal(vm.total))
                VStack(spacing: 8) {
                    ForEach(Array(vm.buy.enumerated()), id: \.element.id) { i, b in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    T(b.n, 14.5, .heavy).lineLimit(1)
                                    T(L.scBuyQty(b.qty, b.u), 11.5, .regular, hx(0x9a8e90))
                                }
                                HStack(spacing: 6) {
                                    SceneTag(text: b.why, color: b.why.hasPrefix("还够") ? hx(0xffb08a) : hx(0x9ccf5a))
                                    T(L.scPerProtein(b.gpy), 11, .regular, hx(0x8a8285))
                                }
                            }
                            Spacer(minLength: 4)
                            T("¥" + Fmt.n(b.cost), 17, .black).monospacedDigit()
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hx(0x1a1617, 0.92)))
                        .appear(i)
                    }
                }
                T(L.scShip(vm.ship), 11.5, .regular, hx(0x9a8e90)).padding(.top, 10)
                HStack {
                    Spacer()
                    SceneLink(title: L.scToStock, icon: "shippingbox.fill") { model.route = .stock }
                    Spacer()
                }
                .padding(.top, 14)
            }
            SceneButton(title: L.scPaydayGo, icon: "checkmark.seal.fill") {
                Task { await model.markSeen("payday"); Gate.done() }
            }
            .padding(.top, 20)
        }
        .task { vm = await model.monthPlan() }
    }
}

// MARK: - 不在学校 / 这周很忙

struct AwayScene: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerAway, title: L.scAwayTitle, sub: L.scAwaySub)
            HStack {
                Spacer()
                ZStack {
                    Circle().fill(hx(0x5a7aa8, 0.16)).frame(width: 150, height: 150)
                    Circle().fill(hx(0x5a7aa8, 0.12)).frame(width: 210, height: 210)
                    Image(systemName: "house.fill").font(.system(size: 54)).foregroundStyle(hx(0xb8c8e0))
                }
                Spacer()
            }
            .padding(.vertical, 34)
            SceneButton(title: L.scAwayGo, icon: "figure.walk.arrival") {
                Task { await model.setLife(["away": false]) }
            }
        }
    }
}

struct BusyScene: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let meals = (model.home?.meals ?? []).filter { !$0.items.isEmpty }
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerBusy, title: L.scBusyTitle, sub: L.scBusySub)
            VStack(spacing: 8) {
                ForEach(Array(meals.enumerated()), id: \.element.slot) { i, m in
                    let done = m.items.allSatisfy(\.done)
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: slotIcon(m.slot)).font(.system(size: 12, weight: .semibold)).foregroundStyle(scRed).frame(width: 18)
                        VStack(alignment: .leading, spacing: 3) {
                            T(m.name, 14, .heavy)
                            T(m.items.map(\.n).joined(separator: "、"), 12, .regular, hx(0xa8a0a0)).lineLimit(2)
                        }
                        Spacer(minLength: 4)
                        Button {
                            Task { await model.eatSlot(m.slot); Gate.done() }
                        } label: {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22))
                                .foregroundStyle(done ? hx(0x9ccf5a) : hx(0x5a5052))
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(PressScale())
                        .disabled(done)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hx(0x171314, 0.9)))
                    .appear(i)
                }
            }
            .padding(.top, 22)
            HStack {
                Spacer()
                SceneLink(title: L.scBusyEnd, icon: "xmark") {
                    Task { await model.setLife(["busyTo": ""]) }
                }
                Spacer()
            }
            .padding(.top, 14)
        }
    }
}
