// 换路页的镜头走哪一段、走到哪、要备哪些图。只有计算，GitHub 上的苹果电脑测得到（tool/ios_logic_test）。
// 镜头的走法照 lib/ui/kit/trip.dart。
import Foundation

enum TripPath {
  /// 停在哪：一个地方；或者纸占满整屏（书页那边 bored，台灯下的纸那边 avoid）
  enum Spot: Equatable {
    case place(String)
    case paper(String)
  }

  /// 怎么过去：沿一段镜头走（p 从 from 到 to，倒着走就是倒放）；或者暗一下换地方
  enum Move: Equatable {
    case ride(shot: String, from: Double, to: Double, seconds: Double)
    case dip(to: String, seconds: Double)
  }

  static let ride = 4.4

  // ---------------- 开头：光球从湖上飞进小屋的窗 ----------------

  static let lampFx = "lamp_in"
  static let lake = ["lamp/near", "lamp/far", "lamp/wide"]
  static let lampSeconds = 2.8
  /// 前面这一截是吸气，光球胀大；后面呼气，它飞走
  static let inhale = 0.35
  static var lampNeeds: [Res] { [Res.fx(lampFx)] + lake.map(Res.art) }
  /// 走了 dt 秒以后到哪：小屋备好了才动身，卡一下也不跳过去
  static func lamp(_ at: Double, _ dt: Double, ready: Bool) -> Double { ready ? min(1, at + min(dt, 0.05) / lampSeconds) : at }

  /// 等图等了多久，只数画面在动的时间：切去别的 App 的那一段不算，不然一回来就当成「图用不了」，换成不动的照片
  struct Patience {
    private(set) var sum = 0.0
    private var last: Double?
    /// 又等了一下。返回是不是等太久了：字要等纸出来才写得上去，所以等纸的时候最多 5 秒，别的 12 秒
    mutating func wait(_ t: Double, paper: Bool = false) -> Bool {
      if let l = last, t > l, t - l < 2 { sum += t - l }
      last = t
      return sum > (paper ? 5 : 12)
    }
    mutating func reset() { sum = 0; last = nil }
  }

  /// 书页占满整屏的位置；纸那一边是 1 减它
  static let pageP = 0.47
  static let page = "trip_bored_avoid"

  static func paperP(_ side: String) -> Double { side == "bored" ? pageP : 1 - pageP }

  /// 下一步怎么走。已经到了返回 nil
  static func next(_ at: Spot, _ goal: Spot) -> Move? {
    if at == goal { return nil }
    switch (at, goal) {
    case let (.place(x), .place(y)):
      // 从小屋出发：推窗、穿云，一口气 4.4 秒
      if x == "now" && ["tired", "bored", "avoid"].contains(y) { return .ride(shot: "trip_now_\(y)", from: 0, to: 1, seconds: ride) }
      if x == "bored" && y == "avoid" { return .ride(shot: page, from: 0, to: 1, seconds: 2.7) }
      if x == "avoid" && y == "bored" { return .ride(shot: page, from: 1, to: 0, seconds: 2.7) }
      return .dip(to: y, seconds: 0.7)
    case let (.place(x), .paper(s)):
      if x == s { return .ride(shot: page, from: s == "bored" ? 0 : 1, to: paperP(s), seconds: 2.3) }
      return next(at, .place(s))
    case let (.paper(s), .place(y)):
      if y == "bored" { return .ride(shot: page, from: paperP(s), to: 0, seconds: 2) }
      if y == "avoid" { return .ride(shot: page, from: paperP(s), to: 1, seconds: 2) }
      return .dip(to: y, seconds: 0.7)
    case let (.paper(s), .paper(t)):
      return .ride(shot: page, from: paperP(s), to: paperP(t), seconds: 0.6)
    }
  }

  /// 一段走完停在哪
  static func end(_ m: Move) -> Spot {
    switch m {
    case let .dip(y, _): return .place(y)
    case let .ride(shot, _, to, _):
      let q = shot.split(separator: "_").map(String.init) // trip, a, b
      if to <= 0 { return .place(q[1]) }
      if to >= 1 { return .place(q[2]) }
      return .paper(to < 0.5 ? q[1] : q[2])
    }
  }

  static func smooth(_ x: Double) -> Double {
    let t = min(1, max(0, x))
    return t * t * (3 - 2 * t)
  }

  /// 暗一下换地方：亮度 1 → 0 → 1，走到一半换
  static func dipExpo(_ t: Double, _ seconds: Double) -> Double { min(1, abs(2 * t / seconds - 1)) }

  // ---------------- 要备哪些东西 ----------------

  /// fx 着色器；art 图（名字里的 now 到时候按钟点换）
  enum Res: Hashable {
    case fx(String)
    case art(String)
  }

  /// 这段着色器要的图，按贴图的顺序
  static func art(_ fx: String) -> [String] {
    let q = fx.split(separator: "_").map(String.init)
    if q.count == 2 { return [q[1], q[1] + "_aux"] } // place_x
    var l = [q[1], q[1] + "_aux", q[2], q[2] + "_aux"]
    if fx == "trip_now_bored" { l.append("cloud") }
    return l
  }

  private static func shader(_ fx: String) -> [Res] { [Res.fx(fx)] + art(fx).map(Res.art) }

  static func needs(_ s: Spot) -> [Res] {
    switch s {
    case let .place(x): return shader("place_\(x)")
    case .paper: return shader(page)
    }
  }

  static func needs(_ m: Move) -> [Res] {
    switch m {
    case let .dip(y, _): return needs(.place(y))
    case let .ride(shot, _, _, _):
      // 到了以后停住用的那一段也先备好，别在到站时卡一下
      return shader(shot) + needs(end(m))
    }
  }

  /// 从 at 走到 goal 一路要用的
  static func needs(from at: Spot, to goal: Spot) -> [Res] {
    var s = at, l = needs(at)
    for _ in 0..<4 {
      guard let m = next(s, goal) else { break }
      l += needs(m)
      s = end(m)
    }
    return l
  }

  // ---------------- 其它 ----------------

  /// 小屋按钟点换：清晨、白天、傍晚、晚上（照 trip.dart 的 sky）
  static func sky(_ hour: Double) -> String {
    if hour < 5.6 || hour >= 19.4 { return "now" }
    if hour < 8 { return "now_dawn" }
    if hour < 17 { return "now_day" }
    return "now_dusk"
  }

  /// 画多大（相对屏幕真实像素）：一开始最多约 160 万像素；quality 是跟不上以后打的折扣，不低于 0.4
  static func scale(pixels: Double, quality: Double) -> Double {
    let cap = min(1, (1_600_000 / max(1, pixels)).squareRoot())
    return max(min(cap, 0.4), cap * quality)
  }
}

/// 镜头：在哪、要去哪、走到哪了。画面（TripCanvas）每画一帧让它走一步
@MainActor
final class RoadCamera {
  private(set) var at: TripPath.Spot
  private(set) var goal: TripPath.Spot
  private(set) var move: TripPath.Move?
  private(set) var close = 0.0
  private(set) var failed = false
  /// 开头走了多少：0 光球在湖上，1 已经在窗里（没有开头也是 1）
  private(set) var intro: Double
  /// 画面第一次出来是什么时候
  var lit: Double?
  /// 「画面会动」关了、系统开了「减弱动态效果」
  let still: Bool
  /// 不走路，直接到位（still，或者测试时的 RoadFlow.fast）
  let instant: Bool
  private var closeTo = 0.0
  private var extra: [TripPath.Spot] = []
  private var began = 0.0
  private var patience = TripPath.Patience()
  private var toldNear = false
  private var toldLanded = false

  /// 哪块画面在画它。换了一块画面时，旧的那块收尾不能把新的接线拆掉
  weak var eye: AnyObject?
  var ready: (([TripPath.Res]) -> Bool)?
  var poke: (() -> Void)?
  /// 差 0.4 秒就到了
  var near: ((TripPath.Spot) -> Void)?
  /// 到了，画面也备好了
  var landed: ((TripPath.Spot) -> Void)?

  init(at: TripPath.Spot, fast: Bool, still: Bool, lamp: Bool = false) {
    self.at = at
    goal = at
    self.still = still
    instant = still || fast
    intro = lamp && !instant ? 0 : 1
  }

  /// 要去哪；close：到了以后走近；then：之后可能还要去哪（先备好）
  func head(_ to: TripPath.Spot, close on: Bool, then: [TripPath.Spot]) {
    closeTo = on ? 1 : 0
    extra = then
    if to != goal {
      goal = to
      toldNear = false
      toldLanded = false
      patience.reset()
    }
    poke?()
  }

  var moving: Bool { (intro > 0 && intro < 1) || move != nil || abs((at == goal ? closeTo : 0) - close) > 0.002 }

  /// 现在要备着的，按先后排好：眼前的、路上的、目的地的、做事要用的。不在里面的图可以放掉
  var wanted: [TripPath.Res] {
    var l = intro < 1 ? TripPath.lampNeeds : []
    l += TripPath.needs(at)
    if let m = move { l += TripPath.needs(m) }
    l += TripPath.needs(from: at, to: goal)
    var s = goal
    for e in extra {
      l += TripPath.needs(from: s, to: e)
      s = e
    }
    var seen = Set<TripPath.Res>()
    return l.filter { seen.insert($0).inserted }
  }

  /// 着色器、图用不了：以后只换静止的照片
  func fail() {
    if failed { return }
    failed = true
    intro = 1
    move = nil
    poke?()
  }

  /// 开头那段用不了：直接从小屋开始
  func skipLamp() {
    intro = 1
    poke?()
  }

  func step(_ t: Double, _ dt: Double) {
    if intro < 1 && !failed {
      // 先看清光球（亮起来以后），小屋也备好了，再动身
      let ok = (lit.map { t - $0 > 0.35 } ?? false) && has(TripPath.needs(at))
      if ok { patience.reset() } else { wait(t) }
      intro = TripPath.lamp(intro, dt, ready: ok)
      if intro < 1 { return }
      poke?()
    }
    if instant || failed {
      at = goal
      move = nil
      close = closeTo
      if failed || has(TripPath.needs(at)) { arrive() } else { wait(t) }
      return
    }
    if let m = move {
      let u = t - began, end = TripPath.end(m)
      let seconds: Double
      switch m {
      case let .ride(_, _, _, s): seconds = s
      case let .dip(y, s):
        seconds = s
        if u >= s / 2 && at != .place(y) { at = .place(y); close = 0 }
      }
      if end == goal && u >= seconds - 0.4 { tellNear() }
      if u >= seconds {
        at = end
        move = nil
        poke?()
      }
      return
    }
    let target = at == goal ? closeTo : 0
    close += (target - close) * (1 - exp(-dt * 1.9))
    if abs(target - close) < 0.0005 { close = target }
    if at != goal, let m = TripPath.next(at, goal) {
      // 走近着的时候先退回来，再走下一段
      if case .ride = m, close > 0.02 { return }
      // 那一段还没备好就等
      if has(TripPath.needs(m)) {
        move = m
        began = t
        patience.reset()
        poke?()
      } else {
        wait(t)
      }
    } else if has(TripPath.needs(at)) {
      patience.reset()
      arrive()
    } else {
      wait(t)
    }
  }

  private func has(_ l: [TripPath.Res]) -> Bool { ready?(l) ?? false }

  /// 等了太久：当它用不了
  private func wait(_ t: Double) {
    if ready == nil { return }
    var paper = false
    if case .paper = goal { paper = true }
    if patience.wait(t, paper: paper) { fail() }
  }

  private func tellNear() {
    if toldNear { return }
    toldNear = true
    let g = goal
    DispatchQueue.main.async { [weak self] in self?.near?(g) }
  }

  private func arrive() {
    tellNear()
    if toldLanded { return }
    toldLanded = true
    let g = goal
    DispatchQueue.main.async { [weak self] in self?.landed?(g) }
  }

  /// 这一帧画什么
  func view(_ t: Double) -> (fx: String, p: Double, close: Double, expo: Double) {
    if case let .ride(shot, from, to, seconds)? = move {
      return (shot, from + (to - from) * TripPath.smooth((t - began) / seconds), 0, 1)
    }
    var expo = 1.0
    if case let .dip(_, seconds)? = move { expo = TripPath.dipExpo(t - began, seconds) }
    switch at {
    case let .place(x): return ("place_\(x)", 0, close, expo)
    case let .paper(s): return (TripPath.page, TripPath.paperP(s), 0, expo)
    }
  }
}
