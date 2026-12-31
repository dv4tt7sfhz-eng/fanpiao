import SwiftUI

// MARK: - 6.38 AI 连接的页面
//
// 我的 → AI 连接：连着谁、它们最近做了什么、能做什么。
// 点「连接 AI」是一整页：后面是食堂那张照片慢慢往前推，前面每家一张磨砂卡片左右滑，点一下就把文件发过去。

private func clockText(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = Calendar.current.isDateInToday(d) ? "HH:mm" : "M月d日"
    return f.string(from: d)
}
private func ago(_ d: Date) -> String {
    let s = Int(Date().timeIntervalSince(d))
    if s < 60 { return "刚刚" }
    if s < 3600 { return "\(s / 60) 分钟前" }
    if s < 86400 { return "\(s / 3600) 小时前" }
    return "\(s / 86400) 天前"
}

/// 每家一块小铜牌，上面一个字
private struct AIBadge: View {
    let app: AIApp
    var size: CGFloat = 38
    var body: some View {
        Text(app.mark).font(.system(size: size * 0.46, weight: .black)).foregroundStyle(Warm.onAmber)
            .frame(width: size, height: size)
            .background { Image("m_brass").resizable().scaledToFill() }
            .clipShape(RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).strokeBorder(.white.opacity(0.28), lineWidth: 0.8))
            .accessibilityHidden(true)
    }
}

/// 整行宽的主按钮
private struct WideButton: View {
    let title: String
    var icon: String? = nil
    var main = true
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 15, weight: .bold)) }
                Text(title).font(.system(size: 17, weight: .bold))
            }
            .foregroundStyle(main ? Warm.onAmber : Color.white)
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(main ? AnyShapeStyle(Warm.amber) : AnyShapeStyle(Color.white.opacity(0.1)), in: Capsule())
        }
        .buttonStyle(.press)
    }
}

struct AICloudSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var add: AIApp?
    @State private var cut: AIApp?
    @State private var say: String?
    private var ai: AICloud { AICloud.shared }

    var body: some View {
        SheetFrame(title: "AI 连接") { AICloudBody(add: $add, cut: $cut) }
            .fullScreenCover(item: $add) { AICloudConnect(first: $0) }
            .task {
                if LaunchArgs.has("-fpLinkCards") { add = AIApp(rawValue: LaunchArgs.value("-fpLinkCards") ?? "") ?? .claude }
                await ai.sync(model)
            }
            .confirmationDialog("断开以后，发给它的文件和地址就都没用了。", isPresented: Binding(get: { cut != nil }, set: { if !$0 { cut = nil } }), titleVisibility: .visible, presenting: cut) { a in
                Button("断开\(a.name)", role: .destructive) {
                    Task { do { try await ai.drop(a) } catch { say = "没断开：\(error.localizedDescription)" } }
                }
            }
            .alert(say ?? "", isPresented: Binding(get: { say != nil }, set: { if !$0 { say = nil } })) { Button("知道了", role: .cancel) {} }
    }
}

private struct AICloudBody: View {
    @Binding var add: AIApp?
    @Binding var cut: AIApp?
    @Environment(\.warmUI) private var warm
    @Environment(\.openURL) private var openURL
    private var ai: AICloud { AICloud.shared }
    private var C: WarmInk { WarmInk(on: warm) }

    private var title: String { ai.linked.isEmpty ? "还没连 AI" : "连着 \(ai.linked.count) 个 AI" }
    private var sub: String {
        if ai.linked.isEmpty { return "连上以后，跟它说「我中午吃了黄焖鸡」，它就帮你记进来。也能让它排饭、改设置。" }
        if let e = ai.log.first { return "最近一次 \(ago(e.at))" }
        return "连着，还没用过"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 30, weight: .black)).foregroundStyle(C.ink)
            Text(sub).font(.system(size: 15)).foregroundStyle(C.ink2).lineSpacing(4).padding(.top, 6)
            VStack(spacing: 0) { ForEach(ai.linked) { l in row(l) } }.padding(.top, ai.linked.isEmpty ? 0 : 12)
            WideButton(title: ai.linked.isEmpty ? "连接 AI" : "连接更多 AI", icon: "link") { add = .claude }.padding(.top, 16)
        }
        .padding(18).padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 26)
        .padding(.top, 40)

        if let t = ai.trouble, !ai.linked.isEmpty {
            Text("现在没连上服务器：\(t)。AI 记的东西会等着，连上再写进来。").font(.system(size: 14)).foregroundStyle(C.ink2).lineSpacing(4).padding(.horizontal, 4)
        }

        HStack(alignment: .firstTextBaseline) {
            Text("最近动态").font(.system(size: 19, weight: .heavy)).foregroundStyle(C.ink)
            Spacer()
            if !ai.log.isEmpty { NavigationLink { AICloudLog() } label: { Text("全部").font(.system(size: 15, weight: .bold)).foregroundStyle(warm ? Warm.amber : PS.red).frame(height: 36) } }
        }
        .padding(.horizontal, 4).padding(.top, 10)
        if ai.log.isEmpty {
            Text("AI 看了什么、改了什么，都会记在这里，都能撤回。").font(.system(size: 15)).foregroundStyle(C.ink2).padding(.horizontal, 4)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(ai.log.prefix(5).enumerated()), id: \.element.id) { k, e in
                    if k > 0 { Rectangle().fill(C.line).frame(height: 1).padding(.leading, 42) }
                    AILogRow(e: e)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 4).glassCard(cornerRadius: 22)
        }

        VStack(spacing: 0) {
            NavigationLink { AICloudRules() } label: { door("gearshape.fill", "它能做什么", rules) }
            Rectangle().fill(C.line).frame(height: 1).padding(.leading, 46)
            NavigationLink { AICloudHelp() } label: { door("questionmark.circle.fill", "连不上怎么办", "") }
        }
        .buttonStyle(.press).padding(.horizontal, 14).glassCard(cornerRadius: 22).padding(.top, 8)
    }
    private var rules: String { let n = AICan.allCases.filter(\.on).count; return n == AICan.allCases.count ? "都开着" : n == 0 ? "都关了" : "开了 \(n) 样" }

    private func door(_ icon: String, _ t: String, _ s: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(warm ? Warm.amber : PS.red).frame(width: 32)
            Text(t).font(.system(size: 17, weight: .bold)).foregroundStyle(C.ink)
            Spacer()
            Text(s).font(.system(size: 14)).foregroundStyle(C.ink2)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(C.ink3)
        }
        .frame(height: 58).contentShape(Rectangle())
    }
    private func row(_ l: AILinked) -> some View {
        HStack(spacing: 12) {
            AIBadge(app: l.app)
            VStack(alignment: .leading, spacing: 2) {
                Text(l.app.name).font(.system(size: 17, weight: .bold)).foregroundStyle(C.ink)
                Text(ai.log.first { $0.app == l.app }.map(\.what) ?? (l.used == nil ? "还没用过" : "连着")).font(.system(size: 13)).foregroundStyle(C.ink2).lineLimit(1)
            }
            Spacer(minLength: 6)
            Menu {
                Button("打开\(l.app.name)") { if let u = URL(string: l.app.site) { openURL(u) } }
                Button("再发一次文件") { add = l.app }
                Button("断开", role: .destructive) { cut = l.app }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 16, weight: .bold)).foregroundStyle(C.ink).frame(width: 46, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("\(l.app.name) 更多")
        }
        .frame(height: 62)
    }
}

/// 一条记录，写过的能撤回
private struct AILogRow: View {
    let e: AIEvent
    var full = false
    @Environment(AppModel.self) private var model
    @Environment(\.warmUI) private var warm
    @State private var no = false
    @State private var busy = false
    var body: some View {
        let C = WarmInk(on: warm)
        HStack(alignment: .top, spacing: 12) {
            AIBadge(app: e.app, size: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(e.app.name) \(e.what)").font(.system(size: 15.5, weight: e.wrote ? .bold : .regular)).foregroundStyle(e.wrote ? C.ink : C.ink2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Text(clockText(e.at))
                    if let t = e.note { Text(t).fixedSize(horizontal: false, vertical: true) }
                }
                .font(.system(size: 13)).foregroundStyle(C.ink3)
            }
            Spacer(minLength: 6)
            if e.canUndo {
                Button { busy = true; Task { if !(await AICloud.shared.undo(e, model)) { no = true }; busy = false } } label: {
                    Text("撤回").font(.system(size: 14, weight: .bold)).foregroundStyle(C.ink).padding(.horizontal, 14).frame(height: 34)
                        .background(Color.white.opacity(0.1), in: Capsule()).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.press).disabled(busy).opacity(busy ? 0.4 : 1).padding(.vertical, -7)
            }
        }
        .padding(.vertical, 12)
        .alert("撤不回来", isPresented: $no) { Button("知道了", role: .cancel) {} } message: { Text("这一样后来又改过了。撤回的话，会把新的也盖掉。") }
    }
}

/// 里面那几页共用的底
private struct AISub<V: View>: View {
    let title: String
    @ViewBuilder var content: V
    var body: some View {
        let warm = Warm.tex
        ScrollView {
            VStack(alignment: .leading, spacing: 14) { content }
                .padding(16).padding(.bottom, 40).frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.warmUI, warm).environment(\.warmTex, warm ? "tx_leather" : nil)
        }
        .scrollIndicators(.hidden)
        .background { if warm { WarmBG() } else { PageBG() } }
        .navigationTitle(title).navigationBarTitleDisplayMode(.large)
    }
}

struct AICloudLog: View {
    var body: some View {
        AISub(title: "记录") {
            let log = AICloud.shared.log
            if log.isEmpty { Text("还没有。AI 看了什么、改了什么，都会记在这里。").font(.system(size: 16)).foregroundStyle(Warm.ink2) }
            else {
                LazyVStack(spacing: 0) { ForEach(log) { e in AILogRow(e: e, full: true); Rectangle().fill(Warm.line).frame(height: 1).padding(.leading, 42) } }
                    .padding(.horizontal, 14).glassCard(cornerRadius: 22)
            }
        }
    }
}

struct AICloudRules: View {
    @Environment(AppModel.self) private var model
    @State private var sure = false
    @State private var say: String?
    @State private var bump = 0
    var body: some View {
        AISub(title: "它能做什么") {
            VStack(spacing: 0) {
                ForEach(AICan.allCases) { c in
                    if c != .food { Rectangle().fill(Warm.line).frame(height: 1) }
                    Toggle(isOn: Binding(get: { _ = bump; return c.on }, set: { v in UserDefaults.standard.set(v, forKey: c.key); bump += 1; Task { await AICloud.shared.sync(model) } })) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(c.name).font(.system(size: 17, weight: .bold)).foregroundStyle(Warm.ink)
                            Text(c.sub).font(.system(size: 14)).foregroundStyle(Warm.ink2)
                        }
                    }
                    .tint(Warm.amber).frame(minHeight: 68)
                }
            }
            .padding(.horizontal, 16).glassCard(cornerRadius: 22)
            Text("连上以后，开着的会传到服务器，AI 要用的时候从那里拿。关掉就从服务器上去掉。\nApple 健康里的运动和体重记录、「这几天」、你填的 AI 密钥都不会传；今天该吃多少会传，里面可能算进了你的运动。\n清空数据、恢复备份这种事它做不了。它写的每一样都能撤回。最后一家断开以后，服务器上的就删掉，备份三天后也清掉。")
                .font(.system(size: 14)).foregroundStyle(Warm.ink2).lineSpacing(5).padding(.horizontal, 4)
            if !AICloud.shared.linked.isEmpty { WideButton(title: "全部断开，删掉服务器上的", main: false) { sure = true }.padding(.top, 8) }
        }
        .confirmationDialog("连着的 AI 都会断开，服务器上的数据删光。手机里的不动。", isPresented: $sure, titleVisibility: .visible) {
            Button("断开并删掉", role: .destructive) {
                Task { do { try await AICloud.shared.erase(); say = "删掉了。备份里的三天后也会清掉" } catch { say = "没删掉：\(error.localizedDescription)" } }
            }
        }
        .alert(say ?? "", isPresented: Binding(get: { say != nil }, set: { if !$0 { say = nil } })) { Button("知道了", role: .cancel) {} }
    }
}

struct AICloudHelp: View {
    /// 从连接页打开的时候，下面多一个「Claude 用连接器连」
    var link: (() -> Void)? = nil
    private static let items: [(String, String)] = [
        ("它说只能看文件", "那个模式不能联网运行代码。换一个能写代码、能运行的模式，再把文件发一次。实在没有，就只能让它看着数据回答，记不了。"),
        ("它说记好了，饭票里没有", "打开饭票等十几秒，看看「最近动态」。还没有的话，问它「结果里有没有 ✅」。没有就是没写进去。"),
        ("Claude 说连不上", "地址要整条复制，最后那一串是钥匙。在饭票里断开、再连一次，会换一条新地址，Claude 里的旧地址也要换掉。"),
        ("上杠也连了，会不会乱", "不会。饭票和上杠是两份文件、两个地址，断开一个不影响另一个。"),
        ("文件或者地址发错人了", "马上在「AI 连接」页把那一家断开，旧的立刻没用。"),
        ("它看不到我的体重", "「看身体」一开始是关着的，在「它能做什么」里打开就行。"),
    ]
    var body: some View {
        AISub(title: "连不上") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.items.enumerated()), id: \.offset) { k, x in
                    if k > 0 { Rectangle().fill(Warm.line).frame(height: 1) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(x.0).font(.system(size: 17, weight: .bold)).foregroundStyle(Warm.ink)
                        Text(x.1).font(.system(size: 15)).foregroundStyle(Warm.ink2).lineSpacing(5)
                    }
                    .padding(.vertical, 14)
                }
            }
            .padding(.horizontal, 16).glassCard(cornerRadius: 22)
            if let link { WideButton(title: "Claude 用连接器连", main: false, tap: link).padding(.top, 8) }
        }
    }
}

// MARK: - 连接页

/// 后面那张照片：很慢地往食堂窗口推过去，再退回来
private struct PushIn: View {
    @State private var near = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Color.black.overlay {
            Image("ph_welcome").resizable().scaledToFill()
                // 人要落在卡片上面那一截：照片放大一点、从右下角往外长
                .scaleEffect(near ? 1.52 : 1.3, anchor: UnitPoint(x: 0.8, y: 1))
        }
        .clipped()
        .onAppear { if !still { withAnimation(.easeInOut(duration: 16).repeatForever(autoreverses: true)) { near = true } } }
    }
}

struct AICloudConnect: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var at: AIApp?
    @State private var say: String?
    @State private var sheet: Page?
    @State private var busy: Want?
    @State private var file: Out?
    @State private var steps = false
    @State private var copied = false
    private let first: AIApp
    init(first: AIApp = .claude) { self.first = first; _at = State(initialValue: first) }
    enum How { case link, file, short }
    struct Want: Equatable { var app: AIApp; var how: How }
    struct Out: Identifiable { var url: URL; var id: String { url.path } }
    enum Page: String, Identifiable { case log, rules, help; var id: String { rawValue } }

    var body: some View {
        GeometryReader { g in
            let h = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom, small = h < 750
            let cardW = min(290, g.size.width - 80), cardH: CGFloat = small ? 268 : 306
            ZStack {
                PushIn().ignoresSafeArea().accessibilityHidden(true)
                // 上下压暗，字压在照片上也看得清
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0.6), .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: h * 0.14)
                    Spacer()
                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.8)], startPoint: .top, endPoint: .bottom).frame(height: h * 0.3)
                }
                .ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 0) {
                    top
                    Spacer(minLength: 0)
                    pill
                    ScrollViewReader { r in
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) { ForEach(AIApp.allCases) { a in card(a, cardW, cardH).id(a) } }.scrollTargetLayout()
                    }
                    // 一打开就滑到点的那一家
                    .onAppear { let a = first; DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { r.scrollTo(a, anchor: .center); at = a } }
                    .scrollTargetBehavior(.viewAligned).scrollPosition(id: $at)
                    .contentMargins(.horizontal, (g.size.width - cardW) / 2, for: .scrollContent)
                    .scrollIndicators(.hidden).frame(height: cardH)
                    }
                    dots.padding(.vertical, small ? 10 : 16)
                    Button("连不上？看排查方法") { sheet = .help }.font(.system(size: 14, weight: .semibold)).frame(height: 30)
                    Text("地址和文件里有钥匙和你的数据，只发给你信得过的 AI").font(.system(size: 12)).foregroundStyle(.white.opacity(0.7)).padding(.top, 4)
                }
                .padding(.bottom, small ? 8 : h * 0.05)
            }
            .foregroundStyle(.white)
        }
        .tint(.white).preferredColorScheme(.dark)
        .alert(say ?? "", isPresented: Binding(get: { say != nil }, set: { if !$0 { say = nil } })) { Button("知道了", role: .cancel) {} }
        .sheet(item: $file) { f in AIShareFile(url: f.url).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $steps) { AIClaudeSteps() }
        .sheet(item: $sheet) { p in
            NavigationStack {
                Group {
                    switch p {
                    case .log: AICloudLog()
                    case .rules: AICloudRules()
                    case .help: AICloudHelp(link: { sheet = nil; Task { try? await Task.sleep(for: .milliseconds(500)); tap(Want(app: .claude, how: .link)) } })
                    }
                }
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { sheet = nil } } }
            }
            .tint(Warm.amber).preferredColorScheme(.dark)
        }
        .task {
            // 截图用：直接走一遍「发文件」
            if let p = LaunchArgs.value("-fpLinkPage") { sheet = Page(rawValue: p) }
            if LaunchArgs.has("-fpLinkSend"), let a = at { try? await Task.sleep(for: .seconds(2)); tap(Want(app: a, how: .file)) }
            if LaunchArgs.has("-fpLinkSteps") { try? await Task.sleep(for: .seconds(2)); tap(Want(app: .claude, how: .link)) }
        }
    }

    private var top: some View {
        ZStack {
            Text("AI 连接").font(.system(size: 17, weight: .semibold)).accessibilityAddTraits(.isHeader)
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).frame(width: 44, height: 44).background(.ultraThinMaterial, in: Circle()) }.accessibilityLabel("关掉")
                Spacer()
                HStack(spacing: 0) {
                    Button { sheet = .log } label: { Image(systemName: "clock").frame(width: 44, height: 44) }.accessibilityLabel("记录")
                    Button { sheet = .rules } label: { Image(systemName: "gearshape").frame(width: 44, height: 44) }.accessibilityLabel("它能做什么")
                }
                .font(.system(size: 16, weight: .semibold)).background(.ultraThinMaterial, in: Capsule())
            }
        }
        .padding(.horizontal, 16).frame(height: 48)
    }
    /// 传什么写在按钮上面，点一下能改
    private var pill: some View {
        let up = [AICan.food.on ? "吃喝" : nil, AICan.body.on ? "身体" : nil, AICan.set.on ? "设置" : nil].compactMap { $0 }
        let t = up.isEmpty ? "现在什么都不传，点这里打开" : "\(up.joined(separator: "、"))会传到服务器" + (AICan.body.on ? "" : "，身体没开")
        return Button { sheet = .rules } label: {
            HStack(spacing: 5) { Text(t); Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)) }
                .font(.system(size: 12)).padding(.horizontal, 14).frame(height: 28).background(.ultraThinMaterial, in: Capsule())
                .padding(.vertical, 8).contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }
    private var dots: some View {
        HStack(spacing: 7) { ForEach(AIApp.allCases) { a in Capsule().fill(Color.white.opacity(at == a ? 0.95 : 0.3)).frame(width: at == a ? 18 : 6, height: 6) } }
            .animation(.snappy, value: at).accessibilityHidden(true)
    }
    private func card(_ a: AIApp, _ w: CGFloat, _ h: CGFloat) -> some View {
        let main = Want(app: a, how: .file), two = Want(app: a, how: .short)
        return VStack(spacing: 0) {
            Spacer(minLength: 0)
            AIBadge(app: a, size: 48).padding(.bottom, 10)
            Text(a.name).font(.system(size: 28, weight: .black))
            Text(a.how).font(.system(size: 13)).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).lineSpacing(4).padding(.top, 10).frame(height: 52, alignment: .top)
            Spacer(minLength: 0)
            Button { tap(main) } label: {
                HStack(spacing: 7) {
                    ZStack { if busy == main { ProgressView().tint(Warm.onAmber) } else { Image(systemName: "square.and.arrow.up").font(.system(size: 15, weight: .bold)).offset(y: -1.5) } }.frame(width: 20)
                    Text("连接 \(a.name)，发文件").font(.system(size: 16, weight: .bold))
                }
                .foregroundStyle(Warm.onAmber).frame(maxWidth: .infinity).frame(height: 50).background(Warm.amber, in: Capsule())
            }
            .buttonStyle(.press)
            Button { tap(two) } label: {
                Text(busy == two ? "等一下…" : copied && at == a ? "复制好了，去贴给它" : "发不了文件？复制短的")
                    .underline(!(copied && at == a)).font(.system(size: 14, weight: .medium)).foregroundStyle(.white.opacity(0.8))
                    .frame(maxWidth: .infinity).frame(height: 40).contentShape(Rectangle())
            }
            .buttonStyle(.press).padding(.bottom, -8)
        }
        .padding(18).frame(width: w, height: h)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }

    private func tap(_ w: Want) {
        guard busy == nil else { return }
        guard AICloud.shared.ready else { say = "这个安装包里没有服务器地址，连不了"; return }
        guard model.hasProfile else { say = "先填好身高体重，饭票排好饭再来连"; return }
        busy = w; copied = false
        Task {
            defer { busy = nil }
            do {
                let ai = AICloud.shared
                try await ai.connect(w.app, model)
                switch w.how {
                case .link: steps = true
                case .short:
                    // 里面有钥匙，半小时后剪贴板里自己没
                    UIPasteboard.general.setItems([["public.utf8-plain-text": try await ai.pack(w.app, short: true)]], options: [.expirationDate: Date().addingTimeInterval(1800)])
                    copied = true
                case .file:
                    let t = try await ai.pack(w.app, short: false), dir = AICloud.out.appendingPathComponent(UUID().uuidString)
                    // 上一次的这时候才删：刚关掉分享的时候，那边可能还在读
                    try? FileManager.default.removeItem(at: AICloud.out)
                    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    let u = dir.appendingPathComponent("饭票方案包-\(UUID().uuidString.prefix(8)).txt")
                    try Data(t.utf8).write(to: u); file = Out(url: u)
                }
            } catch { say = error.localizedDescription }
        }
    }
}

private struct AIShareFile: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ v: UIActivityViewController, context: Context) {}
}

/// Claude：地址复制过去，加成连接器
private struct AIClaudeSteps: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var done = false
    var body: some View {
        let u = AICloud.shared.url(.claude) ?? ""
        NavigationStack {
            AISub(title: "加到 Claude") {
                step(1, "复制这个地址", "只给你一个人用。别人拿到就能看、能改你的饭票。")
                Text(u.count > 34 ? "\(u.prefix(24))……\(u.suffix(4))" : u).font(.system(size: 15, design: .monospaced)).foregroundStyle(Warm.ink).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 50).background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                WideButton(title: done ? "复制好了" : "复制地址", icon: done ? "checkmark" : "doc.on.doc") {
                    UIPasteboard.general.setItems([["public.utf8-plain-text": u]], options: [.expirationDate: Date().addingTimeInterval(1800)]); done = true
                }
                .padding(.bottom, 16)
                step(2, "打开 Claude 的连接器页", "用浏览器打开，手机电脑都行。点「添加自定义连接器」，名字写「饭票」，地址贴进去。")
                WideButton(title: "打开 Claude 设置", main: false) { if let x = URL(string: "https://claude.ai/settings/connectors") { openURL(x) } }.padding(.bottom, 16)
                step(3, "回到聊天里试一句", "「看看我今天还差多少蛋白」\n它第一次用会问你行不行，点允许。")
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
        }
        .tint(Warm.amber).preferredColorScheme(.dark)
    }
    private func step(_ n: Int, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(n)").font(.system(size: 17, weight: .heavy)).foregroundStyle(Warm.onAmber).frame(width: 30, height: 30).background(Warm.amber, in: Circle())
            VStack(alignment: .leading, spacing: 5) {
                Text(t).font(.system(size: 19, weight: .bold)).foregroundStyle(Warm.ink)
                Text(d).font(.system(size: 15)).foregroundStyle(Warm.ink2).lineSpacing(5)
            }
        }
    }
}
