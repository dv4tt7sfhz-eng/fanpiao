import SwiftUI
import AVFoundation

// AI 连接：让 Claude 这类 AI 自己来读训练记录、改模板（MCP）。
// 服务器还没接上：页面是真的，连接按钮会直说还连不上。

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
        Text(app == .claude ? "C" : app == .chatgpt ? "G" : "豆").font(.system(size: size * 0.48, weight: .heavy)).foregroundStyle(Color.ink)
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
                if e.wrote { Text("已经记到上杠").font(.system(size: 13)).foregroundStyle(Color.mute) }
            }
            Spacer(minLength: 6)
            Text(clockText(e.at, now)).font(.system(size: 13)).foregroundStyle(Color.mute).padding(.top, 2)
        }.padding(.bottom, 16).background(alignment: .topLeading) { if !last { Rectangle().fill(Color(hex: 0x3A4147)).frame(width: 1.5).padding(.leading, 4.25).padding(.top, 20).padding(.bottom, -3) } }.accessibilityElement(children: .combine)
    }
}
private struct EventRow: View {
    var e: AIEvent
    var now: Date
    var body: some View {
        HStack(spacing: 12) {
            AIBadge(app: e.app, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(e.app.name) \(e.what)").font(.system(size: 15, weight: .medium)).lineLimit(2)
                if e.wrote { Text("已经记到上杠").font(.system(size: 13)).foregroundStyle(Color.mute) }
            }
            Spacer(minLength: 6)
            Text(clockText(e.at, now)).font(.system(size: 13)).foregroundStyle(Color.mute)
        }.frame(minHeight: 56)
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
                                        Text(d.aiLog.first { $0.app == l.app }.map { $0.what } ?? "连上了").font(.system(size: 13)).foregroundStyle(Color.mute).lineLimit(1)
                                    }
                                    Spacer(minLength: 6)
                                    Button("打开") { if let u = URL(string: l.app == .claude ? "https://claude.ai/" : l.app == .chatgpt ? "https://chatgpt.com/" : "https://www.doubao.com/chat/") { open(u) } }
                                        .font(.system(size: 14, weight: .bold)).foregroundStyle(Color.chalk).padding(.horizontal, 15).frame(height: 34).knob(Capsule())
                                }.padding(.horizontal, 12).frame(height: 60).sunk(RoundedRectangle(cornerRadius: 18))
                            }
                        }.padding(.top, 16)
                        BigButton(title: d.linked.isEmpty ? "连接 AI" : "连接更多 AI", height: 54) { add = true }.matchedTransitionSource(id: "add", in: grow) { $0.clipShape(RoundedRectangle(cornerRadius: 27)) }.padding(.top, 14)
                    }.padding(.horizontal, 18).padding(.top, 104).padding(.bottom, 18).frame(maxWidth: .infinity).raised(RoundedRectangle(cornerRadius: 26))
                        .overlay(alignment: .top) { Image("platemark").resizable().scaledToFill().frame(width: 176, height: 176).clipShape(Circle().inset(by: 11)).brightness(0.05).shadow(color: .black.opacity(0.8), radius: 14, y: 14).offset(y: -76).accessibilityHidden(true) }.padding(.top, 74)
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
            .fullScreenCover(isPresented: $add) { AIConnect().navigationTransition(.zoom(sourceID: "add", in: grow)) }
            .onAppear { if arg("aiadd") { add = true } }
    }
    private func rules(_ s: Settings) -> String { s.aiRead && s.aiWrite ? "读取、写入" : s.aiRead ? "只读" : s.aiWrite ? "只写" : "都关了" }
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
    @State private var at: AIApp? = .claude
    @State private var not = false
    @State private var sheet: Page?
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
                        HStack(spacing: 12) { ForEach(AIApp.allCases) { card($0, short ? 244 : 284).id($0) } }.scrollTargetLayout()
                    }.scrollTargetBehavior(.viewAligned).scrollPosition(id: $at).contentMargins(.horizontal, (g.size.width - min(290, g.size.width - 80)) / 2, for: .scrollContent).scrollIndicators(.hidden).frame(height: short ? 244 : 284)
                    HStack(spacing: 7) { ForEach(AIApp.allCases) { a in Capsule().fill(Color.white.opacity(at == a ? 0.95 : 0.3)).frame(width: at == a ? 18 : 6, height: 6) } }.animation(.snappy, value: at).padding(.vertical, short ? 10 : 16).accessibilityHidden(true)
                    Button("连不上？看排查方法") { sheet = .help }.font(.system(size: 14, weight: .semibold)).frame(height: 30)
                    Text("连上以后，训练记录会传到服务器上").font(.system(size: 12)).foregroundStyle(Color.mute).padding(.top, 4)
                }.padding(.bottom, short ? 8 : h * 0.055)
            }.foregroundStyle(Color.chalk)
        }
        .preferredColorScheme(.dark)
        .alert("现在还连不上", isPresented: $not) { Button("知道了", role: .cancel) {} } message: { Text("服务器还没接上。页面先做出来给你看。") }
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
            Button { not = true } label: { Text(a.button).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 50).background(Color.chalk, in: Capsule()) }.buttonStyle(Press())
        }
        .padding(18).frame(width: min(290, UIScreen.main.bounds.width - 80), height: height)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30))
        .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 30))
        .overlay(RoundedRectangle(cornerRadius: 30).stroke(Color.white.opacity(0.18), lineWidth: 1))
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
    var body: some View {
        Sub(title: "记录") {
            if store.data.aiLog.isEmpty { Text("还没有。AI 读了什么、改了什么，都会记在这里。").font(.system(size: 16)).foregroundStyle(Color.mute) }
            else { ForEach(store.data.aiLog) { e in EventRow(e: e, now: store.clock()); Hair() } }
        }
    }
}
struct AIRulesPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        Sub(title: "能做什么") {
            row("读取", "训练记录、模板、计划、肌肉恢复", \.aiRead)
            row("写入", "改模板、改计划、加训练", \.aiWrite)
            Text("关掉以后，连着的 AI 就做不了那一样。删掉训练记录这种事，它任何时候都做不了。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(4).padding(.top, 14)
        }
    }
    private func row(_ t: String, _ d: String, _ k: WritableKeyPath<Settings, Bool>) -> some View {
        VStack(spacing: 0) {
            Toggle(isOn: Binding(get: { store.data.settings[keyPath: k] }, set: { v in store.change { $0.settings[keyPath: k] = v } })) {
                VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 18, weight: .bold)); Text(d).font(.system(size: 14)).foregroundStyle(Color.mute) }
            }.tint(Color(hex: 0x6E7780)).frame(height: 70)
            Hair()
        }
    }
}
struct AIHelpPage: View {
    static let items: [(String, String)] = [
        ("现在为什么连不上", "服务器还没接上。接上以后这里的按钮才会动。"),
        ("Claude 怎么连", "在 Claude 的设置里找到「连接器」，加一个自己的，把上杠给你的地址贴进去。免费账号只能加一个。"),
        ("ChatGPT 怎么连", "要先打开开发者模式。个人账号现在多半只能读，改不了。"),
        ("豆包怎么连", "打算做成发一个文件给它。手机版行不行还要试。"),
        ("地址能给别人吗", "不能。拿到地址的人能看到你的训练记录。"),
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
