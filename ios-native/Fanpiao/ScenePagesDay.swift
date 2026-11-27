import SwiftUI

// 4.5「此刻」白天的几套页面：规划今天（含赶早八）、这顿吃什么、补记、下午加餐、饭局。

// MARK: - 规划今天

struct PlanScene: View {
    let early: Bool
    @Environment(AppModel.self) private var model
    @State private var vm: TiersVM?
    @State private var sel = "even"
    @State private var loading = false
    @Namespace private var ns

    var body: some View {
        let n = model.now
        let state = n?.money.state ?? "daily"
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: early ? L.scKickerPlan.replacingOccurrences(of: "规划今天", with: "赶早八") : L.scKickerPlan,
                      title: early ? L.scEarlyTitle : (L.scPlanTitles[state] ?? (model.hour < 11 ? L.scPlanTitle : L.scPlanTitleLate)),
                      sub: early ? L.scEarlySub : L.scPlanSub)
            if let n { MoneyStrip(money: n.money).padding(.top, 18) }
            if early { EarlyBlock() } else { tiersBlock }
        }
        .task(id: early) {
            guard !early else { return }
            sel = state == "tight" || state == "fast" ? "save" : "even"
            await load()
            // 录屏用：挨个看一遍三个价位，再选「省钱版」
            if LaunchArgs.has("-fpSceneDemo") {
                for k in ["save", "treat", "even", "save"] {
                    try? await Task.sleep(for: .milliseconds(1300))
                    guard !Task.isCancelled else { return }
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { sel = k }
                }
                try? await Task.sleep(for: .milliseconds(1200))
                guard !Task.isCancelled else { return }
                await model.pickTier(sel)
                Gate.done()
            }
        }
    }

    @ViewBuilder private var tiersBlock: some View {
        SceneSection(title: L.scTrainAsk)
        ChipRow(chips: L.scTrain.map { Chip(id: $0.0, label: $0.1) }, selected: model.now?.flags.train ?? "") { k in
            Task {
                await model.setFlag("train", .str(k))
                await load()
            }
        }
        SceneSection(title: L.scPlanTitleLate, trailing: vm.map { "蛋白目标 \(Fmt.n($0.protein)) g" } ?? "")
        if loading && vm == nil {
            SceneLoading(text: L.scTierLoading)
        } else if let vm {
            VStack(spacing: 12) {
                ForEach(Array(vm.tiers.enumerated()), id: \.element.key) { i, t in
                    TierCard(t: t, selected: sel == t.key, badge: badge(t))
                        .onTapGesture { withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { sel = t.key } }
                        .appear(i)
                }
                if let s = vm.same {
                    TierCard(t: s, selected: sel == s.key, badge: L.scTierBadge["same"] ?? "", compact: true)
                        .onTapGesture { withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { sel = s.key } }
                        .appear(3)
                }
            }
            .opacity(loading ? 0.5 : 1)
            .animation(.easeInOut(duration: 0.25), value: loading)

            SceneSection(title: L.scDiffTitle)
            DiffChips()

            let pick = (vm.tiers + [vm.same].compactMap { $0 }).first { $0.key == sel }
            SceneButton(title: L.scGo(pick?.cash ?? 0), icon: "checkmark.seal.fill") {
                Task { await model.pickTier(sel); Gate.done() }
            }
            .padding(.top, 22)
            T(L.scTierNote, 11.5, .regular, hx(0x8a8285))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
    }

    private func badge(_ t: TierVM) -> String {
        if t.key == "save" { return t.ok ? (L.scTierBadge["save"] ?? "") : L.scTierLow }
        return L.scTierBadge[t.key] ?? ""
    }

    private func load() async {
        withAnimation { loading = true }
        let v = await model.tiers()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) { vm = v; loading = false }
    }
}

/// 一个价位：名字、价格、蛋白；选中的展开看早中晚吃什么
struct TierCard: View {
    let t: TierVM
    let selected: Bool
    let badge: String
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                T(t.n, compact ? 15 : 17.5, .heavy)
                if !badge.isEmpty { SceneTag(text: badge, color: t.ok || t.key != "save" ? hx(0xff9aa0) : hx(0xffb08a)) }
                Spacer(minLength: 0)
                T("¥" + Fmt.yuan(t.cash), compact ? 20 : 27, .black)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: t.cash))
            }
            T(L.scTierLine(t.p, t.kcal, t.stockN), 12, .regular, hx(0xa8a0a0)).padding(.top, 5)
            if selected {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(t.meals) { m in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: slotIcon(m.slot)).font(.system(size: 11, weight: .bold)).foregroundStyle(scRed).frame(width: 16)
                            T(m.name, 12.5, .heavy, hx(0xe8dede)).frame(width: 32, alignment: .leading)
                            T(m.items.map(\.n).joined(separator: "、"), 12.5, .regular, hx(0xc8bcbc))
                                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            T(m.cash == 0 ? "¥0" : "¥" + Fmt.yuan(m.cash), 12, .semibold, m.cash == 0 ? hx(0x9ccf5a) : hx(0xd8cccc)).monospacedDigit()
                        }
                    }
                }
                .padding(.top, 14)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .sceneCard(22, selected: selected)
        .contentShape(Rectangle())
    }
}

/// 今天不一样：点一下就换成那一套
struct DiffChips: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
        LazyVGrid(columns: cols, spacing: 8) {
            ForEach(0..<L.scDiffs.count, id: \.self) { i in
                let d = L.scDiffs[i]
                Button {
                    Task { await act(d.0) }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: L.scIcons[d.0] ?? "thermometer.medium").font(.system(size: 11, weight: .bold))
                        T(d.1, 12.5, .semibold, .white).lineLimit(1)
                    }
                    .foregroundStyle(hx(0xffb0a8))
                    .frame(maxWidth: .infinity).frame(height: 38)
                    .background(Capsule().fill(hx(0x1f1a1c)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
                }
                .buttonStyle(PressScale())
            }
        }
    }

    private func act(_ k: String) async {
        switch k {
        case "early":
            await model.setFlag("early", .bool(true))
            model.pickScene("early")
        case "feast":
            await model.setFlag("feast", .str("d"))
        case "sick":
            await model.setFlag("sick", .bool(true))
            model.say(L.scSickBanner)
        case "busy":
            await model.setLife(["busyTo": AppModel.date(offset: 6)])
        default:
            await model.setLife(["away": true])
        }
    }
}

/// 赶早八：只给早饭，带着走
struct EarlyBlock: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let b = model.home?.meals.first { $0.slot == "b" }
        VStack(alignment: .leading, spacing: 0) {
            SceneSection(title: L.scNames["early"] ?? "", trailing: b.map { "约 \(Fmt.n($0.sum.kcal)) kcal · 蛋白 \(Fmt.n($0.sum.p)) g" } ?? "")
            VStack(alignment: .leading, spacing: 0) {
                if let b {
                    ForEach(b.items, id: \.rowID) { it in ItemLine(item: it, slot: "b") }
                }
            }
            .padding(.vertical, 6)
            .sceneCard(22)
            SceneButton(title: L.scEarlyGo, icon: "figure.run") {
                Task { await model.eatSlot("b"); Gate.done() }
            }
            .padding(.top, 20)
            HStack {
                Spacer()
                SceneLink(title: L.scEarlyBack, icon: "arrow.uturn.left") {
                    Task {
                        await model.setFlag("early", .bool(false))
                        model.pickScene("plan")
                    }
                }
                Spacer()
            }
            .padding(.top, 12)
        }
    }
}

// MARK: - 这顿吃什么

struct MealScene: View {
    let slot: String
    @Environment(AppModel.self) private var model
    @State private var vm: OptsVM?
    @State private var sel = "plan"
    @State private var loading = false
    @State private var reopen = false

    var body: some View {
        let n = model.now
        let upcoming = (n?.upcoming ?? false) && model.sceneOverride == nil && n?.slot == slot
        let picked = n?.picked[slot] != nil
        let h = model.home
        let pLeft = h.map { $0.T.protein - $0.eaten.p } ?? 0
        let meal = h?.meals.first { $0.slot == slot }
        let chosen = upcoming || (picked && !reopen) || (meal?.items.contains { $0.done } ?? false)
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerMeal(slot),
                      title: upcoming ? L.scMealUpcoming(slotName(slot), n?.startH ?? 11) : L.scMealTitle(slotName(slot)),
                      sub: L.scMealSub(pLeft, (n?.money.can ?? 0) - (n?.money.todayCash ?? 0)))
            if let n { MoneyStrip(money: n.money).padding(.top, 18) }
            if n?.sick ?? false { SickBanner().padding(.top, 12) }
            if chosen, let meal {
                ChosenMeal(meal: meal, upcoming: upcoming) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { reopen = true }
                    Task { await load() }
                }
            } else {
                optionsBlock
            }
        }
        .task(id: slot) {
            guard !chosen else { return }
            await load()
            // 录屏用：选第二个，就吃这个，吃完了
            if LaunchArgs.has("-fpSceneDemo"), let v = vm, v.opts.count > 1 {
                try? await Task.sleep(for: .milliseconds(1400))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { sel = v.opts[1].key }
                try? await Task.sleep(for: .milliseconds(1400))
                guard !Task.isCancelled else { return }
                await model.pickOpt(slot, sel)
                Gate.done(after: 900)
                try? await Task.sleep(for: .milliseconds(1800))
                guard !Task.isCancelled else { return }
                await model.eatSlot(slot)
            }
        }
    }

    @ViewBuilder private var optionsBlock: some View {
        if slot != "s" {
            SceneSection(title: L.scWhere)
            ChipRow(chips: L.scModes.map { Chip(id: $0.0, label: $0.1) }, selected: modeKey()) { k in
                Task {
                    await model.setMode(slot, k)
                    await load()
                }
            }
        }
        SceneSection(title: L.scMealTitle(slotName(slot)), trailing: vm?.mode ?? "")
        if loading && vm == nil {
            SceneLoading(text: L.scOptLoading)
        } else if let vm {
            VStack(spacing: 12) {
                ForEach(Array(vm.opts.enumerated()), id: \.element.key) { i, o in
                    OptCard(o: o, selected: sel == o.key)
                        .onTapGesture { withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { sel = o.key } }
                        .appear(i)
                }
            }
            .opacity(loading ? 0.5 : 1)
            SceneButton(title: L.scPickThis, icon: "hand.thumbsup.fill") {
                Task {
                    await model.pickOpt(slot, sel)
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { reopen = false }
                    Gate.done(after: 900)
                }
            }
            .padding(.top, 20)
            HStack {
                Spacer()
                SceneLink(title: L.scSkipPick, icon: "square.and.pencil") { model.pickScene("fill:" + slot) }
                Spacer()
            }
            .padding(.top, 12)
        }
    }

    private func modeKey() -> String {
        let m = model.home?.meals.first { $0.slot == slot }?.mode ?? ""
        switch m {
        case "外食": return "out"
        case "不开火": return "cold"
        default: return "cook"
        }
    }

    private func load() async {
        withAnimation { loading = true }
        let v = await model.mealOpts(slot)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) {
            vm = v
            sel = v?.opts.first?.key ?? "plan"
            loading = false
        }
    }
}

/// 这一顿的一个选择
struct OptCard: View {
    let o: OptVM
    let selected: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                T(o.n, 16.5, .heavy)
                if !o.sub.isEmpty { SceneTag(text: o.sub, color: hx(0xd8b0a8)) }
                Spacer(minLength: 0)
                T("¥" + Fmt.yuan(o.meal.cash), 22, .black).monospacedDigit()
            }
            PlanLinesView(meal: o.meal).padding(.top, 12)
            T(L.scOptTotal(o.meal.cash, o.meal.p, o.meal.kcal), 11.5, .regular, hx(0x9a8e90)).padding(.top, 10)
        }
        .sceneCard(22, selected: selected)
        .contentShape(Rectangle())
    }
}

/// 选好了：这一顿吃这些，吃完点一下
struct ChosenMeal: View {
    let meal: Meal
    let upcoming: Bool
    var onChange: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SceneSection(title: L.scChosen, trailing: "约 \(Fmt.n(meal.sum.kcal)) kcal · 蛋白 \(Fmt.n(meal.sum.p)) g · ¥\(Fmt.yuan(meal.sum.cost))")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(meal.items, id: \.rowID) { it in
                    ItemLine(item: it, slot: meal.slot)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.vertical, 6)
            .sceneCard(22, selected: true)
            if meal.items.contains(where: { !$0.done }) {
                SceneButton(title: upcoming ? L.scAteEarly : L.scAteIt, icon: "checkmark.circle.fill") {
                    Task { await model.eatSlot(meal.slot); Gate.done() }
                }
                .padding(.top, 20)
            }
            HStack(spacing: 10) {
                SceneLink(title: L.scAteOther, icon: "square.and.pencil") { model.pickScene("fill:" + meal.slot) }
                if !upcoming { SceneLink(title: L.scChangeOpt, icon: "arrow.triangle.2.circlepath", action: onChange) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
            LaterList(after: meal.slot)
        }
    }
}

/// 后面几顿（一层层浮上来）
struct LaterList: View {
    let after: String
    @Environment(AppModel.self) private var model
    var body: some View {
        let order = ["b", "l", "s", "d"]
        let idx = order.firstIndex(of: after) ?? 0
        let later = (model.home?.meals ?? []).filter { (order.firstIndex(of: $0.slot) ?? 0) > idx && !$0.items.isEmpty }
        if !later.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SceneSection(title: L.scLaterTitle)
                VStack(spacing: 8) {
                    ForEach(Array(later.enumerated()), id: \.element.slot) { i, m in
                        HStack(alignment: .top, spacing: 12) {
                            ZStack {
                                Circle().fill(hx(0x2a1417))
                                Image(systemName: slotIcon(m.slot)).font(.system(size: 12, weight: .semibold)).foregroundStyle(scRed)
                            }
                            .frame(width: 30, height: 30)
                            VStack(alignment: .leading, spacing: 3) {
                                T(m.name, 14, .heavy)
                                T(m.items.map(\.n).joined(separator: "、"), 12, .regular, hx(0xa8a0a0)).lineLimit(2)
                            }
                            Spacer(minLength: 6)
                            T("\(Fmt.n(m.sum.kcal)) kcal", 11.5, .regular, hx(0x8a8285)).monospacedDigit()
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hx(0x171314, 0.9)))
                        .appear(i)
                    }
                }
            }
        }
    }
}

struct SickBanner: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "thermometer.medium").foregroundStyle(hx(0xffb08a))
            T(L.scSickBanner, 12.5, .semibold, hx(0xffd8c8)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(hx(0xffb08a, 0.12)))
    }
}

// MARK: - 补记

struct FillScene: View {
    let slot: String
    @Environment(AppModel.self) private var model
    @State private var other = LaunchArgs.has("-fpFillOther")
    @State private var size = 1
    @State private var cost: Double = -1
    @State private var weigh = LaunchArgs.has("-fpFillOther")
    @State private var yuan: Double = 12
    @State private var kind = "mix"
    @State private var rice = 1
    @State private var recalled = false

    var body: some View {
        let missing = model.now?.missing ?? []
        let meal = model.home?.meals.first { $0.slot == slot }
        fillBody(missing: missing, meal: meal)
            .onAppear(perform: recall)
    }

    /// 4.8 习惯记忆：上次补记这一顿是多大份、花多少钱，食堂称重拿了多少钱的什么——这次直接默认选好
    private func recall() {
        guard !recalled, let l = model.home?.learn else { return }
        recalled = true
        if let c = l.cost?[slot] { cost = c }
        if let z = l.size?[slot] { size = z }
        if let w = l.weigh {
            yuan = w.yuan
            kind = w.kind
            rice = w.rice
        }
    }

    @ViewBuilder private func fillBody(missing: [String], meal: Meal?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerFill + (missing.count > 1 ? " · " + L.scFillSteps(missing.map { slotName($0) }) : ""),
                      title: L.scFillTitle(slotName(slot)),
                      sub: L.scFillPlan(meal?.items.map(\.n).joined(separator: "、") ?? ""))
            if missing.count > 1 { StepDots(steps: missing, cur: slot).padding(.top, 14) }
            VStack(spacing: 10) {
                BigChoice(icon: "checkmark.circle.fill", title: L.scAsPlan, sub: L.scAsPlanSub, tint: hx(0x9ccf5a), on: false) {
                    Task { await model.eatSlot(slot) }
                }
                .appear(0)
                BigChoice(icon: "square.and.pencil", title: L.scOther, sub: L.scOtherSub, tint: hx(0xffb0a8), on: other) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { other.toggle() }
                }
                .appear(1)
                if other { otherPanel.transition(.opacity.combined(with: .move(edge: .top))) }
                BigChoice(icon: "moon.zzz.fill", title: L.scNone, sub: L.scNoneSub, tint: hx(0x9aa8c8), on: false) {
                    Task { await model.skipMeal(slot) }
                }
                .appear(2)
            }
            .padding(.top, 22)
        }
    }

    @ViewBuilder private var otherPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            if slot == "l" || slot == "d" {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        T(L.scWeigh, 14, .heavy)
                        T(L.scWeighSub, 11.5, .regular, hx(0x9a8e90))
                    }
                    Spacer()
                    Toggle("", isOn: $weigh.animation(.spring(response: 0.4, dampingFraction: 0.86))).labelsHidden().tint(scRed)
                }
                .padding(.bottom, 14)
            }
            if weigh { weighPanel } else { roughPanel }
            HStack(spacing: 10) {
                SceneLink(title: L.scSnap, icon: "camera.fill") { model.focusSlot = slot; model.route = .snap }
                SceneLink(title: L.scLib, icon: "magnifyingglass") { model.route = .addFood(slot, true) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
            SceneButton(title: L.scSave, icon: "checkmark") {
                Task {
                    if weigh { await model.eatWeigh(slot, yuan: yuan, kind: kind, rice: rice) }
                    else { await model.eatOther(slot, size: size, cost: max(0, cost)) }
                }
            }
            .padding(.top, 16)
        }
        .sceneCard(22)
    }

    @ViewBuilder private var roughPanel: some View {
        T(L.scSize, 13, .heavy, hx(0xd8cccc)).padding(.bottom, 8)
        ChipRow(chips: L.scSizes.enumerated().map { Chip(id: String($0.offset), label: $0.element) }, selected: String(size)) { k in size = Int(k) ?? 1 }
        T(L.scCost, 13, .heavy, hx(0xd8cccc)).padding(.top, 16).padding(.bottom, 8)
        // 上次花的钱不在常用档位里，也放进来（习惯记忆）
        let costs: [Double] = {
            var c = L.scCosts[slot] ?? [5, 10, 15, 20]
            if cost > 0, !c.contains(cost) { c.append(cost); c.sort() }
            return c
        }()
        ChipRow(chips: [Chip(id: "0", label: L.scCostFree)] + costs.map { Chip(id: Fmt.n($0), label: "¥\(Fmt.n($0))") }, selected: cost < 0 ? nil : Fmt.n(cost)) { k in
            cost = Double(k) ?? 0
        }
    }

    @ViewBuilder private var weighPanel: some View {
        let g = yuan / (model.home?.prefs?.per50 ?? 2.86) * 50
        let per: (Double, Double) = kind == "meat" ? (19, 210) : kind == "veg" ? (3, 90) : (10, 150)
        HStack(spacing: 14) {
            Button { yuan = max(1, yuan - 0.5) } label: { Image(systemName: "minus").frame(width: 40, height: 40).background(Circle().fill(hx(0x241e20))) }
                .buttonStyle(PressScale())
            VStack(spacing: 2) {
                T("¥" + Fmt.yuan(yuan), 30, .black).monospacedDigit().contentTransition(.numericText(value: yuan))
                T("刷了多少钱", 11, .regular, hx(0x9a8e90))
            }
            .frame(maxWidth: .infinity)
            Button { yuan += 0.5 } label: { Image(systemName: "plus").frame(width: 40, height: 40).background(Circle().fill(hx(0x241e20))) }
                .buttonStyle(PressScale())
        }
        .foregroundStyle(.white)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: yuan)
        ChipRow(chips: [8.0, 12, 15, 20].map { Chip(id: Fmt.n($0), label: "¥\(Fmt.n($0))") }, selected: nil) { k in yuan = Double(k) ?? yuan }
            .padding(.top, 10)
        ChipRow(chips: L.scWeighKinds.map { Chip(id: $0.0, label: $0.1) }, selected: kind) { k in kind = k }
            .padding(.top, 14)
        HStack(spacing: 10) {
            T(L.scRice, 13, .heavy, hx(0xd8cccc))
            ChipRow(chips: [0, 1, 2].map { Chip(id: String($0), label: L.scRiceN($0)) }, selected: String(rice)) { k in rice = Int(k) ?? 1 }
        }
        .padding(.top, 14)
        T(L.scWeighEst(g, per.0 * g / 100 + Double(rice) * 4.5, per.1 * g / 100 + Double(rice) * 230), 13, .semibold, hx(0xffc65c))
            .contentTransition(.numericText())
            .padding(.top, 14)
    }
}

/// 一个大选项：图标 + 标题 + 一句话
struct BigChoice: View {
    let icon: String
    let title: String
    let sub: String
    let tint: Color
    let on: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(tint.opacity(0.16))
                    Image(systemName: icon).font(.system(size: 19, weight: .semibold)).foregroundStyle(tint)
                }
                .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 3) {
                    T(title, 17, .heavy)
                    T(sub, 12, .regular, hx(0xa8a0a0)).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: on ? "chevron.up" : "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(hx(0x8a8285))
            }
            .sceneCard(22, selected: on)
        }
        .buttonStyle(PressScale())
    }
}

/// 补好几顿时：现在记到第几顿
struct StepDots: View {
    let steps: [String]
    let cur: String
    var body: some View {
        HStack(spacing: 8) {
            ForEach(steps, id: \.self) { s in
                HStack(spacing: 5) {
                    Circle().fill(s == cur ? scRed : hx(0x4a4244)).frame(width: 7, height: 7)
                    T(slotName(s), 12, s == cur ? .heavy : .regular, s == cur ? .white : hx(0x8a8285))
                }
                if s != steps.last { Rectangle().fill(hx(0x3a3234)).frame(width: 18, height: 1.5) }
            }
        }
    }
}

// MARK: - 下午加餐

struct SnackScene: View {
    @Environment(AppModel.self) private var model
    @State private var stock: [StockItem] = []

    var body: some View {
        let s = model.home?.meals.first { $0.slot == "s" }
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerSnack, title: L.scSnackTitle, sub: L.scSnackSub)
            if let s, !s.items.isEmpty {
                SceneSection(title: L.scSnackPlanned, trailing: "约 \(Fmt.n(s.sum.kcal)) kcal · 蛋白 \(Fmt.n(s.sum.p)) g")
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(s.items, id: \.rowID) { it in ItemLine(item: it, slot: "s") }
                }
                .padding(.vertical, 6)
                .sceneCard(22)
            }
            SceneSection(title: L.scFromStock)
            if stock.isEmpty {
                T(L.scNoStock, 12.5, .regular, hx(0x9a8e90)).fixedSize(horizontal: false, vertical: true)
            } else {
                FoodPickGrid(items: stock.prefix(6).map { ($0.id, $0.n, L.scLeft($0.left, $0.u)) }, slot: "s")
            }
            SceneSection(title: L.scTrainCard)
            HStack(alignment: .top, spacing: 10) {
                TrainCol(title: L.scPreTrain, foods: [("banana", "香蕉"), ("bread_ww", "全麦面包"), ("oats", "燕麦片")])
                TrainCol(title: L.scPostTrain, foods: [("whey", "蛋白粉"), ("milk", "牛奶"), ("egg", "鸡蛋")])
            }
        }
        .task { stock = (await model.stock()?.items ?? []).filter { $0.left > 0 } }
    }
}

/// 两列小卡片：点一下就记成吃了
struct FoodPickGrid: View {
    let items: [(String, String, String)]
    let slot: String
    @Environment(AppModel.self) private var model
    @State private var done: Set<String> = []

    var body: some View {
        let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        LazyVGrid(columns: cols, spacing: 10) {
            ForEach(0..<items.count, id: \.self) { i in
                let x = items[i]
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { _ = done.insert(x.0) }
                    Task { await model.eatFood(slot, x.0); Gate.done() }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            T(x.1, 14, .heavy).lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: done.contains(x.0) ? "checkmark.circle.fill" : "plus.circle")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(done.contains(x.0) ? hx(0x9ccf5a) : scRed)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        T(x.2, 11, .regular, hx(0x9a8e90)).lineLimit(1)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hx(0x1a1617, 0.92)))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
                }
                .buttonStyle(PressScale())
            }
        }
    }
}

private struct TrainCol: View {
    let title: String
    let foods: [(String, String)]
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            T(title, 12.5, .heavy, hx(0xffb0a8))
            ForEach(0..<foods.count, id: \.self) { i in
                let f = foods[i]
                Button {
                    Task {
                        await model.addFood("s", id: f.0, qty: 1, done: false)
                        model.say(L.scAddSnack)
                        Gate.done()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                        T(f.1, 13, .semibold, .white)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(hx(0xffb0a8))
                    .padding(.horizontal, 12).frame(height: 36)
                    .background(Capsule().fill(hx(0x221c1e)))
                }
                .buttonStyle(PressScale())
            }
        }
        .sceneCard(20)
    }
}

// MARK: - 饭局

struct FeastScene: View {
    let slot: String
    @Environment(AppModel.self) private var model
    @State private var size = 1
    @State private var aa: Double = 50

    var body: some View {
        let meals = (model.home?.meals ?? []).filter { $0.slot != slot && !$0.items.isEmpty }
        VStack(alignment: .leading, spacing: 0) {
            SceneHero(kicker: L.scKickerFeast, title: L.scFeastTitle(slot), sub: L.scFeastSub)
            SceneSection(title: L.scFeastDay)
            VStack(spacing: 8) {
                ForEach(Array(meals.enumerated()), id: \.element.slot) { i, m in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: slotIcon(m.slot)).font(.system(size: 12, weight: .semibold)).foregroundStyle(scRed).frame(width: 18)
                        VStack(alignment: .leading, spacing: 3) {
                            T(m.name, 14, .heavy)
                            T(m.items.map(\.n).joined(separator: "、"), 12, .regular, hx(0xa8a0a0)).lineLimit(2)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: m.items.allSatisfy(\.done) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(m.items.allSatisfy(\.done) ? hx(0x9ccf5a) : hx(0x5a5052))
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hx(0x171314, 0.9)))
                    .appear(i)
                }
            }
            SceneSection(title: L.scFeastAfter)
            VStack(alignment: .leading, spacing: 0) {
                ChipRow(chips: L.scFeastSizes.enumerated().map { Chip(id: String($0.offset), label: $0.element) }, selected: String(size)) { k in size = Int(k) ?? 1 }
                T(L.scFeastAA, 13, .heavy, hx(0xd8cccc)).padding(.top, 16).padding(.bottom, 8)
                ChipRow(chips: L.scFeastAAs.map { Chip(id: Fmt.n($0), label: "¥\(Fmt.n($0))") }, selected: Fmt.n(aa)) { k in aa = Double(k) ?? aa }
                SceneButton(title: L.scSave, icon: "checkmark") {
                    Task { await model.feastDone(size: size, cost: aa); Gate.done() }
                }
                .padding(.top, 18)
            }
            .sceneCard(22)
            HStack {
                Spacer()
                SceneLink(title: L.scFeastCancel, icon: "xmark") {
                    Task { await model.setFlag("feast", .str("")) }
                }
                Spacer()
            }
            .padding(.top, 12)
        }
    }
}
