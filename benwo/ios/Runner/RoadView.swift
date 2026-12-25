import SwiftUI
import UIKit

/// 换路页：先呼一口气，然后一句话、一个大按钮；做完问「好点了吗」，刷完问「值吗」。
/// 照安卓的 RoadActivity.kt。iPhone 不许盖在别的 App 上面，所以它是在本我里打开的，走旧路时再送你回那个 App。
@MainActor
enum RoadPresenter {
  private static var host: UIHostingController<RoadView>?
  static var flow: RoadFlow?
  private static var turn = 0 // 第几次要开

  static func show(_ r: RoadStore.Reach, tries: Int = 0) {
    if let f = flow, f.busy, r.mode == "gate" { return } // 正在走新路，不重来
    turn += 1
    let mine = turn
    // 上一页先真的停掉：只是看不见的话，它到点还会自己「开始」，放起雨声
    flow?.end()
    flow = nil
    host?.dismiss(animated: false)
    host = nil
    guard let top = topVC() else { return }
    // 前一页还在收（或者别的页正在开）：这时候弹，系统会直接丢掉。等它完了再弹
    if tries < 20, top.isBeingPresented || top.presentedViewController != nil {
      // 等的时候又要开别的页：这一次作废，免得回头把新的那页顶掉
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { if mine == turn { show(r, tries: tries + 1) } }
      return
    }
    Voice.me.giveUp() // 正在听你说话的话，把话筒和声音让出来
    let f = RoadFlow(r)
    let h = UIHostingController(rootView: RoadView(f: f))
    h.modalPresentationStyle = .overFullScreen
    h.modalTransitionStyle = .crossDissolve
    h.overrideUserInterfaceStyle = .dark
    h.modalPresentationCapturesStatusBarAppearance = true // 不写这句，听雨、读书时状态栏藏不掉
    h.view.accessibilityViewIsModal = true // 旁白不要念到底下那一层
    f.close = { [weak h, weak f] in
      guard let f, !f.gone else { return } // 只收一次
      f.end()
      h?.dismiss(animated: true)
      if flow === f { host = nil; flow = nil }
      NotificationCenter.default.post(name: .init("benwo.refresh"), object: nil)
    }
    host = h
    flow = f
    top.present(h, animated: r.mode == "self")
  }

  /// 快捷指令或通知留下的「该停一下」
  static func check() {
    guard topVC() != nil, let r = RoadStore.me.pending else { return }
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
  @Published var road: String { didSet { aim() } }
  @Published var screen = "" { didSet { aim() } }
  @Published var landed = false     // 镜头推到纸上了：字可以出来
  @Published var breathOver = false // 气呼完了：那三个字收起来
  private(set) var fromPaper = false
  /// 认原因时的那句「现在出来是因为」
  let reason: String
  private let floor: [String]     // 改成别的路时，门不许比这几条松
  let cam: RoadCamera
  private var heading = false       // 镜头从小屋出发了
  @Published var fill = 0.0
  @Published var secs = 0
  @Published var over = false
  @Published var went = false      // 到点以后选了「继续」
  @Published var did = false
  @Published var toast = ""
  @Published var pageNo = 0
  @Published var text = "" { didSet { moved = Date() } }
  @Published var raining = false
  @Published var why: RoadStore.Why?
  let unsure: Bool
  var close: () -> Void = {}
  private var settled = false
  private var hitT: Int64 = 0
  private var t0 = Date()
  private var shown = Date()
  private var moved = Date()       // 上次有动静
  private var turned = 0
  private var timer: Timer?
  private var autoAt: Date?
  private(set) var gone = false     // 收掉了
  private var leaving = false       // 正在送你去学习 App
  private var light: CGFloat?       // 压暗以前的亮度
  private var dark = false
  private let st = RoadStore.me
  static var fast = false

  init(_ r: RoadStore.Reach) {
    mode = r.mode; app = r.app; label = r.label; trial = r.trial; unsure = r.unsure
    _road = Published(wrappedValue: r.road); guessed = r.road
    // 点通知进来的没带原因：现认一次，认得一样才写
    if let w = r.why { reason = w } else if r.mode == "gate" {
      let now = Roads.nowMs(), g = Roads.recognise(RoadStore.me.state, RoadStore.me.sig(now), now)
      reason = g.road == r.road ? g.why : ""
    } else { reason = "" }
    if r.mode == "gate" {
      let now = Roads.nowMs()
      floor = [r.road, r.floor ?? Roads.natural(RoadStore.me.state, RoadStore.me.sig(now), now)]
    } else { floor = [] }
    cam = RoadCamera(at: .place(r.mode == "gate" ? "now" : r.road), fast: Self.fast,
                     still: UIAccessibility.isReduceMotionEnabled || UserDefaults.standard.bool(forKey: "flutter.sceneStill"), lamp: r.mode == "gate")
    cam.near = { [weak self] s in self?.near(s) }
    cam.landed = { [weak self] s in self?.land(s) }
    Book.warm()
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
      let breath: Double = Self.fast ? 0 : (road == Roads.avoid ? 6 : 3)
      // 光球先飞进小屋（镜头会等它）；最后 3 秒那口气，镜头开始走。不走路时等呼完再换过去
      if !cam.instant {
        DispatchQueue.main.asyncAfter(deadline: .now() + (breath - 3)) { [weak self] in
          guard let self, !self.gone, self.screen == "breathe" else { return }
          self.heading = true
          self.aim()
        }
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + breath) { [weak self] in
        guard let self, !self.gone, self.screen == "breathe" else { return }
        self.breathOver = true
        self.heading = true
        self.aim()
        if self.cam.instant || self.cam.failed { self.next(); return }
        // 一般是快到的时候（near）换页；图备得太慢也不让人一直干等
        DispatchQueue.main.asyncAfter(deadline: .now() + 7) { [weak self] in self?.next() }
      }
    }
    aim()
  }

  // ---------------- 镜头 ----------------

  /// 这一页镜头该在哪
  private func aim() {
    if screen.isEmpty { return }
    let k = hb.kind
    var to = TripPath.Spot.place(road), nearer = false
    var then: [TripPath.Spot] = []
    switch screen {
    case "breathe":
      if !heading { to = .place("now"); then = [.place(road)] }
    case "do":
      if k == "read" { to = .paper("bored") } else if k == "sound" || k == "timer" { nearer = true }
    case "write": to = .paper("avoid")
    case "after": nearer = k == "sound" || k == "timer" || k == "read" || k == "step"
    default: break
    }
    // 做事要用的那一段先备好
    if ["breathe", "ask", "which", "why"].contains(screen) {
      if k == "read" { then.append(.paper("bored")) }
      if k == "step" { then.append(.paper("avoid")) }
    }
    var wasPaper = false
    if case .paper = cam.goal { wasPaper = true }
    fromPaper = wasPaper && to != cam.goal
    if to != cam.goal { landed = false }
    cam.head(to, close: nearer, then: then)
  }

  private func next() {
    guard screen == "breathe", !gone else { return }
    unsure ? go("which") : ask()
  }

  /// 快到那条路的地方了
  private func near(_ s: TripPath.Spot) {
    if breathOver && s == .place(road) { next() }
  }

  /// 推到纸上了：翻页的时间从现在算
  private func land(_ s: TripPath.Spot) {
    guard case .paper = s, s == cam.goal, !landed else { return }
    shown = Date()
    landed = true
    tell()
  }

  func go(_ s: String) { autoAt = nil; fill = 0; moved = Date(); screen = s; tell() }

  /// 还在走新路。开着就锁屏忘了的不算：过了 10 分钟再伸手，要重新呼一口气
  var busy: Bool {
    if gone { return false }
    if screen == "do" && (hb.kind == "sound" || hb.kind == "timer") { return Date().timeIntervalSince(t0) < 3600 }
    return ["do", "write", "after"].contains(screen) && Date().timeIntervalSince(moved) < 600
  }

  /// 换了一页：旁白从新的第一行念起
  private func tell() {
    if UIAccessibility.isVoiceOverRunning { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { UIAccessibility.post(notification: .screenChanged, argument: nil) } }
  }

  // ---------------- 规则 ----------------

  var gate: Roads.Gate? { Roads.gate(st.state, road, Roads.nowMs(), floor: floor) ?? (trial ? Roads.trial(st.state, road) : nil) }
  var hb: Roads.Habit { st.state[road].h }
  var amount: Int { let r = st.state[road]; return r.h.ladder[Roads.amountIdx(st.state, r, Roads.nowMs())] }
  var task: String { st.nextTask() }
  var works: Bool { Roads.oftenWorks(st.state, app, st.sig(Roads.nowMs()).minute) }

  func ask() {
    // 选了学习 App 却还没选软件：先改回读书，按钮上的字才对
    if hb.kind == "app" && st.opt("app").isEmpty { st.edit { Roads.setHabit(&$0, self.road, "read") } }
    guard let g = gate else { settled = true; close(); return }
    go("ask")
    // 累的时候人只挑最省力的：什么都不按，就等于走新路。开着旁白时 5 秒念不完，等他自己按
    if g.auto && !Self.fast && !UIAccessibility.isVoiceOverRunning { autoAt = Date().addingTimeInterval(5.2); withAnimation(.linear(duration: 5)) { fill = 1 } }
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

  /// 旁白的「返回」手势：和按最下面那个字一样
  func quit() {
    switch screen {
    case "do", "out", "write": finish()
    case "after", "worth", "bye": close()
    default: leave()
    }
  }

  /// 你直接回桌面、锁屏，或者切走了
  func away() {
    // 雨声接着放；去拍照、去学习 App 是新习惯本身
    if leaving || raining || ["do", "out", "after", "bye", "worth", "write"].contains(screen) { return }
    if mode == "gate" { settle(Roads.left) }
    close()
  }

  func end() {
    if gone { return }
    gone = true
    autoAt = nil
    timer?.invalidate()
    stopSound()
    UIApplication.shared.isIdleTimerDisabled = false
    bright()
  }

  /// 屏幕亮回来
  private func bright() {
    if let l = light, dark { UIScreen.main.brightness = l }
    light = nil
    dark = false
  }

  /// 压暗的是整台手机：离开本我就还回去，回来再压暗
  func front(_ on: Bool) {
    guard let l = light, on != dark else { return }
    dark = on
    if on { light = UIScreen.main.brightness; UIScreen.main.brightness = 0.08 } else { UIScreen.main.brightness = l }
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
        if UIApplication.shared.applicationState == .active { self.front(true) }
      }
    }
    if k == "timer" { UIApplication.shared.isIdleTimerDisabled = true }
    if k == "app" { study(); return }
    go("do")
  }

  func sound() { if Rain.me.on { Rain.me.stop() } else { Rain.me.start(loud: true) }; objectWillChange.send() }

  private func tick() {
    if let a = autoAt, Date() >= a, screen == "ask" { autoAt = nil; start(); return }
    // 读书、写字的字要等纸出来。不管画面卡在哪，最多等 9 秒：换成一张白纸，字先出来
    if !landed, screen == "write" || (screen == "do" && hb.kind == "read"), Date().timeIntervalSince(moved) > 9 {
      cam.fail()
      land(cam.goal)
    }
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
    moved = Date()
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
    leaving = true // 切走时会先收到「进了后台」，那不是放弃
    UIApplication.shared.open(u) { ok in
      self.leaving = false
      if ok { self.achieved(); self.close() } else { self.st.edit { Roads.setHabit(&$0, self.road, "read") }; self.say("那个 App 打不开，先读一页。"); self.start() }
    }
  }

  func wrote() {
    let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.count < 2 { say("写几个字就行。"); return }
    st.setFirstStep(s)
    achieved()
    after()
  }

  // ---------------- 好点了吗 / 值吗 / 还是进去 ----------------

  func after() {
    UIApplication.shared.isIdleTimerDisabled = false
    bright()
    go("after")
  }

  func feel(_ v: Int) {
    st.edit { s in if let i = s[self.road].hits.lastIndex(where: { $0.t == self.hitT }) { s[self.road].hits[i].f = v } }
    let w = Roads.week(st.state[road], Roads.nowMs())
    say(v == 0 ? "记下了。主页的「拦截」里能换一个新习惯。" : "这周走新路第 \((w[Roads.selfGo] ?? 0) + (w[Roads.new] ?? 0)) 次。")
    mode == "gate" ? go("bye") : close()
  }

  func price(_ v: Int) { Notes.price(v, road, calm: mode == "calm"); say("记下了。"); close() }

  /// 还是进去：给 10 分钟
  func enter() {
    if did { settled = false }
    settle(Roads.old)
    st.allow("pass", road, Roads.passMin)
    Locker.pass(Roads.passMin)
    st.pull()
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
    UIAccessibility.post(notification: .announcement, argument: s)
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in if self?.toast == s { self?.toast = "" } }
  }
}

// ======================= 画面 =======================

enum Ink {
  static let night = Color(red: 0.008, green: 0.012, blue: 0.012) // 软件里别的页面的底 #020303
  static let dark = Color(red: 0.043, green: 0.047, blue: 0.055)
  static let card = Color(red: 0.082, green: 0.090, blue: 0.102)
  static let line = Color(red: 0.169, green: 0.180, blue: 0.200)
  static let ink = Color(red: 0.945, green: 0.953, blue: 0.961)
  static let dim = Color(red: 0.733, green: 0.749, blue: 0.765)
  static let silver = Color(red: 0.914, green: 0.925, blue: 0.933)  // 银白 #E9ECEE
  static let paper = Color(red: 0.102, green: 0.110, blue: 0.122)   // 纸上的墨 #1A1C1F
  static let onPaper = Color(red: 0.933, green: 0.941, blue: 0.949) // 墨色按钮上的字 #EEF0F2
}

/// 字号跟着手机的「文字大小」走；大标题放大得慢一点，免得一个字占一行
struct Zi: ViewModifier {
  @ScaledMetric private var size: CGFloat
  private let weight: Font.Weight
  init(_ s: CGFloat, _ w: Font.Weight) {
    _size = ScaledMetric(wrappedValue: s, relativeTo: s >= 28 ? .largeTitle : .body)
    weight = w
  }
  func body(content: Content) -> some View { content.font(.system(size: size, weight: weight)) }
}

/// 拉丝银的大按钮；fill 是「什么都不按就开始」的进度
struct SilverButton: View {
  let title: String
  var fill = 0.0
  let tap: () -> Void
  var body: some View {
    Button(action: tap) {
      Text(title).zi(18, .semibold).foregroundStyle(Color(red: 0.05, green: 0.06, blue: 0.07)).multilineTextAlignment(.center)
        .padding(.horizontal, 20).padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 60)
        .background(alignment: .leading) {
          GeometryReader { g in Color(red: 0.063, green: 0.078, blue: 0.094).opacity(0.32).frame(width: g.size.width * fill) }
        }
        .clipShape(Capsule())
        .background(Slab(stuff: .steel))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
    }.buttonStyle(PressStyle())
  }
}

/// 印在纸上的按钮：实心墨色是主要的那个，另一个只描边
struct InkButton: View {
  let title: String
  var solid = true
  let tap: () -> Void
  var body: some View {
    Button(action: tap) {
      Text(title).zi(17, .semibold).foregroundStyle(solid ? Ink.onPaper : Ink.paper).multilineTextAlignment(.center)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(solid ? Ink.paper : Ink.paper.opacity(0.08), in: Capsule())
        .overlay(Capsule().strokeBorder(Ink.paper.opacity(solid ? 0 : 0.4), lineWidth: 1))
        .contentShape(Capsule())
    }.buttonStyle(PressStyle())
  }
}

/// 过一会儿才浮出来（镜头还在从纸上退回来时，白字先等一等）
struct Late: ViewModifier {
  let wait: Double
  @State private var on = false
  func body(content: Content) -> some View {
    content.opacity(on ? 1 : 0).onAppear { withAnimation(.easeIn(duration: 0.8).delay(wait)) { on = true } }
  }
}

struct PressStyle: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View {
    c.label.scaleEffect(c.isPressed ? 0.965 : 1).animation(.spring(response: 0.28, dampingFraction: 0.7), value: c.isPressed)
  }
}

extension View {
  func zi(_ s: CGFloat, _ w: Font.Weight = .regular) -> some View { modifier(Zi(s, w)) }
  /// 暗的金属小按钮
  func glassPill() -> some View { background(Slab(stuff: .pill)) }
}

struct GlassPill: View {
  let title: String
  var height: CGFloat = 52
  let tap: () -> Void
  var body: some View {
    Button(action: tap) {
      Text(title).zi(16, .medium).foregroundStyle(Ink.ink).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: height)
        .glassPill().contentShape(Capsule())
    }.buttonStyle(PressStyle())
  }
}

struct RoadView: View {
  @ObservedObject var f: RoadFlow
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
          Text(f.toast).zi(15).foregroundStyle(Ink.ink).padding(.horizontal, 18).padding(.vertical, 12).background(Ink.card, in: Capsule()).padding(.bottom, 12)
        }.transition(.opacity)
      }
    }
    .animation(.easeInOut(duration: 0.35), value: f.screen)
    .animation(.easeInOut(duration: 0.25), value: f.toast)
    .animation(.easeInOut(duration: 0.7), value: f.landed)
    .statusBarHidden((f.screen == "do" && f.hb.kind == "sound") || f.landed)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2) // 再大，三个并排的按钮就放不下了
    .accessibilityAction(.escape) { f.quit() }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in f.away() }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in f.front(false) }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in f.front(true) }
  }

  /// 写字、读书：镜头推到纸占满
  private var onSheet: Bool { f.screen == "write" || (f.screen == "do" && f.hb.kind == "read") }

  /// 一镜到底的画面，上面按需要垫一层很淡的明暗让字看得清
  private var picture: some View {
    ZStack {
      RoadScene(cam: f.cam)
      // 字在下半截：书页、灯下的纸比较亮，垫暗一点
      LinearGradient(stops: [.init(color: .clear, location: 0.34), .init(color: Ink.dark.opacity(0.48), location: 0.66), .init(color: Ink.dark.opacity(0.6), location: 1)], startPoint: .top, endPoint: .bottom)
        .opacity(onSheet ? 0 : (f.screen == "breathe" ? 0.5 : 1))
      // 「为什么」字多，整个再压暗一点
      LinearGradient(colors: [.clear, Ink.dark.opacity(f.screen == "why" ? 0.62 : 0)], startPoint: .top, endPoint: .center)
      Ink.dark.opacity(f.screen == "do" && f.hb.kind == "sound" && f.secs > 8 ? 0.45 : 0).animation(.easeInOut(duration: 4), value: f.secs > 8)
    }
    .ignoresSafeArea()
    .accessibilityHidden(true)
  }

  @ViewBuilder private var content: some View {
    switch f.screen {
    case "breathe": breathe
    case "ask": ask
    case "which": which
    case "why": whyPage
    case "do", "out": doing
    case "write": if f.landed { write.transition(.opacity) } else { Color.clear }
    case "after": three("好点了吗？", "按一下就行。", [("好一点", 2), ("一样", 1), ("更差", 0)], f.feel, enter: f.mode == "gate" && f.gate?.enter == 1).modifier(Late(wait: f.fromPaper ? 0.9 : 0))
    case "worth": three(f.mode == "calm" ? "这段值吗？" : "刚才值吗？", "照实说，它只记账。", [("值", 2), ("一般", 1), ("不值", 0)], f.price, enter: false)
    case "bye": bye.modifier(Late(wait: f.fromPaper ? 0.9 : 0))
    default: EmptyView()
    }
  }

  private func title(_ s: String, _ size: CGFloat = 34) -> some View {
    Text(s).zi(size, .bold).foregroundStyle(Ink.ink).shadow(color: .black.opacity(0.55), radius: 14).fixedSize(horizontal: false, vertical: true)
  }
  private func sub(_ s: String, _ size: CGFloat = 16) -> some View {
    Text(s).zi(size).foregroundStyle(Ink.ink.opacity(0.80)).shadow(color: .black.opacity(0.6), radius: 10).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
  }
  private func low(_ s: String, _ size: CGFloat = 15, _ tap: @escaping () -> Void) -> some View {
    Button(action: tap) { Text(s).zi(size).foregroundStyle(Ink.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle()) }
  }

  /// 内容靠下；字调大了、手机矮的可以滚；平板上不拉成一长条
  private func bottom<V: View>(@ViewBuilder _ v: @escaping () -> V) -> some View {
    GeometryReader { g in
      ScrollView(showsIndicators: false) {
        VStack(alignment: .leading, spacing: 12) { v() }
          .padding(.horizontal, 24).padding(.top, 90).padding(.bottom, 20)
          .frame(maxWidth: 508, minHeight: g.size.height, alignment: .bottomLeading) // 508 - 两边 24 = 按钮最宽 460
          .frame(maxWidth: .infinity)
      }
    }
  }

  /// 印在纸上的东西：从上往下排，长了能滚
  private func printed<V: View>(@ViewBuilder _ v: @escaping () -> V) -> some View {
    GeometryReader { g in
      ScrollView(showsIndicators: false) {
        VStack(alignment: .leading, spacing: 14) { v() }
          .padding(.horizontal, 28).padding(.top, 36).padding(.bottom, 20)
          .frame(maxWidth: 516, minHeight: g.size.height, alignment: .topLeading) // 516 - 两边 28 = 460
          .frame(maxWidth: .infinity)
      }
    }
  }

  /// 三个字，跟着这口气亮起来、淡下去
  private var breathe: some View {
    GeometryReader { g in
      Text("呼一口气").zi(22).kerning(6 + 5 * breath).foregroundStyle(Ink.ink).opacity(0.3 + 0.7 * breath)
        .shadow(color: .black.opacity(0.6), radius: 12)
        .opacity(f.breathOver ? 0 : 1).animation(.easeOut(duration: 0.8), value: f.breathOver)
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
          if !f.task.isEmpty { nextLine(f.task, big: f.road == Roads.avoid) }
          // 你改过原因以后，原来那句就不对了
          if !f.reason.isEmpty && f.road == f.guessed { sub("现在出来是因为：\(f.reason)", 13) }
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
        Button { f.work() } label: { Text("我来做事").zi(15).foregroundStyle(Ink.ink).padding(.horizontal, 18).frame(minHeight: 44) }
          .glassPill().padding(.leading, 20).padding(.top, 8)
      }
    }
  }

  /// 躲事时要做的就是这件事：字大一点
  private func nextLine(_ t: String, big: Bool) -> some View {
    let size: CGFloat = big ? 21 : 16
    let weight: Font.Weight = big ? .semibold : .regular
    return Text("下一件：\(t)").zi(size, weight).foregroundStyle(Ink.ink).shadow(color: .black.opacity(0.6), radius: 10).lineLimit(2)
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
      Text(f.why?.why ?? "手机答应给你，却没有给。换一条路，去真的有的地方。").zi(17).foregroundStyle(Ink.ink).lineSpacing(6).fixedSize(horizontal: false, vertical: true)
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
          low("听够了") { f.finish() }.padding(.top, 60).frame(maxWidth: 240)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
        Button { f.sound() } label: { Text(Rain.me.on ? "静音" : "开声音").zi(15).foregroundStyle(Ink.ink).padding(.horizontal, 18).frame(minHeight: 44) }
          .glassPill().padding(.leading, 20).padding(.top, 8)
      }
    case "read": if f.landed { read.transition(.opacity) } else { Color.clear }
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
        if f.hb.k == "start" && !f.task.isEmpty { Text(f.task).zi(20, .semibold).foregroundStyle(Ink.ink) }
        big(f.clock)
        sub(f.over && !f.went ? "到了。继续，还是停？" : (f.went ? "接着做，时间往上走。" : (f.did ? "记上了。" : (["eyes": "闭上眼睛，到了会轻轻震一下。", "stretch": "站起来，伸一伸肩膀和腰。", "desk": "只收眼前这一块。"][f.hb.k] ?? "写差一点也行，先写第一句。"))))
        if f.over && !f.went { SilverButton(title: "继续") { f.went = true }.padding(.top, 8) }
        low("停在这里") { f.finish() }
      }
    }
  }

  private func big(_ s: String) -> some View { Text(s).zi(76, .thin).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(Ink.ink).shadow(color: .black.opacity(0.5), radius: 16).contentTransition(.numericText()) }

  private var read: some View {
    printed {
      let p = Book.page()
      Text(p.0).zi(22, .semibold).foregroundStyle(Ink.paper).fixedSize(horizontal: false, vertical: true)
      Text(p.1).zi(18).foregroundStyle(Ink.paper).lineSpacing(12).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 16)
      if !f.readNote.isEmpty { Text(f.readNote).zi(14).foregroundStyle(Ink.paper).frame(maxWidth: .infinity) }
      HStack(spacing: 10) {
        InkButton(title: "就读到这里", solid: false) { f.stopReading() }
        InkButton(title: "下一页") { withAnimation { f.turn() } }
      }
    }
    .id(f.pageNo).transition(.opacity) // 翻页：淡过去，回到最上面
  }

  private var write: some View {
    printed {
      Text("写下第一步").zi(30, .bold).foregroundStyle(Ink.paper)
      Text(f.task.isEmpty ? "小到 2 分钟能做完，比如「打开文档」。" : f.task).zi(16).foregroundStyle(Ink.paper).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
      TextField("", text: $f.text, prompt: Text("第一步是……").foregroundColor(Ink.paper.opacity(0.65))).zi(19).foregroundStyle(Ink.paper).tint(Ink.paper).focused($typing)
        .submitLabel(.done).onSubmit { f.wrote() }.accessibilityLabel("第一步") // 矮屏上键盘会挡住下面的按钮，键盘上也能交
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.paper.opacity(0.4)).frame(height: 1) }
        .onAppear { typing = true }
      InkButton(title: "写好了") { f.wrote() }.padding(.top, 8)
      InkButton(title: "先不写", solid: false) { f.leave() }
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
