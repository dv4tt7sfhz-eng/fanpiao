import SwiftUI
import AVFoundation

// AI 连接。Claude 加一个连接器（MCP）；别家把一份说明文件发过去，它照着里面的办法记和看。

private func ago(_ d: Date, _ now: Date) -> String {
    let s = Int(now.timeIntervalSince(d))
    if s < 60 { return "刚刚" }
    if s < 3600 { return "\(s / 60) 分钟前" }
    if Calendar.current.isDate(d, inSameDayAs: now) { return "\(s / 3600) 小时前" }
    return "\(max(1, Engine.days(d, now))) 天前"
}
private func clockText(_ d: Date, _ now: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = Calendar.current.isDate(d, inSameDayAs: now) ? "HH:mm" : "M月d日"
    return f.string(from: d)
}

// 每家一个小方块，只写一个字，不用别人的标志
struct AIBadge: View {
    var app: AIApp
    var size: CGFloat = 34
    var body: some View {
        Text(app.mark).font(.system(size: size * 0.48, weight: .heavy)).foregroundStyle(Color.ink)
            .frame(width: size, height: size).background(Color.chalk, in: RoundedRectangle(cornerRadius: size * 0.27))
    }
}
private struct Panel<V: View>: View {
    @ViewBuilder var content: V
    var body: some View { VStack(spacing: 0) { content }.padding(.horizontal, 14).grouped(RoundedRectangle(cornerRadius: 20)) }
}
// 动态：一条线串着。改过东西的那条亮，只是看过的暗
private struct Step: View {
    var e: AIEvent, now: Date, last: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 15) {
            Circle().fill(e.wrote ? Color.chalk : Color(hex: 0x59626A)).frame(width: 10, height: 10).padding(.top, 6)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(e.app.name) \(e.what)").font(.system(size: e.wrote ? 16 : 15, weight: e.wrote ? .heavy : .regular)).foregroundStyle(e.wrote ? Color.chalk : Color.mute)
                if let t = e.note { Text(t).font(.system(size: 13)).foregroundStyle(Color.mute) }
            }
            Spacer(minLength: 6)
            Text(clockText(e.at, now)).font(.system(size: 13)).foregroundStyle(Color.mute).padding(.top, 2)
        }.padding(.bottom, 16).background(alignment: .topLeading) { if !last { Rectangle().fill(Color(hex: 0x3A4147)).frame(width: 1.5).padding(.leading, 4.25).padding(.top, 20).padding(.bottom, -3) } }.accessibilityElement(children: .combine)
    }
}
private extension AIEvent {
    var note: String? { !wrote ? nil : undone == true ? "撤回了" : why.map { "没写成：\($0)" } ?? "已经记到上杠" }
}
private struct EventRow: View {
    var e: AIEvent
    var now: Date
    var undo: (() -> Void)?
    var body: some View {
        HStack(spacing: 12) {
            AIBadge(app: e.app, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(e.app.name) \(e.what)").font(.system(size: 15, weight: .medium)).lineLimit(2)
                if let t = e.note { Text(t).font(.system(size: 13)).foregroundStyle(Color.mute) }
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 5) {
                Text(clockText(e.at, now)).font(.system(size: 13)).foregroundStyle(Color.mute)
                if e.canUndo, let undo { Button("撤回", action: undo).font(.system(size: 14, weight: .bold)).padding(.horizontal, 14).frame(height: 32).knob(Capsule()).buttonStyle(Press()) }
            }
        }.padding(.vertical, 8).frame(minHeight: 56)
    }
}
// 右上角：记录、更多
private struct TopPill: View {
    var log: () -> Void
    var rules: () -> Void
    var help: () -> Void
    var brief: (() -> Void)?
    var body: some View {
        HStack(spacing: 0) {
            Button(action: log) { Image(systemName: "clock").frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("记录")
            Menu {
                Button("能读什么、能改什么", action: rules)
                Button("连不上？看排查方法", action: help)
                if let brief { Button("复制一段话去问别的 AI", action: brief) }
            } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("更多")
        }.font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.chalk).knob(Capsule())
    }
}
private struct Bar<L: View, R: View>: View {
    var title: String
    @ViewBuilder var left: L
    @ViewBuilder var right: R
    var body: some View { ZStack { Text(title).font(.system(size: 17, weight: .semibold)).accessibilityAddTraits(.isHeader); HStack { left; Spacer(); right } }.frame(height: 48) }
}

// 第一页：连了几个、连着谁、它们最近做了什么
struct AIPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var add = false
    @Namespace private var grow
    @Environment(\.openURL) private var open
    @State private var cut: AIApp?
    @State private var say: String?
    @State private var first: AIApp = .claude
    var body: some View {
        let d = store.data, now = store.clock()
        VStack(spacing: 0) {
            Bar(title: "AI 连接") { BackButton().padding(.leading, -12) } right: {
                TopPill(log: { nav.path.append(.aiLog) }, rules: { nav.path.append(.aiRules) }, help: { nav.path.append(.aiHelp) }, brief: { nav.path.append(.aiBrief) })
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: 0) {
                        Text(d.linked.isEmpty ? "还没连 AI" : "已连接 \(d.linked.count) 个 AI").font(.hei(30))
                        Text(d.linked.isEmpty ? "连上以后，让它看记录、改模板" : d.aiLog.first.map { "最近一次 \(ago($0.at, now))" } ?? "连着，还没用过").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 5)
                        VStack(spacing: 10) {
                            ForEach(d.linked) { l in
                                HStack(spacing: 12) {
                                    AIBadge(app: l.app)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(l.app.name).font(.system(size: 17, weight: .bold))
                                        Text(d.aiLog.first { $0.app == l.app }.map { $0.what } ?? (l.used == nil ? "还没用过" : "连着")).font(.system(size: 13)).foregroundStyle(Color.mute).lineLimit(1)
                                    }
                                    Spacer(minLength: 6)
                                    Menu {
                                        Button(l.app == .claude ? "打开 Claude" : "打开\(l.app.name)") { if let u = URL(string: l.app.site) { open(u) } }
                                        Button(l.app == .claude ? "再看一遍地址" : "再发一次文件") { first = l.app; add = true }
                                        Button("断开", role: .destructive) { cut = l.app }
                                    } label: { Image(systemName: "ellipsis").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.chalk).frame(width: 46, height: 36).knob(Capsule()) }.accessibilityLabel("\(l.app.name) 更多")
                                }.padding(.horizontal, 12).frame(height: 60).sunk(RoundedRectangle(cornerRadius: 18))
                            }
                        }.padding(.top, 16)
                        BigButton(title: d.linked.isEmpty ? "连接 AI" : "连接更多 AI", height: 54) { first = .claude; add = true }.matchedTransitionSource(id: "add", in: grow) { $0.clipShape(RoundedRectangle(cornerRadius: 27)) }.padding(.top, 14)
                    }.padding(.horizontal, 18).padding(.top, 104).padding(.bottom, 18).frame(maxWidth: .infinity).raised(RoundedRectangle(cornerRadius: 26))
                        .overlay(alignment: .top) { Image("platemark").resizable().scaledToFill().frame(width: 176, height: 176).clipShape(Circle().inset(by: 11)).brightness(0.05).shadow(color: .black.opacity(0.8), radius: 14, y: 14).offset(y: -76).accessibilityHidden(true) }.padding(.top, 74)
                    if let t = AILink.shared.trouble, !d.linked.isEmpty { Text("现在没连上服务器：\(t)。AI 记的东西会等着，连上再写进来。").font(.system(size: 14)).foregroundStyle(Color.soft).lineSpacing(4).padding(.horizontal, 4).padding(.top, 16) }
                    Text("最近动态").font(.system(size: 19, weight: .heavy)).padding(.leading, 4).padding(.top, 26).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
                    if d.aiLog.isEmpty { Text("AI 读了什么、改了什么，都会记在这里。").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.leading, 4) }
                    else {
                        VStack(alignment: .leading, spacing: 0) { ForEach(Array(d.aiLog.prefix(6).enumerated()), id: \.element.id) { k, e in Step(e: e, now: now, last: k == min(6, d.aiLog.count) - 1) } }.padding(.horizontal, 6)
                    }
                    Panel {
                        Button { nav.path.append(.aiRules) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "gearshape").font(.system(size: 17, weight: .semibold)).frame(width: 34)
                                Text("设置").font(.system(size: 17, weight: .medium)); Spacer()
                                Text(rules(d.settings)).font(.system(size: 14)).foregroundStyle(Color.mute)
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute)
                            }.frame(height: 58).contentShape(Rectangle())
                        }.door(.aiRules, 18).buttonStyle(Press())
                    }.padding(.top, 16)
                }.padding(.bottom, 40).padding(.horizontal, 18)
            }.scrollIndicators(.hidden).padding(.horizontal, -18)
        }.padding(.horizontal, 18).foregroundStyle(Color.chalk).background(Floor())
            .fullScreenCover(isPresented: $add) { AIConnect(first: first).navigationTransition(.zoom(sourceID: "add", in: grow)) }
            .onAppear { if arg("aiadd") { add = true } }
            .task { await AILink.shared.sync(store) }
            .confirmationDialog("断开以后，发给它的文件和地址就都没用了。", isPresented: Binding(get: { cut != nil }, set: { if !$0 { cut = nil } }), titleVisibility: .visible, presenting: cut) { a in
                Button("断开\(a.name)", role: .destructive) { Task { do { try await AILink.shared.drop(a, store) } catch { say = "没断开：\(error.localizedDescription)" } } }
            }
            .alert(say ?? "", isPresented: Binding(get: { say != nil }, set: { if !$0 { say = nil } })) { Button("知道了", role: .cancel) {} }
    }
    private func rules(_ s: Settings) -> String { let on = [s.aiRead, s.aiBody, s.aiNote, s.aiWrite].filter { $0 }.count; return on == 4 ? "都开着" : on == 0 ? "都关了" : "开了 \(on) 样" }
}

// 后面的动画：冲进杠铃片走一圈，回来以后光点沿着槽一直跑
struct PlateFilm: UIViewRepresentable {
    static let back = 7.6              // 回到原样的时刻，从这里开始循环
    var still: Double?
    final class V: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var pl: AVPlayerLayer { layer as! AVPlayerLayer }
        var tokens: [NSObjectProtocol] = []
    }
    func makeUIView(context: Context) -> V {
        let v = V(); v.isUserInteractionEnabled = false
        guard let u = Bundle.main.url(forResource: "connect", withExtension: "mp4") else { return v }
        let item = AVPlayerItem(url: u), p = AVPlayer(playerItem: item)
        p.isMuted = true; p.actionAtItemEnd = .pause; p.preventsDisplaySleepDuringVideoPlayback = false
        v.pl.player = p; v.pl.videoGravity = .resizeAspectFill
        let c = NotificationCenter.default, t = CMTime(seconds: Self.back, preferredTimescale: 600)
        v.tokens.append(c.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak p] _ in p?.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero) { _ in p?.play() } })
        v.tokens.append(c.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak p] _ in if still == nil, !UIAccessibility.isReduceMotionEnabled { p?.play() } })
        // 系统里开了“减弱动态效果”：直接停在原样那一帧
        if let still = still ?? (UIAccessibility.isReduceMotionEnabled ? Self.back : nil) { p.seek(to: CMTime(seconds: still, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) } else { p.play() }
        return v
    }
    func updateUIView(_ v: V, context: Context) {}
    static func dismantleUIView(_ v: V, coordinator: ()) { v.tokens.forEach { NotificationCenter.default.removeObserver($0) }; v.pl.player?.pause(); v.pl.player = nil }
}

// 连接页：动画在后面，每家一张磨砂卡片，左右滑
struct AIConnect: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Store.self) private var store
    init(first: AIApp = .claude) { _at = State(initialValue: first) }
    @State private var at: AIApp?
    @State private var say: String?
    @State private var sheet: Page?
    @State private var ask: Want?            // 第一次：先选给它看什么
    @State private var busy: Want?
    @State private var file: Out?
    @State private var steps = false
    @State private var copied = false
    struct Want: Equatable, Identifiable { var app: AIApp; var how: How; enum How { case link, file, short }; var id: String { app.rawValue + "\(how)" } }
    struct Out: Identifiable { var url: URL; var id: String { url.path } }
    enum Page: String, Identifiable { case log, rules, help; var id: String { rawValue } }
    private var still: Double? { let a = ProcessInfo.processInfo.arguments; guard a.contains("-sgDemo"), let i = a.firstIndex(of: "-sgAt"), i + 1 < a.count else { return nil }; return Double(a[i + 1]) }
    var body: some View {
        GeometryReader { g in
            let h = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom, short = h < 750
            ZStack {
                Color.black.ignoresSafeArea()
                PlateFilm(still: still).ignoresSafeArea().accessibilityHidden(true)
                // 上下压暗，字压在动画上也看得清
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0.62), .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: h * 0.14)
                    Spacer()
                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.75)], startPoint: .top, endPoint: .bottom).frame(height: h * 0.24)
                }.ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 0) {
                    Bar(title: "AI 连接") {
                        Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44).knob(Circle()) }.accessibilityLabel("关掉")
                    } right: { TopPill(log: { sheet = .log }, rules: { sheet = .rules }, help: { sheet = .help }, brief: nil) }
                    .padding(.horizontal, 16)
                    Spacer(minLength: 0)
                    Text("能读、能改训练，每一次都有记录").font(.system(size: 12)).padding(.horizontal, 14).frame(height: 26).background(.ultraThinMaterial, in: Capsule()).padding(.bottom, 8)
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) { ForEach(AIApp.allCases) { card($0, short ? 268 : 306).id($0) } }.scrollTargetLayout()
                    }.scrollTargetBehavior(.viewAligned).scrollPosition(id: $at).contentMargins(.horizontal, (g.size.width - min(290, g.size.width - 80)) / 2, for: .scrollContent).scrollIndicators(.hidden).frame(height: short ? 268 : 306)
                    HStack(spacing: 7) { ForEach(AIApp.allCases) { a in Capsule().fill(Color.white.opacity(at == a ? 0.95 : 0.3)).frame(width: at == a ? 18 : 6, height: 6) } }.animation(.snappy, value: at).padding(.vertical, short ? 10 : 16).accessibilityHidden(true)
                    Button("连不上？看排查方法") { sheet = .help }.font(.system(size: 14, weight: .semibold)).frame(height: 30)
                    Text("地址和文件里有钥匙和你的数据，只发给你信得过的 AI").font(.system(size: 12)).foregroundStyle(Color.soft).padding(.top, 4)
                }.padding(.bottom, short ? 8 : h * 0.055)
            }.foregroundStyle(Color.chalk)
        }
        .preferredColorScheme(.dark)
        .alert(say ?? "", isPresented: Binding(get: { say != nil }, set: { if !$0 { say = nil } })) { Button("知道了", role: .cancel) {} }
        .sheet(item: $ask) { w in AIAllow(app: w.app) { ask = nil; go(w) }.presentationDetents([.large]).presentationDragIndicator(.visible) }
        .sheet(item: $file) { f in ShareFile(url: f.url).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $steps) { AIClaudeSteps().presentationDragIndicator(.visible) }
        .sheet(item: $sheet) { p in
            Group { switch p { case .log: AILogPage(); case .rules: AIRulesPage(); case .help: AIHelpPage() } }.presentationDragIndicator(.visible).padding(.top, 8).background(Floor())
        }
    }
    private func card(_ a: AIApp, _ height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            AIBadge(app: a, size: 46).padding(.bottom, 10)
            Text(a.name).font(.hei(28))
            Text(a.how).font(.system(size: 13)).foregroundStyle(Color.soft).multilineTextAlignment(.center).lineSpacing(4).padding(.top, 10).frame(height: 52, alignment: .top)
            Spacer(minLength: 0)
            let main = Want(app: a, how: a == .claude ? .link : .file), two = Want(app: a, how: a == .claude ? .file : .short)
            Button { tap(main) } label: {
                Group { if busy == main { ProgressView().tint(Color.ink) } else { Text(a.button).font(.system(size: 16, weight: .bold)) } }.foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 50).background(Color.chalk, in: Capsule())
            }.buttonStyle(Press()).accessibilityLabel(a.button)
            Button { tap(two) } label: { Text(busy == two ? "等一下…" : a == .claude ? "不想加连接器？发文件" : copied && at == a ? "复制好了，去贴给它" : "发不了文件？复制短的").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft).frame(maxWidth: .infinity).frame(height: 40).contentShape(Rectangle()) }.buttonStyle(Press()).padding(.bottom, -8)
        }
        .padding(18).frame(width: min(290, UIScreen.main.bounds.width - 80), height: height)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30))
        .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 30))
        .overlay(RoundedRectangle(cornerRadius: 30).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }
}

extension AIConnect {
    static let out = FileManager.default.temporaryDirectory.appendingPathComponent("aifile")
    private func tap(_ w: Want) {
        guard busy == nil else { return }
        guard AILink.shared.ready else { say = "这个安装包里没有服务器地址，连不了"; return }
        if store.data.linked.isEmpty { ask = w } else { go(w) }
    }
    private func go(_ w: Want) {
        busy = w; copied = false
        Task {
            defer { busy = nil }
            do {
                try await AILink.shared.connect(w.app, store)
                switch w.how {
                case .link: steps = true
                case .short:
                    UIPasteboard.general.setItems([["public.utf8-plain-text": try await AILink.shared.pack(w.app, short: true)]], options: [.expirationDate: Date().addingTimeInterval(1800)])      // 里面有钥匙，半小时后自己没
                    copied = true
                case .file:
                    let t = try await AILink.shared.pack(w.app, short: false), dir = Self.out.appendingPathComponent(UUID().uuidString)
                    try? FileManager.default.removeItem(at: Self.out)          // 上一次的这时候才删：刚关掉分享的时候，那边可能还在读
                    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    let u = dir.appendingPathComponent("上杠给\(w.app.name)的说明.txt"); try Data(t.utf8).write(to: u); file = Out(url: u)
                }
            } catch { say = error.localizedDescription }
        }
    }
}
// 四个开关：第一次连的时候先看一遍，以后在「能做什么」里改
struct AISwitches: View {
    @Environment(Store.self) private var store
    var body: some View {
        row("看训练", "记录、模板、计划、恢复、用多重", \.aiRead)
        row("看身体", "你自己记的体重、睡觉、心情，还有身高年龄", \.aiBody)
        row("帮我记", "记训练、记体重、改记错的", \.aiNote)
        row("改计划", "改模板、排日子、改几样设置", \.aiWrite)
    }
    private func row(_ t: String, _ d: String, _ k: WritableKeyPath<Settings, Bool>) -> some View {
        VStack(spacing: 0) {
            Toggle(isOn: Binding(get: { store.data.settings[keyPath: k] }, set: { v in store.change { $0.settings[keyPath: k] = v }; Task { await AILink.shared.sync(store) } })) {
                VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 18, weight: .bold)); Text(d).font(.system(size: 14)).foregroundStyle(Color.mute) }
            }.tint(Color(hex: 0x6E7780)).frame(height: 70)
            Hair()
        }
    }
}
private struct AIAllow: View {
    var app: AIApp
    var ok: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("先选好\n让它做什么").font(.hei(34)).lineSpacing(4).padding(.top, 34).padding(.bottom, 14)
                    AISwitches()
                    Text("开着的那几样会传到上杠的服务器，\(app.name)要用的时候从那里拿。Apple 健康里的数不会传。\n它写的每一样都能撤回。最后一家断开以后，服务器上的就删掉，备份三天后也清掉。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 14)
                }
            }.scrollIndicators(.hidden)
            BigButton(title: "好，连接", height: 56, action: ok).padding(.vertical, 12)
        }.padding(.horizontal, 22).foregroundStyle(Color.chalk).background(Floor()).preferredColorScheme(.dark)
    }
}
// Claude：地址复制过去，加成连接器
private struct AIClaudeSteps: View {
    @Environment(\.openURL) private var open
    @State private var done = false
    var body: some View {
        let u = AILink.shared.url(.claude) ?? ""
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("把上杠\n加到 Claude").font(.hei(34)).lineSpacing(4).padding(.top, 34).padding(.bottom, 18)
                step(1, "复制这个地址", "只给你一个人用。别人拿到就能看你的记录。")
                Text(u.count > 34 ? "\(u.prefix(24))……\(u.suffix(4))" : u).font(.system(size: 15, design: .monospaced)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 50).sunk(RoundedRectangle(cornerRadius: 16)).padding(.top, 10).accessibilityIdentifier(mine(u))
                BigButton(title: done ? "复制好了" : "复制地址", height: 54) { UIPasteboard.general.setItems([["public.utf8-plain-text": u]], options: [.expirationDate: Date().addingTimeInterval(1800)]); done = true }.padding(.top, 10).padding(.bottom, 26)
                step(2, "打开 Claude 的连接器页", "用浏览器打开，手机电脑都行。点「添加自定义连接器」，名字写「上杠」，地址贴进去。")
                BigButton(title: "打开 Claude 设置", main: false, height: 54) { open(URL(string: "https://claude.ai/settings/connectors")!) }.padding(.top, 10).padding(.bottom, 26)
                step(3, "回到聊天里试一句", "「看看我最近练得怎么样」\n它第一次用会问你行不行，点允许。")
            }.padding(.bottom, 40)
        }.scrollIndicators(.hidden).padding(.horizontal, 22).foregroundStyle(Color.chalk).background(Floor()).preferredColorScheme(.dark)
    }
    private func mine(_ u: String) -> String {
        #if DEBUG
        return u
        #else
        return ""
        #endif
    }
    private func step(_ n: Int, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(n)").font(.system(size: 17, weight: .heavy)).foregroundStyle(Color.ink).frame(width: 30, height: 30).background(Color.chalk, in: Circle())
            VStack(alignment: .leading, spacing: 5) { Text(t).font(.system(size: 19, weight: .bold)); Text(d).font(.system(size: 15)).foregroundStyle(Color.soft).lineSpacing(5) }
        }
    }
}

private struct Sub<V: View>: View {
    var title: String
    @ViewBuilder var content: V
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView { VStack(alignment: .leading, spacing: 0) { Text(title).font(.hei(36)).padding(.top, 6).padding(.bottom, 14); content }.padding(.bottom, 40) }.scrollIndicators(.hidden)
        }.padding(.horizontal, 22).foregroundStyle(Color.chalk).background(Floor())
    }
}
struct AILogPage: View {
    @Environment(Store.self) private var store
    @State private var no = false
    var body: some View {
        Sub(title: "记录") {
            if store.data.aiLog.isEmpty { Text("还没有。AI 读了什么、改了什么，都会记在这里。").font(.system(size: 16)).foregroundStyle(Color.mute) }
            else { ForEach(store.data.aiLog) { e in EventRow(e: e, now: store.clock()) { if let a = e.act, !AILink.shared.undo(a, store) { no = true } }; Hair() } }
        }.alert("撤不回来", isPresented: $no) { Button("知道了", role: .cancel) {} } message: { Text("这一样后来又改过了。撤回的话，会把新的也盖掉。") }
    }
}
struct AIRulesPage: View {
    @Environment(Store.self) private var store
    @State private var sure = false
    @State private var say: String?
    var body: some View {
        Sub(title: "能做什么") {
            AISwitches()
            Text("关掉以后，连着的 AI 就做不了那一样，服务器上的那一份也跟着去掉。它只能删自己写的，你自己记的删不了。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(4).padding(.top, 14)
            if !store.data.linked.isEmpty { BigButton(title: "全部断开，删掉服务器上的", main: false, height: 54) { sure = true }.padding(.top, 26) }
        }
        .confirmationDialog("连着的 AI 都会断开，服务器上的数据删光。手机里的不动。", isPresented: $sure, titleVisibility: .visible) {
            Button("断开并删掉", role: .destructive) { Task { do { try await AILink.shared.erase(store); say = "删掉了。备份里的三天后也会清掉" } catch { say = "没删掉：\(error.localizedDescription)" } } }
        }
        .alert(say ?? "", isPresented: Binding(get: { say != nil }, set: { if !$0 { say = nil } })) { Button("知道了", role: .cancel) {} }
    }
}
struct AIHelpPage: View {
    static let items: [(String, String)] = [
        ("它说只能看文件", "那个模式不能联网运行代码。换一个能写代码、能运行的模式，再把文件发一次。实在没有，就只能让它看着数据回答，记不了。"),
        ("它说记好了，上杠里没有", "打开上杠等十几秒，看看「最近动态」。还没有的话，问它「结果里有没有 ✅」。没有就是没写进去。"),
        ("Claude 说连不上", "地址要整条复制，最后那一串是钥匙。在上杠里重新断开、再连一次，会换一条新地址，Claude 里的旧地址也要换掉。"),
        ("正在练的时候没有动静", "练的时候不打扰你。练完点结束，它记的才会进来。"),
        ("文件或者地址发错人了", "马上在「AI 连接」页把那一家断开，旧的立刻没用。"),
        ("Apple 健康里的数它看不到", "对，那些只留在手机里。它能看的是你自己在上杠记的体重、睡觉和心情。"),
    ]
    var body: some View {
        Sub(title: "连不上") {
            ForEach(Self.items, id: \.0) { q, a in
                VStack(alignment: .leading, spacing: 6) { Text(q).font(.system(size: 17, weight: .bold)); Text(a).font(.system(size: 15)).foregroundStyle(Color.soft).lineSpacing(5) }.padding(.vertical, 14)
                Hair()
            }
        }
    }
}
