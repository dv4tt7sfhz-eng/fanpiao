import SwiftUI
import Security

// 连你自己的 AI（用你自己的密钥）。密钥只存在手机的钥匙串里，只发给你选的那一家。
enum Vault {
    private static let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.shanggang.app", kSecAttrAccount as String: "ai"]
    static func get() -> String {
        var a = q; a[kSecReturnData as String] = true
        var r: AnyObject?
        guard SecItemCopyMatching(a as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return "" }
        return String(data: d, encoding: .utf8) ?? ""
    }
    @discardableResult static func set(_ s: String) -> Bool {
        SecItemDelete(q as CFDictionary)
        guard !s.isEmpty else { return true }
        var a = q; a[kSecValueData as String] = Data(s.utf8); a[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(a as CFDictionary, nil) == errSecSuccess
    }
}
struct AIError: LocalizedError { var text: String; var errorDescription: String? { text } }

enum AI {
    static let list: [(name: String, base: String)] = [("DeepSeek", "https://api.deepseek.com"), ("通义千问", "https://dashscope.aliyuncs.com/compatible-mode/v1"), ("智谱", "https://open.bigmodel.cn/api/paas/v4"), ("Kimi", "https://api.moonshot.cn/v1"), ("自己填", "")]
    private static func call(_ base: String, _ path: String, key: String, body: [String: Any]?) async throws -> Data {
        let b = base.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let u = URL(string: b + path), u.scheme == "https" else { throw AIError(text: "地址不对，要用 https:// 开头") }
        var r = URLRequest(url: u, timeoutInterval: 90)
        r.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        if let body { r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try JSONSerialization.data(withJSONObject: body) }
        let d: Data, p: URLResponse
        do { (d, p) = try await URLSession.shared.data(for: r) } catch { throw AIError(text: "连不上，看看网络") }
        switch (p as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200..<300: return d
        case 401, 403: throw AIError(text: "密钥不对，重新复制一次")
        case 402: throw AIError(text: "这个账号没钱了，要去它的网站充值")
        case 429: throw AIError(text: "问得太快或者额度用完了，等一会儿再试")
        case let c: throw AIError(text: "它回了一个错误（\(c)）")
        }
    }
    static func models(_ base: String, key: String) async throws -> [String] {
        struct R: Decodable { struct M: Decodable { var id: String }; var data: [M] }
        let d = try await call(base, "/models", key: key, body: nil)
        guard let r = try? JSONDecoder().decode(R.self, from: d) else { throw AIError(text: "它没给出能用的模型，自己填一个名字") }
        return r.data.map(\.id).sorted()
    }
    static func ask(_ s: Settings, _ text: String) async throws -> String {
        struct R: Decodable { struct C: Decodable { struct M: Decodable { var content: String? }; var message: M }; var choices: [C] }
        let d = try await call(s.aiBase, "/chat/completions", key: Vault.get(), body: ["model": s.aiModel, "messages": [["role": "user", "content": text]], "stream": false])
        guard let t = (try? JSONDecoder().decode(R.self, from: d))?.choices.first?.message.content, !t.isEmpty else { throw AIError(text: "AI 没回内容") }
        return t
    }
    static func ready(_ s: Settings) -> Bool { !s.aiBase.isEmpty && !s.aiModel.isEmpty && !Vault.get().isEmpty }
}

struct AIPlanPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var days = 4
    @State private var goal = Engine.Goal.leg
    @State private var avoid: Joint?
    @State private var words = ""
    @State private var draft: WeekDraft?
    @State private var busy = false
    @State private var trouble = ""
    @State private var job: Task<Void, Never>?
    @State private var ai = false
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: "ai", lift: 14, ratio: 4 / 3, stops: [stop(0.15, 0), stop(0, 0.14), stop(1, 0.41)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 178)
                    if let d = draft { result(d) } else { ask }
                }.padding(.horizontal, 24).padding(.bottom, 100)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                if let d = draft {
                    HStack(spacing: 12) {
                        BigButton(title: "再改改", main: false) { withAnimation(.snappy) { draft = nil } }.frame(maxWidth: 140)
                        BigButton(title: "就用这个") { store.apply(d, avoid: avoid); nav.tab = .plan; dismiss() }
                    }
                } else if busy { BigButton(title: "不等了", main: false) { job?.cancel(); busy = false } }
                else { BigButton(title: "排好给我看", action: make) }
            }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 12).background(Color.ink.ignoresSafeArea())
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .onAppear { ai = AI.ready(store.data.settings); if avoid == nil { avoid = store.data.avoid }; if ProcessInfo.processInfo.arguments.contains("aidone") { avoid = .knee; draft = rules() } }.onDisappear { job?.cancel() }
    }
    private var ask: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("AI 帮你排一周").font(.hei(42)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.7).padding(.bottom, 26)
            group("一周能练几天") { ForEach(3..<7, id: \.self) { n in box("\(n) 天", days == n) { days = n } } }
            group("最想练哪里") { ForEach(Engine.Goal.allCases, id: \.self) { g in box(g.rawValue, goal == g) { goal = g } } }
            group("哪里不舒服，要避开") { box("没有", avoid == nil) { avoid = nil }; ForEach(Joint.allCases, id: \.self) { j in box(j.rawValue, avoid == j) { avoid = j } } }
            if ai {
                TextField("还有什么想说的（可以不写）", text: $words, axis: .vertical).font(.system(size: 17)).lineLimit(1...3).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
            } else {
                Button { nav.path.append(.ai) } label: { Text("还没连 AI，先按固定的规则来排。\n想让真的 AI 排，点这里连一个。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).multilineTextAlignment(.leading).frame(minHeight: 48) }
            }
            if busy { HStack(spacing: 10) { ProgressView(); Text("\(store.data.settings.aiName) 正在排，大约半分钟").font(.system(size: 16)) }.padding(.top, 18) }
        }.disabled(busy)
    }
    private func group<V: View>(_ t: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) { Text(t).font(.system(size: 18, weight: .bold)); HStack(spacing: 8, content: c) }.padding(.bottom, 26)
    }
    private func box(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button { Feel.tick(store.data.settings); f() } label: { Text(t).font(.system(size: 16, weight: .medium)).foregroundStyle(on ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 50).background(on ? Color.chalk : Color.slate, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func result(_ d: WeekDraft) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("排好了，练 \(d.week.compactMap { $0 }.count) 天").font(.hei(42)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.7)
            Text(d.why).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 8)
            if !trouble.isEmpty { Text(trouble).font(.system(size: 15)).foregroundStyle(Color.tired).lineSpacing(4).padding(.top, 8) }
            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let t = d.week[i].flatMap { id in d.made.first { $0.id == id } ?? store.template(id) ?? Catalog.templates.first { $0.id == id } }
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(Engine.dayNames[i]).frame(width: 62, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(t?.name ?? "休息").fontWeight(.bold)
                            if let t { Text(names(t)).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(2) }
                        }
                        Spacer(minLength: 0)
                    }.font(.system(size: 17)).foregroundStyle(t == nil ? Color(hex: 0x9AA3AB) : Color.chalk).padding(.vertical, 11)
                }
            }.padding(.top, 14)
        }
    }
    private func names(_ t: Template) -> String { Engine.avoid(t.items, avoid, all: store.exercises).compactMap { store.ex($0.ex)?.name }.joined(separator: "、") }
    private func rules() -> WeekDraft {
        let a = goal == .all ? "三个部位轮着练" : "\(goal.rawValue)排在最前面，趁最有劲的时候练"
        let b = avoid.map { "。避开了会压到\($0.rawValue)的动作，疼得厉害就先别练，去看医生。" } ?? "。同一个部位不会连着两天练。"
        return WeekDraft(why: a + b, week: Engine.schedule(days: days, goal: goal), made: [], byAI: false)
    }
    private func make() {
        trouble = ""
        guard ai else { withAnimation(.snappy) { draft = rules() }; return }
        busy = true
        let s = store.data.settings, p = AIPlan.prompt(days: days, goal: goal, avoid: avoid, words: String(words.prefix(200)), sessions: store.data.sessions, all: store.exercises.filter { !$0.custom }, now: store.clock()), n = days, j = avoid, all = store.exercises
        job = Task { @MainActor in
            do {
                let t = try await AI.ask(s, p)
                let d = try AIPlan.read(t, days: n, avoid: j, all: all)
                guard !Task.isCancelled else { return }
                withAnimation(.snappy) { draft = d }
            } catch {
                guard !Task.isCancelled else { return }
                let why = (error as? AIPlan.Bad)?.why ?? error.localizedDescription
                trouble = "\(why)。下面是按固定规则排的，不是 AI 排的。"
                withAnimation(.snappy) { draft = rules() }
            }
            busy = false
        }
    }
}

struct AISetupPage: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var who = 0
    @State private var base = AI.list[0].base
    @State private var key = ""
    @State private var model = ""
    @State private var models: [String] = []
    @State private var busy = false
    @State private var say = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("连一个 AI").font(.hei(42)).padding(.top, 6)
                    Text("用你自己的密钥。去它的网站开一个，复制过来。每排一次会花一点点钱，由那一家收。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5)
                    ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(AI.list.indices, id: \.self) { i in Chip(title: AI.list[i].name, on: who == i) { who = i; base = AI.list[i].base; models = []; model = ""; say = "" } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24)
                    if who == AI.list.count - 1 { field { TextField("地址，https:// 开头", text: $base).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled() } }
                    field { SecureField("密钥", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled() }
                    BigButton(title: busy ? "正在连" : "连一下，看有哪些模型", main: models.isEmpty, height: 54, action: link).disabled(busy || key.isEmpty || base.isEmpty).opacity(key.isEmpty || base.isEmpty ? 0.4 : 1)
                    if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4) }
                    if !models.isEmpty || !model.isEmpty || !say.isEmpty {
                        field { TextField("模型名字", text: $model).textInputAutocapitalization(.never).autocorrectionDisabled() }
                        ForEach(models.prefix(40), id: \.self) { m in
                            Button { model = m } label: { HStack { Text(m).font(.system(size: 16)); Spacer(); if m == model { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)) } }.frame(height: 44).contentShape(Rectangle()) }.buttonStyle(Press())
                        }
                    }
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
            if !model.isEmpty { BigButton(title: "用这个") { save() }.padding(.bottom, 12) }
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
            .onAppear { let s = store.data.settings; if !s.aiBase.isEmpty { base = s.aiBase; model = s.aiModel; key = Vault.get(); who = AI.list.firstIndex { $0.base == s.aiBase } ?? AI.list.count - 1 } }
    }
    private func field<V: View>(@ViewBuilder _ c: () -> V) -> some View { c().font(.system(size: 17)).padding(.horizontal, 16).frame(height: 52).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }
    private func link() {
        busy = true; say = ""
        let b = base, k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { @MainActor in
            do { models = try await AI.models(b, key: k); say = models.isEmpty ? "它没给出模型，自己填一个名字" : ""; if !models.contains(model) { model = "" } } catch { say = error.localizedDescription }
            busy = false
        }
    }
    private func save() {
        guard Vault.set(key.trimmingCharacters(in: .whitespacesAndNewlines)) else { say = "密钥存不进手机的钥匙串，可能是签名的问题"; return }
        store.change { $0.settings.aiName = who == AI.list.count - 1 ? "AI" : AI.list[who].name; $0.settings.aiBase = base.trimmingCharacters(in: .whitespacesAndNewlines); $0.settings.aiModel = model }
        dismiss()
    }
}
