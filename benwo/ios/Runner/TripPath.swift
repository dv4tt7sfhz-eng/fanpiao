// 换路页的镜头走哪一段、走到哪、要备哪些图。只有计算，GitHub 上的苹果电脑测得到（tool/ios_logic_test）。
// 镜头的走法照 lib/ui/kit/trip.dart。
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
