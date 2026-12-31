import SwiftUI
import UserNotifications

@main
struct FanpiaoApp: App {
    @State private var model = AppModel()
    @State private var ui = UIState()
    @State private var motion = TodayMotion()
    @AppStorage(UIMode.key) private var legacy = false
    @AppStorage(Look.key) private var look = "ti"
    /// 打开动画：每次冷启动放一次；截图（-fpDemo）时不放，除非 -fpIntro
    @State private var intro: Bool = FanpiaoApp.wantsIntro()

    static func wantsIntro() -> Bool {
        if LaunchArgs.has("-fpIntro") { return true }
        if LaunchArgs.has("-fpDemo") || LaunchArgs.has("-fpNoNews") { return false }
        return UserDefaults.standard.object(forKey: "fp.intro") as? Bool ?? true
    }

    init() {
        UNUserNotificationCenter.current().delegate = NotifDelegate.shared
        // 5.4 第一次用时的提示
        FPTips.configure()
        // 6.1.1 先在后台把打开动画和常用页面的金色标志搭好（第一次打开那一页就不卡）
        // 6.9.4 钛与光里打开动画和页面顶上都不用立体字了，不用先搭
        if !Look.ti {
            EmblemCache.shared.prewarm(["fanpiao"])
            let later = [EmblemKind.perks.glyph(), "7", "我", "变", "5"]
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { EmblemCache.shared.prewarm(later) }
        }
        // 6.1.2 3D 管饭猫和 3D 食物模型也在后台先读进来；打开动画放完之前首页不建 3D 视图（不和动画抢主线程）
        if !Self.wantsIntro() { Boot.shared.introDone = true }
        // 6.9.2 管饭猫不用了，不再读 4.6 MB 的猫模型
        DispatchQueue.global(qos: .utility).async { _ = Assets3D.food }
        // 6.9.2 钛与光：选中的标签是白的，没选中的是半透明白（以前选中的反而是灰的，看起来像点不了）
        if Look.ti { UITabBar.appearance().unselectedItemTintColor = UIColor(white: 1, alpha: 0.5) }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                // 设置里「用旧版界面」打开了就用 5.1 那一套
                if legacy || LaunchArgs.has("-fpLegacy") { LegacyRootView() } else { RootView() }
            }
                // 6.0 配色一换，整个界面重画
                .id(look)
                // 6.0 打开软件：金黄的 fanpiao 从屏幕里拉出来（照着 Msats 教练页）
                .overlay {
                    if intro {
                        LaunchIntro {
                            intro = false
                            Boot.shared.introDone = true
                        }
                            .transition(.opacity)
                            .zIndex(10)
                    }
                }
                .environment(model)
                .environment(ui)
                .environment(motion)
                .preferredColorScheme(.dark)
                // 6.38 连着 AI 的时候，打开着就每 15 秒对一次
                .task { await AICloud.shared.loop(model) }
        }
        // 6.33 晚上系统叫醒饭票时：把明天的饭排好
        .backgroundTask(.appRefresh(AIPlanner.taskID)) {
            await model.aiAuto()
            await AIPlanner.schedule()
        }
    }
}

/// 5.2 整体框架（从第一性原理重做）：打开就是「今天」——下一顿吃什么、一个大大的「吃了」；
/// 底栏三个标签：今天 / 这周 / 我的；底栏上面一直有一条「记一笔」（液态玻璃浮窗），吃了什么都能随手记。
struct RootView: View {
    @Environment(UIState.self) private var ui
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var width: CGFloat = 390
    /// 新页面从点的那个框里长出来（iOS 18 的缩放转场）
    @Namespace private var zoom

    var body: some View {
        @Bindable var ui = ui
        @Bindable var model = model
        TabView(selection: $ui.tab) {
            Tab("今天", systemImage: "fork.knife", value: 0) {
                NavigationStack {
                    Group {
                        // 5.5 首页四种样式（设置里选）；截图用 -fpHomeV 0 看 5.4 的老首页
                        if LaunchArgs.value("-fpHomeV") == "0" { HomePage() } else { HomeStyled() }
                    }
                    // 6.34 首页、这周是暖底：上下的渐变也用暖近黑（以前底栏上面有一条纯黑的带子）
                    .barFade(Warm.on ? Warm.bg : .black)
                    .topFade(Warm.on ? Warm.bg : .black)
                    .toolbar(.hidden, for: .navigationBar)
                    // 6.8 底栏一直用深色（钛与光里，系统有时会把玻璃底栏换成浅色）
                    .toolbarColorScheme(Look.ti ? .dark : nil, for: .tabBar)
                    .modifier(PerkSheets())
                }
            }
            Tab("这周", systemImage: "chart.bar.fill", value: 1) {
                NavigationStack {
                    WeekPage().barFade(Warm.tex ? Warm.bg : .black).topFade(Warm.tex ? .clear : .black).toolbar(.hidden, for: .navigationBar)
                        .toolbarColorScheme(Look.ti ? .dark : nil, for: .tabBar)
                }
            }
            Tab("我的", systemImage: "person.fill", value: 3) {
                NavigationStack {
                    MyPage().barFade(Warm.tex ? Warm.bg : .black).topFade(Warm.tex ? .clear : .black).toolbar(.hidden, for: .navigationBar)
                        .toolbarColorScheme(Look.ti ? .dark : nil, for: .tabBar)
                }
            }
        }
        .modifier(RecordBar(tap: { ui.record = SlotPick(slot: currentSlot) }, snap: { model.route = .snap }))
        // 6.5.5 钛与光：整个界面的系统强调色用钛灰。用接近白色的银白时，底栏（记一笔 + 标签栏）
        // 刷新的那一下会被系统染成浅色玻璃，而且会停在浅色（6.5.4 用截图对比试出来的）
        .tint(Look.ti ? Color.white : PS.red)
        .environment(\.designK, width / 390)
        .environment(\.zoomNS, zoom)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { w in
            if w > 0 { width = w }
        }
        .background(PS.bg)
        // 5.3「吃了什么」从点的那个框（底栏的记一笔 / 卡片上的吃了别的）放大出来
        .sheet(item: $ui.record) { p in
            RecordSheet(slot: p.slot)
                .navigationTransition(.zoom(sourceID: p.from, in: zoom))
        }
        .overlay(alignment: .top) {
            if let t = model.toast {
                ToastView(text: t)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .animation(Motion.quick, value: model.toast)
        .overlay {
            if let m = model.moment {
                MomentView(m: m) { model.moment = nil }
                    .id(m.id)
            }
        }
        .sheet(item: $model.route) { r in
            RouteView(route: r)
                .navigationTransition(.zoom(sourceID: r.id, in: zoom))
        }
        .fullScreenCover(isPresented: Binding(get: { !model.hasProfile && !ui.bootShow }, set: { _ in })) {
            WelcomeView()
                .environment(model)
                .preferredColorScheme(.dark)
                .overlay(alignment: .top) {
                    if let t = model.toast { ToastView(text: t).allowsHitTesting(false) }
                }
        }
        .overlay {
            if ui.bootShow {
                SplashView()
                    .opacity(ui.splashOpacity)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .task {
            WhatsNew.existingAtLaunch = model.hasProfile
            if !LaunchArgs.has("-fpNoSplash") { ui.playBoot() }
            await prepare()
            await model.refresh()
            await model.loadNow()
            ui.ready = true
            // 5.4 Apple 健康：读手表的活动千卡、写今天吃的喝的
            await model.healthRefresh()
            // 更新后第一次打开：弹一次「这次更新了什么」
            if model.hasProfile, WhatsNew.due(existing: WhatsNew.existingAtLaunch), model.route == nil, !LaunchArgs.has("-fpNoNews") {
                try? await Task.sleep(for: .milliseconds(1400))
                if model.route == nil, ui.record == nil { model.route = .whatsNew }
            }
            // 5.6 还没选过饭票人格：等「更新了什么」关掉后问一次（只问一次，可以跳过）
            if model.hasProfile, !UserDefaults.standard.bool(forKey: Persona.askedKey), !LaunchArgs.has("-fpDemo"), !LaunchArgs.has("-fpNoNews") {
                for _ in 0..<120 where model.route != nil { try? await Task.sleep(for: .milliseconds(500)) }
                try? await Task.sleep(for: .milliseconds(800))
                if model.route == nil, ui.record == nil {
                    UserDefaults.standard.set(true, forKey: Persona.askedKey)
                    model.route = .persona
                }
            }
            if let k = LaunchArgs.value("-fpMoment"), let kind = MomentKind(rawValue: k) {
                try? await Task.sleep(for: .milliseconds(600))
                model.show(kind)
            }
            // 截图用：-fpRecord 一打开就弹出「吃了什么」
            if LaunchArgs.has("-fpRecord") {
                try? await Task.sleep(for: .milliseconds(1200))
                ui.record = SlotPick(slot: currentSlot)
            }
            if let s = LaunchArgs.value("-fpMeal") {
                try? await Task.sleep(for: .milliseconds(1200))
                ui.mealDetail = SlotPick(slot: s)
            }
        }
        .onChange(of: model.hasProfile) { _, v in if v { Task { await model.refresh(); await model.loadNow() } } }
        // 回到前台：重新算「现在该吃哪一顿」
        // 6.33 打开时：晚上排明天；昨晚没排过的，补上今天
        .task(id: model.hasProfile) {
            guard model.hasProfile else { return }
            try? await Task.sleep(for: .seconds(2))
            await model.linkPull()
            await model.aiAuto()
        }
        .onChange(of: phase) { _, p in
            if p == .active { Task { await model.refresh(); await model.loadNow(); await model.healthRefresh(); await model.linkPull(); await model.aiAuto() } }
            if p == .background { AIPlanner.schedule() }
        }
        // 5.4 桌面小组件点进来：fanpiao://eat?slot=l&d=… 记上这一顿；fanpiao://water 喝了一杯水；fanpiao://record 打开记一笔
        .onOpenURL { open($0) }
    }

    private func open(_ url: URL) {
        guard url.scheme == "fanpiao" else { return }
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let v: (String) -> String? = { k in q.first(where: { $0.name == k })?.value }
        model.route = nil
        ui.tab = 0
        switch url.host {
        case "eat":
            if let s = v("slot"), !s.isEmpty, (v("d") ?? AppModel.today) == AppModel.today { ui.eatRequest = s }
        case "water":
            Task {
                while !ui.ready { try? await Task.sleep(for: .milliseconds(100)) }
                let ml = Double(v("ml") ?? "") ?? (model.home?.x?.water.cup ?? 250)
                await model.waterAdd(ml)
                model.say("记上了：喝水 \(Fmt.n(ml)) 毫升")
            }
        // 6.37 上杠跳过来的：收下它的，要的话再带着饭票的跳回去
        case "sync":
            Task {
                for _ in 0..<80 where model.home == nil { try? await Task.sleep(for: .milliseconds(100)) }
                if let d = v("d"), let x = GymLink.unpack(FromShanggang.self, d) { await model.linkTake(x) }
                if v("back") != nil { model.linkSend(back: false) }
            }
        case "record":
            Task {
                while !ui.ready { try? await Task.sleep(for: .milliseconds(100)) }
                ui.record = SlotPick(slot: v("slot") ?? currentSlot)
            }
        default:
            break
        }
    }

    /// 底栏「记一笔」默认记到哪一顿：首页正在说的那一顿
    private var currentSlot: String {
        model.home.flatMap { DayPlan($0, hour: model.hour).focus?.id } ?? Route.guessSlot()
    }

    /// 截图用：-fpFresh 换一份干净的示例；-fpEaten b,l 只把这几顿打勾；-fpAte l:o_hmj 午饭吃了别的
    private func prepare() async {
        FXBus.shared.mute = true
        defer { FXBus.shared.mute = false; FXBus.shared.armedAt = .distantPast }
        if LaunchArgs.has("-fpFresh") { model.protoReset() }
        guard LaunchArgs.has("-fpEaten") || LaunchArgs.has("-fpAte") else { return }
        await model.refresh()
        if let e = LaunchArgs.value("-fpEaten") {
            let want = Set(e.split(separator: ",").map(String.init).filter { $0 != "-" })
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

/// 开场：黑底 + 标志 + 名字
struct SplashView: View {
    var body: some View {
        ZStack {
            hx(0x0c0c0d)
            HStack(spacing: 8) {
                NI.logoSplash().frame(width: 44, height: 48)
                T(L.brand, 44, .heavy, .white, track: -1.5)
            }
        }
    }
}
