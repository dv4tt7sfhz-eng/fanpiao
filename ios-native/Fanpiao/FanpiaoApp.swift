import SwiftUI
import UserNotifications

@main
struct FanpiaoApp: App {
    @State private var model = AppModel()
    @State private var ui = UIState()
    @State private var motion = TodayMotion()

    init() {
        UNUserNotificationCenter.current().delegate = NotifDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            Group {
                // 5.2 方案截图：-fpHome a|b|c 直接看新首页
                if let k = ProtoKind.current { ProtoRoot(kind: k) } else { RootView() }
            }
                .environment(model)
                .environment(ui)
                .environment(motion)
                .preferredColorScheme(.dark)
        }
    }
}

/// 整体框架照 Norg 可点预览：开场标志 → 四个标签页。底栏用苹果原生 TabView，iOS 26 上就是液态玻璃（按住拖动时的玻璃泡泡也是系统自带的）。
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
            // 4.5.1：「此刻」不再是标签——打开 App 先看场景页（GateLayer），选完 / 做完再进来
            Tab(L.tabDay, systemImage: "calendar", value: 0) {
                NavigationStack {
                    TodayPage()
                        .toolbar(.hidden, for: .navigationBar)
                }
                .modifier(TabEnter(tag: 0))
            }
            Tab(L.tabPlan, systemImage: "dumbbell.fill", value: 1) {
                PlanPage()
                    .modifier(TabEnter(tag: 1))
            }
            Tab(L.tabMe, systemImage: "person.fill", value: 3) {
                MePage()
                    .modifier(TabEnter(tag: 3))
            }
        }
        .modifier(TabChrome())
        .tint(Accent.of(model.accent).tint)
        .environment(\.designK, width / 390)
        .environment(\.zoomNS, zoom)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { w in
            if w > 0 { width = w }
        }
        .background(hx(0x0c0a0b))
        // 4.5.0（31）：整页上的玻璃条画在最上层（比底栏和系统浮窗都高，起飞那一刻能正好盖住原来的浮窗）
        .overlay { MealPillLayer(k: Double(width / 390)) }
        // 4.5.1：场景页盖在主页面上面；选完、做完缩进底栏玻璃浮窗
        .overlay { GateLayer(k: Double(width / 390)) }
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
            ui.gateEnter(delay: LaunchArgs.has("-fpNoSplash") ? 150 : 520)
            await model.refresh()
            // 截图检查用：把场景页定格在收到一半的样子（-fpGateP 0.5）
            if let x = Double(LaunchArgs.value("-fpGateP") ?? "") {
                try? await Task.sleep(for: .milliseconds(3000))
                let r = AccessoryAnchor.frame()
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) {
                    ui.gateRect = r
                    ui.gateHideAcc = r != nil
                    ui.gateP = x
                }
            }
            // 录屏用：场景页选完收进浮窗 → 点浮窗长出来 → 先跳过 → 换几个标签
            if LaunchArgs.has("-fpGateDemo") {
                for _ in 0..<100 where ui.gateOn { try? await Task.sleep(for: .milliseconds(200)) }
                try? await Task.sleep(for: .milliseconds(2200))
                ui.gateShow()
                try? await Task.sleep(for: .milliseconds(3400))
                ui.gateFinish()
                try? await Task.sleep(for: .milliseconds(2400))
                for t in [1, 3, 0] {
                    ui.tab = t
                    try? await Task.sleep(for: .milliseconds(1500))
                }
            }
            if let k = LaunchArgs.value("-fpMoment"), let kind = MomentKind(rawValue: k) {
                try? await Task.sleep(for: .milliseconds(600))
                model.show(kind)
            }
            // 录屏用：依次从入口框里放大打开 囤货柜 → 每元蛋白 → 奶茶计算
            if LaunchArgs.has("-fpZoomDemo") {
                for r in [Route.stock, .value, .tea] {
                    try? await Task.sleep(for: .milliseconds(1600))
                    model.route = r
                    try? await Task.sleep(for: .milliseconds(2200))
                    model.route = nil
                }
            }
        }
        .onChange(of: model.hasProfile) { _, v in if v { Task { await model.refresh() } } }
        // 5.0 更新后第一次：场景页收起来以后弹一次「这次更新了什么」
        .onChange(of: ui.gateOn) { _, on in
            if !on, model.hasProfile, WhatsNew.due(existing: WhatsNew.existingAtLaunch), model.route == nil {
                Task {
                    try? await Task.sleep(for: .milliseconds(700))
                    model.route = .whatsNew
                }
            }
        }
        // 离开超过 30 分钟再回来：重新看一次此刻的场景（从底栏浮窗里长出来）
        .onChange(of: phase) { _, p in
            if p == .background {
                ui.noteLeaving()
            } else if p == .active, let t = ui.leftAt {
                ui.leftAt = nil
                if Date().timeIntervalSince(t) >= 1800, model.hasProfile {
                    model.clearOverride()
                    Task { await model.loadNow() }
                    ui.gateShow()
                }
            }
        }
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
