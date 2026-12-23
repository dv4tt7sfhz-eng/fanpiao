import Foundation
import SwiftUI
import UIKit
import Observation
import WidgetKit

/// 整个 App 的数据。状态（和网页版一样的 fanpiao.v1 格式）存在手机里的一个文件里。
@MainActor
@Observable
final class AppModel {
    var state: String = ""
    var home: HomeVM?
    var hasProfile = false
    var busy = false
    var toast: String?
    var accent: String = ""
    /// 今日页正在看哪一天：0 今天，-1 昨天，1 明天……
    var dayOffset = 0
    /// 累计数字（连续天数、段位、记录天数）
    var stats: StatsVM?
    /// 弹出页面
    var route: Route?
    /// 暖心小动画（安慰、欢迎回来、体重涨的是水、蛋白吃够了）
    var moment: Moment?

    private let file: URL = AppModel.stateFile
    /// 数据文件（快捷指令 / Siri 也从这里读）
    nonisolated static var stateFile: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("fanpiao.v1.json")
    }
    let engine = Engine.shared
    private var homeFile: URL { file.deletingLastPathComponent().appendingPathComponent("home-cache.json") }

    init() {
        if let s = try? String(contentsOf: file, encoding: .utf8), !s.isEmpty { state = s }
        else { state = (try? engine.callSync("blank", [], as: StateOnly.self).S) ?? "" }
        hasProfile = (try? engine.callSync("hasProfile", [.raw(state)], as: Bool.self)) ?? false
        // 先把上次的首页直接摆出来（同一天才用），后台再算最新的
        if let d = try? Data(contentsOf: homeFile), let h = try? JSONDecoder().decode(HomeVM.self, from: d), h.date == Self.today {
            home = h; accent = h.accent
        }
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-fpDemo") && !hasProfile { applyDemo() }
        if args.contains("-fpHer") { applyHerDemo(nonum: args.contains("-fpNonum")) }
        if args.contains("-fpDemo") {
            if let r = try? engine.callSync("demoMoney", [.raw(state), .str(Self.today)], as: StateOnly.self) { adopt(r.S) }
            if let k = LaunchArgs.value("-fpSpend"), let r = try? engine.callSync("demoSpend", [.raw(state), .str(k), .str(Self.today)], as: StateOnly.self) { adopt(r.S) }
            if args.contains("-fpMorning"), let r = try? engine.callSync("demoMorning", [.raw(state)], as: StateOnly.self) { adopt(r.S); home = nil }
        }
        // 上次打开是哪天（欢迎回来用），然后记下今天
        // 5.6.0 有个 bug 往这个键里写过数字（时间戳）：不是日期就当今天
        let saved = UserDefaults.standard.object(forKey: "fp.lastOpen") as? String
        prevOpen = LaunchArgs.value("-fpLastOpen") ?? (saved?.count == 10 ? saved : nil) ?? Self.today
        UserDefaults.standard.set(Self.today, forKey: "fp.lastOpen")
        // 截图用：-fpScene wrap 直接看某一套页面
        sceneOverride = LaunchArgs.value("-fpScene")
        stats = try? engine.callSync("stats", [.raw(state)], as: StatsVM.self)
        if let r = LaunchArgs.value("-fpRoute") { route = Route.named(r) }
    }

    /// 正在看的那一天（yyyy-MM-dd）
    var day: String { Self.date(offset: dayOffset) }

    static func date(offset: Int) -> String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let d = Calendar(identifier: .gregorian).date(byAdding: .day, value: offset, to: anchor) ?? anchor
        return f.string(from: d)
    }

    /// 凌晨 4 点以前还算前一天（和引擎一样）
    static var anchor: Date { Date().addingTimeInterval(-4 * 3600) }

    /// 换一天看：日期条、标题一起滑过去，数字跟着滚
    func setDay(_ offset: Int) async {
        guard offset != dayOffset else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { dayOffset = offset }
        await refresh()
    }

    /// 从某天（yyyy-MM-dd）到今天过了几天
    static func daysSince(_ d: String) -> Int {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let x = f.date(from: d), let y = f.date(from: today) else { return 0 }
        return Int((y.timeIntervalSince(x) / 86400).rounded())
    }

    static var today: String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: anchor)
    }

    /// 存文件放在后台的一条队列上（按顺序写，不会乱）
    static let io = DispatchQueue(label: "fanpiao.save", qos: .utility)
    private func save() {
        let s = state, f = file
        Self.io.async { try? s.write(to: f, atomically: true, encoding: .utf8) }
    }

    /// 4.8 备份：看看是不是饭票的数据（能被引擎读懂、有 days 和 prefs）
    func looksLikeBackup(_ s: String) -> Bool {
        guard let d = s.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return false }
        return o["days"] != nil && o["prefs"] != nil
    }

    /// 4.8 从备份恢复：整份替换，然后重新算今天
    func restore(_ s: String) async {
        guard looksLikeBackup(s), (try? engine.callSync("hasProfile", [.raw(s)], as: Bool.self)) != nil else {
            say(L.backupBad)
            return
        }
        adopt(s)
        home = nil
        await refresh()
        say(L.backupDone)
    }

    func adopt(_ s: String) {
        state = s; save()
        hasProfile = (try? engine.callSync("hasProfile", [.raw(state)], as: Bool.self)) ?? false
        stats = try? engine.callSync("stats", [.raw(state)], as: StatsVM.self)
    }

    /// 5.3 记一顿、打个勾这种常用操作：有没有建档不会变，统计数字放到后台慢慢算，存文件也放后台，
    /// 主线程只换一下数据，「吃了」的动画就不会被卡住
    func adoptFast(_ s: String) {
        state = s; save()
        statsTask?.cancel()
        let snapshot = s
        statsTask = Task { [engine] in
            // 连着记好几样时只算最后一次；也等「吃了」的动画走完再算
            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled else { return }
            guard let st = try? await engine.call("stats", [.raw(snapshot)], as: StatsVM.self), !Task.isCancelled else { return }
            self.stats = st
        }
    }
    @ObservationIgnored private var statsTask: Task<Void, Never>?
    /// 5.4 记完东西过一会儿再写进 Apple 健康（连着记好几样只写最后一次）
    @ObservationIgnored private var healthTask: Task<Void, Never>?

    func say(_ text: String) {
        toast = text
        // 6.33 长一点的话多留一会儿
        Task { try? await Task.sleep(for: .seconds(max(2.4, Double(text.count) * 0.16))); if toast == text { toast = nil } }
    }

    // ---------- 首页 ----------
    func refresh() async { await homeCall("home", [.raw(state), .str(day)]) }
    func replan() async {
        // 6.33 连着 AI 就让 AI 换一份；没连、没网时用引擎自己的排法
        if aiReady {
            if await aiPlan(day, again: true) { say("AI 换了一份"); return }
            if AIPlanner.shared.busy != nil { return }
        }
        await homeCall("replan", [.raw(state), .str(day)]); say(L.replanStock)
    }
    func toggle(_ slot: String, _ i: Int) async {
        FXBus.shared.arm()
        let before = home
        await homeCall("toggle", [.raw(state), .str(day), .str(slot), .num(Double(i))])
        guard let a = before, let b = home, dayOffset == 0 else { return }
        if a.eaten.kcal <= a.T.kcal && b.eaten.kcal > b.T.kcal { show(.comfort) }
        else if a.eaten.p < a.T.protein && b.eaten.p >= b.T.protein { show(.cheer) }
    }
    /// 这一餐没打勾的全部打勾（底栏浮窗上的 ✓）
    func eatMeal(_ slot: String) async {
        FXBus.shared.arm()
        guard let meal = home?.meals.first(where: { $0.slot == slot }) else { return }
        let before = home
        for it in meal.items where !it.done {
            await homeCall("toggle", [.raw(state), .str(day), .str(slot), .num(Double(it.i))])
        }
        say(L.ateMeal(meal.name))
        guard let a = before, let b = home, dayOffset == 0 else { return }
        if a.eaten.kcal <= a.T.kcal && b.eaten.kcal > b.T.kcal { show(.comfort) }
        else if a.eaten.p < a.T.protein && b.eaten.p >= b.T.protein { show(.cheer) }
    }
    /// 记好一餐：这一餐只留打勾的，后面几餐按今天还剩多少重新排
    func rebalance(_ slot: String) async {
        await homeCall("rebalance", [.raw(state), .str(day), .str(slot)])
        say(L.rebalanced(slotName(slot)))
    }
    // ---------- 女生模式 ----------
    /// 6.10 嘴馋暂停：最后吃没吃（只记在手机上）
    func craveLog(_ ate: Bool) async { await homeCall("craveLog", [.raw(state), .str(Self.today), .bool(ate)]) }
    func herSet(_ p: [String: Any]) async {
        let json = String(data: (try? JSONSerialization.data(withJSONObject: p)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
        await homeCall("herSet", [.raw(state), .str(day), .raw(json)])
    }
    func periodStart() async {
        await homeCall("periodStart", [.raw(state), .str(day)])
        say(L.herStarted)
    }
    func periodEnd() async {
        await homeCall("periodEnd", [.raw(state), .str(day)])
        say(L.herEnded)
    }
    func periodDelete(_ s: String) async { await homeCall("periodDelete", [.raw(state), .str(day), .str(s)]) }
    func setSym(_ k: String, _ v: Int) async { await homeCall("setSym", [.raw(state), .str(day), .str(k), .num(Double(v))]) }
    func herClear() async {
        await homeCall("herClear", [.raw(state), .str(day)])
        say(L.herCleared)
    }

    /// 记录页正在记哪一餐（拍照、奶茶默认记到这一餐）
    var focusSlot: String?

    // ---------- 4.5 场景 ----------
    /// 现在是哪个场景（引擎判断的）
    var now: NowVM?
    /// 自己在「换个场景」里选的；做完一件事就清掉，回到自动判断
    var sceneOverride: String?
    /// 上次打开是哪天（判断「欢迎回来」）
    var prevOpen: String = ""


    /// 放一个暖心小动画
    func show(_ kind: MomentKind) { moment = Moment(kind: kind) }
    func remove(_ slot: String, _ i: Int) async { await homeCall("removeItem", [.raw(state), .str(day), .str(slot), .num(Double(i))]) }
    func setQty(_ slot: String, _ i: Int, _ q: Double) async { await homeCall("setQty", [.raw(state), .str(day), .str(slot), .num(Double(i)), .num(q)]) }
    func setMode(_ slot: String, _ mode: String) async { await homeCall("setMode", [.raw(state), .str(day), .str(slot), .str(mode)]) }
    func addFood(_ slot: String, id: String, qty: Double, done: Bool) async {
        FXBus.shared.arm()
        await homeCall("addFood", [.raw(state), .str(day), .str(slot), .str(id), .num(qty), .bool(done)])
    }
    func addLib(_ hit: LibHit, grams: Double, slot: String, done: Bool) async {
        FXBus.shared.arm()
        await homeCall("addLib", [.raw(state), .str(day), .num(Double(hit.lid)), .num(grams), .str(slot), .bool(done)])
        say("已记到\(slotName(slot))：\(hit.n) \(Fmt.n(grams)) 克")
    }

    /// 6.33 算的时候数据被别的动作改了（比如 AI 刚排好、又记了一顿）：用新数据重算一遍，不把别人刚存的盖掉
    func callFresh<T: Decodable & Sendable>(_ name: String, _ args: [Engine.Arg], as t: T.Type) async throws -> T {
        var a = args
        for _ in 0..<4 {
            let s0 = state
            a[0] = .raw(s0)
            let r = try await engine.call(name, a, as: t)
            if state == s0 { return r }
        }
        a[0] = .raw(state)
        return try engine.callSync(name, a, as: t)
    }

    func homeCall(_ name: String, _ args: [Engine.Arg]) async {
        guard hasProfile else { return }
        busy = true; defer { busy = false }
        do {
            let r = try await callFresh(name, args, as: StateAndHome.self)
            adoptFast(r.S)
            if let p = r.v.prefs { Route.times = p.times }
            // 5.3 先把「现在该看哪一顿」也算好，再一次性换上：卡片换下一顿、选档卡片收起来是同一下动的，
            // 动画进行的时候后台也没有别的计算在抢
            await loadNow()
            // 第一次有内容时直接摆上（首页自己会让内容一块块浮上来）；带动画的话 ScrollView 会从一条窄缝撑开，难看
            if home == nil { home = r.v } else { withAnimation(Motion.quick) { home = r.v } }
            accent = r.v.accent
            if let p = r.v.prefs { Reminders.sync(p) }
            if r.v.date == Self.today { PushPlan.sync(r.v) }
            if r.v.date == Self.today {
                let v = r.v, f = homeFile
                Self.io.async { if let d = try? JSONEncoder().encode(v) { try? d.write(to: f) } }
                // 5.4 桌面小组件：数据变了就写一份给它，让它马上刷新
                let snap = widgetSnap(r.v)
                Self.io.async {
                    if snap.save() { DispatchQueue.main.async { WidgetCenter.shared.reloadAllTimelines() } }
                }
                // 5.4 Apple 健康：停 2 秒再写（连着记好几样只写一次）
                linkPush()
                healthTask?.cancel()
                healthTask = Task {
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled else { return }
                    await self.healthWrite()
                }
            }
        } catch {
            say(error.localizedDescription)
            await loadNow()
        }
    }

    // ---------- 其他页 ----------
    /// 和昨天一样
    func copyYesterday() async {
        FXBus.shared.arm()
        guard hasProfile else { return }
        do {
            let r = try await engine.call("copyDay", [.raw(state), .str(day)], as: CopyResult.self)
            adopt(r.S)
            withAnimation(Motion.quick) { home = r.v }
            say(r.ok ? L.copyDone : L.copyNone)
        } catch { say(error.localizedDescription) }
    }
    func stock() async -> StockVM? { try? await engine.call("stock", [.raw(state)], as: StockVM.self) }
    func stockIn(_ id: String, _ n: Double, total: Double) async {
        if let r = try? await engine.call("stockIn", [.raw(state), .str(id), .num(n), .num(total)], as: StateOnly.self) { adopt(r.S); await refresh() }
    }
    func setStock(_ id: String, _ n: Double) async {
        if let r = try? await engine.call("setStock", [.raw(state), .str(id), .num(n)], as: StateOnly.self) { adopt(r.S); await refresh() }
    }
    // ---------- 拍照识别 ----------
    func aiInfo() -> AIInfo? { try? engine.callSync("aiInfo", [.raw(state)], as: AIInfo.self) }
    func setAI(_ p: [String: Any]) async {
        let json = String(data: (try? JSONSerialization.data(withJSONObject: p)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
        if let r = try? await engine.call("setAI", [.raw(state), .raw(json)], as: StateOnly.self) { adopt(r.S) }
    }
    /// mode: 0 拍饭菜，1 拍营养成分表，2 说一句
    func snap(mode: Int, images: [UIImage], desc: String) async throws -> SnapResult {
        guard let info = aiInfo() else { throw AIClient.Failure(message: L.aiFailed(0)) }
        if mode == 1 {
            let prompt = try engine.callSync("packPrompt", [.bool(images.count > 1)], as: String.self)
            let raw = try await AIClient.ask(info.vision, prompt: prompt, images: images)
            return try engine.callSync("packClean", [.raw(raw)], as: SnapResult.self)
        }
        let prompt = try engine.callSync("snapPrompt", [.raw(state), .str(desc), .bool(mode == 2)], as: String.self)
        let raw = mode == 2
            ? try await AIClient.ask(info.text, prompt: prompt, userText: String(desc.prefix(300)))
            : try await AIClient.ask(info.vision, prompt: prompt, images: images)
        return try engine.callSync("snapClean", [.raw(state), .raw(raw)], as: SnapResult.self)
    }
    func snapSave(_ items: [SnapItem], slot: String, ate: Bool) async {
        guard let data = try? JSONEncoder().encode(items), let json = String(data: data, encoding: .utf8) else { return }
        await homeCall("snapSave", [.raw(state), .str(day), .str(slot), .raw(json), .bool(ate)])
        say(L.snapSaved(items.count))
    }

    func values() async -> [ValueItem] { (try? await engine.call("values", [.raw(state)], as: [ValueItem].self)) ?? [] }
    /// 记一杯奶茶这类不在食物库里的东西（直接记成已吃）
    func addQuick(_ slot: String, name: String, k: Double, p: Double, f: Double, cb: Double, cost: Double) async {
        await homeCall("addQuick", [.raw(state), .str(day), .str(slot), .str(name), .num(k), .num(p), .num(f), .num(cb), .num(cost)])
        show(.comfort)
    }
    /// 不放暖心动画的快速记一样（女生模式里的小零食）
    func addQuickQuiet(_ slot: String, name: String, k: Double, p: Double, f: Double, cb: Double, cost: Double) async {
        await homeCall("addQuick", [.raw(state), .str(day), .str(slot), .str(name), .num(k), .num(p), .num(f), .num(cb), .num(cost)])
    }
    func foods() async -> FoodsVM? { try? await engine.call("foods", [.raw(state)], as: FoodsVM.self) }
    func setOn(_ id: String, _ on: Bool) async {
        if let r = try? await engine.call("setOn", [.raw(state), .str(id), .bool(on)], as: StateOnly.self) { adopt(r.S) }
    }
    func search(_ q: String) async -> [LibHit] { (try? await engine.call("search", [.str(q)], as: [LibHit].self)) ?? [] }
    func records(_ n: Int) async -> RecordsVM? { try? await engine.call("records", [.raw(state), .num(Double(n))], as: RecordsVM.self) }
    func plans() async -> PlansVM? { try? await engine.call("plans", [.raw(state)], as: PlansVM.self) }
    func setPlan(_ id: String) async {
        if let r = try? await engine.call("setPlan", [.raw(state), .str(id)], as: StateOnly.self) { adopt(r.S); await refresh() }
    }
    func goals() -> GoalsVM? { try? engine.callSync("goals", [], as: GoalsVM.self) }
    func addWeight(_ kg: Double) async {
        let prev = stats?.w.last?.kg
        if let r = try? await engine.call("addWeight", [.raw(state), .num(kg)], as: StateOnly.self) {
            adopt(r.S); linkPush()
            if HealthSync.available, HealthSync.on { let d = Self.today; Task { await HealthSync.shared.writeWeight(kg, date: d) } }
            if let prev, kg - prev >= 0.3 { show(.water) } else { say("记下了：\(Fmt.one(kg)) kg") }
        }
    }
    func setProfile(_ p: [String: Any]) async {
        let json = String(data: (try? JSONSerialization.data(withJSONObject: p)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
        if let r = try? await engine.call("setProfile", [.raw(state), .raw(json)], as: StateOnly.self) { adopt(r.S); await refresh() }
    }
    func setPrefs(_ p: [String: Any]) async {
        let json = String(data: (try? JSONSerialization.data(withJSONObject: p)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
        if let r = try? await engine.call("setPrefs", [.raw(state), .raw(json)], as: StateOnly.self) { adopt(r.S); await refresh() }
    }
    func setAccent(_ id: String) async {
        accent = id
        await setPrefs(["accent": id])
    }
    func importPreview(_ text: String) async throws -> ImportPreview {
        try await engine.call("importPreview", [.raw(state), .str(text)], as: ImportPreview.self)
    }
    func importApply(_ pv: ImportPreview) async {
        if let r = try? await engine.call("importApply", [.raw(state), .raw(pv.next)], as: StateOnly.self) { adopt(r.S); await refresh(); say("导入好了") }
    }

    /// 给 AI 的说明（复制后发给任何 AI，附上营养成分表照片）
    func aiPrompt() -> String { (try? engine.callSync("aiPrompt", [.raw(state), .bool(true)], as: String.self)) ?? "" }

    /// 截图用（-fpFresh）：换回一份干净的示例数据，每张截图互不影响
    func protoReset() {
        engine.resetClock()
        if let r = try? engine.callSync("blank", [], as: StateOnly.self) { adopt(r.S) }
        applyDemo()
        if let r = try? engine.callSync("demoMoney", [.raw(state), .str(Self.today)], as: StateOnly.self) { adopt(r.S) }
        if let k = LaunchArgs.value("-fpSpend"), let r = try? engine.callSync("demoSpend", [.raw(state), .str(k), .str(Self.today)], as: StateOnly.self) { adopt(r.S) }
        // 宣传片截图用：-fpBudget 40 把每天预算调高，画面里不出现「比预算多」
        if let b = LaunchArgs.value("-fpBudget"), Double(b) != nil,
           let r = try? engine.callSync("setPrefs", [.raw(state), .raw("{\"budget\":\(b)}")], as: StateOnly.self) { adopt(r.S) }
        if LaunchArgs.has("-fpMorning"), let r = try? engine.callSync("demoMorning", [.raw(state)], as: StateOnly.self) { adopt(r.S) }
        home = nil
    }

    /// 截图 / 演示用：一份通用的示例资料和一周的示例记录（不是任何真人的数据）
    private func applyDemo() {
        let json = #"{"sex":"m","age":20,"height":175,"weight":65,"goal":"gain","activity":1.55}"#
        if let r = try? engine.callSync("setProfile", [.raw(state), .raw(json)], as: StateOnly.self) { adopt(r.S) }
        if let r = try? engine.callSync("demo", [.raw(state)], as: StateOnly.self) { adopt(r.S) }
        // 5.4 今天也放一点喝水、咖啡因的示例
        if let r = try? engine.callSync("demoDaily", [.raw(state), .str(Self.today)], as: StateOnly.self) { adopt(r.S) }
        home = nil
    }
    /// 截图用：一个女生的演示数据，正在经前一周
    private func applyHerDemo(nonum: Bool) {
        let json = #"{"sex":"f","age":19,"height":162,"weight":52,"goal":"cut","activity":1.375}"#
        if let r = try? engine.callSync("setProfile", [.raw(state), .raw(json)], as: StateOnly.self) { adopt(r.S) }
        if let r = try? engine.callSync("demo", [.raw(state)], as: StateOnly.self) { adopt(r.S) }
        if let r = try? engine.callSync("herDemo", [.raw(state), .str(Self.today)], as: StateOnly.self) { adopt(r.S) }
        if nonum, let r = try? engine.callSync("herSet", [.raw(state), .str(Self.today), .raw(#"{"nonum":true}"#)], as: StateOnly.self) { adopt(r.S) }
        home = nil
    }
}

func slotName(_ s: String) -> String { ["b": "早餐", "l": "午餐", "d": "晚餐", "s": "加餐"][s] ?? s }
func slotIcon(_ s: String) -> String { ["b": "sunrise", "l": "sun.max", "d": "moon.stars", "s": "cup.and.saucer"][s] ?? "fork.knife" }
