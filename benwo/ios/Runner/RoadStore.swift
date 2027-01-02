import Foundation
import UIKit
import UserNotifications
import WidgetKit

/// 三条路在 iPhone 上的存储：判断都在 Shared/Roads.swift，这里负责存、交给界面、执行操作，
/// 并且和共享屏幕的扩展来回递东西。照安卓的 RoadStore.kt 写。
final class RoadStore {
  static let me = RoadStore()
  private let d = UserDefaults.standard
  private(set) var state: Roads.State
  private(set) var share: ShareSide
  private(set) var side: AppSide

  private static let file: URL = {
    let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("benwo")
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    return u.appendingPathComponent("roads.json")
  }()

  private init() {
    state = (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode(Roads.State.self, from: $0) } ?? Roads.State()
    side = Bridge.read("app.json", AppSide.self) ?? AppSide()
    share = Bridge.read("share.json", ShareSide.self) ?? ShareSide()
  }

  func opt(_ k: String) -> String { d.string(forKey: "o_\(k)") ?? "" }
  func setOpt(_ k: String, _ v: String) { d.set(v, forKey: "o_\(k)") }

  // ---------------- 存、同步 ----------------

  func edit(_ f: (inout Roads.State) -> Void) {
    f(&state)
    if let j = try? JSONEncoder().encode(state) { try? j.write(to: Self.file, options: .atomic) }
    push()
    lockSync()
  }

  /// 锁的规则跟着三条路走：头 3 天、三条都停着时不锁
  private func lockSync() {
    let w = !state.roads.contains { $0.stage >= Roads.build && !$0.paused }
    if Locker.conf.watching != w { Locker.change { $0.watching = w } }
    // 锁那边只记得住一段安心刷：总是交给它最近的、还没结束的那一段（原来后定的会盖掉先定的）
    let now = Roads.nowMs(), next = state.calms.first { $0.e > now }, l = Locker.conf
    let s = next.map { Double($0.s) / 1000 } ?? 0, e = next.map { Double($0.e) / 1000 } ?? 0
    if next != nil ? (l.calmS != s || l.calmE != e) : l.calmE > Double(now) / 1000 { Locker.calm(s, e) }
  }

  func editSide(_ f: (inout AppSide) -> Void) { f(&side); push() }

  /// 把最新的规则、作息、放行时间交给扩展
  func push(_ then: (() -> Void)? = nil) {
    if Bridge.shared != nil { pull() }
    side.state = state
    for i in side.state.roads.indices { side.state.roads[i].hits = side.state.roads[i].hits.suffix(30) }
    Bridge.write("app.json", side)
    // 小组件只在「哪条路做多少」变了时才刷新
    let k = state.roads.map { "\($0.habit)\($0.amount)" }.joined() + "\(side.sleep)\(side.wake)\(Roads.softToday(state, Roads.nowMs()))"
    if k != opt("widget") { setOpt("widget", k); WidgetCenter.shared.reloadAllTimelines() }
    if Bridge.shared != nil { Bridge.ring(); then?(); return }
    // 没有共享文件夹：走本机端口
    guard let j = try? JSONEncoder().encode(side) else { then?(); return }
    Loop.exchange(j) { [weak self] r in
      if let r, let s = try? JSONDecoder().decode(ShareSide.self, from: r) { Bridge.write("share.json", s); self?.take(s) } else { self?.stale() }
      then?()
    }
  }

  /// 读扩展写的记录
  func pull() {
    if let s = Bridge.read("share.json", ShareSide.self) { take(s) }
    // 锁定页上点过的按钮
    if let l = Bridge.read("taps.json", [Happen].self), !l.isEmpty {
      Bridge.write("taps.json", [Happen]())
      for h in l { Roads.record(&state, h.road, h.r, h.app, h.t) }
      if let a = Bridge.read("app.json", AppSide.self), a.handledAt > side.handledAt { side.allowUntil = a.allowUntil; side.allowKind = a.allowKind; side.allowRoad = a.allowRoad; side.handledAt = a.handledAt }
      if let j = try? JSONEncoder().encode(state) { try? j.write(to: Self.file, options: .atomic) }
    }
    stale()
  }

  /// 超过 40 秒没心跳、画面又一直在变，说明已经停了（也可能是屏幕一直没动）
  private func stale() {
    if share.on && share.reading && Roads.nowMs() - share.beat > 8000 {
      share.on = false
      share.lite = true
      share.endedBy = "这台手机认字太占内存，系统把它停了。已经换成省内存的认法，再点一次开始就行"
    }
    if share.on && !share.alive(Roads.nowMs()) { share.on = false; if share.endedBy.isEmpty { share.endedBy = "被系统停掉了" } }
  }

  private func take(_ got: ShareSide) {
    var s = got
    // 扩展还没来得及忘掉的，这边先不认，删掉的才不会又回来
    let f = Set(side.forget)
    s.segments.removeAll { f.contains($0.id) || $0.end <= side.forgetBefore }
    s.happens.removeAll { $0.t <= side.forgetBefore }
    if (s.forgot ?? 0) < side.forgetBefore { s.base = [:] }
    share = s
    let last = Int64(d.double(forKey: "happenAt"))
    let l = s.happens.filter { $0.t > last }.sorted { $0.t < $1.t }
    if l.isEmpty && s.base.isEmpty { return }
    for h in l { Roads.record(&state, h.road, h.r, h.app, h.t) }
    if !s.base.isEmpty { state.base = s.base }
    Roads.advance(&state, Roads.nowMs())
    if let t = l.last?.t { d.set(Double(t), forKey: "happenAt") }
    if let j = try? JSONEncoder().encode(state) { try? j.write(to: Self.file, options: .atomic) }
  }

  /// 正在看：开着，而且最近还有心跳
  var watching: Bool { share.on }

  // ---------------- Flutter 交过来的设置 ----------------

  static func hm(_ s: Any?) -> Int? {
    let p = (s as? String ?? "").split(separator: ":").compactMap { Int($0) }
    return p.count == 2 ? p[0] * 60 + p[1] : nil
  }

  func config(_ json: String) {
    guard let o = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] else { return }
    let p = o["profile"] as? [String: Any], g = o["goal"] as? [String: Any]
    setOpt("nextTask", g?["nextTask"] as? String ?? "")
    let days = Today.parse(g), m = o["session"] as? [String: Any]
    setOpt("focusStart", "\((m?["start"] as? NSNumber)?.int64Value ?? 0)")
    setOpt("focusEnd", "\((m?["end"] as? NSNumber)?.int64Value ?? 0)")
    editSide {
      $0.sleep = Self.hm(p?["sleep"]) ?? 23 * 60
      $0.wake = Self.hm(p?["wake"]) ?? 6 * 60 + 30
      $0.skip = o["skipApps"] as? [String] ?? []
      $0.extra = o["packages"] as? [String] ?? []
      $0.taskDay = g?["date"] as? String ?? ""
      $0.tasks = (g?["tasks"] as? [[String: Any]] ?? []).compactMap { t in
        Self.hm(t["time"]).map { AppSide.TaskLite(time: $0, done: (t["done"] as? Bool ?? false) || (t["skip"] as? Bool ?? false)) }
      }
      $0.days = days.isEmpty ? nil : days
    }
    Notes.plan()
    Notes.focus(m)
  }

  /// 下一件没做的事，按现在算
  func nextTask() -> String { Today.tasks(side.days ?? [], Date()).map(Today.next) ?? opt("nextTask") }

  func sig(_ now: Int64) -> Roads.Sig {
    let date = Date(timeIntervalSince1970: Double(now) / 1000)
    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
    return Roads.Sig(minute: c.hour! * 60 + c.minute!, sleep: side.sleep, wake: side.wake, pending: side.pending(date))
  }

  // ---------------- 伸手（快捷指令、锁定页、通知都走这里） ----------------

  struct Reach: Codable { var mode: String; var road: String; var app: String; var label: String; var unsure = false; var trial = false; var t = Roads.nowMs(); var why: String?; var floor: String? }

  /// 打开了一个刷的 App：要不要停一下。要停就把换路页准备好
  func reach(_ id: String, _ label: String) -> Bool {
    pull()
    let now = Roads.nowMs()
    if state.started == 0 || state.buildAt == 0 { edit { Roads.advance(&$0, now) } }
    if side.allowUntil > now || Roads.calmNow(state, now) != nil { return false }
    let sg = sig(now), g = Roads.recognise(state, sg, now), floor = Roads.natural(state, sg, now)
    let trial = opt("try") == "1"
    if trial { setOpt("try", "") }
    if !trial && Roads.gate(state, g.road, now, floor: [floor]) == nil {
      edit { Roads.record(&$0, g.road, Roads.seen, id, now) }
      return false
    }
    editSide { $0.handledAt = now }
    pending = Reach(mode: "gate", road: g.road, app: id, label: label, unsure: g.unsure, trial: trial, why: g.why, floor: floor)
    return true
  }

  var pending: Reach? {
    get { (d.data(forKey: "pending")).flatMap { try? JSONDecoder().decode(Reach.self, from: $0) }.flatMap { Roads.nowMs() - $0.t < 2 * Roads.min ? $0 : nil } }
    set { d.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "pending") }
  }

  func allow(_ kind: String, _ road: String, _ minutes: Int) {
    editSide { $0.allowUntil = Roads.nowMs() + Int64(minutes) * Roads.min; $0.allowKind = kind; $0.allowRoad = road; $0.handledAt = Roads.nowMs() }
  }

  // ---------------- 给界面 ----------------

  func habitName(_ h: Roads.Habit) -> String {
    let l = opt("appLabel")
    return h.kind == "app" && !l.isEmpty ? "打开\(l)" : h.name
  }

  func view() -> [String: Any] {
    let now = Roads.nowMs()
    pull()
    edit { Roads.advance(&$0, now) }
    let s = state, sg = sig(now), guess = Roads.recognise(s, sg, now)
    var out: [String: Any] = ["day": Int((now - s.started) / Roads.day) + 1, "line": line(s, sg, guess, now)]
    out["roads"] = s.roads.map { r -> [String: Any] in
      let h = r.h, amt = h.ladder[Roads.amountIdx(s, r, now)], w = Roads.worth(r)
      return ["id": r.id, "name": Roads.names[r.id]!, "habit": r.habit, "habitName": habitName(h), "do": h.say(amt), "amount": amt, "unit": h.unit,
              "stage": r.stage, "stageName": r.paused ? "先停一停" : Roads.stages[r.stage], "paused": r.paused, "swap": r.swap, "next": Roads.nextText(s, r, now),
              "worthLine": Roads.worthLine(r), "worth": ["n": w.n, "bad": w.bad, "fine": w.fine],
              "week": Roads.week(r, now), "weekBefore": Roads.week(r, now, back: 1), "last": r.real.suffix(10).map(\.r),
              "hits": r.hits.suffix(60).reversed().map { ["t": $0.t, "r": $0.r, "p": $0.p, "w": $0.w, "f": $0.f, "label": Catalog.app($0.p)?.label ?? ""] as [String: Any] }]
    }
    out["habits"] = Roads.habits.mapValues { $0.map { ["k": $0.k, "name": habitName($0), "tiny": $0.say($0.ladder[0]), "kind": $0.kind] } }
    out["studyApp"] = opt("app")
    out["book"] = opt("book")
    if let c = s.calms.first(where: { $0.e > now }) { out["calm"] = ["start": c.s, "end": c.e, "on": now >= c.s] as [String: Any] }
    out["softToday"] = Roads.softToday(s, now)
    out["softLeft"] = Roads.softLeft(s, now)
    out["notice"] = s.notice
    out["trying"] = opt("try") == "1"
    out["selfWeek"] = s.roads.reduce(0) { $0 + (Roads.week($1, now)[Roads.selfGo] ?? 0) }
    out["steps"] = Roads.steps(s, now)
    out["stepsBefore"] = Roads.steps(s, now, back: 1)
    out["guesses"] = s.guesses
    out["wrongs"] = s.wrongs
    var slots = [[Int]](repeating: [0, 0, 0], count: 12)
    for (i, r) in s.roads.enumerated() where i < 3 {
      for h in r.hits where h.r != Roads.selfGo && now - h.t < 14 * Roads.day {
        slots[Calendar.current.component(.hour, from: Date(timeIntervalSince1970: Double(h.t) / 1000)) / 2][i] += 1
      }
    }
    out["rhythm"] = slots
    out["share"] = shareView(now)
    let text = opt("firstStep"), at = Int64(opt("firstStepAt")) ?? 0
    if at > 0 && !text.isEmpty { out["firstStep"] = ["text": text, "t": at] as [String: Any] }
    out["calmLog"] = s.calms.reversed().filter { $0.e <= now }.map { ["start": $0.s, "end": $0.e, "worth": $0.w ?? -1] as [String: Any] }
    return out
  }

  private func shareView(_ now: Int64) -> [String: Any] {
    let day = Roads.dayStart(now)
    let l = share.segments.filter { $0.end > day }
    return ["on": watching, "last": watching ? (l.last?.label ?? "") : "", "minutes": Int(l.reduce(0) { $0 + $1.ms } / Roads.min), "flips": l.reduce(0) { $0 + $1.flips },
            "text": DayText.lines(share.segments, from: day, to: now), "endedBy": share.endedBy, "ever": share.startedAt > 0]
  }

  /// 「每周报告」用的：每小时每类多少秒（和安卓一样的格式），还有存下来的分析
  func data() -> [String: Any] {
    pull()
    var usage: [String: [String: Int]] = [:], adult: [[String: Any]] = []
    let f = DateFormatter()
    f.dateFormat = "yyyyMMddHH"
    f.locale = Locale(identifier: "en_US_POSIX")
    for s in share.segments {
      usage[f.string(from: Date(timeIntervalSince1970: Double(s.id) / 1000)), default: [:]][s.cat, default: 0] += Int(s.ms / 1000)
      if s.cat == "adult" { adult.append(["t": s.id, "kind": "adult"]) }
    }
    let day = Roads.dayStart(Roads.nowMs())
    return ["usage": usage, "events": adult, "analyses": analyses, "dayText": DayText.lines(share.segments, from: day, to: Roads.nowMs())]
  }

  private var analyses: [[String: Any]] { (try? JSONSerialization.jsonObject(with: Data(opt("analyses").utf8))) as? [[String: Any]] ?? [] }

  /// 「现在」页最上面那句话
  private func line(_ s: Roads.State, _ sg: Roads.Sig, _ g: Roads.Guess, _ now: Int64) -> String {
    if Roads.calmNow(s, now) != nil { return "现在是你定好的安心刷，好好看。" }
    if s.started > 0 && now - s.started < Roads.observeDays * Roads.day { return "头 3 天只看不拦，先认识你。" }
    if Roads.softToday(s, now) { return "今天放轻，每条路都只做最小的。" }
    // 昨晚走了旧路：早上只说一句，把今晚的变小
    let t = s[Roads.tired], today = Roads.dayStart(now)
    if (300..<720).contains(sg.minute), !Roads.asleep(sg), !t.paused, t.stage != Roads.observe,
       let last = t.hits.last(where: { $0.t >= today - 4 * Roads.hour && $0.t < today + 6 * Roads.hour }), last.r == Roads.old {
      return "昨晚走了旧路。今晚只\(t.h.say(t.h.ladder[t.amount]))。"
    }
    let r = s[g.road], say = r.h.say(r.h.ladder[Roads.amountIdx(s, r, now)])
    switch g.road {
    case Roads.tired: return Roads.asleep(sg) ? "到睡觉时间了，\(say) 就好。" : "\(g.why)，歇一歇：\(say)。"
    case Roads.avoid: return "有事还没做，\(say) 就算开始。"
    default: return "现在挺平稳，想做什么就去做。"
    }
  }

  /// 界面上的操作。返回空字符串表示成功，否则是给人看的原因
  func op(_ a: [String: Any]) -> String {
    let road = a["road"] as? String ?? "", ok = Roads.all.contains(road), now = Roads.nowMs()
    func ms(_ k: String) -> Int64 { (a[k] as? NSNumber)?.int64Value ?? 0 }
    var msg = ""
    switch a["op"] as? String ?? "" {
    case "habit": if ok { edit { Roads.setHabit(&$0, road, a["k"] as? String ?? "") } }
    case "app": setOpt("app", a["pkg"] as? String ?? ""); setOpt("appLabel", a["label"] as? String ?? "")
    case "calm": edit { msg = Roads.planCalm(&$0, ms("start"), ms("end"), now) }
      if msg.isEmpty { Notes.calm(end: ms("end")) }
    case "calmCancel":
      let end = state.calms.first { $0.s == ms("start") }?.e
      edit { msg = Roads.cancelCalm(&$0, ms("start"), now) ? "" : "已经开始了，不能取消。" }
      if msg.isEmpty, let end { Notes.cancel("calm\(end)") }
    case "soft": edit { msg = Roads.soften(&$0, now) ? "" : "这周的 2 次用完了。" }
    case "moved": edit { Roads.moved(&$0) }
    // 救大脑：刚才放行的先收回来
    case "stopPass":
      editSide { $0.allowUntil = 0; $0.handledAt = Roads.nowMs() }
      Locker.change { $0.until = 0 }
    case "resume": if ok { edit { $0[road].paused = false } }
    case "try": setOpt("try", "1"); editSide { $0.trial = true }
    case "seen": edit { $0.notice = "" }
    case "fix":
      msg = "没找到这条记录。"
      let r = a["r"] as? String ?? "", t = ms("t")
      if ok, [Roads.new, Roads.old, Roads.left].contains(r) {
        edit { if let i = $0[road].hits.firstIndex(where: { $0.t == t }) { $0[road].hits[i].r = r; msg = "" } }
      }
    // 删除全部记录：记下的、看到的、分析、第一步、值不值都清；设置、锁机、名单不动
    case "clear":
      Bridge.write("taps.json", [Happen]())
      forget(nil)
      edit {
        for i in $0.roads.indices { $0.roads[i].hits = []; $0.roads[i].undo = nil }
        for i in $0.calms.indices { $0.calms[i].w = nil }
        $0.base = [:]; $0.fixes = [:]; $0.works = [:]
      }
      for k in ["analyses", "firstStep", "firstStepAt"] { setOpt(k, "") }
    case "analysis":
      let l = (analyses + [["t": now, "summary": a["summary"] as? String ?? "", "advice": a["advice"] as? String ?? ""]]).suffix(30)
      if let j = try? JSONSerialization.data(withJSONObject: Array(l)) { setOpt("analyses", String(data: j, encoding: .utf8) ?? "") }
    case "book": Book.put(a["text"] as? String ?? "", a["title"] as? String ?? "")
    case "start": if ok { MainActor.assumeIsolated { RoadPresenter.show(Reach(mode: "self", road: road, app: "", label: "")) } } else { msg = "没有这条路。" }
    // 自己把新习惯做到最小的了：和换路页里「自己来走」记的一样
    case "did":
      if ok { edit { Roads.record(&$0, road, Roads.selfGo, "", now); Roads.advance(&$0, now) } } else { msg = "没有这条路。" }
    // 好点了吗：只记在 2 小时内、这条路最后那次走新路上
    case "feel":
      let v = (a["v"] as? NSNumber)?.intValue ?? -1
      if ok, (0...2).contains(v), let h = state[road].hits.last, h.r == Roads.selfGo || h.r == Roads.new, now >= h.t, now - h.t <= 2 * Roads.hour {
        edit { let i = $0[road].hits.count - 1; if i >= 0 { $0[road].hits[i].f = v } }
      }
    case "page":
      let p = Book.page()
      if let j = try? JSONSerialization.data(withJSONObject: ["title": p.0, "text": p.1]) { msg = String(data: j, encoding: .utf8) ?? "" }
    case "turn": _ = Book.pages(); Book.next() // 先切好页，才知道翻的是自己的书还是短文
    case "first": setFirstStep(a["text"] as? String ?? "")
    // 首页把第一步收走了
    case "stepTaken":
      if ms("t") == Int64(opt("firstStepAt")) { setOpt("firstStep", ""); setOpt("firstStepAt", "") }
    default: msg = "不认识这个操作。"
    }
    return msg
  }

  /// 首页会问一句「接着做吗」，所以连写下的时间一起记
  func setFirstStep(_ text: String) {
    guard let line = Today.firstStep(text) else { return }
    setOpt("firstStep", line)
    setOpt("firstStepAt", "\(Roads.nowMs())")
  }

  /// 删掉看过的记录：一条，或者全部（nil）
  func forget(_ ids: [Int64]?) {
    let now = Roads.nowMs()
    if let ids {
      side.forget = Array((side.forget + ids).suffix(400))
      share.segments.removeAll { ids.contains($0.id) }
    } else {
      side.forgetBefore = now
      side.forget = []
      share.segments = []
      share.happens = []
      share.base = [:]
      share.forgot = now
    }
    if !share.on { Bridge.write("share.json", share) }
    push()
  }

  // ---------------- 为什么：从 1000 条知识里挑一条 ----------------

  struct Why { let title: String, why: String, ev: String, index: Int }

  func why(_ road: String, _ stage: Int) -> Why? {
    guard let tips = Asset.json("assets/tips.json") as? [[String: Any]], let rt = (Asset.json("assets/road_tips.json") as? [String: Any])?["tips"] as? [[String: Any]] else { return nil }
    let sk = ["observe", "build", "firm", "hold"][min(3, max(0, stage))]
    let l = rt.filter { o in
      guard let i = o["i"] as? Int, i < tips.count, ["why", "both"].contains(o["k"] as? String ?? ""), (o["r"] as? [String] ?? []).contains(road), (o["s"] as? [String] ?? []).contains(sk) else { return false }
      return ["强", "中"].contains(tips[i]["e"] as? String ?? "")
    }
    if l.isEmpty { return nil }
    let k = "why_\(road)_\(stage)", n = d.integer(forKey: k)
    d.set(n + 1, forKey: k)
    let i = l[n % l.count]["i"] as! Int
    return Why(title: tips[i]["t"] as? String ?? "", why: tips[i]["w"] as? String ?? "", ev: tips[i]["e"] as? String ?? "", index: i)
  }
}

/// Flutter 打包进来的素材，原生这边直接读
enum Asset {
  static func url(_ p: String) -> URL? {
    let u = Bundle.main.bundleURL.appendingPathComponent("Frameworks/App.framework/flutter_assets/\(p)")
    return FileManager.default.fileExists(atPath: u.path) ? u : nil
  }
  static func json(_ p: String) -> Any? { url(p).flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONSerialization.jsonObject(with: $0) } }
  static func image(_ road: String) -> UIImage? { url("assets/road/\(road).webp").flatMap { UIImage(contentsOfFile: $0.path) } }
}

/// 「读 1 页」：先读你自己放进来的书（txt），没有就读自带的短文
enum Book {
  private static var built: [(String, String)]?
  private static var mine = false
  private static var ver = 0 // 换了一本书就加一
  private static let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("benwo/book.txt")

  static func put(_ text: String, _ title: String) {
    if text.isEmpty { try? FileManager.default.removeItem(at: file) } else { try? text.write(to: file, atomically: true, encoding: .utf8) }
    RoadStore.me.setOpt("book", title)
    RoadStore.me.setOpt("at_book", "0")
    built = nil
    ver += 1
  }

  /// 自己放的书可能有几百万字，切成页要好几秒。换路页一出来就在后台先切，读的时候才不会卡住
  static func warm() {
    if built != nil { return }
    let n = RoadStore.me.opt("book"), f = file, v = ver
    DispatchQueue.global(qos: .userInitiated).async {
      guard let s = try? String(contentsOf: f, encoding: .utf8), s.count > 50 else { return }
      let l = split(s).map { (n.isEmpty ? "我的书" : n, $0) }
      DispatchQueue.main.async { if built == nil && ver == v { mine = true; built = l } }
    }
  }

  static func decode(_ b: Data) -> String {
    if b.starts(with: [0xFF, 0xFE]) || b.starts(with: [0xFE, 0xFF]) { return String(data: b, encoding: .utf16) ?? "" }
    if let s = String(data: b, encoding: .utf8) { return s.hasPrefix("\u{FEFF}") ? String(s.dropFirst()) : s }
    let gb = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
    return String(data: b, encoding: String.Encoding(rawValue: gb)) ?? ""
  }

  /// 切成每页 160 字左右，尽量停在句号
  static func split(_ raw: String, _ size: Int = 160) -> [String] {
    let t = Array(raw.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "[ \\t　]+", with: " ", options: .regularExpression)
      .replacingOccurrences(of: "\\n\\s*\\n+", with: "\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines))
    var out = [String](), i = 0
    while i < t.count {
      var e = min(i + size, t.count)
      if e < t.count, let k = (min(i + size / 2, t.count - 1)..<min(e + 40, t.count)).last(where: { "。！？\n".contains(t[$0]) }) { e = k + 1 }
      let s = String(t[i..<e]).trimmingCharacters(in: .whitespacesAndNewlines)
      if !s.isEmpty { out.append(s) }
      i = e
    }
    return out
  }

  static func pages() -> [(String, String)] {
    if let b = built { return b }
    if let s = try? String(contentsOf: file, encoding: .utf8), s.count > 50 {
      let n = RoadStore.me.opt("book")
      mine = true
      built = split(s).map { (n.isEmpty ? "我的书" : n, $0) }
    } else {
      mine = false
      var by: [(String, [[String: Any]])] = []
      for o in Asset.json("assets/reads.json") as? [[String: Any]] ?? [] {
        let c = o["c"] as? String ?? ""
        if let i = by.firstIndex(where: { $0.0 == c }) { by[i].1.append(o) } else { by.append((c, [o])) }
      }
      var out = [(String, String)]()
      for i in 0..<(by.map(\.1.count).max() ?? 0) {
        for g in by where i < g.1.count {
          let p = g.1[i]["p"] as? [String] ?? []
          for (k, s) in p.enumerated() { out.append(("\(g.1[i]["t"] ?? "")　\(k + 1)/\(p.count)", s)) }
        }
      }
      built = out.isEmpty ? [("本我", "抬头看看窗外，找一样今天还没注意过的东西。")] : out
    }
    return built!
  }

  private static var key: String { mine ? "at_book" : "at_short" }
  static func page() -> (String, String) {
    let p = pages()
    if p.isEmpty { return ("本我", "抬头看看窗外，找一样今天还没注意过的东西。") }
    let i = (Int(RoadStore.me.opt(key)) ?? 0) % p.count
    return mine ? ("\(p[i].0)　\(i + 1)/\(p.count)", p[i].1) : p[i]
  }
  static func next() { RoadStore.me.setOpt(key, "\((Int(RoadStore.me.opt(key)) ?? 0) + 1)") }
}

/// 本地通知：问值不值、安心刷结束
enum Notes {
  static func setup() {
    let start = UNNotificationAction(identifier: "start", title: "走新路", options: [.foreground])
    let w = [("w2", "值"), ("w1", "一般"), ("w0", "不值")].map { UNNotificationAction(identifier: $0.0, title: $0.1, options: []) }
    UNUserNotificationCenter.current().setNotificationCategories([
      UNNotificationCategory(identifier: "road", actions: [start], intentIdentifiers: []),
      UNNotificationCategory(identifier: "worth", actions: w, intentIdentifiers: []),
      UNNotificationCategory(identifier: "calm", actions: w, intentIdentifiers: []),
    ])
  }
  static func ask(_ done: @escaping (Bool) -> Void) {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in DispatchQueue.main.async { done(ok) } }
  }
  private static func add(_ id: String, _ cat: String, _ title: String, _ body: String, _ info: [String: Any], _ after: Double) {
    let c = UNMutableNotificationContent()
    c.title = title; c.body = body; c.sound = .default; c.categoryIdentifier = cat; c.userInfo = info
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, after), repeats: false)))
  }
  static func worth(_ road: String, _ app: String, _ label: String, minutes: Int) {
    add("worth", "worth", "刚才值吗？", "\(minutes) 分钟到了。照实说，它只记账。按住这条，选一个。", ["go": "worth", "road": road, "app": app, "label": label], Double(minutes) * 60)
  }
  static func calm(end: Int64) {
    // 一段一个编号：原来都叫 calm，定第二段会把第一段的提醒顶掉
    add("calm\(end)", "calm", "安心刷到时间了", "这段值吗？按住这条，选一个。", ["go": "calm", "road": Roads.bored], Double(end - Roads.nowMs()) / 1000)
  }
  static func test() { ask { _ in add("test", "road", "提醒能出来", "以后伸手的时候，它就这样叫你。", [:], 3) } }
  static func cancel(_ id: String) { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id]) }

  /// 每件事到点提醒一次。数据一变就整批重排；响过的记在 reminded 里
  static func plan() {
    let st = RoadStore.me, d = UserDefaults.standard, now = Roads.nowMs()
    let old = (d.dictionary(forKey: "reminded") ?? [:]).compactMapValues { ($0 as? NSNumber)?.int64Value }
    cancel(old.filter { $0.value > now }.map { "task|\($0.key)" })
    let l = Today.reminders(st.side.days ?? [], now: now, sleep: st.side.sleep, wake: st.side.wake,
                            focus: (Int64(st.opt("focusStart")) ?? 0, Int64(st.opt("focusEnd")) ?? 0), sent: old)
    var keep = old.filter { $0.value <= now && now - $0.value < 4 * Roads.day }
    for r in l {
      keep[r.key] = r.time
      add("task|\(r.key)", "", r.title, r.body, ["go": "focus", "task": r.id], Double(r.time - Roads.nowMs()) / 1000)
    }
    d.set(keep.mapValues { NSNumber(value: $0) }, forKey: "reminded")
  }

  /// 专注、见面、救大脑到点叫一声，番茄钟该歇、该回来也叫。界面每次存东西都会叫到这里：整批重排，提前结束的就不响了
  static func focus(_ session: [String: Any]?) {
    var ids = ["focus|end"]
    for i in 1...12 { ids += ["focus|r\(i)", "focus|w\(i)"] }
    cancel(ids)
    func n(_ k: String) -> Int64 { (session?[k] as? NSNumber)?.int64Value ?? 0 }
    let now = Roads.nowMs(), start = n("start"), end = n("end"), work = n("work"), rest = n("rest"), rounds = Int(n("rounds"))
    guard let s = session, end > now else { return }
    func bell(_ id: String, _ at: Int64, _ title: String, _ body: String) {
      if at > now { add("focus|\(id)", "", title, body, ["go": "focus", "kind": s["kind"] as? String ?? ""], Double(at - now) / 1000) }
    }
    switch s["kind"] as? String {
    case "save": bell("end", end, "好了", "回到本我，挑一件慢的事。")
    case "meet": bell("end", end, "见面时间到了", "花 30 秒记下今天聊了什么。")
    default: bell("end", end, "专注结束了", "记一下做完了什么，然后起来走一走。")
    }
    guard work > 0, rounds > 1, rounds <= 12 else { return }
    let title = s["title"] as? String ?? ""
    for i in 1..<rounds {
      let from = start + Int64(i - 1) * (work + rest) * 60_000
      bell("r\(i)", from + work * 60_000, "第 \(i)/\(rounds) 轮完成了", "休息 \(rest) 分钟，起来走一走，看看远处。")
      bell("w\(i)", from + (work + rest) * 60_000, "回来专注：第 \(i + 1)/\(rounds) 轮", title.isEmpty ? "继续刚才的事。" : title)
    }
  }
  private static func cancel(_ ids: [String]) { if !ids.isEmpty { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids) } }

  /// 记「值不值」
  static func price(_ v: Int, _ road: String, calm: Bool) {
    RoadStore.me.edit { s in
      if calm { Roads.priceCalm(&s, v, Roads.nowMs()) } else if let i = s[road].hits.lastIndex(where: { $0.r == Roads.old }) { s[road].hits[i].w = v }
    }
  }
}
