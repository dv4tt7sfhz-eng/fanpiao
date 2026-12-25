import SwiftUI
import UIKit

/// 换路页：先呼一口气，然后一句话、一个大按钮；做完问「好点了吗」，刷完问「值吗」。
/// 照安卓的 RoadActivity.kt。iPhone 不许盖在别的 App 上面，所以它是在本我里打开的，走旧路时再送你回那个 App。
@MainActor
enum RoadPresenter {
  private static var host: UIHostingController<RoadView>?
  static var flow: RoadFlow?

  static func show(_ r: RoadStore.Reach) {
    if let f = flow, ["do", "write", "after"].contains(f.screen), r.mode == "gate" { return } // 正在走新路，不重来
    host?.dismiss(animated: false)
    guard let top = topVC() else { return }
    let f = RoadFlow(r)
    let h = UIHostingController(rootView: RoadView(f: f))
    h.modalPresentationStyle = .overFullScreen
    h.modalTransitionStyle = .crossDissolve
    h.overrideUserInterfaceStyle = .dark
    f.close = { [weak h] in
      f.end()
      h?.dismiss(animated: true)
      host = nil
      flow = nil
      NotificationCenter.default.post(name: .init("benwo.refresh"), object: nil)
    }
    host = h
    flow = f
    top.present(h, animated: r.mode == "self")
  }

  /// 快捷指令或通知留下的「该停一下」
  static func check() {
    guard let r = RoadStore.me.pending else { return }
    RoadStore.me.pending = nil
    show(r)
  }

  static func topVC() -> UIViewController? {
    let s = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let win = s.flatMap(\.windows).first { $0.isKeyWindow } ?? s.first?.windows.first
    var v = win?.rootViewController
    while let p = v?.presentedViewController, !p.isBeingDismissed { v = p }
    return v
  }
}

@MainActor
final class RoadFlow: ObservableObject {
  let mode: String, app: String, label: String, trial: Bool
  let guessed: String
  @Published var road: String
  @Published var screen = ""
  @Published var fill = 0.0
  @Published var secs = 0
  @Published var over = false
  @Published var went = false      // 到点以后选了「继续」
  @Published var did = false
  @Published var toast = ""
  @Published var pageNo = 0
  @Published var text = ""
  @Published var raining = false
  @Published var why: RoadStore.Why?
  let unsure: Bool
  var close: () -> Void = {}
  private var settled = false
  private var hitT: Int64 = 0
  private var t0 = Date()
  private var shown = Date()
  private var turned = 0
  private var timer: Timer?
  private var autoAt: Date?
  private var light: CGFloat?
  private let st = RoadStore.me
  static var fast = false

  init(_ r: RoadStore.Reach) {
    mode = r.mode; app = r.app; label = r.label; trial = r.trial; unsure = r.unsure
    road = r.road; guessed = r.road
    timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in Task { @MainActor in self?.tick() } }
    switch mode {
    case "self": start()
    case "worth", "calm":
      settled = true
      Notes.cancel(mode)
      screen = "worth"
    default:
      Rain.hush()
      screen = "breathe"
      DispatchQueue.main.asyncAfter(deadline: .now() + (Self.fast ? 0 : (road == Roads.avoid ? 6 : 3))) { [weak self] in
        guard let self, self.screen == "breathe" else { return }
        self.unsure ? self.go("which") : self.ask()
      }
    }
  }

  func go(_ s: String) { autoAt = nil; fill = 0; screen = s }

  // ---------------- 规则 ----------------

  var gate: Roads.Gate? { Roads.gate(st.state, road, Roads.nowMs()) ?? (trial ? Roads.trial(st.state, road) : nil) }
  var hb: Roads.Habit { st.state[road].h }
  var amount: Int { let r = st.state[road]; return r.h.ladder[Roads.amountIdx(st.state, r, Roads.nowMs())] }
  var task: String { st.opt("nextTask") }
  var works: Bool { Roads.oftenWorks(st.state, app, st.sig(Roads.nowMs()).minute) }

  func ask() {
    guard let g = gate else { settled = true; close(); return }
    if g.habit.kind == "app" && st.opt("app").isEmpty { st.edit { Roads.setHabit(&$0, self.road, "read") } }
    go("ask")
    // 累的时候人只挑最省力的：什么都不按，就等于走新路
    if g.auto && !Self.fast { autoAt = Date().addingTimeInterval(5.2); withAnimation(.linear(duration: 5)) { fill = 1 } }
  }

  func pick(_ id: String) {
    let s = st.sig(Roads.nowMs())
    st.edit { Roads.correct(&$0, s, self.guessed, id) }
    road = id
    ask()
  }

  // ---------------- 记录 ----------------

  private func settle(_ r: String) {
    if settled { return }
    settled = true
    let now = Roads.nowMs()
    st.edit { self.hitT = Roads.record(&$0, self.road, r, self.app, now); Roads.advance(&$0, now) }
  }

  private func achieved() {
    if did { return }
    did = true
    settle(mode == "self" ? Roads.selfGo : Roads.new)
    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
  }

  func leave() {
    if mode == "gate" { settle(Roads.left) }
    stopSound()
    if mode == "gate" { go("bye") } else { close() }
  }

  /// 你直接回桌面、锁屏，或者切走了
  func away() {
    // 雨声接着放；去拍照、去学习 App 是新习惯本身
    if raining || ["do", "out", "after", "bye", "worth", "write"].contains(screen) { return }
    if mode == "gate" { settle(Roads.left) }
    close()
  }

  func end() {
    timer?.invalidate()
    stopSound()
    UIApplication.shared.isIdleTimerDisabled = false
    if let l = light { UIScreen.main.brightness = l; light = nil }
  }

  private func stopSound() { if raining { raining = false; Rain.me.stop() } }

  // ---------------- 走新路 ----------------

  func start() {
    if hb.kind == "app" && st.opt("app").isEmpty { st.edit { Roads.setHabit(&$0, self.road, "read") } }
    t0 = Date(); shown = Date(); secs = 0; over = false; went = false; turned = 0
    let k = hb.kind
    if k == "step" { go("write"); return }
    if k == "sound" {
      raining = true
      Rain.me.start(loud: Rain.ears)
      DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
        guard let self, self.raining, self.light == nil else { return }
        self.light = UIScreen.main.brightness
        UIScreen.main.brightness = 0.08
      }
    }
    if k == "timer" { UIApplication.shared.isIdleTimerDisabled = true }
    if k == "app" { study(); return }
    go("do")
  }

  func sound() { if Rain.me.on { Rain.me.stop() } else { Rain.me.start(loud: true) }; objectWillChange.send() }

  private func tick() {
    if let a = autoAt, Date() >= a, screen == "ask" { autoAt = nil; start(); return }
    guard screen == "do", hb.kind == "sound" || hb.kind == "timer" else { return }
    let s = Int(Date().timeIntervalSince(t0))
    if s != secs { secs = s }
    if s >= hb.ladder[0] * 60 { achieved() }
    if s >= amount * 60 && !over { over = true; if amount > hb.ladder[0] { UINotificationFeedbackGenerator().notificationOccurred(.success) } }
    // 到点 3 分钟没人理：多半睡着了
    if over && !went && hb.kind == "timer" && s > amount * 60 + 180 { stopSound(); close() }
    if s > 3600 { stopSound(); close() }
  }

  var clock: String {
    let total = amount * 60, v = secs < total ? total - secs : secs
    return String(format: "%d:%02d", v / 60, v % 60)
  }

  func finish() { stopSound(); did ? after() : leave() }

  func turn() {
    // 太快翻过去的不算读
    if Date().timeIntervalSince(shown) >= (Self.fast ? 0 : 4) { turned += 1; achieved() }
    Book.next()
    shown = Date()
    pageNo += 1
  }
  func stopReading() {
    if !did && Date().timeIntervalSince(shown) >= 8 { achieved() }
    did ? after() : leave()
  }
  var readNote: String { did ? (turned < amount ? "读了 \(turned) 页" : "够了。想读就接着读") : "" }

  func camera() {
    screen = "out"
    if let u = URL(string: "camera://") { UIApplication.shared.open(u) { ok in if !ok { self.say("请自己打开相机，拍完回来按「拍好了」。") } } }
  }
  func shot() { achieved(); after() }

  private func study() {
    guard let u = URL(string: Catalog.app(st.opt("app"))?.scheme ?? ""), !u.absoluteString.isEmpty else {
      st.edit { Roads.setHabit(&$0, self.road, "read") }
      start()
      return
    }
    // iPhone 看不到你在那边待了多久：打开成功就先记上，共享屏幕开着时记录里能看到
    st.allow("study", road, 30)
    UIApplication.shared.open(u) { ok in
      if ok { self.achieved(); self.close() } else { self.st.edit { Roads.setHabit(&$0, self.road, "read") }; self.say("那个 App 打不开，先读一页。"); self.start() }
    }
  }

  func wrote() {
    let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.count < 2 { say("写几个字就行。"); return }
    st.setOpt("firstStep", s)
    achieved()
    after()
  }

  // ---------------- 好点了吗 / 值吗 / 还是进去 ----------------

  func after() {
    UIApplication.shared.isIdleTimerDisabled = false
    if let l = light { UIScreen.main.brightness = l; light = nil }
    go("after")
  }

  func feel(_ v: Int) {
    st.edit { s in if let i = s[self.road].hits.lastIndex(where: { $0.t == self.hitT }) { s[self.road].hits[i].f = v } }
    let w = Roads.week(st.state[road], Roads.nowMs())
    say(v == 0 ? "记下了。换一个新习惯试试，在「现在」里点这条路。" : "这周走新路第 \((w[Roads.selfGo] ?? 0) + (w[Roads.new] ?? 0)) 次。")
    mode == "gate" ? go("bye") : close()
  }

  func price(_ v: Int) { Notes.price(v, road, calm: mode == "calm"); say("记下了。"); close() }

  /// 还是进去：给 10 分钟
  func enter() {
    if did { settled = false }
    settle(Roads.old)
    st.allow("pass", road, Roads.passMin)
    Locker.pass(Roads.passMin)
    if !st.watching { Notes.worth(road, app, label, minutes: Roads.passMin) }
    back()
  }

  func work() {
    settled = true
    st.allow("work", road, 30)
    Locker.pass(30)
    back()
  }

  private func back() {
    guard let s = Catalog.app(app)?.scheme, !s.isEmpty, let u = URL(string: s) else { go("bye"); say("放行了，回到刚才的 App 就行。"); return }
    UIApplication.shared.open(u) { ok in ok ? self.close() : self.say("放行了，自己切回去就行。") }
  }

  func say(_ s: String) {
    toast = s
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in if self?.toast == s { self?.toast = "" } }
  }
}

// ======================= 画面 =======================

enum Ink {
  static let dark = Color(red: 0.043, green: 0.047, blue: 0.055)
  static let card = Color(red: 0.082, green: 0.090, blue: 0.102)
  static let line = Color(red: 0.169, green: 0.180, blue: 0.200)
  static let ink = Color(red: 0.945, green: 0.953, blue: 0.961)
  static let dim = Color(red: 0.706, green: 0.729, blue: 0.757)
  static let ice = Color(red: 0.875, green: 0.945, blue: 0.984)
}

/// 喷砂钛的大按钮；fill 是「什么都不按就开始」的进度
struct SilverButton: View {
  let title: String
  var fill = 0.0
  let tap: () -> Void
  var body: some View {
    Button(action: tap) {
      Text(title).font(.system(size: 18, weight: .semibold)).foregroundStyle(Color(red: 0.05, green: 0.06, blue: 0.07))
        .frame(maxWidth: .infinity, minHeight: 60)
        .background(alignment: .leading) {
          GeometryReader { g in Color(red: 0.24, green: 0.33, blue: 0.39).opacity(0.30).frame(width: g.size.width * fill) }
        }
        .background(Titanium())
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.2), .black.opacity(0.35)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
    }.buttonStyle(PressStyle())
  }
}

struct PressStyle: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View {
    c.label.scaleEffect(c.isPressed ? 0.965 : 1).animation(.spring(response: 0.28, dampingFraction: 0.7), value: c.isPressed)
  }
}

extension View {
  /// iOS 26 用系统的液态玻璃，旧系统用半透明描边
  @ViewBuilder func glassPill() -> some View {
    if #available(iOS 26.0, *) { self.glassEffect(.regular.interactive(), in: .capsule) } else {
      self.background(.white.opacity(0.09), in: Capsule()).overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 1))
    }
  }
}

struct GlassPill: View {
  let title: String
  var height: CGFloat = 52
  let tap: () -> Void
  var body: some View {
    Button(action: tap) { Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.ink).frame(maxWidth: .infinity, minHeight: height).contentShape(Capsule()) }
      .buttonStyle(PressStyle()).glassPill()
  }
}

struct RoadView: View {
  @ObservedObject var f: RoadFlow
  @StateObject private var pool = SceneControl()
  @State private var arrived = false
  @State private var breath = 0.0
  @FocusState private var typing: Bool

  var body: some View {
    ZStack {
      Ink.dark.ignoresSafeArea()
      picture
      content
        .id(f.screen)
        .transition(.opacity)
      if !f.toast.isEmpty {
        VStack {
          Spacer()
          Text(f.toast).font(.system(size: 15)).foregroundStyle(Ink.ink).padding(.horizontal, 18).padding(.vertical, 12).background(Ink.card, in: Capsule()).padding(.bottom, 12)
        }.transition(.opacity)
      }
    }
    .animation(.easeInOut(duration: 0.35), value: f.screen)
    .animation(.easeInOut(duration: 0.25), value: f.toast)
    .statusBarHidden(f.screen == "do" && f.hb.kind == "sound")
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in f.away() }
  }

  /// 先是静水里的月亮；呼完气，涟漪推开，露出那条路的地方
  private var picture: some View {
    ZStack {
      if arrived || f.mode != "gate" {
        SceneView(name: f.road, fade: [0.48, 0.82, 1, 1]).id(f.road).transition(.opacity)
      } else {
        SceneView(name: "water", next: f.road, control: pool)
          .contentShape(Rectangle())
          .onTapGesture(coordinateSpace: .local) { p in
            let s = UIScreen.main.bounds.size
            pool.ripple(CGPoint(x: p.x / s.width, y: p.y / s.height), 0.8)
          }
      }
      // 字多的时候把画面压暗一点
      LinearGradient(colors: [.clear, Ink.dark.opacity(["why", "write"].contains(f.screen) || (f.screen == "do" && f.hb.kind == "read") ? 0.62 : 0)], startPoint: .top, endPoint: .center)
      Ink.dark.opacity(f.screen == "do" && f.hb.kind == "sound" && f.secs > 8 ? 0.45 : 0).animation(.easeInOut(duration: 4), value: f.secs > 8)
    }
    .animation(.easeInOut(duration: 1.2), value: f.road)
    .ignoresSafeArea()
    .accessibilityHidden(true)
    .onAppear {
      guard f.mode == "gate" else { return }
      for i in 0..<(f.road == Roads.avoid ? 2 : 1) { DispatchQueue.main.asyncAfter(deadline: .now() + 1.1 + Double(i) * 3) { pool.ripple(CGPoint(x: 0.5, y: 0.47), 1) } }
    }
    .onChange(of: f.screen) { s in
      if s != "breathe" && !arrived && f.mode == "gate" {
        pool.ripple(CGPoint(x: 0.5, y: 0.47), 1.6)
        pool.wipe { arrived = true }
      }
    }
  }

  @ViewBuilder private var content: some View {
    switch f.screen {
    case "breathe": breathe
    case "ask": ask
    case "which": which
    case "why": whyPage
    case "do", "out": doing
    case "write": write
    case "after": three("好点了吗？", "按一下就行。", [("好一点", 2), ("一样", 1), ("更差", 0)], f.feel, enter: f.mode == "gate" && f.gate?.enter == 1)
    case "worth": three(f.mode == "calm" ? "这段值吗？" : "刚才值吗？", "照实说，它只记账。", [("值", 2), ("一般", 1), ("不值", 0)], f.price, enter: false)
    case "bye": bye
    default: EmptyView()
    }
  }

  private func title(_ s: String, _ size: CGFloat = 34) -> some View {
    Text(s).font(.system(size: size, weight: .bold)).foregroundStyle(Ink.ink).shadow(color: .black.opacity(0.55), radius: 14).fixedSize(horizontal: false, vertical: true)
  }
  private func sub(_ s: String, _ size: CGFloat = 16) -> some View {
    Text(s).font(.system(size: size)).foregroundStyle(Ink.ink.opacity(0.80)).shadow(color: .black.opacity(0.6), radius: 10).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
  }
  private func low(_ s: String, _ size: CGFloat = 15, _ tap: @escaping () -> Void) -> some View {
    Button(action: tap) { Text(s).font(.system(size: size)).foregroundStyle(Ink.dim).frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle()) }
  }

  /// 内容靠下；字调大了可以滚
  private func bottom<V: View>(@ViewBuilder _ v: @escaping () -> V) -> some View {
    GeometryReader { g in
      ScrollView(showsIndicators: false) {
        VStack(alignment: .leading, spacing: 12) { v() }
          .padding(.horizontal, 24).padding(.top, 90).padding(.bottom, 20)
          .frame(maxWidth: .infinity, minHeight: g.size.height, alignment: .bottomLeading)
      }
    }
  }

  /// 月亮下面三个字，跟着这口气亮起来、淡下去
  private var breathe: some View {
    GeometryReader { g in
      Text("呼一口气").font(.system(size: 22, weight: .regular)).kerning(6 + 5 * breath).foregroundStyle(Ink.ink).opacity(0.3 + 0.7 * breath)
        .shadow(color: .black.opacity(0.6), radius: 12)
        .frame(maxWidth: .infinity).position(x: g.size.width / 2, y: g.size.height * 0.74)
        .onAppear {
          withAnimation(.easeInOut(duration: 1.1)) { breath = 1 }
          DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { withAnimation(.easeInOut(duration: 1.9)) { breath = 0 } }
          if f.road == Roads.avoid {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { withAnimation(.easeInOut(duration: 1.1)) { breath = 1 } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.1) { withAnimation(.easeInOut(duration: 1.9)) { breath = 0 } }
          }
        }
    }
  }

  private var ask: some View {
    ZStack(alignment: .topLeading) {
      bottom {
        if let g = f.gate {
          title(g.habit.say(g.amount))
          if f.road == Roads.avoid && !f.task.isEmpty { Text(f.task).font(.system(size: 17)).foregroundStyle(Ink.ink) }
          let w = Roads.worthLine(RoadStore.me.state[f.road])
          if !w.isEmpty { sub(w, 15) }
          if g.enter == 2 { sub("这个时候，刷的 App 打不开。", 15) }
          SilverButton(title: g.habit.kind == "app" ? RoadStore.me.habitName(g.habit) : "开始", fill: f.fill) { f.start() }.padding(.top, 8)
          if f.works { GlassPill(title: "我来做事") { f.work() } }
          if g.enter == 0 { low("还是进去") { f.enter() } } else if g.enter == 1 { sub("做完才能选「还是进去」", 14).frame(maxWidth: .infinity) }
          HStack {
            low("我猜你\([Roads.tired: "累了", Roads.bored: "无聊了", Roads.avoid: "在躲一件事"][f.road]!) · 改", 14) { f.go("which") }
            low("为什么", 14) { f.why = RoadStore.me.why(f.road, g.stage); f.go("why") }
          }
        }
      }
      if !f.works {
        Button { f.work() } label: { Text("我来做事").font(.system(size: 15)).foregroundStyle(Ink.ink).padding(.horizontal, 18).frame(height: 44) }
          .glassPill().padding(.leading, 20).padding(.top, 8)
      }
    }
  }

  private var which: some View {
    bottom {
      title("现在是哪一种？", 32)
      sub("点一个，它会记住。", 15)
      HStack(spacing: 10) { ForEach(Roads.all, id: \.self) { id in GlassPill(title: Roads.names[id]!, height: 56) { f.pick(id) } } }.padding(.top, 10)
    }
  }

  private var whyPage: some View {
    bottom {
      title(f.why?.title ?? "身体在要一样东西", 28)
      Text(f.why?.why ?? "手机答应给你，却没有给。换一条路，去真的有的地方。").font(.system(size: 17)).foregroundStyle(Ink.ink).lineSpacing(6)
      if let w = f.why { sub("可靠程度：\(w.ev)　知识库第 \(w.index + 1) 条", 13) }
      SilverButton(title: "知道了") { f.ask() }.padding(.top, 8)
    }
  }

  @ViewBuilder private var doing: some View {
    switch f.hb.kind {
    case "sound":
      ZStack(alignment: .topLeading) {
        VStack(spacing: 14) {
          big(f.clock)
          sub(f.did ? "记上了。想听多久都行" : (Rain.me.on ? "把手机放下就好" : "已经静音。闭眼歇一会儿"))
          low("听够了") { f.finish() }.padding(.top, 60).frame(width: 200)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
        Button { f.sound() } label: { Text(Rain.me.on ? "静音" : "开声音").font(.system(size: 15)).foregroundStyle(Ink.ink).padding(.horizontal, 18).frame(height: 44) }
          .glassPill().padding(.leading, 20).padding(.top, 8)
      }
    case "read": read
    case "camera":
      bottom {
        title("去拍 \(f.amount) 张照片", 32)
        sub("看看周围，找一样平时没注意的东西。拍完回来按一下。")
        SilverButton(title: "打开相机") { f.camera() }.padding(.top, 8)
        GlassPill(title: "拍好了") { f.shot() }
        low("先不拍") { f.leave() }
      }
    default:
      bottom {
        if f.hb.k == "start" && !f.task.isEmpty { Text(f.task).font(.system(size: 20, weight: .semibold)).foregroundStyle(Ink.ink) }
        big(f.clock)
        sub(f.over && !f.went ? "到了。继续，还是停？" : (f.went ? "接着做，时间往上走。" : (f.did ? "记上了。" : (["eyes": "闭上眼睛，到了会轻轻震一下。", "stretch": "站起来，伸一伸肩膀和腰。", "desk": "只收眼前这一块。"][f.hb.k] ?? "写差一点也行，先写第一句。"))))
        if f.over && !f.went { SilverButton(title: "继续") { f.went = true }.padding(.top, 8) }
        low("停在这里") { f.finish() }
      }
    }
  }

  private func big(_ s: String) -> some View { Text(s).font(.system(size: 76, weight: .thin)).monospacedDigit().foregroundStyle(Ink.ink).shadow(color: .black.opacity(0.5), radius: 16).contentTransition(.numericText()) }

  private var read: some View {
    bottom {
      let p = Book.page()
      sub(p.0, 15)
      Text(p.1).font(.system(size: 18)).foregroundStyle(Color(red: 0.145, green: 0.133, blue: 0.114)).lineSpacing(9)
        .frame(maxWidth: .infinity, alignment: .leading).padding(22)
        .background { ZStack { Color(red: 0.93, green: 0.925, blue: 0.91); if let i = Tex.paper { Image(uiImage: i).resizable().scaledToFill() } }.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)) }
        .shadow(color: .black.opacity(0.55), radius: 30, y: 16)
        .id(f.pageNo).transition(.opacity)
      if !f.readNote.isEmpty { sub(f.readNote, 14).frame(maxWidth: .infinity) }
      SilverButton(title: "下一页") { withAnimation { f.turn() } }
      low("就读到这里") { f.stopReading() }
    }
  }

  private var write: some View {
    bottom {
      title("写下第一步", 32)
      sub(f.task.isEmpty ? "小到 2 分钟能做完，比如「打开文档」。" : f.task)
      TextField("", text: $f.text, prompt: Text("第一步是……").foregroundColor(Color(red: 0.42, green: 0.44, blue: 0.47))).font(.system(size: 18)).foregroundStyle(Ink.ink).focused($typing)
        .padding(18).background(Ink.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Ink.line))
        .onAppear { typing = true }
      SilverButton(title: "写好了") { f.wrote() }
      low("先不写") { f.leave() }
    }
  }

  private func three(_ t: String, _ s: String, _ l: [(String, Int)], _ tap: @escaping (Int) -> Void, enter: Bool) -> some View {
    bottom {
      if f.mode == "calm" { sub("时间到了。", 17) }
      title(t, 32)
      sub(s, 15)
      HStack(spacing: 10) { ForEach(l, id: \.1) { x in GlassPill(title: x.0, height: 56) { tap(x.1) } } }.padding(.top, 10)
      if enter { low("还是进去") { f.enter() } }
    }
  }

  /// iPhone 不许 App 自己退回桌面，所以这里请你自己放下
  private var bye: some View {
    bottom {
      title("好，放下手机吧", 32)
      sub("按一下侧边的键，屏幕就黑了。")
      GlassPill(title: "回到本我") { f.close() }.padding(.top, 10)
    }
  }
}
