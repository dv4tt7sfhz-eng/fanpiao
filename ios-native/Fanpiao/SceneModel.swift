import SwiftUI

// 4.5：场景页用到的引擎调用。场景页做的事都记在「今天」（凌晨 4 点前算前一天）。

extension AppModel {
    /// 现在几点（小数，比如 7.5 = 七点半）。截图时可以用 -fpHour 指定
    var hour: Double {
        if let h = Double(LaunchArgs.value("-fpHour") ?? "") { return h }
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
    }

    /// 页面上真正显示的场景（自己选的优先）
    var sceneKey: String {
        if let o = sceneOverride { return o.components(separatedBy: ":").first ?? o }
        return now?.key ?? "meal"
    }
    var sceneSlot: String {
        if let o = sceneOverride, o.contains(":") { return o.components(separatedBy: ":").last ?? "l" }
        if let s = now?.slot, !s.isEmpty { return s }
        return Route.guessSlot()
    }

    func loadNow() async {
        guard hasProfile else { return }
        if let v = try? await engine.call("now", [.raw(state), .str(Self.today), .num(hour), .str(prevOpen)], as: NowVM.self) {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.88)) { now = v }
        }
    }

    /// 场景里做完一件事：回到自动判断，页面跟着换
    private func toToday() { if dayOffset != 0 { dayOffset = 0 } }
    func clearOverride() {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.88)) { sceneOverride = nil }
    }
    func pickScene(_ key: String?) {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.88)) { sceneOverride = key }
    }

    // 早上：三个价位
    func tiers() async -> TiersVM? {
        guard hasProfile else { return nil }
        guard let r = try? await engine.call("tiers", [.raw(state), .str(Self.today)], as: StateWith<TiersVM>.self) else { return nil }
        adoptFast(r.S)
        return r.v
    }
    func pickTier(_ key: String) async {
        toToday()
        await homeCall("pickTier", [.raw(state), .str(Self.today), .str(key)])
        clearOverride()
        say(L.scTierDone)
    }

    // 饭点：这一顿的几个选择
    func mealOpts(_ slot: String) async -> OptsVM? {
        guard hasProfile else { return nil }
        guard let r = try? await engine.call("mealOpts", [.raw(state), .str(Self.today), .str(slot)], as: StateWith<OptsVM>.self) else { return nil }
        adoptFast(r.S)
        return r.v
    }
    func pickOpt(_ slot: String, _ key: String) async {
        toToday()
        await homeCall("pickOpt", [.raw(state), .str(Self.today), .str(slot), .str(key)])
    }

    // 记一顿
    func eatSlot(_ slot: String) async {
        FXBus.shared.arm()
        toToday()
        let before = home
        await homeCall("eatSlot", [.raw(state), .str(Self.today), .str(slot)])
        clearOverride()
        say(L.ateMeal(slotName(slot)))
        cheerIfNeeded(before)
    }
    func eatOther(_ slot: String, size: Int, cost: Double) async {
        FXBus.shared.arm()
        toToday()
        await homeCall("eatOther", [.raw(state), .str(Self.today), .str(slot), .num(Double(size)), .num(cost)])
        clearOverride()
        say(L.scLaterFixed)
    }
    func eatWeigh(_ slot: String, yuan: Double, kind: String, rice: Int) async {
        FXBus.shared.arm()
        toToday()
        let before = home
        await homeCall("eatWeigh", [.raw(state), .str(Self.today), .str(slot), .num(yuan), .str(kind), .num(Double(rice))])
        clearOverride()
        say(L.scLaterFixed)
        cheerIfNeeded(before)
    }
    func skipMeal(_ slot: String) async {
        toToday()
        await homeCall("skipMeal", [.raw(state), .str(Self.today), .str(slot)])
        clearOverride()
        say(L.scSkipped)
    }
    private func cheerIfNeeded(_ before: HomeVM?) {
        guard let a = before, let b = home else { return }
        if a.eaten.kcal <= a.T.kcal && b.eaten.kcal > b.T.kcal { show(.comfort) }
        else if a.eaten.p < a.T.protein && b.eaten.p >= b.T.protein { show(.cheer) }
    }

    /// 记一样吃了的（柜子里有就扣掉）
    func eatFood(_ slot: String, _ id: String, qty: Double = 1) async {
        FXBus.shared.arm()
        toToday()
        let before = home
        await homeCall("eatFood", [.raw(state), .str(Self.today), .str(slot), .str(id), .num(qty)])
        cheerIfNeeded(before)
    }

    // 今天不一样
    func setFlag(_ key: String, _ value: Engine.Arg) async {
        toToday()
        await homeCall("setFlag", [.raw(state), .str(Self.today), .str(key), value])
    }
    func feastDone(size: Int, cost: Double) async {
        FXBus.shared.arm()
        toToday()
        await homeCall("feastDone", [.raw(state), .str(Self.today), .num(Double(size)), .num(cost)])
        clearOverride()
        say(L.scFeastNoted)
    }
    func setLife(_ p: [String: Any]) async {
        let json = String(data: (try? JSONSerialization.data(withJSONObject: p)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
        await homeCall("setLife", [.raw(state), .str(Self.today), .raw(json)])
        clearOverride()
    }
    func markSeen(_ key: String) async {
        await homeCall("seen", [.raw(state), .str(Self.today), .str(key)])
        clearOverride()
    }

    // 晚上：明天
    func tomorrow(_ flags: [String: Any]) async -> HomeVM? {
        guard hasProfile else { return nil }
        let json = String(data: (try? JSONSerialization.data(withJSONObject: flags)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
        guard let r = try? await engine.call("tomorrow", [.raw(state), .str(Self.today), .raw(json)], as: StateAndHome.self) else { return nil }
        adoptFast(r.S)
        // 6.33 明天有变化（赶早八、要练、有饭局）或者还没排过：让 AI 排
        if r.v.ai == nil, aiReady, await aiPlan(Self.tomorrow), let v = await dayView(Self.tomorrow) { return v }
        return r.v
    }
    func okTomorrow(_ d: String) async {
        guard hasProfile, let r = try? await engine.call("okDay", [.raw(state), .str(d)], as: StateAndHome.self) else { return }
        adoptFast(r.S)
        say(L.scTomorrowOk)
        show(.cheer)
    }

    // 发生活费那天
    func monthPlan() async -> MonthPlanVM? {
        guard hasProfile else { return nil }
        return try? await engine.call("monthPlan", [.raw(state), .str(Self.today)], as: MonthPlanVM.self)
    }
    // ---------- 6.9 钱的场景 ----------
    /// 这一顿实际花了多少：记上，并让默认价钱慢慢靠近实际的
    func actualCost(_ slot: String, _ amount: Double) async {
        await homeCall("actualCost", [.raw(state), .str(Self.today), .str(slot), .num(amount)])
        say("记好了 ¥\(Fmt.yuan(amount)) · 以后排饭按你常付的价钱算")
    }
    func moneyPage() async -> MoneyPageVM? {
        guard hasProfile else { return nil }
        return try? await engine.call("moneyPage", [.raw(state), .str(Self.today)], as: MoneyPageVM.self)
    }
    func tomorrowPeek() async -> TomorrowPeekVM? {
        guard hasProfile, let r = try? await engine.call("tomorrowPeek", [.raw(state), .str(Self.today)], as: StateWith<TomorrowPeekVM>.self) else { return nil }
        adoptFast(r.S)
        return r.v
    }
    func setExp(_ id: String, _ date: String) async {
        if let r = try? await engine.call("setExp", [.raw(state), .str(id), .str(date)], as: StateOnly.self) { adoptFast(r.S) }
    }

    func setMonth(_ month: Double, payday: Int) async {
        await setPrefs(["month": month, "payday": payday])
    }
}
