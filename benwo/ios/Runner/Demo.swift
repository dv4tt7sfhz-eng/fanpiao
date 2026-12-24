import Foundation

/// 只在调试版里有用：GitHub 上截图时用启动参数 -bwShot 打开某一屏，并放一些假数据。正式版永远是空的。
enum Demo {
  static var name: String {
    #if DEBUG
    return UserDefaults.standard.string(forKey: "bwShot") ?? ""
    #else
    return ""
    #endif
  }

  #if DEBUG
  @MainActor static func run() {
    let n = name
    if n.isEmpty || n == "setup" { return }
    let now = Roads.nowMs(), s = RoadStore.me
    s.edit { st in
      st = Roads.State()
      st.started = now - 9 * Roads.day
      st.buildAt = now - 6 * Roads.day
      for i in st.roads.indices {
        st.roads[i].stage = 1
        st.roads[i].stageAt = now - 6 * Roads.day
        for k in 0..<9 { st.roads[i].hits.append(Roads.Hit(t: now - Int64(9 - k) * 13 * Roads.hour, r: k % 4 == 1 ? "old" : (k % 3 == 0 ? "self" : "new"), p: "douyin", w: k % 4 == 1 ? 0 : -1)) }
      }
    }
    let day = Roads.dayStart(now)
    var sh = ShareSide()
    sh.on = n != "shareoff"; sh.startedAt = now - Roads.hour; sh.beat = now; sh.frames = 5120; sh.reads = 96; sh.readMs = 210; sh.freeMB = 27
    func g(_ from: Int64, _ m: Int64, _ a: String, _ t: [String: Int], _ s: [String], _ f: Int, cat: String? = nil) {
      let k = Catalog.app(a)!, b = max(day + 60_000, now - from * Roads.min)
      sh.segments.append(Segment(id: b, end: b + m * Roads.min, app: a, label: k.label, cat: cat ?? k.cat, topics: t, titles: s, flips: f))
    }
    g(150, 24, "chaoxing", ["学习": 9], ["第三章 数组 随堂练习"], 4)
    g(120, 6, "wechat", [:], [], 0)
    g(110, 31, "douyin", ["航拍影视": 12, "搞笑": 9, "美食": 3], ["新手航拍一定要会的三个运镜"], 142)
    g(70, 18, "bili", ["学习": 8], ["高等数学 第九讲 函数的微分"], 6, cat: "study")
    g(45, 12, "xhs", ["旅行": 5, "美食": 3], ["大阪三天两晚怎么走最省钱"], 48)
    g(9, 8, "douyin", ["科技": 4, "搞笑": 3], ["这个机器人会自己叠衣服"], 37)
    if n.hasPrefix("share") { Bridge.write("share.json", sh); s.pull() } else { Bridge.write("share.json", { var x = sh; x.on = true; return x }()); s.pull() }
    Task { @MainActor in
      try? await Task.sleep(nanoseconds: 6_000_000_000)
      RoadFlow.fast = n != "breathe"
      let p = n.split(separator: "-").map(String.init)
      switch p[0] {
      case "share", "shareoff": GuardPlugin.sheet { ShareView(close: $0) }
      case "shortcut": GuardPlugin.sheet { ShortcutView(close: $0) }
      case "breathe": RoadPresenter.show(.init(mode: "gate", road: Roads.bored, app: "douyin", label: "抖音"))
      case "gate": RoadPresenter.show(.init(mode: "gate", road: p[1], app: "douyin", label: "抖音"))
      case "which": RoadPresenter.show(.init(mode: "gate", road: Roads.avoid, app: "douyin", label: "抖音", unsure: true))
      case "self": RoadPresenter.show(.init(mode: "self", road: p[1], app: "", label: ""))
      case "worth": RoadPresenter.show(.init(mode: "worth", road: Roads.bored, app: "douyin", label: "抖音"))
      default: break
      }
    }
  }
  #endif
}
