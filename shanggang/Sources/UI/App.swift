import SwiftUI
import UIKit

enum Route: Hashable { case template(String), library, recovery, aiPlan, askWeek, aiOne, scan, exercise(String), session(UUID), settings, ai, cardio, course(String), single(String), program(String), article(String), trend(Trend), load, person, lifts, health, remind, shots, memos, buds, watch, desk, belt, fanpiao, grow, enough }
enum PlanTab: String, CaseIterable { case week = "计划", month = "日历", market = "市场" }
enum Tab: String, CaseIterable { case today = "今天", plan = "计划", records = "记录", me = "我的" }

@Observable final class Nav {
    static var shared: Nav?
    var tab = Tab.today
    var path: [Route] = []
    var training = false
    var cardio = false
    var planTab = PlanTab.week
    var finished: Session?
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
            if let i = a.firstIndex(of: "-sgLater"), i + 1 < a.count, let m = Double(a[i + 1]) { s.clock = { Date().addingTimeInterval(m * 60) } }     // 测试用：假装过了几分钟
            #endif
            s.changed = { [weak s] in Task { @MainActor in if let s { Desk.changed(s) } } }
            _store = State(initialValue: s); Store.shared = s
        }
        let n = Nav(); _nav = State(initialValue: n); Nav.shared = n
    }
    var body: some Scene {
        WindowGroup { Root().environment(store).environment(nav).preferredColorScheme(.dark).tint(Color.chalk).dynamicTypeSize(...DynamicTypeSize.xxLarge) }
    }
}

struct Root: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var opening = true
    @Environment(\.scenePhase) private var phase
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
                        case .ai: AISetupPage()
                        case .grow: FlowSetup()
                        case .enough: EnoughPage()
                        }
                    }.toolbar(.hidden, for: .navigationBar).navigationBarBackButtonHidden()
                }
            }
            if opening { Opening { withAnimation(.easeOut(duration: 0.45)) { opening = false } }.transition(.opacity).zIndex(2).accessibilityAddTraits(.isModal) }
        }
        .fullScreenCover(isPresented: $nav.training) { TrainingPage() }
        .onAppear(perform: jump)
        .task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(15)); if phase == .active { quiet(); turn() } } }
        .onOpenURL { if !Bridge.take($0, store) { Desk.open($0, nav) } }
        // 打开、关掉的时候：和 Apple 健康对一下，把以后的提醒重新排好
        .onChange(of: phase, initial: true) { _, p in
            if p == .active { quiet(); turn() }
            guard p != .inactive else { return }
            Notices.sync(store)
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
        case "recovery", "flesh", "cold": nav.path = [.recovery]
        case "ai", "aidone": nav.path = [.aiPlan]
        case "settings": nav.path = [.settings]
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
        case "count": store.start(t("legs")); nav.training = true
        case "train", "breath", "dumbbell", "bodyw", "finish", "record", "resume", "super", "fixset", "pausing":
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
        .contentShape(Rectangle()).onTapGesture { if !first { leave() } }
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
                case .today: TodayPage()
                case .plan: PlanPage()
                case .records: RecordsHome()
                case .me: MePage()
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TabBar()
        }
        .background(Color.ink.ignoresSafeArea())
    }
}
