import SwiftUI
import UIKit

enum Route: Hashable { case template(String), library, recovery, aiPlan, askWeek, aiOne, scan, exercise(String), session(UUID), settings, ai, cardio, course(String), single(String), program(String), article(String), trend(Trend), load, person, lifts, health, remind, shots, memos, buds, watch, desk, belt, fanpiao, grow, enough, marks, aiLog, aiRules, aiHelp, aiBrief, gyms, turn, lock }
enum PlanTab: String, CaseIterable { case week = "计划", month = "日历", market = "市场" }
enum Tab: String, CaseIterable { case today = "今天", plan = "计划", records = "记录", me = "我的" }

@Observable final class Nav {
    static var shared: Nav?
    var tab = Tab.today
    var path: [Route] = [] { didSet { moved(oldValue) } }
    var training = false { didSet { if training != oldValue { trained() } } }
    @ObservationIgnored private var came: [String: String] = [:]     // 这一页是从谁那里飞过来的
    private func moved(_ old: [Route]) {
        MainActor.assumeIsolated {
            let g = Glide.shared
            if path.count == old.count + 1, case .template(let id)? = path.last, let a = g.next { came[id] = a; g.next = nil; g.go(a, "page-" + id) }
            else if path.count + 1 == old.count, case .template(let id)? = old.last, let a = came[id], Date().timeIntervalSince(g.tapped) < 0.5 { g.back(a, "page-" + id) }
            else if path != old { g.next = nil; g.stop() }
        }
    }
    private func trained() {
        MainActor.assumeIsolated {
            var a = tab == .today ? "home" : "plan-now"; if case .template(let id)? = path.last { a = "page-" + id } else if !path.isEmpty { a = "" }
            if training { Glide.shared.go(a, "train") } else { Glide.shared.back(a, "train") }
        }
    }
    var cardio = false
    var planTab = PlanTab.week
    var finished: Session?
    @ObservationIgnored var before: AppData?       // 收工以前的样子，点错了能回去
    var asking = false                  // 很久没动静，正在问「还在练吗」
}

@main struct ShanggangApp: App {
    @State private var store: Store
    @State private var nav: Nav
    init() {
        Feel.prepare()
        let a = ProcessInfo.processInfo.arguments
        if a.contains("-sgDemo") {
            // 截图用：固定在 2026 年 12 月 23 日
            let flow = a.contains { $0.hasPrefix("flow") }                  // 会变的课表：第 4 周的周四，周二没来
            let d = Engine.cal.date(from: DateComponents(year: 2026, month: 12, day: flow ? 24 : 23, hour: 18, minute: 30))!
            let t0 = Date()
            let s = flow ? Store.demoFlow(now: d) : Store.demo(now: d); s.clock = { d.addingTimeInterval(Date().timeIntervalSince(t0)) }
            _store = State(initialValue: s)
        } else {
            let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            let s = Store(file: dir.appendingPathComponent("上杠.json"))
            #if DEBUG
            if a.contains("-sgWipe") { s.wipe() }                                  // 测试用：从头开始
            if let i = a.firstIndex(of: "-sgLock"), i + 1 < a.count, let n = Int(a[i + 1]) { s.change { $0.settings.lock = n } }      // 测试用：换锁屏样子
            if let i = a.firstIndex(of: "-sgLater"), i + 1 < a.count, let m = Double(a[i + 1]) { s.clock = { Date().addingTimeInterval(m * 60) } }     // 测试用：假装过了几分钟
            #endif
            s.changed = { [weak s] in Task { @MainActor in if let s { Desk.changed(s); AILink.shared.dirty = true } } }
            _store = State(initialValue: s); Store.shared = s
        }
        let n = Nav(); _nav = State(initialValue: n); Nav.shared = n
        // 灵动岛上点 −15、+15、不歇了。App 在后台被叫起来也走这里
        LiveHook.run = { d in
            guard let s = Store.shared, s.active?.restUntil != nil else { return }
            if d == 0 { s.afterRest(); RestNotice.cancel() }
            else { s.moreRest(Double(d)); if let u = s.active?.restUntil, s.active?.pausedAt == nil { RestNotice.plan(u, now: s.clock(), next: "接着做下一组") } }
            Live.train(s); await Live.job?.value
        }
    }
    var body: some Scene {
        WindowGroup { Root().environment(store).environment(nav).dynamicTypeSize(...DynamicTypeSize.xxLarge) }
    }
}

// 手机现在是浅色还是深色。窗口和窗口场景的值会被我们自己的 preferredColorScheme 盖住，只有屏幕的是真的
@MainActor @Observable final class Day {
    static let shared = Day()
    private(set) var light = UIScreen.main.traitCollection.userInterfaceStyle == .light
    func look() { let l = UIScreen.main.traitCollection.userInterfaceStyle == .light; if l != light { withAnimation(.easeInOut(duration: 0.3)) { light = l } } }
}

struct Root: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var opening = true
    @Environment(\.scenePhase) private var phase
    @Namespace private var doors
    @State private var sky = Day.shared
    @State private var bright = false       // 现在这一页用白天那套
    // 白天那套先做了训练页，别的页还是黑的
    private var want: Bool { nav.training && sky.light && nav.finished == nil && !nav.asking && store.active.map { !$0.session.items.isEmpty } == true }
    @State private var covered = false      // 训练页盖严了：底下那页不用再画，省电
    var body: some View {
        @Bindable var nav = nav
        ZStack {
            Color.ink.ignoresSafeArea().fullScreenCover(isPresented: $nav.cardio) { CardioRunPage() }
            NavigationStack(path: $nav.path) {
                Home().toolbar(.hidden, for: .navigationBar).navigationDestination(for: Route.self) { r in
                    Group {
                        switch r {
                        case .template(let id): TemplatePage(id: id)
                        case .library: LibraryPage()
                        case .recovery: RecoveryPage()
                        case .aiPlan: AIPlanPage()
                        case .askWeek: AIPlanPage(outside: true)
                        case .aiOne: AIOnePage()
                        case .scan: ScanPage()
                        case .cardio: CardioPage()
                        case .belt: BeltPage()
                        case .fanpiao: FanpiaoPage()
                        case .course(let id): CoursePage(id: id)
                        case .single(let id): SinglePage(id: id)
                        case .program(let id): ProgramPage(id: id)
                        case .article(let id): ArticlePage(id: id)
                        case .exercise(let id): ExercisePage(id: id)
                        case .session(let id): SessionPage(id: id)
                        case .settings: SettingsPage()
                        case .trend(let t): TrendPage(t: t)
                        case .load: LoadPage()
                        case .person: PersonPage()
                        case .lifts: LiftsPage()
                        case .health: HealthPage()
                        case .remind: RemindPage()
                        case .shots: ShotsPage()
                        case .memos: MemosPage()
                        case .buds: BudsPage()
                        case .watch: WatchPage()
                        case .desk: DeskPage()
                        case .ai: AIPage()
                        case .aiLog: AILogPage()
                        case .aiRules: AIRulesPage()
                        case .aiHelp: AIHelpPage()
                        case .aiBrief: AIBriefPage()
                        case .grow: FlowSetup()
                        case .enough: EnoughPage()
                        case .marks: MarksPage()
                        case .gyms: GymsPage()
                        case .lock: LockPage()
                        case .turn: TurnPage()
                        }
                    }.toolbar(.hidden, for: .navigationBar).navigationBarBackButtonHidden().environment(\.doors, doors).through(r, doors)
                }
            }.environment(\.doors, doors).environment(\.colorScheme, .dark).opacity(covered ? 0 : 1).accessibilityHidden(nav.training).allowsHitTesting(!nav.training)
            // 训练页盖在上面，不用弹出来的那种，标题和按钮才能一路滑过去
            if nav.training { TrainingPage().transition(.asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.32).delay(0.12)), removal: .opacity.animation(.easeOut(duration: 0.26)))).zIndex(1).accessibilityAddTraits(.isModal) }
            GlideLayer().zIndex(1.5)
            UndoBar().zIndex(1.8)
            if opening { Opening { withAnimation(.easeOut(duration: 0.45)) { opening = false } }.transition(.opacity).zIndex(2).accessibilityAddTraits(.isModal) }
        }
        .animation(.easeOut(duration: 0.4), value: nav.training)
        .onChange(of: nav.training) { _, on in
            if on { Task { try? await Task.sleep(for: .seconds(0.8)); if nav.training { covered = true; SolidClock.shared.covered = true } } } else { covered = false; SolidClock.shared.covered = false }
        }
        .onAppear { sky.look() }
        .onAppear(perform: jump)
        .onChange(of: want, initial: true) { _, w in
            if w || nav.training { bright = w } else { Task { try? await Task.sleep(for: .seconds(0.3)); if !want { bright = false } } }      // 等训练页退完再变黑
        }
        .preferredColorScheme(bright ? .light : .dark).tint(Color.chalk)
        // 这里不能问 phase：循环里拿到的一直是刚启动那一刻的值
        .task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(15)); if UIApplication.shared.applicationState == .active { sky.look(); quiet(); turn(); await AILink.shared.sync(store) } } }
        .onOpenURL { if !Bridge.take($0, store) { Desk.open($0, nav) } }
        // 打开、关掉的时候：和 Apple 健康对一下，把以后的提醒重新排好
        .onChange(of: phase, initial: true) { _, p in
            if p == .active { sky.look(); quiet(); turn() }
            guard p != .inactive else { return }
            Notices.sync(store)
            if AILink.shared.live {
                let bg = p == .background ? UIApplication.shared.beginBackgroundTask() : .invalid
                Task { await AILink.shared.sync(store); if bg != .invalid { UIApplication.shared.endBackgroundTask(bg) } }
            }
            if !ProcessInfo.processInfo.arguments.contains("-sgDemo") { Wrist.shared.start(store); Bridge.pull(store); Desk.flush(store) }
            if store.data.settings.health {
                let id = p == .background ? UIApplication.shared.beginBackgroundTask() : .invalid
                Task { await Health.shared.sync(store); if id != .invalid { UIApplication.shared.endBackgroundTask(id) } }
            }
        }
    }
    // 换了一天：没来的课往后挪，新的一周加组
    @State private var day = ""
    private func turn() { let k = Store.key(store.clock()); if day != k { day = k; store.roll() } }
    // 忘了点结束：到时间就问，再过五分钟没人理就自己收工
    private func quiet() {
        guard !ProcessInfo.processInfo.arguments.contains("-sgDemo") else { return }
        switch store.idle {
        case .no: if nav.asking { withAnimation { nav.asking = false } }
        case .ask: if !nav.asking { Feel.restOver(store.data.settings); withAnimation { nav.asking = true } }
        case .over: withAnimation { nav.asking = false; _ = store.autoEnd() }; RestNotice.cancel(); Live.end()
        }
    }
    // 截图时直接跳到某一页
    private func jump() {
        let a = ProcessInfo.processInfo.arguments
        guard a.contains("-sgDemo"), let i = a.firstIndex(of: "-sgPage"), i + 1 < a.count else { if !store.data.settings.opening, store.data.entered { opening = false }; return }
        opening = a[i + 1] == "opening"
        if a[i + 1] == "opening" { store.change { $0.entered = false } }
        func t(_ id: String) -> Template { store.template(id)! }
        switch a[i + 1] {
        case "plan", "flowplan": nav.tab = .plan
        case "flowset": nav.path = [.grow]
        case "flowenough": nav.path = [.enough]
        case "flowlesson", "flowsay": nav.path = [.template("flow-1")]
        case "flowhome": break
        case "glide":
            Task {
                let w: (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }
                await w(3); store.start(t("legs")); nav.training = true; await w(2.5); nav.training = false; await w(1.5); store.cancel(); await w(0.8)
                nav.tab = .plan; await w(1.8); Glide.shared.next = "card-legs"; nav.path.append(.template("legs")); await w(2); Glide.shared.tapped = Date(); nav.path = []; await w(1.6)
                nav.tab = .me; await w(1.2); nav.path.append(.ai); await w(1.8); nav.path = []; await w(1.2); nav.path.append(.settings); await w(2)
            }
        case "flowdone":
            store.start(t("flow-1"))
            store.edit { $0.session.start = $0.session.start.addingTimeInterval(-43 * 60); for k in $0.session.items.indices { $0.session.items[k].warm = nil } }
            for (k, xs) in [[8, 8, 7, 7], [11, 11, 11], [14, 14, 13], [13, 12, 12], [8, 7, 7, 7]].enumerated() where k < store.active!.session.items.count { store.go(k); for r in xs where !store.active!.session.items[k].full { store.edit { $0.session.items[k].doing = r }; store.logSet(work: true); store.endRest() } }
            nav.finished = store.finish(); nav.training = true
        case "fanpiao": nav.path = [.fanpiao]
        case "belt": nav.path = [.belt]
        case "nolink": store.change { $0.link = nil }; nav.path = [.fanpiao]
        case "month": nav.tab = .plan; nav.planTab = .month
        case "market": nav.tab = .plan; nav.planTab = .market
        case "cardio": nav.path = [.cardio]
        case "course": nav.path = [.course("r-8x400")]
        case "single": nav.path = [.single("m-dorm")]
        case "program": nav.path = [.program("g-3to5")]
        case "article": nav.path = [.article("t-weight")]
        case "ask": nav.path = [.askWeek]
        case "aione": nav.path = [.aiOne]
        case "scan": nav.path = [.scan]
        case "follow": store.follow(Market.programs[1], from: store.nextMonday); nav.tab = .plan
        case "courseday": store.set("r-60", on: store.clock())
        case "running", "rundone":
            store.startCardio(Cardio.map["r-fartlek"], kind: .run, outdoors: false)
            store.editCardio { $0.start = $0.start.addingTimeInterval(-560); $0.km = 1.4 }
            if a[i + 1] == "rundone" { store.editCardio { $0.start = $0.start.addingTimeInterval(-1800); $0.outdoors = true; $0.km = 6.2; $0.phase = 18 } }
            nav.cardio = true
        case "records": nav.tab = .records
        case "body", "bodymore", "sleep": nav.tab = .records
        case "me", "memore": nav.tab = .me
        case "trend": nav.path = [.trend(.sleep)]
        case "trendkg": nav.path = [.trend(.kg)]
        case "load": nav.path = [.load]
        case "person": nav.path = [.person]
        case "lifts": nav.path = [.lifts]
        case "health", "healthmore": nav.path = [.health]
        case "nohealth": store.change { $0.settings.health = false }; nav.path = [.health]
        case "remind": nav.path = [.remind]
        case "buds": nav.path = [.buds]
        case "watch": nav.path = [.watch]
        case "desk": nav.path = [.desk]
        case "shots": nav.path = [.shots]
        case "template", "edit": nav.path = [.template("legs")]
        case "push", "pull": nav.path = [.template(a[i + 1])]
        case "rest": store.set(nil, on: store.clock())
        case "library": nav.path = [.library]
        case "exercise": nav.path = [.library, .exercise("squat")]
        case "move": nav.path = [.library, .exercise(a.firstIndex(of: "-sgMove").flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } ?? "bench")]
        case "recovery", "flesh", "cold": nav.path = [.recovery]
        case "ai", "aidone": nav.path = [.aiPlan]
        case "ailinks", "aiadd": store.change { d in
                let now = store.clock()
                d.linked = [.init(app: .claude, at: now.addingTimeInterval(-86400 * 2))]
                d.aiLog = [.init(app: .claude, at: now.addingTimeInterval(-120), what: "帮你改了模板：背和二头", wrote: true), .init(app: .claude, at: now.addingTimeInterval(-300), what: "读了你的训练记录"), .init(app: .claude, at: now.addingTimeInterval(-320), what: "读了你的训练模板")]
            }; nav.path = [.ai]
        case "ainone": nav.path = [.ai]
        case "ailog": nav.path = [.ai, .aiLog]
        case "airules": nav.path = [.ai, .aiRules]
        case "aihelp": nav.path = [.ai, .aiHelp]
        case "aibrief": nav.path = [.ai, .aiBrief]
        case "settings": nav.path = [.settings]
        case "lock": nav.path = [.lock]
        case "session": nav.path = [.session(store.data.sessions.last { $0.template == "legs" }!.id)]
        case "warm", "warmrest", "swap":
            store.change { $0.settings.count = false }; store.start(t("legs")); store.edit { $0.session.start = $0.session.start.addingTimeInterval(-94) }
            if a[i + 1] == "warmrest" { store.logSet() }
            if a[i + 1] == "swap" { store.skipWarm(); store.logSet(); store.endRest(); store.removeFromActive(5); store.removeFromActive(4) }
            nav.training = true
        case "quiet", "forgot":
            store.change { $0.settings.count = false; $0.settings.warm = false }; store.start(t("legs")); for _ in 0..<3 { store.logSet(); store.endRest() }
            let go = store.clock; store.clock = { go().addingTimeInterval(46 * 60) }
            if a[i + 1] == "quiet" { nav.asking = true; nav.training = true } else { store.autoEnd() }
        case "left":
            store.change { $0.settings.count = false }; store.start(t("legs")); for k in 0..<5 { store.go(k); store.logSet(work: true) }; store.finish(); store.set("push", on: store.clock()); nav.path = [.template("push")]
        case "counting", "counted", "reps":
            store.change { $0.settings.count = false; $0.settings.warm = false }; store.start(t("push")); if !store.active!.session.items.contains(where: { $0.ex == "lateral" }) { store.addToActive(["lateral"]) }
            store.go(store.active!.session.items.firstIndex { $0.ex == "lateral" }!); store.edit { $0.session.start = $0.session.start.addingTimeInterval(-1106); $0.session.items[$0.index].kg = 5; $0.session.items[$0.index].sets = 4; $0.session.items[$0.index].doing = 10; $0.session.items[$0.index].reps = 10 }
            for k in 0..<(a[i + 1] == "counting" ? 2 : 3) { store.logSet(work: true); store.note("lateral", Demo18.note(k)); if k < 2 { store.endRest() } }
            if a[i + 1] == "counting" { let n = Demo18.note(2); Wrist.shared.pose(.init(id: "lateral", n: 6, line: n.line.prefix(n.line.count * 6 / 10).map { Float($0) / 100 })) } else { store.spare("lateral", 1) }
            nav.training = true
        case "gyms", "gymedit": var g = Gym(); g.name = "学校健身房"; g.plates = ["20": 2, "15": 1, "10": 2, "5": 2, "2.5": 1]; g.bells = [2.5, 5, 7.5, 10, 12.5, 15, 20]; store.save(g); nav.path = [.gyms]
        case "turnset": store.startTurn(["push", "pull", "legs"]); nav.path = [.turn]
        case "turn", "turnhome": store.startTurn(["legs", "push", "pull"]); nav.tab = a[i + 1] == "turn" ? .plan : .today
        case "drop", "dropped", "sides", "over", "versus", "peek":
            store.change { $0.settings.count = false; $0.settings.warm = false }; store.start(t(a[i + 1] == "sides" ? "pull" : "legs")); store.edit { $0.session.start = $0.session.start.addingTimeInterval(-754) }
            if a[i + 1] == "sides" { if !store.active!.session.items.contains(where: { $0.ex == "dbrow" }) { store.addToActive(["dbrow"]) }; store.go(store.active!.session.items.firstIndex { $0.ex == "dbrow" }!); store.setRight(8); store.logSet(); store.endRest(); store.setRight(9) }
            else { store.logSet(); if a[i + 1] != "versus", a[i + 1] != "peek" { store.endRest(); store.edit { $0.session.items[0].doing = 7 }; store.logSet() } else { store.endRest(); store.edit { $0.session.items[0].kg = 57.5; $0.session.items[0].doing = 9 }; store.logSet(); store.endRest(); store.edit { $0.session.items[0].doing = 6 }; store.logSet(); store.endRest() } }
            if a[i + 1] == "drop" { store.startDrop() }; if a[i + 1] == "dropped" { store.startDrop(); store.logDrop() }; if a[i + 1] == "over" { store.endRest(); store.edit { $0.over = store.clock().addingTimeInterval(-73) } }
            nav.training = true
        case "drift":
            store.change { $0.settings.count = false; $0.settings.warm = false }; store.start(t("push")); store.edit { $0.session.start = $0.session.start.addingTimeInterval(-41 * 60) }; store.removeFromActive(store.active!.session.items.count - 1); store.addToActive(["facepull"])
            for k in store.active!.session.items.indices { store.go(k); while !store.active!.session.items[k].full { store.logSet(work: true); store.endRest() } }; nav.finished = store.finish(); nav.training = true
        case "past", "pastedit", "editpick": nav.path = [.session(store.data.sessions.last { $0.template == "legs" }!.id)]
        case "goal": store.aim(66); nav.path = [.trend(.kg)]
        case "goalset": nav.path = [.trend(.kg)]
        case "memos": store.change { d in if let k = d.sessions.lastIndex(where: { $0.run == nil && !$0.items.isEmpty }) { d.sessions[k].items[0].memo = "座椅调到第 4 格，握宽一点" } }; nav.path = [.memos]
        case "loosewatch": store.startLoose(); store.edit { $0.session.start = $0.session.start.addingTimeInterval(-9) }; nav.training = true
        case "loose", "loosedone":
            store.startLoose(); store.edit { $0.session.start = $0.session.start.addingTimeInterval(-19 * 60) }
            for (id, kg, xs) in [("dbcurl", 10.0, [12, 11, 10]), ("dbrow", 20.0, [10, 10])] { store.addLoose(id); for n in xs { store.edit { $0.session.items[$0.index].kg = kg; $0.session.items[$0.index].doing = n }; store.logSet(work: true); store.endRest() } }
            if a[i + 1] == "loosedone" { nav.finished = store.finish() }; nav.training = true
        case "photo", "photoplan":      // 看某个动作的真人照片：-sgMove 动作编号（把示例里的深蹲换成它）
            let id = a.firstIndex(of: "-sgMove").flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } ?? "bench"
            store.change { d in
                for k in d.sessions.indices { for n in d.sessions[k].items.indices where d.sessions[k].items[n].ex == "squat" { d.sessions[k].items[n].ex = id } }
                for k in d.templates.indices { if d.templates[k].look == "squat" || d.templates[k].id == "legs" { d.templates[k].look = id }; for n in d.templates[k].items.indices where d.templates[k].items[n].ex == "squat" { d.templates[k].items[n].ex = id } }
            }
            nav.tab = a[i + 1] == "photo" ? .records : .plan
        case "marks": Demo18.fill(store); nav.path = [.marks]
        case "watch0": nav.path = [.marks]
        case "count": store.start(t("legs")); nav.training = true
        case "train", "addsheet", "order", "breath", "dumbbell", "bodyw", "finish", "record", "resume", "super", "fixset", "pausing":
            let id = a[i + 1] == "bodyw" ? "pull" : "legs"
            store.change { $0.settings.count = false; $0.settings.warm = false }
            store.start(t(id))
            store.edit { $0.session.start = $0.session.start.addingTimeInterval(-754) }
            if a[i + 1] == "breath" { store.logSet(); store.logSet(); store.endRest(); store.logSet() }
            if a[i + 1] == "super" { store.toggleLink(0); store.logSet(); store.logSet(); store.afterRest(); store.logSet() }
            if a[i + 1] == "fixset" { store.logSet(); store.endRest(); store.setPlan(2) { $0.kg += 5 }; store.setPlan(3) { $0.kg += 10; $0.reps = 5 } }
            if a[i + 1] == "pausing" { store.logSet(); store.pause() }
            if a[i + 1] == "dumbbell" { store.go(4) }
            if a[i + 1] == "finish" || a[i + 1] == "record" {
                if a[i + 1] == "finish" { store.edit { for k in 0..<3 { $0.session.items[k].kg = 45 } } }
                for k in 0..<3 { store.go(k); for _ in 0..<4 { store.logSet() } }
                nav.finished = store.finish()
            }
            if a[i + 1] == "resume" { store.logSet(); store.endRest() } else { nav.training = true }
        default: break
        }
    }
}

// 打开：拍一次镁粉，然后直接到“今天”。点一下就跳过。
struct Opening: View {
    @Environment(Store.self) private var store
    var done: () -> Void
    @State private var gone = false
    private var first: Bool { !store.data.entered }
    private func leave() { guard !gone else { return }; gone = true; if first { store.change { $0.entered = true }; if store.data.sessions.isEmpty { Nav.shared?.path = [.grow] } }; done() }
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Backdrop(name: "opening", video: "clip01", loop: false, sound: store.data.settings.sound, stops: [stop(0, 0.3), stop(0.85, 0.52), stop(1, 0.62)], onEnd: { if !first { leave() } })
            VStack(alignment: .leading, spacing: 0) {
                Text("上杠").font(.hei(128)).kerning(-6).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color.chalk)
                Text("今天练什么，打开就知道").font(.system(size: 19)).foregroundStyle(Color.soft).padding(.leading, 4)
                BigButton(title: "进去", action: leave).padding(.top, 72).opacity(first ? 1 : 0).disabled(!first)
            }.padding(.horizontal, 24).padding(.bottom, 24)
        }
        .contentShape(Rectangle()).onTapGesture { if !first { leave() } }.turns()
        .task {
            // 没有视频，或者视频没放起来，也不能卡在这里
            let has = Bundle.main.url(forResource: "clip01", withExtension: "mp4") != nil
            try? await Task.sleep(for: .seconds(has ? 7 : 1.3))
            if !first { leave() }
        }
        .accessibilityAction { leave() }
    }
}

struct Home: View {
    @Environment(Nav.self) private var nav
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch nav.tab {
                case .today: TodayPage().transition(.opacity)
                case .plan: PlanPage().transition(.opacity)
                case .records: RecordsHome().transition(.opacity)
                case .me: MePage().transition(.opacity)
                }
            }.animation(.easeOut(duration: 0.24), value: nav.tab).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TabBar()
        }
        .background(Color.ink.ignoresSafeArea())
    }
}

// 截图用：一个真人做 10 次侧平举（公开数据里的），后面慢了两成半
enum Demo18 {
    static let each = [2.6, 2.66, 2.64, 2.8, 2.86, 2.96, 3.06, 3.06, 2.92, 3.32]
    static let line = [4, 29, 63, 85, 89, 70, 37, 13, 4, 3, 4, 10, 33, 71, 92, 95, 81, 46, 16, 3, 2, 3, 8, 34, 74, 94, 97, 81, 43, 14, 3, 1, 1, 7, 18, 54, 91, 97, 94, 69, 34, 12, 6, 3, 2, 2, 11, 37, 74, 95, 94, 81, 47, 19, 6, 3, 2, 2, 4, 13, 46, 91, 98, 91, 73, 40, 17, 6, 3, 3, 1, 7, 23, 62, 93, 94, 83, 53, 23, 8, 5, 3, 2, 2, 6, 30, 72, 97, 93, 74, 40, 14, 8, 6, 3, 3, 10, 27, 69, 97, 95, 84, 58, 28, 12, 6, 3, 3, 3, 3, 12, 42, 80, 94, 89, 66, 30, 8, 6, 0]
    static let tops = [4, 15, 26, 37, 49, 62, 74, 87, 99, 113]
    static func note(_ k: Int) -> RepNote { RepNote(raw: 10, each: each.map { ((2.6 + ($0 - 2.6) * [0.25, 0.55, 1][min(2, k)]) * 100).rounded() / 100 }, line: line, tops: tops) }
    static func fill(_ s: Store) {
        s.change { d in
            for i in d.sessions.indices { for j in d.sessions[i].items.indices { let id = d.sessions[i].items[j].ex; guard ["squat", "rdl", "bench", "row", "dbpress"].contains(id) else { continue }
                for k in d.sessions[i].items[j].done.indices { let r = d.sessions[i].items[j].done[k].reps, off = (i * 7 + j * 3 + k * 5) % 3 == 0 ? [1, -1][k % 2] : 0; d.sessions[i].items[j].done[k].note = RepNote(raw: r + off, each: [], line: [], tops: [], saw: id == "row" && k == 0 ? "rdl" : id) } } }
        }
    }
}

// 底下那条「撤回」
struct UndoBar: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var u = Undo.shared
    var body: some View {
        let x = u.now.flatMap { $0.ok() && nav.finished == nil ? $0 : nil }
        VStack {
            Spacer()
            if let x {
                HStack(spacing: 4) {
                    Text(x.text).font(.system(size: 16, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    Button { Feel.tap(store.data.settings); withAnimation(.snappy) { _ = u.undo() } } label: { Label("撤回", systemImage: "arrow.uturn.backward").font(.system(size: 16, weight: .black)).padding(.horizontal, 14).frame(height: 46).contentShape(Rectangle()) }.accessibilityLabel("撤回")
                }.foregroundStyle(Color.ink).padding(.leading, 20).padding(.trailing, 6).frame(height: 48).background(Color.chalk, in: Capsule()).shadow(color: .black.opacity(0.5), radius: 14, y: 6).padding(.horizontal, 24)
                    .padding(.bottom, nav.training ? (store.active?.restUntil != nil ? 166 : 94) : 92).transition(.move(edge: .bottom).combined(with: .opacity)).id(x.id)
            }
        }.animation(.snappy, value: x?.id).task(id: u.now?.id) { guard let id = u.now?.id else { return }; try? await Task.sleep(for: .seconds(7)); if !Task.isCancelled { u.clear(id) } }
    }
}
