import SwiftUI
import BackgroundTasks

// MARK: - 6.33 AI 排饭
//
// AI 只管挑吃什么（真菜名、为什么这样配），热量、蛋白、钱由引擎核对（core/aiday.js），对不上就只改分量。
// 两条路，有哪条走哪条：
// 1. 饭票自带 AI：发到自己的小服务器（server/ai-lite.mjs），密钥在服务器上，不在安装包里。
// 2. 自己的密钥：直接发给你在「AI 设置」里选的那一家。
// 都没有、没网、AI 出错：用引擎自己的排法，不会没饭看。

enum AIHost {
    /// 饭票自带 AI 的网址。服务器放好以后填在这里，别人下载就能直接用
    static let builtIn = ""
    static let key = "fp.aiHost"

    static var url: String {
        if let v = LaunchArgs.value("-fpAIHost") { return v }
        let s = UserDefaults.standard.string(forKey: key) ?? ""
        return s.isEmpty ? builtIn : s
    }

    static func normalize(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return "" }
        if !t.lowercased().hasPrefix("http") { t = "https://" + t }
        while t.hasSuffix("/") { t.removeLast() }
        return t
    }

    /// 只用来数「这台手机今天排了几次」的随机编号，和你是谁没有关系
    static var device: String {
        if let s = UserDefaults.standard.string(forKey: "fp.aiDevice") { return s }
        let s = UUID().uuidString.lowercased()
        UserDefaults.standard.set(s, forKey: "fp.aiDevice")
        return s
    }

    /// 看看服务器在不在、密钥填了没有。没问题返回 nil
    static func check(_ base: String) async -> String? {
        guard let u = URL(string: base + "/v1/health") else { return "网址不对" }
        do {
            let (d, _) = try await URLSession.shared.data(for: URLRequest(url: u, timeoutInterval: 12))
            guard let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], j["ready"] != nil else { return "这个网址不是饭票的服务器" }
            return (j["ready"] as? Bool) == true ? nil : "服务器连上了，但还没填 AI 密钥"
        } catch { return "连不上：\(error.localizedDescription)" }
    }
}

struct AIInputVM: Decodable, Sendable {
    struct Msg: Decodable, Sendable { var role: String; var content: String }
    var ok: Bool
    var error: String
    var body: String
    var messages: [Msg]
}

struct AIApplyVM: Decodable, Sendable {
    var S: String
    var ok: Bool
    var fix: String
    var said: [String]?
    var v: HomeVM?
}

struct AINeedVM: Decodable, Sendable { var need: Bool; var ai: Bool }

struct AISaysVM: Codable, Sendable, Hashable {
    struct Say: Codable, Sendable, Hashable { var t: String; var d: String }
    struct Food: Codable, Sendable, Hashable, Identifiable { var id: String; var n: String }
    var says: [Say]
    var likes: [Food]
    var dislikes: [Food]
    var none: [Food]
}

@MainActor @Observable
final class AIPlanner {
    static let shared = AIPlanner()
    static let taskID = "com.fanpiao.ai.tomorrow"

    /// 正在排哪一天（yyyy-MM-dd）
    var busy: String?
    var error: String?
    /// 每排好一次加 1：明天那一条、钱的那一页跟着刷新
    var rev = 0
    var left: Int?
    @ObservationIgnored fileprivate var tried: [String: Date] = [:]

    enum Source: Equatable { case host(String), own(AIEndpoint), none }

    static func source(_ m: AppModel) -> Source {
        if LaunchArgs.has("-fpAIDemo") { return .host("demo") }
        let h = AIHost.url
        if !h.isEmpty { return .host(h) }
        if let t = m.aiInfo()?.text, !t.key.isEmpty, !t.base.isEmpty, !t.model.isEmpty { return .own(t) }
        return .none
    }

    // ---------- 发出去、拿回来 ----------

    /// 返回 AI 排的那份（JSON 文字）
    static func fetch(_ src: Source, _ input: AIInputVM) async throws -> String {
        switch src {
        case .none: throw AIClient.Failure(message: "还没连上 AI")
        case .host("demo"):
            try? await Task.sleep(for: .milliseconds(LaunchArgs.has("-fpAIBusy") ? 60_000 : 300))
            return demo
        case .host(let base):
            guard let u = URL(string: base + "/v1/plan") else { throw AIClient.Failure(message: "服务器网址不对") }
            var r = URLRequest(url: u, timeoutInterval: 60)
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = Data("{\"device\":\"\(AIHost.device)\",\"payload\":\(input.body)}".utf8)
            let d: Data
            do { (d, _) = try await URLSession.shared.data(for: r) } catch { throw AIClient.Failure(message: "连不上 AI，检查一下网络") }
            guard let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { throw AIClient.Failure(message: "服务器回的看不懂") }
            if let e = j["error"] as? String { throw AIClient.Failure(message: e) }
            guard let p = j["plan"], let pd = try? JSONSerialization.data(withJSONObject: p) else { throw AIClient.Failure(message: "服务器回的看不懂") }
            if let n = j["left"] as? Int { shared.left = n }
            return String(decoding: pd, as: UTF8.self)
        case .own(let ep):
            guard let u = URL(string: ep.base.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/chat/completions") else { throw AIClient.Failure(message: L.aiBadBase) }
            var body: [String: Any] = ["model": ep.model, "messages": input.messages.map { ["role": $0.role, "content": $0.content] },
                                       "temperature": 1.0, "max_tokens": 2000, "response_format": ["type": "json_object"]]
            // DeepSeek 新模型默认先「思考」：又慢又贵，排饭用不上
            if ep.base.contains("deepseek") { body["thinking"] = ["type": "disabled"] }
            func post(_ b: [String: Any]) async throws -> (Data, Int) {
                var r = URLRequest(url: u, timeoutInterval: 60)
                r.httpMethod = "POST"
                r.setValue("application/json", forHTTPHeaderField: "Content-Type")
                r.setValue("Bearer " + ep.key, forHTTPHeaderField: "Authorization")
                r.httpBody = try JSONSerialization.data(withJSONObject: b)
                do { let (d, resp) = try await URLSession.shared.data(for: r); return (d, (resp as? HTTPURLResponse)?.statusCode ?? 0) }
                catch { throw AIClient.Failure(message: L.aiNetwork) }
            }
            var (d, code) = try await post(body)
            // 有的模型不认 response_format，去掉再试一次
            if code == 400 { body["response_format"] = nil; (d, code) = try await post(body) }
            switch code {
            case 200..<300: break
            case 401, 403: throw AIClient.Failure(message: L.aiBadKey)
            case 402: throw AIClient.Failure(message: "AI 账户没钱了，去充一点")
            case 400, 404: throw AIClient.Failure(message: L.aiBadModel)
            case 429: throw AIClient.Failure(message: L.aiBusy)
            default: throw AIClient.Failure(message: L.aiFailed(code))
            }
            guard let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
                  let msg = (j["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any], let t = msg["content"] as? String,
                  let a = t.firstIndex(of: "{"), let z = t.lastIndex(of: "}"), a < z else { throw AIClient.Failure(message: L.aiBadReply) }
            if let use = j["usage"] as? [String: Any] { AIUse.add(use["prompt_tokens"] as? Int ?? 0, use["completion_tokens"] as? Int ?? 0, deepseek: ep.model.contains("deepseek-flash")) }
            let s = String(t[a...z])
            guard (try? JSONSerialization.jsonObject(with: Data(s.utf8))) != nil else { throw AIClient.Failure(message: L.aiBadReply) }
            return s
        }
    }

    // ---------- 每晚自动排：手机在后台时，系统会找空闲的时候叫醒饭票一下 ----------

    static func schedule() {
        let cal = Calendar.current, now = Date()
        var at = cal.date(bySettingHour: 20, minute: 30, second: 0, of: now) ?? now
        if at < now { at = cal.date(byAdding: .day, value: 1, to: at) ?? now }
        let r = BGAppRefreshTaskRequest(identifier: taskID)
        r.earliestBeginDate = at
        try? BGTaskScheduler.shared.submit(r)
    }

    /// 截图用：假装 AI 回了这一份
    static let demo = """
    {"meals":{"b":{"t":"牛奶燕麦配香蕉","why":"热水一冲就好，赶课也来得及","items":[{"id":"oats","q":2},{"id":"milk","q":1},{"id":"banana","q":1}]},
    "l":{"t":"清蒸鱼配番茄炒蛋","why":"昨天吃了鸡腿，今天换成鱼，不辣也不油","items":[{"id":"c_rice","q":1.5},{"id":"c_qingzhengyu","q":1,"alt":"c_baiqie"},{"id":"c_fanqiedan","q":0.5,"alt":"c_zhengdan"},{"id":"c_xiaobaicai","q":1,"alt":"c_shengcai"}]},
    "s":{"t":"苹果加一小包坚果","why":"下午饿了垫一下，拿了就能吃","items":[{"id":"apple","q":1},{"id":"nuts","q":1}]},
    "d":{"t":"鸡胸西兰花盖饭","why":"把今天的蛋白补齐，一锅就能做好","items":[{"id":"rice","q":2},{"id":"chicken","q":1.5},{"id":"broccoli","q":1}]}},
    "tip":"中午吃鱼，晚上补鸡胸，钱刚好够","heard":"好，午饭换成清淡的清蒸鱼，晚上还是鸡胸。","remember":["不吃香菜"]}
    """
}

/// 用自己密钥时：这个月排了几次、大概花了多少
@MainActor
enum AIUse {
    private static var month: String { String(AppModel.today.prefix(7)) }
    static func add(_ i: Int, _ o: Int, deepseek: Bool) {
        let d = UserDefaults.standard
        if d.string(forKey: "fp.aiUseMonth") != month { d.set(month, forKey: "fp.aiUseMonth"); d.set(0, forKey: "fp.aiUseN"); d.set(0.0, forKey: "fp.aiUseY") }
        d.set(d.integer(forKey: "fp.aiUseN") + 1, forKey: "fp.aiUseN")
        guard deepseek else { return }
        // DeepSeek 官网 2026 年 12 月的价：每百万 token 输入 1 元、输出 4 元；工作日 9–12 点、14–18 点翻倍
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let c = cal.dateComponents([.weekday, .hour], from: Date()), h = c.hour ?? 0
        let peak = (2...6).contains(c.weekday ?? 1) && ((9..<12).contains(h) || (14..<18).contains(h))
        let y = (Double(i) * 1 + Double(o) * 4) / 1_000_000 * (peak ? 2 : 1)
        d.set(d.double(forKey: "fp.aiUseY") + y, forKey: "fp.aiUseY")
    }
    static var text: String? {
        let d = UserDefaults.standard
        guard d.string(forKey: "fp.aiUseMonth") == month, d.integer(forKey: "fp.aiUseN") > 0 else { return nil }
        let y = d.double(forKey: "fp.aiUseY")
        return "这个月用了 \(d.integer(forKey: "fp.aiUseN")) 次" + (y > 0 ? String(format: "，大约 ¥%.2f", max(0.01, y)) : "")
    }
}

// MARK: - 排一天

extension AppModel {
    static var tomorrow: String { date(offset: 1) }
    var aiReady: Bool { AIPlanner.source(self) != .none }

    /// 某一天的安排（AI 页看明天用）
    func dayView(_ d: String) async -> HomeVM? {
        guard hasProfile, let r = try? await engine.call("home", [.raw(state), .str(d)], as: StateAndHome.self) else { return nil }
        adoptFast(r.S)
        return r.v
    }

    /// 让 AI 排这一天还没吃的几顿。ask 是用户说的话，again = 换一份。成功返回 true
    @discardableResult
    func aiPlan(_ d: String, ask: String = "", again: Bool = false) async -> Bool {
        let P = AIPlanner.shared, src = AIPlanner.source(self)
        guard hasProfile, src != .none, P.busy == nil else { return false }
        withAnimation(Motion.quick) { P.busy = d; P.error = nil }
        defer { withAnimation(Motion.quick) { P.busy = nil } }
        var fix = ""
        do {
            for n in 0..<2 {
                let o: [String: Any] = ["ask": ask, "again": again, "fix": fix]
                let oj = String(decoding: (try? JSONSerialization.data(withJSONObject: o)) ?? Data("{}".utf8), as: UTF8.self)
                let input = try await engine.call("aiInput", [.raw(state), .str(d), .raw(oj)], as: AIInputVM.self)
                guard input.ok else { P.error = input.error == "没有要排的餐" ? "这一天的饭都吃完了，不用排了" : input.error; return false }
                let raw = try await AIPlanner.fetch(src, input)
                // 等 AI 的时候可能又记了一顿：用现在的数据来放
                let ao: [String: Any] = ["ask": ask, "last": n == 1]
                let aj = String(decoding: (try? JSONSerialization.data(withJSONObject: ao)) ?? Data("{}".utf8), as: UTF8.self)
                let r = try await engine.call("aiApply", [.raw(state), .str(d), .raw(raw), .raw(aj)], as: AIApplyVM.self)
                if r.ok || n == 1 {
                    adoptFast(r.S)
                    if let v = r.v { await aiShow(v, d) }
                    P.rev += 1
                    if !r.ok { P.error = "AI 这次没排好，先用饭票自己的排法" }
                    return r.ok
                }
                fix = r.fix
            }
        } catch { P.error = (error as? LocalizedError)?.errorDescription ?? "AI 出错了，等会儿再试" }
        return false
    }

    /// 换到首页上（今天、而且首页正看着今天的时候）
    private func aiShow(_ v: HomeVM, _ d: String) async {
        guard d == day else { return }
        await loadNow()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { home = v }
        if d == Self.today { PushPlan.sync(v) }
    }

    /// 自动排：晚上 8 点以后排明天；昨晚没打开过、今天还没有 AI 排的，打开时补上今天
    func aiAuto() async {
        guard hasProfile, AIPlanner.shared.busy == nil, aiReady else { return }
        let h = hour < 4 ? hour + 24 : hour
        let d = h >= 20 ? Self.tomorrow : Self.today
        // 失败了半小时内不再自动试
        if let t = AIPlanner.shared.tried[d], Date().timeIntervalSince(t) < 1800 { return }
        guard let n = try? await engine.call("aiNeed", [.raw(state), .str(d)], as: AINeedVM.self), n.need else { return }
        AIPlanner.shared.tried[d] = Date()
        await aiPlan(d)
    }

    func noDish(_ d: String, _ slot: String, _ i: Int) async -> HomeVM? {
        struct R: Decodable, Sendable { var S: String; var to: String?; var from: String?; var v: HomeVM }
        guard let r = try? await engine.call("noDish", [.raw(state), .str(d), .str(slot), .num(Double(i))], as: R.self) else { return nil }
        adoptFast(r.S)
        await aiShow(r.v, d)
        AIPlanner.shared.rev += 1
        if let a = r.from, let b = r.to, !b.isEmpty { say("\(a) 换成了 \(b)，以后不再排 \(a)") }
        return r.v
    }
    func aiSays() async -> AISaysVM? { try? await engine.call("says", [.raw(state)], as: AISaysVM.self) }
    func aiDelSay(_ i: Int) async { if let r = try? await engine.call("delSay", [.raw(state), .num(Double(i))], as: StateOnly.self) { adoptFast(r.S) } }
    func aiForget(_ id: String) async { if let r = try? await engine.call("forget", [.raw(state), .str(id)], as: StateOnly.self) { adoptFast(r.S) } }
}

// MARK: - 首页：AI 正在排的那一条

struct AIBusyStrip: View {
    @State private var P = AIPlanner.shared
    var body: some View {
        if let d = P.busy {
            HStack(spacing: 10) {
                ProgressView().tint(Warm.amber)
                Text(d == AppModel.today ? "AI 正在排今天剩下的饭…" : "AI 正在排明天的饭…").font(.system(size: 14, weight: .heavy)).foregroundStyle(Warm.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).frame(height: 48)
            .glassCard(cornerRadius: 24)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
}

// MARK: - 跟 AI 说一句

struct AISayBar: View {
    var hint = "想吃什么、不吃什么，直接说"
    let send: (String) -> Void
    @State private var text = ""
    @FocusState private var focus: Bool
    var body: some View {
        HStack(spacing: 10) {
            TextField(hint, text: $text, axis: .vertical).lineLimit(1...3)
                .font(.system(size: 16)).foregroundStyle(Warm.ink)
                .focused($focus).submitLabel(.send)
                .onChange(of: text) { _, t in if t.hasSuffix("\n") { text = String(t.dropLast()); go() } }
            Button(action: go) {
                Image(systemName: "arrow.up").font(.system(size: 16, weight: .heavy)).foregroundStyle(Warm.onAmber)
                    .frame(width: 36, height: 36).background(Circle().fill(clean.isEmpty ? Warm.amber.opacity(0.35) : Warm.amber))
            }
            .buttonStyle(.press(0.9)).disabled(clean.isEmpty)
            .accessibilityLabel("发给 AI")
        }
        .padding(.leading, 16).padding(.trailing, 7).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 25, style: .continuous).fill(Warm.card))
        .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous).strokeBorder(Warm.line, lineWidth: 1))
    }
    private var clean: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private func go() { let t = clean; guard !t.isEmpty else { return }; text = ""; focus = false; send(String(t.prefix(200))) }
}

// MARK: - AI 排饭这一页

struct AIPlanSheet: View {
    @Environment(AppModel.self) private var model
    @State private var P = AIPlanner.shared
    @State private var tomorrow = true
    @State private var v: HomeVM?
    @State private var mem: AISaysVM?
    @State private var ready = false
    @State private var linking = false

    private var d: String { tomorrow ? AppModel.tomorrow : AppModel.today }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if ready || LaunchArgs.has("-fpAIDemo") { plan } else { AIConnect(done: { ready = true; Task { await run() } }) }
                }
                .padding(16).padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(WarmBG())
            .navigationTitle("AI 排饭").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { DoneButton() } }
        }
        .environment(\.warmUI, true)
        .tint(Warm.amber)
        .preferredColorScheme(.dark)
        .task {
            ready = model.aiReady
            tomorrow = LaunchArgs.has("-fpAIToday") ? false : (model.hour >= 19.5 || model.hour < 4 || LaunchArgs.has("-fpAITomorrow"))
            await load()
            // 还没让 AI 排过这一天：打开就排
            if ready, v?.ai == nil, P.busy == nil { await run() }
        }
        .onChange(of: tomorrow) { _, _ in Task { await load(); if ready, v?.ai == nil, P.busy == nil, P.error == nil { await run() } } }
        .onChange(of: P.rev) { _, _ in Task { await load() } }
    }

    private func load() async {
        let x = await model.dayView(d), m = await model.aiSays()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { v = x; mem = m }
    }
    private func run(ask: String = "", again: Bool = false) async { await model.aiPlan(d, ask: ask, again: again); await load() }

    // ---------- 排好的 ----------

    @ViewBuilder private var plan: some View {
        Picker("哪一天", selection: $tomorrow) { Text("今天").tag(false); Text("明天").tag(true) }.pickerStyle(.segmented)
        AISayBar { t in Task { await run(ask: t) } }.disabled(P.busy != nil)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["清淡一点", "想吃辣的", "再省一点", "多吃点蛋白", "不想自己做饭"], id: \.self) { t in
                    Button { Task { await run(ask: t) } } label: { chip(t) }.buttonStyle(.press(0.95))
                }
                Button { Task { await run(again: true) } } label: { chip("换一份", icon: "arrow.triangle.2.circlepath") }.buttonStyle(.press(0.95))
            }
        }
        .scrollClipDisabled().disabled(P.busy != nil).opacity(P.busy == nil ? 1 : 0.5)
        AIBusyStrip()
        if let e = P.error {
            Label(e, systemImage: "exclamationmark.circle.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(Warm.ink2)
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 18)
        }
        if let v {
            if let a = v.ai, !a.ask.isEmpty, !a.heard.isEmpty { heard(a) }
            if let a = v.ai, !a.tip.isEmpty { Text(a.tip).font(.system(size: 20, weight: .heavy)).foregroundStyle(Warm.ink).padding(.top, 2) }
            sums(v)
            ForEach(v.meals.filter { !$0.items.isEmpty && !$0.skip }) { m in mealCard(m) }
            if v.ai == nil && P.busy == nil {
                Text("这份是饭票自己排的。").font(.system(size: 13)).foregroundStyle(Warm.ink3)
            }
        }
        memory
        AIStatusCard(open: { linking = true })
            .sheet(isPresented: $linking) {
                NavigationStack {
                    ScrollView { VStack(alignment: .leading, spacing: 14) { AIConnect(done: { ready = model.aiReady; linking = false }) }.padding(16) }
                        .background(WarmBG()).navigationTitle("连接 AI").navigationBarTitleDisplayMode(.inline)
                        .toolbar { ToolbarItem(placement: .topBarTrailing) { DoneButton() } }
                }
                .environment(\.warmUI, true).tint(Warm.amber).preferredColorScheme(.dark)
            }
    }

    private func chip(_ t: String, icon: String? = nil) -> some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon).font(.system(size: 12, weight: .bold)) }
            Text(t).font(.system(size: 14, weight: .bold))
        }
        .foregroundStyle(Warm.ink).padding(.horizontal, 14).frame(height: 38)
        .background(Capsule().fill(Warm.card)).overlay(Capsule().strokeBorder(Warm.line, lineWidth: 1))
    }

    private func heard(_ a: AIDayVM) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("你说：\(a.ask)").font(.system(size: 13)).foregroundStyle(Warm.ink3)
            Text(a.heard).font(.system(size: 16, weight: .bold)).foregroundStyle(Warm.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
    }

    private func sums(_ v: HomeVM) -> some View {
        HStack(spacing: 14) {
            Text("¥\(Fmt.yuan(v.planned.cost))").foregroundStyle(Warm.money)
            Text("\(Fmt.n(v.planned.kcal)) 千卡").foregroundStyle(Warm.ink2)
            Text("蛋白 \(Fmt.n(v.planned.p)) / \(Fmt.n(v.T.protein))g").foregroundStyle(Warm.ink2)
        }
        .font(.system(size: 14, weight: .bold, design: .rounded)).monospacedDigit()
    }

    private func mealCard(_ m: Meal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(m.name).font(.system(size: 13, weight: .bold)).foregroundStyle(Warm.amber)
                if let t = PF.mode(m.mode) { Text(t).font(.system(size: 13)).foregroundStyle(Warm.ink3) }
                Spacer(minLength: 6)
                Text("¥\(Fmt.yuan(m.sum.cost)) · 蛋白 \(Fmt.n(m.sum.p))g").font(.system(size: 13, design: .rounded)).foregroundStyle(Warm.ink2).monospacedDigit()
            }
            if let t = m.title, !t.isEmpty { Text(t).font(.system(size: 19, weight: .heavy)).foregroundStyle(Warm.ink) }
            if let w = m.why, !w.isEmpty { Text(w).font(.system(size: 14)).foregroundStyle(Warm.ink2).fixedSize(horizontal: false, vertical: true) }
            ForEach(m.items, id: \.rowID) { it in line(it, m) }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
    }

    private func line(_ it: MealItem, _ m: Meal) -> some View {
        HStack(spacing: 10) {
            FoodIcon(id: it.id, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(it.n).font(.system(size: 15.5, weight: .bold)).foregroundStyle(it.done ? Warm.ink3 : Warm.ink).lineLimit(1)
                    if it.add == true { Text("饭票补的").font(.system(size: 11, weight: .bold)).foregroundStyle(Warm.ink3) }
                }
                if let a = it.alt { Text("没有就换 \(a)").font(.system(size: 12)).foregroundStyle(Warm.ink3) }
            }
            Spacer(minLength: 6)
            Text(it.done ? "吃了" : PF.amount(it).0).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Warm.ink2)
            if it.dish == true {
                Menu {
                    Button("食堂没有这个，换一样") { Task { if let n = await model.noDish(d, m.slot, it.i) { withAnimation(Motion.quick) { v = n }; mem = await model.aiSays() } } }
                } label: { Image(systemName: "ellipsis").font(.system(size: 14, weight: .bold)).foregroundStyle(Warm.ink3).frame(width: 30, height: 36).contentShape(Rectangle()) }
                .accessibilityLabel("\(it.n) 的更多操作")
            }
        }
    }

    // ---------- 它记住的 ----------

    @ViewBuilder private var memory: some View {
        if let mem, !(mem.says.isEmpty && mem.likes.isEmpty && mem.dislikes.isEmpty && mem.none.isEmpty) {
            VStack(alignment: .leading, spacing: 12) {
                Text("它记住的").font(.system(size: 17, weight: .heavy)).foregroundStyle(Warm.ink)
                ForEach(Array(mem.says.enumerated()), id: \.element) { i, s in
                    HStack {
                        Text(s.t).font(.system(size: 15)).foregroundStyle(Warm.ink)
                        Spacer()
                        Button { Task { await model.aiDelSay(i); self.mem = await model.aiSays() } } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Warm.ink3).frame(width: 36, height: 30).contentShape(Rectangle()) }
                            .accessibilityLabel("忘掉 \(s.t)")
                    }
                }
                foods("常吃", mem.likes); foods("总换掉", mem.dislikes); foods("食堂没有", mem.none)
                Text("点一下菜名就忘掉它，以后照常排。").font(.system(size: 12.5)).foregroundStyle(Warm.ink3)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
        }
    }

    @ViewBuilder private func foods(_ t: String, _ a: [AISaysVM.Food]) -> some View {
        if !a.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Warm.ink3)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(a) { f in
                            Button { Task { await model.aiForget(f.id); mem = await model.aiSays() } } label: {
                                Text(f.n).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Warm.ink2).padding(.horizontal, 12).frame(height: 32)
                                    .overlay(Capsule().strokeBorder(Warm.line, lineWidth: 1))
                            }
                            .buttonStyle(.press(0.95))
                        }
                    }
                }
            }
        }
    }
}

private struct DoneButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { Button("完成") { dismiss() } }
}

// MARK: - 连接 AI

private struct AIStatusCard: View {
    @Environment(AppModel.self) private var model
    let open: () -> Void
    var body: some View {
        let src = AIPlanner.source(model)
        Button(action: open) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    switch src {
                    case .host: Text("用的是饭票自带 AI").font(.system(size: 15, weight: .bold)); sub(AIPlanner.shared.left.map { "今天还能排 \($0) 次" } ?? "每天晚上 8 点以后自动排好明天的饭")
                    case .own: Text("用的是你自己的密钥").font(.system(size: 15, weight: .bold)); sub(AIUse.text ?? "每天晚上 8 点以后自动排好明天的饭")
                    case .none: Text("还没连上 AI").font(.system(size: 15, weight: .bold)); sub("点这里连接")
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Warm.ink3)
            }
            .foregroundStyle(Warm.ink).padding(16).glassCard(cornerRadius: 22, interactive: true)
        }
        .buttonStyle(.press(0.98))
    }
    private func sub(_ t: String) -> some View { Text(t).font(.system(size: 13)).foregroundStyle(Warm.ink3) }
}

struct AIConnect: View {
    @Environment(AppModel.self) private var model
    let done: () -> Void
    @State private var url = UserDefaults.standard.string(forKey: AIHost.key) ?? ""
    @State private var busy = false
    @State private var err: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("让 AI 每天晚上排好明天的饭").font(.system(size: 24, weight: .heavy)).foregroundStyle(Warm.ink)
            Text("它会看你还能花多少钱、最近吃了什么、柜子里有什么，写出真的菜名。热量、蛋白和钱由饭票再核对一遍。").font(.system(size: 15)).foregroundStyle(Warm.ink2).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 10) {
                Text("饭票自带 AI").font(.system(size: 16, weight: .heavy)).foregroundStyle(Warm.ink)
                Text("填你自己放好的服务器网址。").font(.system(size: 13.5)).foregroundStyle(Warm.ink2)
                TextField("https://…", text: $url).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .font(.system(size: 15, design: .monospaced)).foregroundStyle(Warm.ink)
                    .padding(.horizontal, 14).frame(height: 46).background(Capsule().fill(Color.black.opacity(0.35))).overlay(Capsule().strokeBorder(Warm.line, lineWidth: 1))
                if let err { Label(err, systemImage: "exclamationmark.circle.fill").font(.system(size: 13.5)).foregroundStyle(Warm.ink2) }
                Button { connect() } label: {
                    HStack(spacing: 8) { if busy { ProgressView().tint(.black) }; Text(busy ? "正在连接" : url.isEmpty && UserDefaults.standard.string(forKey: AIHost.key) != nil ? "不用服务器了" : "连接") }
                        .font(.system(size: 16, weight: .heavy)).foregroundStyle(Warm.onAmber).frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Warm.amber))
                }
                .buttonStyle(.press(0.97)).disabled(busy || (url.isEmpty && UserDefaults.standard.string(forKey: AIHost.key) == nil))
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            Button { model.route = .aiSettings } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("先用我自己的密钥").font(.system(size: 16, weight: .heavy)).foregroundStyle(Warm.ink)
                        Text("在 DeepSeek 这类网站拿一个密钥填进来，马上能用").font(.system(size: 13.5)).foregroundStyle(Warm.ink2)
                    }
                    Spacer(); Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Warm.ink3)
                }
                .padding(16).glassCard(cornerRadius: 24, interactive: true)
            }
            .buttonStyle(.press(0.98))
            Text("只发排饭要用的东西：目标、能花的钱、最近吃了什么、你说的口味。不发身高、体重、年龄和名字。").font(.system(size: 13)).foregroundStyle(Warm.ink3).fixedSize(horizontal: false, vertical: true)
        }
    }
    private func connect() {
        let u = AIHost.normalize(url); err = nil
        if u.isEmpty { UserDefaults.standard.removeObject(forKey: AIHost.key); done(); return }
        busy = true
        Task { @MainActor in
            let e = await AIHost.check(u); busy = false
            if let e { err = e } else { UserDefaults.standard.set(u, forKey: AIHost.key); url = u; UINotificationFeedbackGenerator().notificationOccurred(.success); done() }
        }
    }
}
