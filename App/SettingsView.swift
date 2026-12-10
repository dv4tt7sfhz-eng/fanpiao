import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("passwordOn", store: SharedStore.defaults) private var passwordOn = false
    @AppStorage("password", store: SharedStore.defaults) private var password = ""

    private enum SheetKind: String, Identifiable {
        case setup, change, verifyOff
        var id: String { rawValue }
    }
    @State private var sheet: SheetKind?

    var body: some View {
        NavigationStack {
            Form {
                Section("设置密码") {
                    Toggle(isOn: Binding(
                        get: { passwordOn },
                        set: { on in sheet = on ? .setup : .verifyOff })) {
                        Label("密码", systemImage: "lock.fill")
                    }
                    if passwordOn {
                        Button {
                            sheet = .change
                        } label: {
                            Label("修改密码", systemImage: "ellipsis.rectangle")
                        }
                    }
                }

                Section("权限") {
                    HStack {
                        Label("屏幕使用时间", systemImage: "hourglass")
                        Spacer()
                        Text(model.authorized ? "已授权" : "未授权")
                            .foregroundStyle(model.authorized ? .green : .red)
                    }
                    if !model.authorized {
                        Button("重新授权") { Task { await model.requestAuth() } }
                    }
                }

                Section {
                    Text("回到桌面 → 长按空白处 → 左上角「+」→ 搜索「定心」→ 添加。锁屏也可以加：长按锁屏 → 自定 → 锁定屏幕 → 添加小组件。")
                        .font(.footnote)
                } header: {
                    Text("桌面 / 锁屏小组件")
                }

                Section("关于") {
                    LabeledContent("版本", value: "1.0")
                }
            }
            .navigationTitle("设置")
            .sheet(item: $sheet) { kind in
                switch kind {
                case .setup, .change:
                    PasswordSetupView { value in
                        password = value
                        passwordOn = true
                        sheet = nil
                    }
                case .verifyOff:
                    PasswordVerifyView {
                        passwordOn = false
                        sheet = nil
                    }
                }
            }
        }
    }
}
