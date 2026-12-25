import SwiftUI
import Security

// 连你自己的 AI（用你自己的密钥）。每家一把，只存在手机的钥匙串里，只发给那一家。
enum Vault {
    private static func q(_ id: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.shanggang.app", kSecAttrAccount as String: id] }
    private static func read(_ id: String) -> String {
        var a = q(id); a[kSecReturnData as String] = true
        var r: AnyObject?
        guard SecItemCopyMatching(a as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return "" }
        return String(data: d, encoding: .utf8) ?? ""
    }
    // 1.8 以前只有一把，叫 ai
    static func get(_ id: String, old: Bool = false) -> String { let k = read("ai-" + id); return k.isEmpty && old ? read("ai") : k }
    @discardableResult static func set(_ s: String, _ id: String) -> Bool {
        SecItemDelete(q("ai-" + id) as CFDictionary)
        guard !s.isEmpty else { return true }
        var a = q("ai-" + id); a[kSecValueData as String] = Data(s.utf8); a[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(a as CFDictionary, nil) == errSecSuccess
    }
    static func drop(_ id: String, old: Bool) { SecItemDelete(q("ai-" + id) as CFDictionary); if old { SecItemDelete(q("ai") as CFDictionary) } }
}
struct AIError: LocalizedError { var text: String; var bad = false; var errorDescription: String? { text } }      // bad：密钥不对

enum AI {
    private static func call(_ l: AILink, _ path: String, key: String, body: [String: Any]?, wait: Double = 90) async throws -> Data {
        let b = l.base.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let u = URL(string: b + path), u.scheme == "https" else { throw AIError(text: "地址不对，要用 https:// 开头") }
        var r = URLRequest(url: u, timeoutInterval: wait)
        if l.claude == true { r.setValue(key, forHTTPHeaderField: "x-api-key"); r.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version") } else { r.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        if let body { r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try JSONSerialization.data(withJSONObject: body) }
        let d: Data, p: URLResponse
        do { (d, p) = try await URLSession.shared.data(for: r) } catch { throw AIError(text: AIWho.of(l.id)?.far == true ? "连不上\(l.name)。它在国内要能上外网才连得上。" : "连不上\(l.name)，看看网络") }
        switch (p as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200..<300: return d
        case 401: throw AIError(text: "密钥不对，重新复制一次", bad: true)
        case 402: throw AIError(text: "这个账号没钱了，要去它的网站充值")
        case 403: throw AIError(text: AIWho.of(l.id)?.far == true ? "\(l.name)不让用。可能是密钥不对，也可能是它不给你现在的地区用。" : "\(l.name)不让用。可能是密钥不对，或者这个模型还没开通。")
        case 404: throw AIError(text: "它说没有「\(l.model.isEmpty ? "这个地址" : l.model)」。换一个模型，或者先去它的网站开通。")
        case 429: throw AIError(text: "问得太快，或者额度用完了，等一会儿再试")
        case let c: throw AIError(text: "它回了一个错误（\(c)）")
        }
    }
    static func models(_ l: AILink, key: String) async throws -> [String] {
        let m = AITalk.models(try await call(l, "/models" + (l.claude == true ? "?limit=100" : ""), key: key, body: nil, wait: 25))
        guard !m.isEmpty else { throw AIError(text: "它没说有哪些模型") }
        return m
    }
    static func send(_ l: AILink, key: String, _ text: String, jpeg: Data? = nil, wait: Double = 120) async throws -> String {
        let d = try await call(l, l.claude == true ? "/messages" : "/chat/completions", key: key, body: AITalk.body(l, text, jpeg: jpeg?.base64EncodedString()), wait: wait)
        guard let t = AITalk.read(d, claude: l.claude == true) else { throw AIError(text: "\(l.name)没回内容，再试一次") }
        return t
    }
    static func key(_ l: AILink, _ s: Settings) -> String { Vault.get(l.id, old: s.ais == nil) }
    // 1.8 以前连的那一家：密钥搬到它自己名下
    @MainActor static func move(_ store: Store) {
        let s = store.data.settings; guard s.ais == nil, let l = s.links.first else { return }
        let k = Vault.get(l.id, old: true); if !k.isEmpty { Vault.set(k, l.id) }
        store.change { $0.settings.ais = [l]; $0.settings.aiName = ""; $0.settings.aiBase = ""; $0.settings.aiModel = "" }
    }
    private static func use(_ s: Settings, _ j: AIJob) throws -> (AILink, String) {
        guard let l = s.link(j) else { throw AIError(text: "还没连 AI") }
        let k = key(l, s); guard !k.isEmpty else { throw AIError(text: "\(l.name)的密钥不见了，去「连 AI」里再贴一次", bad: true) }
        return (l, k)
    }
    static func ask(_ s: Settings, _ text: String, _ j: AIJob = .plan) async throws -> String { let (l, k) = try use(s, j); return try await send(l, key: k, text) }
    // 看图：不是每个模型都会看
    static func look(_ s: Settings, _ text: String, jpeg: Data) async throws -> String {
        let (l, k) = try use(s, .look)
        do { return try await send(l, key: k, text, jpeg: jpeg) } catch let e as AIError where e.text.contains("（4") { throw AIError(text: "\(l.model) 可能不会看图。去「连 AI」里，把「看照片」交给别家。") }
    }
    static func ready(_ s: Settings, _ j: AIJob = .plan) -> Bool { s.link(j).map { !key($0, s).isEmpty } ?? false }
    static func name(_ s: Settings, _ j: AIJob = .plan) -> String { s.link(j)?.name ?? "AI" }
}

// 拿去问别的 AI：复制一段话 → 打开它 → 把回答粘贴回来
struct OutsideSteps: View {
    var prompt: String
    var got: (String) -> Void
    @State private var copied = false
    @State private var say = ""
    @Environment(\.openURL) private var open
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            step(1, "复制这段话") { BigButton(title: copied ? "复制好了" : "复制", main: !copied, height: 52) { UIPasteboard.general.string = prompt; withAnimation(.snappy) { copied = true } } }
            step(2, "打开一个 AI，粘贴，发送") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) { ForEach(AIBriefPage.sites, id: \.0) { n, u in
                    Button { if let l = URL(string: u) { open(l) } } label: { Text(n).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press())
                } }
            }
            step(3, "把它的回答整段复制，回到这里") { BigButton(title: "粘贴回答", main: copied, height: 52) { let t = UIPasteboard.general.string ?? ""; if t.isEmpty { say = "剪贴板是空的，先去复制它的回答" } else if t == prompt { say = "这还是刚才那段话，先去复制它的回答" } else { say = ""; got(t) } } }
            if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4).padding(.top, 10) }
        }
    }
    private func step<V: View>(_ n: Int, _ t: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) { HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(n)").font(.num(28)); Text(t).font(.system(size: 18, weight: .bold)) }; c() }.padding(.bottom, 24)
    }
}

struct AIPlanPage: View {
    var outside = false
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
    @State private var steps = false
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: "ai", lift: 14, ratio: 4 / 3, stops: [stop(0.15, 0), stop(0, 0.14), stop(1, 0.41)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 178)
                    if let d = draft { result(d) } else if steps { outsideSteps } else { ask }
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
                } else if steps { BigButton(title: "回去改选项", main: false) { withAnimation(.snappy) { steps = false; trouble = "" } }
                } else if busy { BigButton(title: "不等了", main: false) { job?.cancel(); busy = false } }
                else { BigButton(title: outside ? "做成一段话" : "排好给我看", action: make) }
            }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 12).background(Color.ink.ignoresSafeArea())
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(330)
        .onAppear { ai = AI.ready(store.data.settings); if avoid == nil { avoid = store.data.avoid }; if ProcessInfo.processInfo.arguments.contains("aidone") { avoid = .knee; draft = rules() } }.onDisappear { job?.cancel() }
    }
    private var prompt: String { AIPlan.prompt(days: days, goal: goal, avoid: avoid, words: String(words.prefix(200)), sessions: store.data.sessions, all: store.exercises.filter { !$0.custom }, now: store.clock()) }
    private var outsideSteps: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("拿去问一下").font(.hei(42)).kerning(-0.5).padding(.bottom, 24)
            OutsideSteps(prompt: prompt) { t in
                do { let d = try AIPlan.read(t, days: days, avoid: avoid, all: store.exercises); trouble = ""; withAnimation(.snappy) { draft = d } }
                catch { trouble = ((error as? AIPlan.Bad)?.why ?? "看不懂它的回答") + "。让它按要求重新回一次，再粘贴。" }
            }
            if !trouble.isEmpty { Text(trouble).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4) }
        }
    }
    private var ask: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(outside ? "用豆包或 ChatGPT 排" : "AI 帮你排一周").font(.hei(42)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.7).padding(.bottom, 26)
            group("一周能练几天") { ForEach(3..<7, id: \.self) { n in box("\(n) 天", days == n) { days = n } } }
            group("最想练哪里") { ForEach(Engine.Goal.allCases, id: \.self) { g in box(g.rawValue, goal == g) { goal = g } } }
            group("哪里不舒服，要避开") { box("没有", avoid == nil) { avoid = nil }; ForEach(Joint.allCases, id: \.self) { j in box(j.rawValue, avoid == j) { avoid = j } } }
            if ai || outside {
                TextField("还有什么想说的（可以不写）", text: $words, axis: .vertical).font(.system(size: 17)).lineLimit(1...3).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
            } else {
                Button { nav.path.append(.ai) } label: { Text("还没连 AI，先按固定的规则来排。\n想让真的 AI 排，点这里连一个。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).multilineTextAlignment(.leading).frame(minHeight: 48) }
            }
            if busy { HStack(spacing: 10) { ProgressView(); Text("\(AI.name(store.data.settings)) 正在排，大约半分钟").font(.system(size: 16)) }.padding(.top, 18) }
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
        if outside { withAnimation(.snappy) { steps = true }; return }
        guard ai else { withAnimation(.snappy) { draft = rules() }; return }
        busy = true
        let s = store.data.settings, p = prompt, n = days, j = avoid, all = store.exercises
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

// 连 AI：连好的、谁干什么、再连一家、不想弄密钥
struct AISetupPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let s = store.data.settings, ls = s.links, left = AIWho.all.filter { w in !ls.contains { $0.id == w.id } }
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("连 AI").font(.hei(42)).padding(.top, 6)
                    Text("用你自己的密钥，可以同时连好几家。密钥只存在这台手机里，只发给那一家。用多少钱由那一家收。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 8).padding(.bottom, 22)
                    if !ls.isEmpty {
                        head("连好的")
                        ForEach(ls) { l in link(l.name, l.model, dot: AI.key(l, s).isEmpty && !arg("-sgDemo") ? "密钥不见了" : nil) { nav.path.append(.aiLink(l.id)) } }
                        head("谁干什么").padding(.top, 26)
                        ForEach(AIJob.allCases, id: \.self) { j in
                            Menu { ForEach(ls) { l in Button { store.change { var m = $0.settings.aiJobs ?? [:]; m[j.rawValue] = l.id; $0.settings.aiJobs = m } } label: { if s.link(j)?.id == l.id { Label(l.name, systemImage: "checkmark") } else { Text(l.name) } } } } label: {
                                HStack { Text(j.name).font(.system(size: 17)); Spacer(); Text(AI.name(s, j)).font(.system(size: 17, weight: .bold)); Image(systemName: "chevron.up.chevron.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 56).contentShape(Rectangle())
                            }.accessibilityLabel("\(j.name)，现在是\(AI.name(s, j))"); Hair()
                        }
                        Text("看照片要用会看图的模型。它说看不了，就在这里交给别家，或者进去换一个模型。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(4).padding(.top, 10)
                    }
                    head(ls.isEmpty ? "国内能直接用的" : "再连一家").padding(.top, ls.isEmpty ? 0 : 30)
                    ForEach(left.filter { !$0.far }) { w in link(w.name, "") { nav.path.append(.aiLink(w.id)) } }
                    head("要能上外网的").padding(.top, 26)
                    ForEach(left.filter(\.far)) { w in link(w.name, "") { nav.path.append(.aiLink(w.id)) } }
                    head("别的").padding(.top, 26)
                    link("自己填地址", "说话方式和 ChatGPT 一样的都能连") { nav.path.append(.aiLink("own-\(UUID().uuidString.prefix(4))")) }
                    link("不想弄密钥", "把训练记录整理成一段话，拿去别的 AI 问") { nav.path.append(.aiBrief) }
                }.padding(.bottom, 40)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
    private func head(_ t: String) -> some View { Text(t).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.mute).padding(.bottom, 2).accessibilityAddTraits(.isHeader) }
    private func link(_ t: String, _ d: String, dot: String? = nil, _ f: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: f) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 18, weight: .bold)); if !d.isEmpty { Text(d).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1) } }
                    Spacer(minLength: 6); if let dot { Text(dot).font(.system(size: 14)).foregroundStyle(Color.tired) }; Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute)
                }.frame(minHeight: d.isEmpty ? 56 : 66).contentShape(Rectangle())
            }.buttonStyle(Press())
            Hair()
        }
    }
}

// 连一家：去拿密钥 → 贴进来 → 连一下 → 试一句
struct AILinkPage: View {
    var id: String
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var open
    @State private var name = ""
    @State private var base = ""
    @State private var key = ""
    @State private var model = ""
    @State private var models: [String] = []
    @State private var busy = false
    @State private var trying = false
    @State private var say = ""
    @State private var heard = ""
    @State private var more = false
    @State private var remove = false
    private var who: AIWho? { AIWho.of(id) }
    private var mine: AILink? { store.data.settings.links.first { $0.id == id } }
    private var now: AILink { AILink(id: id, name: name.isEmpty ? "AI" : name, base: base.trimmingCharacters(in: .whitespacesAndNewlines), model: model.trimmingCharacters(in: .whitespacesAndNewlines), claude: who?.claude == true ? true : nil) }
    private var code: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(who?.name ?? "自己填地址").font(.hei(42)).padding(.top, 6)
                    if who?.far == true { Text("在国内要能上外网才连得上。").font(.system(size: 16)).foregroundStyle(Color.tired).padding(.top, 8) }
                    if let w = who {
                        step(1, "去它的网站拿一把密钥") {
                            Text(w.how).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5)
                            BigButton(title: "打开\(w.name)的网站", main: false, height: 52) { if let u = URL(string: w.home) { open(u) } }
                        }
                    } else {
                        step(1, "名字和地址") {
                            field { TextField("名字，随便起", text: $name) }
                            field { TextField("地址，https:// 开头", text: $base).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled() }
                        }
                    }
                    step(2, "复制密钥，贴到这里") {
                        HStack(spacing: 10) {
                            field { SecureField("密钥", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled() }
                            PasteButton(payloadType: String.self) { x in if let t = x.first { Task { @MainActor in key = t.trimmingCharacters(in: .whitespacesAndNewlines) } } }.labelStyle(.titleOnly).tint(Color(hex: 0x3A4047)).buttonBorderShape(.capsule)
                        }
                        BigButton(title: busy ? "正在连" : "连一下", main: model.isEmpty, height: 54, action: link).disabled(busy || code.isEmpty || base.isEmpty).opacity(code.isEmpty || base.isEmpty ? 0.4 : 1)
                        if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4) }
                    }
                    if !model.isEmpty || !models.isEmpty {
                        step(3, "用哪个模型") {
                            field { TextField("模型名字", text: $model).textInputAutocapitalization(.never).autocorrectionDisabled() }
                            let xs = more ? models : Array(AIWho.chat(models).prefix(5))
                            VStack(spacing: 0) { ForEach(xs, id: \.self) { m in
                                Button { model = m; heard = "" } label: { HStack { Text(m).font(.system(size: 16)).lineLimit(1).truncationMode(.middle); Spacer(); if m == model { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)) } }.frame(height: 46).contentShape(Rectangle()) }.buttonStyle(Press()); Hair()
                            } }
                            if models.count > xs.count { Button("看全部 \(models.count) 个") { withAnimation(.snappy) { more = true } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(height: 40) }
                        }
                        step(4, "试一句") {
                            BigButton(title: trying ? "等它回" : "问它：你能帮我排训练吗", main: false, height: 52, action: test).disabled(trying || model.isEmpty || code.isEmpty)
                            if !heard.isEmpty { Text(heard).font(.system(size: 17)).lineSpacing(6).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18)) }
                        }
                    }
                    if who != nil { DisclosureGroup("换地址") { field { TextField("地址", text: $base).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled() }.padding(.top, 8) }.font(.system(size: 16)).tint(Color.mute).foregroundStyle(Color.mute).padding(.top, 26) }
                    if mine != nil { Button("断开，密钥也删掉") { remove = true }.font(.system(size: 16)).foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 56).padding(.top, 14) }
                }.padding(.bottom, 40)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            if !model.isEmpty, !code.isEmpty { BigButton(title: mine == nil ? "连好了，用它" : "存下来") { save() }.padding(.bottom, 12) }
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
            .onAppear { if base.isEmpty { let l = mine; name = l?.name ?? who?.name ?? ""; base = l?.base ?? who?.base ?? ""; model = l?.model ?? ""; if let l { key = AI.key(l, store.data.settings) } } }
            .confirmationDialog("断开\(name)？", isPresented: $remove, titleVisibility: .visible) { Button("断开", role: .destructive) { drop() } }
    }
    private func step<V: View>(_ n: Int, _ t: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 12) { HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(n)").font(.num(28)); Text(t).font(.system(size: 18, weight: .bold)) }; c() }.padding(.top, 28)
    }
    private func field<V: View>(@ViewBuilder _ c: () -> V) -> some View { c().font(.system(size: 17)).padding(.horizontal, 16).frame(height: 52).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }
    private func link() {
        busy = true; say = ""; heard = ""; let l = now, k = code
        Task { @MainActor in
            do {
                let m = try await AI.models(l, key: k); models = m
                if model.isEmpty || !m.contains(model) { model = who?.best(m) ?? AIWho.chat(m).first ?? "" }
                say = ""
            } catch let e as AIError where !e.bad && !e.text.hasPrefix("连不上") && who != nil { models = who?.tips ?? []; if model.isEmpty { model = models.first ?? "" }; say = "它没说有哪些模型，先给你几个常用的。下面试一句，能回就行。" }
            catch { say = error.localizedDescription }
            busy = false
        }
    }
    private func test() {
        trying = true; heard = ""; let l = now, k = code, t0 = Date()
        Task { @MainActor in
            do { let t = try await AI.send(l, key: k, "用一句很短的中文回答：你能帮我排健身训练吗？", wait: 60); heard = "\(String(t.prefix(160)))\n用了 \(Engine.num((Date().timeIntervalSince(t0) * 10).rounded() / 10)) 秒" } catch { heard = error.localizedDescription }
            trying = false
        }
    }
    private func save() {
        guard Vault.set(code, id) else { say = "密钥存不进手机的钥匙串，可能是签名的问题"; return }
        let l = now; AI.move(store); store.change { d in var a = d.settings.links; if let i = a.firstIndex(where: { $0.id == l.id }) { a[i] = l } else { a.append(l) }; d.settings.ais = a }
        dismiss()
    }
    private func drop() {
        AI.move(store); Vault.drop(id, old: true)
        store.change { d in d.settings.ais = d.settings.links.filter { $0.id != id }; d.settings.aiJobs = d.settings.aiJobs?.filter { $0.value != id } }
        dismiss()
    }
}

// 不连密钥也能问：训练记录整理成一段话
struct AIBriefPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.openURL) private var open
    @State private var ask = ""
    @State private var copied = false
    static let sites: [(String, String)] = [("豆包", "https://www.doubao.com/chat/"), ("DeepSeek", "https://chat.deepseek.com/"), ("Kimi", "https://www.kimi.com/"), ("千问", "https://www.qianwen.com/"), ("元宝", "https://yuanbao.tencent.com/"), ("ChatGPT", "https://chatgpt.com/"), ("Claude", "https://claude.ai/"), ("Gemini", "https://gemini.google.com/")]
    var body: some View {
        let t = AITalk.brief(store.data, all: Dictionary(store.exercises.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }), ask: ask, now: store.clock())
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("拿去别的 AI 问").font(.hei(38)).padding(.top, 6)
                    Text("最近四周练了什么，整理成一段话。不用密钥，也不花钱。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 8).padding(.bottom, 20)
                    TextField("想问什么？比如：我卧推为什么一直不涨", text: $ask, axis: .vertical).font(.system(size: 17)).lineLimit(2...4).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)).onChange(of: ask) { _, _ in copied = false }
                    Text(t).font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(4).lineLimit(9).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14)).padding(.top, 12)
                    HStack(spacing: 10) {
                        BigButton(title: copied ? "复制好了" : "复制这段话", main: !copied, height: 54) { UIPasteboard.general.string = t; withAnimation(.snappy) { copied = true } }
                        ShareLink(item: t) { Image(systemName: "square.and.arrow.up").font(.system(size: 20, weight: .semibold)).frame(width: 60, height: 54).background(Color.slate, in: Capsule()) }.accessibilityLabel("发到别的 App")
                    }.padding(.top, 14)
                    Text("然后打开一个，粘贴，发送").font(.system(size: 18, weight: .bold)).padding(.top, 28).padding(.bottom, 12)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) { ForEach(Self.sites, id: \.0) { n, u in
                        Button { if let l = URL(string: u) { open(l) } } label: { Text(n).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press())
                    } }
                    Hair().padding(.top, 28)
                    Button { nav.path.append(.askWeek) } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text("让它帮你排一周").font(.system(size: 17, weight: .bold)); Text("把它的回答粘贴回来，直接变成课表").font(.system(size: 14)).foregroundStyle(Color.mute) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 70).contentShape(Rectangle()) }.buttonStyle(Press())
                }.padding(.bottom, 40)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
}

// 让 AI 做一套训练
struct AIOnePage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var words = ""
    @State private var busy = false
    @State private var steps = false
    @State private var say = ""
    @State private var got: Template?
    @State private var job: Task<Void, Never>?
    private var ai: Bool { AI.ready(store.data.settings) }
    private var prompt: String { AIPlan.onePrompt(String(words.prefix(200)), avoid: store.data.avoid, all: store.exercises) }
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: "arm", stops: [stop(0.3, 0), stop(0, 0.14), stop(1, 0.44)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 210)
                    if let t = got {
                        Text(t.name).font(.hei(48)).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(t.items.count) 个动作，大约 \(Engine.minutes(t.items, store.ex)) 分钟").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.bottom, 10)
                        ForEach(t.items) { i in if let e = store.ex(i.ex) { ItemRow(e: e, i: i, kg: store.kg(e.id)) } }
                    } else {
                        Text(steps ? "拿去问一下" : "让 AI 做一套").font(.hei(42)).kerning(-0.5).padding(.bottom, 18)
                        if steps { OutsideSteps(prompt: prompt) { read($0) } } else {
                            Text("想练什么").font(.system(size: 18, weight: .bold)).padding(.bottom, 10)
                            TextField("比如：半小时，练肩，只有哑铃", text: $words, axis: .vertical).font(.system(size: 17)).lineLimit(2...4).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
                            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(["半小时", "只有哑铃", "不用器械", "练肩", "练背", "练臀", "今天很累，轻一点"], id: \.self) { w in Chip(title: w, on: words.contains(w)) { if words.contains(w) { words = words.replacingOccurrences(of: "，" + w, with: "").replacingOccurrences(of: w, with: "") } else { words += (words.isEmpty ? "" : "，") + w } } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24).padding(.top, 12)
                            if busy { HStack(spacing: 10) { ProgressView(); Text("\(AI.name(store.data.settings)) 正在想").font(.system(size: 16)) }.padding(.top, 18) }
                        }
                    }
                    if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4).padding(.top, 14) }
                }.padding(.horizontal, 24).padding(.bottom, 30)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let t = got { HStack(spacing: 12) { BigButton(title: "再来一个", main: false) { got = nil }.frame(maxWidth: 140); BigButton(title: "加进我的训练") { let id = store.add(t); nav.path.removeLast(); nav.path.append(.template(id)) } } }
                else if steps { BigButton(title: "回去改要求", main: false) { steps = false; say = "" } }
                else if busy { BigButton(title: "不等了", main: false) { job?.cancel(); busy = false } }
                else {
                    if ai { BigButton(title: "让 \(AI.name(store.data.settings)) 做", action: make) }
                    BigButton(title: "用豆包或 ChatGPT 做", main: !ai) { say = ""; steps = true }
                    if !ai { Button("连一个自己的 AI，就不用来回复制") { nav.path.append(.ai) }.font(.system(size: 15)).foregroundStyle(Color.mute).frame(height: 36) }
                }
            }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 12).background(Color.ink.ignoresSafeArea())
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(330).onDisappear { job?.cancel() }
    }
    private func read(_ t: String) {
        do { let x = try AIPlan.readOne(t, avoid: store.data.avoid, all: store.exercises); say = ""; withAnimation(.snappy) { got = x; steps = false } }
        catch { say = ((error as? AIPlan.Bad)?.why ?? "看不懂它的回答") + "，再试一次。" }
    }
    private func make() {
        busy = true; say = ""
        let s = store.data.settings, p = prompt
        job = Task { @MainActor in
            do { let t = try await AI.ask(s, p); if !Task.isCancelled { read(t) } } catch { if !Task.isCancelled { say = error.localizedDescription } }
            busy = false
        }
    }
}
