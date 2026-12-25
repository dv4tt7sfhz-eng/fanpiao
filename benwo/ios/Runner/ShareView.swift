import ReplayKit
import SwiftUI
import UserNotifications

/// 「共享屏幕」页：开始 / 停止、今天看了什么（能删）、它记什么不记什么、体检。
struct ShareView: View {
  @State private var s = RoadStore.me.share
  @State private var nudge = RoadStore.me.side.nudge
  @State private var notify = true
  @State private var ask: Ask?
  @State private var checkup = false
  @State private var copied = false
  let close: () -> Void
  private let tick = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

  private enum Ask: Identifiable { case one(Segment), today, all; var id: String { switch self { case let .one(s): "\(s.id)"; case .today: "t"; case .all: "a" } } }

  private var today: [Segment] { let d = Roads.dayStart(Roads.nowMs()); return s.segments.filter { $0.end > d }.reversed() }

  var body: some View {
    ZStack(alignment: .top) {
      Ink.dark.ignoresSafeArea()
      GeometryReader { g in SceneView(name: "brain", fade: [0.12, 0.96, 1, 1]).frame(height: g.size.height * 0.62) }.ignoresSafeArea().accessibilityHidden(true)
      ScrollView(showsIndicators: false) {
        VStack(alignment: .leading, spacing: 14) {
          head
          if !notify { warn } else if s.on || s.startedAt > 0 { tryNote }
          if !today.isEmpty { sum }
          list
          rules
          check
        }.padding(.horizontal, 20).padding(.top, 150).padding(.bottom, 40)
      }
      HStack {
        Button(action: close) { Image(systemName: "chevron.down").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.ink).frame(width: 44, height: 44) }.glassPill().accessibilityLabel("关上")
        Spacer()
      }.padding(.horizontal, 20).padding(.top, 8)
    }
    .preferredColorScheme(.dark)
    .onAppear { load() }
    .onReceive(tick) { _ in load() }
    .alert(item: $ask) { a in
      let t: String, go: () -> Void
      switch a {
      case let .one(x): t = "删掉这一条？"; go = { RoadStore.me.forget([x.id]) }
      case .today: t = "删掉今天的记录？"; go = { RoadStore.me.forget(today.map(\.id)) }
      case .all: t = "删掉全部看过的记录？"; go = { RoadStore.me.forget(nil) }
      }
      return Alert(title: Text(t), message: Text("删了就找不回来。"), primaryButton: .destructive(Text("删除")) { go(); s = RoadStore.me.share }, secondaryButton: .cancel(Text("取消")))
    }
  }

  private func load() {
    RoadStore.me.push { s = RoadStore.me.share }
    UNUserNotificationCenter.current().getNotificationSettings { x in DispatchQueue.main.async { notify = x.authorizationStatus == .authorized || x.authorizationStatus == .notDetermined } }
  }

  // ---------------- 上面：开始、停止 ----------------

  private var head: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 10) {
        Circle().fill(s.on ? Color(red: 1, green: 0.27, blue: 0.23) : Ink.line).frame(width: 10, height: 10)
        Text(s.on ? "正在看" : "没有在看").font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.dim)
      }
      Text(s.on ? (s.segments.last.map { "\($0.label)" } ?? "刚开始") : "让本我看懂你在刷什么").font(.system(size: 32, weight: .bold)).foregroundStyle(Ink.ink)
      Text(s.on ? "你可以去用别的 App 了。想停：点屏幕左上角的红点，或者回来点下面。" : "点下面的按钮，再点「开始直播」。名字叫直播，其实哪里都不会播：画面只在这台手机里看一眼就丢掉。")
        .font(.system(size: 15)).foregroundStyle(Ink.dim).lineSpacing(5)
      if !s.on && !s.endedBy.isEmpty { Text("上次：\(s.endedBy)").font(.system(size: 13)).foregroundStyle(Ink.dim.opacity(0.7)) }
      ZStack {
        Text(s.on ? "停止共享" : "开始共享屏幕").font(.system(size: 18, weight: .semibold)).foregroundStyle(s.on ? Ink.ink : Color(red: 0.05, green: 0.06, blue: 0.07))
          .frame(maxWidth: .infinity, minHeight: 60)
          .background { if s.on { Capsule().fill(Ink.card).overlay(Capsule().strokeBorder(Ink.line)) } else { Titanium().clipShape(Capsule()) } }
        // 真正能按的是系统的按钮，透明地盖在上面：苹果规定必须由你自己点
        Picker().frame(maxWidth: .infinity, minHeight: 60).accessibilityLabel(s.on ? "停止共享" : "开始共享屏幕")
      }.padding(.top, 8)
    }.padding(.top, 8)
  }

  private var warn: some View {
    card {
      Text("通知没打开，它看到了也没法提醒你。").font(.system(size: 15)).foregroundStyle(Ink.ink)
      GlassPill(title: "去打开通知", height: 44) { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
    }
  }

  /// 共享屏幕时，iPhone 有一个总开关会把所有通知藏起来，App 看不到这个开关，只能请你试一下
  @State private var tried = false
  private var tryNote: some View {
    card {
      Text(tried ? "3 秒后来一条提醒。没看到的话：打开手机的「设置」→「通知」→「屏幕共享」，把「允许通知」打开。" : "共享的时候，iPhone 可能会把通知藏起来。试一条，看看出不出得来。")
        .font(.system(size: 15)).foregroundStyle(Ink.ink).lineSpacing(5)
      GlassPill(title: tried ? "再试一条" : "试一条提醒", height: 44) { tried = true; Notes.test() }
    }
  }

  // ---------------- 今天 ----------------

  private var sum: some View {
    let g = Dictionary(grouping: today, by: \.cat).map { (k: $0.key, ms: $0.value.reduce(0) { $0 + $1.ms }) }.filter { $0.ms > 0 }.sorted { $0.ms > $1.ms }
    let all = max(1, g.reduce(0) { $0 + $1.ms })
    return card {
      Text("今天").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.dim)
      GeometryReader { r in
        HStack(spacing: 2) { ForEach(g, id: \.k) { x in Self.color(x.k).frame(width: max(2, (r.size.width - CGFloat(g.count * 2)) * CGFloat(x.ms) / CGFloat(all))) } }
      }.frame(height: 12).clipShape(Capsule())
      ForEach(g.prefix(5), id: \.k) { x in
        HStack { Circle().fill(Self.color(x.k)).frame(width: 9, height: 9); Text(Reader.catNames[x.k] ?? x.k); Spacer(); Text(Self.span(x.ms)).monospacedDigit().foregroundStyle(Ink.dim) }
          .font(.system(size: 15)).foregroundStyle(Ink.ink)
      }
      let f = today.reduce(0) { $0 + $1.flips }
      if f > 0 { Text("一共划了 \(f) 下。").font(.system(size: 14)).foregroundStyle(Ink.dim) }
    }
  }

  /// 深浅不一的银蓝：越亮越有用，越暗越像在刷
  static func color(_ c: String) -> Color {
    switch c {
    case "study", "reading": Color(red: 0.93, green: 0.97, blue: 1.0)
    case "chat": Color(red: 0.66, green: 0.78, blue: 0.87)
    case "video": Color(red: 0.50, green: 0.62, blue: 0.72)
    case "feed": Color(red: 0.42, green: 0.52, blue: 0.61)
    case "shortvideo": Color(red: 0.34, green: 0.43, blue: 0.52)
    case "game": Color(red: 0.28, green: 0.35, blue: 0.43)
    case "adult": Color(red: 0.55, green: 0.30, blue: 0.30)
    default: Color(red: 0.45, green: 0.48, blue: 0.52)
    }
  }
  static func span(_ ms: Int64) -> String { let m = Int((ms + 30_000) / 60_000); return m < 1 ? "不到 1 分钟" : (m < 60 ? "\(m) 分钟" : "\(m / 60) 小时 \(m % 60) 分") }

  private var list: some View {
    card {
      HStack {
        Text("它看到了什么").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.ink)
        Spacer()
        if !today.isEmpty { Button("删掉今天的") { ask = .today }.font(.system(size: 14)).foregroundStyle(Ink.ice) }
      }
      if today.isEmpty { Text("还没有。开始共享以后，这里会一条条列出来，每条都能删。").font(.system(size: 15)).foregroundStyle(Ink.dim).lineSpacing(5) }
      ForEach(today.prefix(60)) { x in
        HStack(alignment: .top, spacing: 12) {
          Text(Self.clock(x.id)).font(.system(size: 13)).monospacedDigit().foregroundStyle(Ink.dim).padding(.top, 2)
          VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
              Circle().fill(Self.color(x.cat)).frame(width: 8, height: 8)
              Text(x.label).font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.ink)
              Text(Self.span(x.ms)).font(.system(size: 13)).foregroundStyle(Ink.dim)
            }
            let t = x.topics.sorted { $0.value > $1.value }.prefix(3).map(\.key)
            if !t.isEmpty || x.flips > 0 { Text((t + (x.flips > 0 ? ["划了 \(x.flips) 下"] : [])).joined(separator: " · ")).font(.system(size: 13)).foregroundStyle(Ink.dim) }
            if let l = x.titles.last { Text(l).font(.system(size: 13)).foregroundStyle(Ink.dim.opacity(0.75)).lineLimit(1) }
          }
          Spacer(minLength: 0)
          Button { ask = .one(x) } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.dim).frame(width: 32, height: 32) }.accessibilityLabel("删掉这一条")
        }
      }
    }
  }

  private static let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
  static func clock(_ t: Int64) -> String { hm.string(from: Date(timeIntervalSince1970: Double(t) / 1000)) }

  // ---------------- 说明、开关 ----------------

  private var rules: some View {
    card {
      Text("它怎么看").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.ink)
      row("eye", "每 20 秒左右看一眼，认出上面的字，图马上丢掉。不录像，不录音。")
      row("text.alignleft", "留下的只有：哪个 App、哪一类、大概什么内容、一句标题、划了几下。")
      row("bubble.left", "聊天只记「聊天」两个字，聊了什么不留。")
      row("lock", "付款、密码、验证码的页面整页不记。万一认错了，在上面删。")
      row("iphone", "全部在这台手机里，不上传，7 天后自动删。")
      Divider().overlay(Ink.line)
      Toggle(isOn: $nudge) { VStack(alignment: .leading, spacing: 3) { Text("伸手时提醒我").foregroundStyle(Ink.ink); Text("头 3 天只看不提醒").font(.system(size: 13)).foregroundStyle(Ink.dim) } }
        .tint(Color(red: 0.62, green: 0.74, blue: 0.82)).onChange(of: nudge) { v in RoadStore.me.editSide { $0.nudge = v } }
      Button("删掉全部看过的记录") { ask = .all }.font(.system(size: 15)).foregroundStyle(Color(red: 1, green: 0.54, blue: 0.48)).padding(.top, 4)
    }
  }

  private func row(_ i: String, _ t: String) -> some View {
    HStack(alignment: .top, spacing: 12) { Image(systemName: i).font(.system(size: 15)).foregroundStyle(Ink.ice).frame(width: 22); Text(t).font(.system(size: 15)).foregroundStyle(Ink.ink.opacity(0.9)).lineSpacing(4) }
  }

  // ---------------- 体检 ----------------

  private var report: String {
    [
      "本我 \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "") · iOS \(UIDevice.current.systemVersion)",
      "共享：\(s.on ? "开着" : "关着")\(s.endedBy.isEmpty ? "" : "（\(s.endedBy)）")，扩展\(Picker.id == nil ? "不在安装包里" : "在")",
      "两边怎么递东西：\(Bridge.shared != nil ? "共享文件夹" : "本机端口")",
      "看到画面 \(s.frames) 次，认字 \(s.reads) 次，上次用了 \(s.readMs) 毫秒",
      "扩展剩余内存 \(s.freeMB) MB，内存不够跳过 \(s.lowMem) 次\(s.lite ? "，用省内存的认法" : "")",
      "第一个打开的 App：\(s.firstApp.isEmpty ? "系统没说" : s.firstApp)",
    ].joined(separator: "\n")
  }

  private var check: some View {
    card {
      Button { withAnimation { checkup.toggle() } } label: {
        HStack { Text("体检").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.ink); Spacer(); Image(systemName: checkup ? "chevron.up" : "chevron.down").foregroundStyle(Ink.dim) }.contentShape(Rectangle())
      }
      if checkup {
        Text(report).font(.system(size: 13)).foregroundStyle(Ink.dim).lineSpacing(5)
        if s.lite {
          Text("现在用的是省内存的认法：能认出是哪个 App、划了几下，认不出内容。").font(.system(size: 13)).foregroundStyle(Ink.ink).lineSpacing(4)
          GlassPill(title: "下次开始时，再试一次识字", height: 44) { RoadStore.me.editSide { $0.retryRead = Roads.nowMs() } }
        }
        GlassPill(title: copied ? "复制好了" : "复制，发给 Claude 看", height: 44) { UIPasteboard.general.string = report; copied = true }
      }
    }
  }

  private func card<V: View>(@ViewBuilder _ v: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 12) { v() }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
      .background(DarkMetal())
  }

  /// 系统的「开始直播」按钮。自签工具会改包名，所以扩展的名字现场去找
  struct Picker: UIViewRepresentable {
    static let id: String? = {
      guard let d = Bundle.main.builtInPlugInsURL, let l = try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil) else { return nil }
      return l.compactMap { Bundle(url: $0) }.first { ($0.object(forInfoDictionaryKey: "NSExtension") as? [String: Any])?["NSExtensionPointIdentifier"] as? String == "com.apple.broadcast-services-upload" }?.bundleIdentifier
    }()
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
      let v = Wide(frame: .init(x: 0, y: 0, width: 300, height: 60))
      v.preferredExtension = Self.id
      v.showsMicrophoneButton = false
      return v
    }
    func updateUIView(_ v: RPSystemBroadcastPickerView, context: Context) {}
    /// 里面那个小按钮撑满整块，图标藏起来
    final class Wide: RPSystemBroadcastPickerView {
      override func layoutSubviews() {
        super.layoutSubviews()
        for case let b as UIButton in subviews { b.frame = bounds; b.setImage(nil, for: .normal); b.imageView?.isHidden = true; b.tintColor = .clear }
      }
    }
  }
}

/// 快捷指令怎么设：打开抖音时先到本我
struct ShortcutView: View {
  let close: () -> Void
  private var steps: [String] {
    var l = ["点下面的按钮，打开「快捷指令」App，点底下的「自动化」。", "点右上角的 +，往下找到「App」，点它。", "选「抖音」（可以一次选好几个），勾上「已打开」，再选「立即运行」，点「下一步」。",
             "点「新建空白自动化」，搜「本我」，选「先呼一口气」。点里面的「App」，选同一个 App。"]
    if #available(iOS 26.0, *) { l.append("点右上角的勾，就好了。以后点开抖音，换路页会先出来。") } else {
      l.append("再加一步「如果」：如果「先呼一口气」的结果是「是」，就「打开 App」，选「本我」。")
      l.append("点「完成」。以后点开抖音，换路页会先出来。")
    }
    return l
  }
  var body: some View {
    ZStack(alignment: .top) {
      Ink.dark.ignoresSafeArea()
      GeometryReader { g in SceneView(name: "guard", fade: [0.10, 0.92, 1, 1]).frame(height: g.size.height * 0.60) }.ignoresSafeArea().accessibilityHidden(true)
      ScrollView(showsIndicators: false) {
        VStack(alignment: .leading, spacing: 16) {
          Text("点开抖音时，先到这里").font(.system(size: 30, weight: .bold)).foregroundStyle(Ink.ink)
          Text("苹果不让 App 自己盖到别的 App 上面，但是允许你自己设一条自动化。只要设一次，每个 App 大约一分钟。").font(.system(size: 15)).foregroundStyle(Ink.dim).lineSpacing(5)
          ForEach(Array(steps.enumerated()), id: \.0) { i, t in
            HStack(alignment: .top, spacing: 14) {
              Text("\(i + 1)").font(.system(size: 15, weight: .bold)).foregroundStyle(Color(red: 0.05, green: 0.06, blue: 0.07)).frame(width: 28, height: 28).background(Ink.ice, in: Circle())
              Text(t).font(.system(size: 16)).foregroundStyle(Ink.ink).lineSpacing(5)
            }
          }
          SilverButton(title: "打开「快捷指令」") { if let u = URL(string: "shortcuts://") { UIApplication.shared.open(u) } }.padding(.top, 8)
          Text("「还是进去」以后 10 分钟里再点开，它不会再出来。").font(.system(size: 13)).foregroundStyle(Ink.dim)
        }.padding(.horizontal, 24).padding(.top, 190).padding(.bottom, 40)
      }
      HStack {
        Button(action: close) { Image(systemName: "chevron.down").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.ink).frame(width: 44, height: 44) }.glassPill().accessibilityLabel("关上")
        Spacer()
      }.padding(.horizontal, 20).padding(.top, 8)
    }.preferredColorScheme(.dark)
  }
}
