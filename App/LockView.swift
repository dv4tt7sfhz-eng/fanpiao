import SwiftUI

/// 6 个格子 + 数字键盘
struct PinPad: View {
    let title: String
    let hint: String?
    let onComplete: (String) -> Void
    @State private var input = ""

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            Image(systemName: "lock.circle.fill")
                .font(.system(size: 88))
                .foregroundStyle(LinearGradient(colors: [Color(hex: 0x5C6BC0), Color(hex: 0x1A237E)],
                                                startPoint: .top, endPoint: .bottom))
            Text(title).font(.title3.bold()).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(0..<6, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white)
                        .frame(width: 44, height: 56)
                        .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
                        .overlay(Text(i < input.count ? "＊" : "").font(.title2.bold()))
                }
            }
            if let hint { Text(hint).font(.footnote).foregroundStyle(.red) }
            Spacer()
            keypad
        }
        .padding()
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }

    private var keypad: some View {
        let keys = ["1","2","3","4","5","6","7","8","9","","0","⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 14) {
            ForEach(keys, id: \.self) { key in
                if key.isEmpty {
                    Color.clear.frame(height: 60)
                } else {
                    Button {
                        tap(key)
                    } label: {
                        Text(key).font(.title.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.bottom, 20)
    }

    private func tap(_ key: String) {
        if key == "⌫" {
            if !input.isEmpty { input.removeLast() }
            return
        }
        guard input.count < 6 else { return }
        input += key
        if input.count == 6 {
            let value = input
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                input = ""
                onComplete(value)
            }
        }
    }
}

/// 打开 App 时的密码页
struct LockView: View {
    let onUnlock: () -> Void
    @AppStorage("password", store: SharedStore.defaults) private var password = ""
    @State private var wrong = false

    var body: some View {
        PinPad(title: "输入密码", hint: wrong ? "密码不对，再试一次" : nil) { value in
            if value == password { onUnlock() } else { wrong = true }
        }
    }
}

/// 设置 / 修改密码：输两次
struct PasswordSetupView: View {
    let onDone: (String) -> Void
    @State private var first: String?
    @State private var hint: String?

    var body: some View {
        PinPad(title: first == nil ? "设置 6 位新密码" : "再输一次确认", hint: hint) { value in
            if let f = first {
                if f == value { onDone(value) } else { first = nil; hint = "两次不一样，请重新设置" }
            } else {
                first = value
                hint = nil
            }
        }
        .id(first == nil ? "a" : "b")
    }
}

/// 验证当前密码（关闭密码时用）
struct PasswordVerifyView: View {
    let onSuccess: () -> Void
    @AppStorage("password", store: SharedStore.defaults) private var password = ""
    @State private var wrong = false

    var body: some View {
        PinPad(title: "输入当前密码", hint: wrong ? "密码不对" : nil) { value in
            if value == password { onSuccess() } else { wrong = true }
        }
    }
}
