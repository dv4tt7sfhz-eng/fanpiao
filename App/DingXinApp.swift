import SwiftUI

@main
struct DingXinApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var phase
    @AppStorage("passwordOn", store: SharedStore.defaults) private var passwordOn = false
    @State private var unlocked = false
    @State private var didAppear = false

    var body: some View {
        Group {
            if passwordOn && !unlocked {
                LockView { unlocked = true }
            } else {
                MainTabs()
            }
        }
        .onAppear {
            if !didAppear { unlocked = !passwordOn; didAppear = true }
        }
        .task { if !model.authorized { await model.requestAuth() } }
        .onChange(of: phase) { _, p in
            if p == .background { unlocked = false }
            if p == .active { model.reload() }
        }
        .alert("提示", isPresented: Binding(
            get: { model.message != nil },
            set: { if !$0 { model.message = nil } })) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(model.message ?? "")
        }
    }
}

struct MainTabs: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("模式", systemImage: "square.stack.fill") }
            MineView()
                .tabItem { Label("我的", systemImage: "bookmark.fill") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
    }
}
