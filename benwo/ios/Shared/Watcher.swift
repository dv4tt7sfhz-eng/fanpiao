import Foundation

// 共享屏幕时的「看守」：把一次次看到的东西连成一段一段的记录，认出「伸手」，决定要不要提醒。
// 规则用 Roads 里那一套。这里也不碰苹果接口，方便测试。

/// 一段记录：从几点到几点，在哪个 App，看的大概是什么
struct Segment: Codable, Identifiable {
  var id: Int64          // 开始时间，也当编号
  var end: Int64
  var app: String
  var label: String
  var cat: String
  var topics: [String: Int] = [:]
  var titles: [String] = []
  var flips = 0
  var ms: Int64 { max(0, end - id) }
}

/// 扩展告诉 App 的一件事：seen 观察期伸手 / left 提醒后离开 / old 提醒后接着刷
struct Happen: Codable { var id: Int; var t: Int64; var r: String; var road: String; var app: String }

/// App 交给扩展的东西
struct AppSide: Codable {
  var state = Roads.State()
  var sleep = 23 * 60
  var wake = 6 * 60 + 30
  /// 今天的事：几点、做完没有
  var tasks: [TaskLite] = []
  var taskDay = ""
  /// 放行到什么时候（还是进去 / 我来做事），以及放行的原因是哪条路
  var allowUntil: Int64 = 0
  var allowRoad = ""
  var allowKind = ""     // pass / work / study
  /// App 上一次自己处理「伸手」的时间：比它早的提醒就不用再记结果了
  var handledAt: Int64 = 0
  /// 不算「刷」的 App
  var skip: [String] = []
  /// 你自己加的「刷的 App」
  var extra: [String] = []
  var nudge = true
  /// 在「体检」里点了「再试一次识字」的时间
  var retryRead: Int64 = 0
  /// 要忘掉的：这些编号，以及这个时间以前的全部
  var forget: [Int64] = []
  var forgetBefore: Int64 = 0
  var trial = false

  struct TaskLite: Codable { var time: Int; var done: Bool }
  /// 今天起 3 天的事。要可选：旧版存下的 app.json 里没有这一项，不可选会整份读不出来
  var days: [DayList]?

  func pending(_ now: Date) -> Bool {
    if let days, let l = Today.tasks(days, now) { return Today.overdue(l, Today.minuteOf(now)) }
    let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: now)
    guard taskDay == String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!) else { return false }
    return tasks.contains { !$0.done && $0.time < c.hour! * 60 + c.minute! }
  }
}

// ---------------- 计划里的事 ----------------

struct DayTask: Codable, Equatable {
  var id: String
  var t: String
  /// 一天里的第几分钟；没定时间是 nil
  var at: Int?
  var mins = 0
  var cue = ""
  var done = false
}

struct DayList: Codable, Equatable { var date: String; var tasks: [DayTask] }

/// 排好的一条到点提醒
struct Remind: Equatable { var key: String; var id: String; var time: Int64; var title: String; var body: String }

/// 「下一件」「过了点没做」都照现在的时间现算（和电脑版 road_store.dart 一样），早上没打开本我也对
enum Today {
  /// 推来的日期是公历，手机设成别的历法也要对得上
  private static var cal: Calendar { Calendar(identifier: .gregorian) }

  static func date(_ d: Date) -> String {
    let c = cal.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }

  static func minuteOf(_ d: Date) -> Int {
    let c = cal.dateComponents([.hour, .minute], from: d)
    return c.hour! * 60 + c.minute!
  }

  static func minute(_ s: Any?) -> Int? {
    let p = (s as? String ?? "").replacingOccurrences(of: "：", with: ":").split(separator: ":").compactMap { Int($0) }
    guard p.count == 2, (0...24).contains(p[0]), (0..<60).contains(p[1]) else { return nil }
    return (p[0] * 60 + p[1]) % 1440
  }

  /// 目标摘要里的 days；老格式只有推的那一天（date + tasks），跳过的不要
  static func parse(_ goal: [String: Any]?) -> [DayList] {
    var days = goal?["days"] as? [[String: Any]]
    if days == nil, let ts = goal?["tasks"] as? [[String: Any]], let d = goal?["date"] as? String {
      let l = ts.filter { !($0["skip"] as? Bool ?? false) }.map { k -> [String: Any] in ["t": k["title"] ?? "", "at": k["time"] ?? "", "done": k["done"] ?? false] }
      days = [["date": d, "tasks": l]]
    }
    return (days ?? []).map { d in
      DayList(date: d["date"] as? String ?? "", tasks: (d["tasks"] as? [[String: Any]] ?? []).compactMap { k -> DayTask? in
        let t = (k["t"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }
        return DayTask(id: k["id"] as? String ?? "", t: t, at: minute(k["at"]), mins: (k["min"] as? NSNumber)?.intValue ?? 0,
                       cue: (k["cue"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines), done: k["done"] as? Bool ?? false)
      })
    }
  }

  /// 今天的事，按时间排（没定时间的在后面）。nil = 根本没推清单，用旧字段
  static func tasks(_ days: [DayList], _ now: Date) -> [DayTask]? {
    if days.isEmpty { return nil }
    let d = date(now)
    return (days.first { $0.date == d }?.tasks ?? []).sorted { ($0.at ?? 9999) < ($1.at ?? 9999) }
  }

  static func clock(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }

  /// 第一件没做的，写成「19:30 背 10 个单词」
  static func next(_ l: [DayTask]) -> String {
    guard let k = l.first(where: { !$0.done }) else { return "" }
    return k.at.map { "\(clock($0)) \(k.t)" } ?? k.t
  }

  /// 点了到点提醒去哪：有编号就打开那一件
  static func route(_ id: String) -> String { id.isEmpty ? "focusNew" : "focus:\(id)" }

  static func overdue(_ l: [DayTask], _ minute: Int) -> Bool { l.contains { k in !k.done && (k.at.map { $0 < minute } ?? false) } }

  /// 写下的第一步：只要第一行，24 个字内；不到 2 个字不算
  static func firstStep(_ text: String) -> String? {
    let line = (text.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n").first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if line.utf16.count < 2 { return nil }
    return String(String.UnicodeScalarView(line.unicodeScalars.prefix(24)))
  }

  private static func time(_ date: String, _ minute: Int) -> Int64? {
    let p = date.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3, let d = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: minute / 60, minute: minute % 60)) else { return nil }
    return Int64(d.timeIntervalSince1970 * 1000)
  }

  /// 要排的到点提醒，近的在前，最多 limit 条（系统一共只留 64 条）。
  /// 做完的、睡觉时间里的、专注中的不排；sent 里记着已经响过的，改了时间也不再响
  static func reminders(_ days: [DayList], now: Int64, sleep: Int, wake: Int, focus: (Int64, Int64), sent: [String: Int64], limit: Int = 50) -> [Remind] {
    var out = [Remind]()
    for d in days {
      for k in d.tasks where !k.done {
        guard let m = k.at, let t = time(d.date, m), t > now else { continue }
        if sleep != wake && Roads.inWindow(m, sleep, wake) { continue }
        if t >= focus.0 && t < focus.1 { continue }
        let key = "\(d.date)|\(k.id.isEmpty ? k.t : k.id)"
        if let s = sent[key], s <= now { continue }
        out.append(Remind(key: key, id: k.id, time: t, title: "该\(k.t)了", body: !k.cue.isEmpty ? k.cue : (k.mins > 0 ? "\(k.mins) 分钟就好。" : "现在开始就好。")))
      }
    }
    return Array(out.sorted { ($0.time, $0.key) < ($1.time, $1.key) }.prefix(limit))
  }
}

/// 扩展交给 App 的东西
struct ShareSide: Codable {
  var on = false
  var startedAt: Int64 = 0
  var beat: Int64 = 0            // 上一次还活着的时间
  var frames = 0
  var reads = 0                  // 识字做了几次
  var readMs = 0                 // 上一次识字用了多少毫秒
  var freeMB = -1                // 剩多少内存
  var lowMem = 0
  var lite = false               // 识字会超内存：改成只数划动
  var reading = false            // 正在认字：这时候突然没了，多半是内存超了
  var endedBy = ""
  var firstApp = ""              // 系统告诉我们的第一个 App
  var seq = 0
  var happens: [Happen] = []
  var segments: [Segment] = []
  /// 你平常的样子（切换几次、拿起几次），Roads 判断「多不多」时用
  var base: [Int: [Double]] = [:]
  /// base 是按哪一次「删除全部记录」清过的
  var forgot: Int64?

  /// 扩展每 30 秒写一次时间；超过 90 秒没写，就是没在看了
  func alive(_ now: Int64) -> Bool { on && now - beat <= 90_000 }
}

enum Nudge: Equatable {
  case road(road: String, app: String, label: String, unsure: Bool, title: String, body: String)
  case worth(road: String, app: String, label: String)
}

final class Watcher {
  var app: AppSide
  var out: ShareSide

  private struct Open { let road: String; let app: String; let at: Int64 }
  private var open: Open?
  private var reach: Int64 = 0         // 这一轮「在刷」从什么时候开始；0 = 不在刷
  private var lastScroll: Int64 = 0
  private var lastSeenEvent: Int64 = 0
  private var asked = false            // 这一轮走旧路，问过值不值了
  private var passAsked: Int64 = 0     // 哪一次放行到点已经问过
  private var oldAt: Int64 = 0         // 提醒后接着刷，从什么时候算起
  private var oldRoad = ""
  private var switches: [Int64] = []
  private var pickups: [Int64] = []
  private var awake: Int64 = 0         // 这次连续用手机从什么时候开始
  private var lastFrame: Int64 = 0
  private var flips: [Int64] = []
  private var learnAt: Int64 = 0
  /// 上一次提醒时，不看学到的时段本来是哪条路（跟着通知带给 App）
  private(set) var floor = ""

  init(app: AppSide, out: ShareSide) {
    self.app = app
    self.out = out
  }

  // ---------------- 手机在不在用 ----------------

  /// 来了一帧画面。锁屏以后不会再来画面，隔了一分钟以上就算放下过
  func frame(_ now: Int64) {
    out.frames += 1
    if lastFrame == 0 || now - lastFrame > Roads.min {
      pickups.append(now)
      if lastFrame == 0 || now - lastFrame > 5 * Roads.min { awake = now }
      if lastFrame > 0 { closeOpen(now, stayed: false); reach = 0; oldAt = 0 }
    }
    lastFrame = now
  }

  func flip(_ now: Int64) {
    flips.append(now)
    flips.removeAll { now - $0 > 10 * Roads.min }
    if let i = out.segments.indices.last, now - out.segments[i].end < 90_000 { out.segments[i].flips += 1 }
  }

  /// 最近 5 分钟里划了几下
  func flips5(_ now: Int64) -> Int { flips.filter { now - $0 <= 5 * Roads.min }.count }

  func sig(_ now: Int64) -> Roads.Sig {
    let d = Date(timeIntervalSince1970: Double(now) / 1000)
    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
    switches.removeAll { now - $0 > 5 * Roads.min }
    pickups.removeAll { now - $0 > 30 * Roads.min }
    return Roads.Sig(minute: c.hour! * 60 + c.minute!, sleep: app.sleep, wake: app.wake, screen: awake == 0 ? 0 : Int((now - awake) / Roads.min),
                     study: studyMin(now), pending: app.pending(d), switches5: switches.count, pickups30: pickups.count)
  }

  /// 到现在为止连续学了几分钟（中间断开不超过 5 分钟）
  private func studyMin(_ now: Int64) -> Int {
    var from = now, at = now
    for s in out.segments.reversed() {
      if at - s.end > 5 * Roads.min { break }
      if s.cat == "study" || s.cat == "reading" { from = s.id; at = s.id } else if s.ms > 5 * Roads.min || Reader.scrollCats.contains(s.cat) { break }
    }
    return Int((now - from) / Roads.min)
  }

  // ---------------- 看到了什么 ----------------

  /// 看完一屏。返回要发的提醒
  func saw(_ s0: Seen, _ now: Int64) -> Nudge? {
    var s = s0
    out.reads += 1
    // 认不出是哪个 App，但一页一页地往上划：当成在刷短视频
    if s.app.isEmpty && !s.home && !s.skipped && s.cat == "other" && flips.filter({ now - $0 <= 2 * Roads.min }).count >= 5 {
      if let l = out.segments.last, Reader.scrollCats.contains(l.cat), now - l.end < 60_000 { s.app = l.app; s.label = l.label; s.cat = l.cat } else { s.label = "像在刷短视频"; s.cat = "shortvideo"; s.app = "unknown" }
    }
    // 同一个 App 里的子页面常常认不出来：一分钟内接着算
    if s.app.isEmpty && !s.home && !s.skipped && s.cat == "other", let l = out.segments.last, now - l.end < 60_000, !l.app.isEmpty {
      s.app = l.app; s.label = l.label; s.cat = l.cat
    }
    note(s, now)
    learn(now)
    return judge(s, now)
  }

  private func note(_ s: Seen, _ now: Int64) {
    if s.home || s.own { return }
    if s.skipped { return }
    let key = s.app.isEmpty ? s.cat : s.app
    if let i = out.segments.indices.last, now - out.segments[i].end < 90_000,
       (out.segments[i].app.isEmpty ? out.segments[i].cat : out.segments[i].app) == key, out.segments[i].cat == s.cat {
      out.segments[i].end = now
      add(&out.segments[i], s)
    } else {
      if let l = out.segments.last, now - l.end < 90_000 { switches.append(now) }
      var g = Segment(id: now, end: now, app: s.app, label: s.label.isEmpty ? (Reader.catNames[s.cat] ?? "其他") : s.label, cat: s.cat)
      add(&g, s)
      out.segments.append(g)
    }
    // 只留 7 天，最多 1500 段
    out.segments.removeAll { now - $0.end > 7 * Roads.day }
    if out.segments.count > 1500 { out.segments.removeFirst(out.segments.count - 1500) }
  }

  private func add(_ g: inout Segment, _ s: Seen) {
    if !s.topic.isEmpty { g.topics[s.topic, default: 0] += 1 }
    if !s.title.isEmpty, !g.titles.contains(s.title) {
      g.titles.append(s.title)
      if g.titles.count > 6 { g.titles.removeFirst() }
    }
  }

  private func learn(_ now: Int64) {
    if now - learnAt < 30_000 { return }
    learnAt = now
    let s = sig(now)
    var st = Roads.State()
    st.base = out.base
    Roads.learnBase(&st, s.minute, s.switches5, s.pickups30)
    out.base = st.base
  }

  // ---------------- 要不要出手 ----------------

  private func tell(_ r: String, _ road: String, _ a: String, _ now: Int64) {
    out.seq += 1
    out.happens.append(Happen(id: out.seq, t: now, r: r, road: road, app: a))
    if out.happens.count > 400 { out.happens.removeFirst(out.happens.count - 400) }
  }

  /// 提醒发出去以后：90 秒里离开了，算「直接离开」；还在刷，算走了旧路
  private func closeOpen(_ now: Int64, stayed: Bool) {
    guard let o = open else { return }
    open = nil
    if app.handledAt >= o.at { return }
    tell(stayed ? Roads.old : Roads.left, o.road, o.app, now)
    if stayed { oldAt = now; oldRoad = o.road; asked = false }
  }

  private func judge(_ s: Seen, _ now: Int64) -> Nudge? {
    let g = sig(now)
    let scroll = !s.skipped && !s.own && !s.home && (Reader.scrolls(s.cat, asleep: Roads.asleep(g)) || app.extra.contains(s.app)) && !app.skip.contains(s.app)
    if !scroll {
      // 付款、密码页只是路过，不算离开
      if s.skipped { return nil }
      if open != nil { closeOpen(now, stayed: false) }
      if s.home || s.own || now - lastScroll > Roads.min { reach = 0; oldAt = 0 }
      return nil
    }
    let fresh = reach == 0 || now - lastScroll > 2 * Roads.min
    lastScroll = now
    if fresh { reach = now; oldAt = 0 }
    if Roads.calmNow(app.state, now) != nil { return nil }
    if app.allowUntil > now { open = nil; return nil }
    // 放行刚到点，还在刷：问一句值不值，然后重新算一次伸手
    if app.allowUntil > 0, app.allowKind == "pass", now - app.allowUntil < 5 * Roads.min, passAsked != app.allowUntil {
      passAsked = app.allowUntil
      reach = now
      oldAt = now
      asked = true
      oldRoad = app.allowRoad
      return .worth(road: app.allowRoad, app: s.app, label: s.label)
    }
    if let o = open {
      if app.handledAt >= o.at { open = nil } else if now - o.at >= 90_000 { closeOpen(now, stayed: true) }
      return nil
    }
    // 接着刷满 10 分钟：问值不值，下一次再重新提醒
    if oldAt > 0 {
      if now - oldAt < Int64(Roads.passMin) * Roads.min { return nil }
      if !asked { asked = true; oldAt = now; return .worth(road: oldRoad, app: s.app, label: s.label) }
      oldAt = 0
      asked = false
    } else if !fresh && reach != now && lastSeenEvent >= reach { return nil }

    let guess = Roads.recognise(app.state, g, now)
    floor = Roads.natural(app.state, g, now)
    guard let gate = app.trial ? Roads.trial(app.state, guess.road) : Roads.gate(app.state, guess.road, now, floor: [floor]) else {
      if now - lastSeenEvent > 5 * Roads.min || lastSeenEvent < reach { tell(Roads.seen, guess.road, s.app, now); lastSeenEvent = now }
      return nil
    }
    lastSeenEvent = now
    guard app.nudge else { tell(Roads.seen, guess.road, s.app, now); return nil }
    app.trial = false
    open = Open(road: guess.road, app: s.app, at: now)
    let n = flips5(now)
    let why = guess.unsure ? "有事还没做。" : (guess.road == Roads.bored ? "" : guess.why + "。")
    let count = n >= 10 ? "5 分钟里划了 \(n) 下。" : ""
    return .road(road: guess.road, app: s.app, label: s.label, unsure: guess.unsure, title: "先呼一口气", body: "\(why)\(count)\(gate.habit.say(gate.amount))，点这里开始。")
  }

  // ---------------- 忘掉 ----------------

  func apply(_ a: AppSide) {
    app = a
    let f = Set(a.forget)
    out.segments.removeAll { f.contains($0.id) || $0.end <= a.forgetBefore }
    if a.forgetBefore > 0 { out.happens.removeAll { $0.t <= a.forgetBefore } }
    // 删过记录：学到的「你平常的样子」也清一次，不然它会把旧的又交回给 App
    if a.forgetBefore > (out.forgot ?? 0) { out.base = [:]; out.forgot = a.forgetBefore }
  }
}

/// 把一天的记录写成一段文字：给你看，也可以（你同意以后）发给云端 AI
enum DayText {
  static func lines(_ segs: [Segment], from: Int64, to: Int64) -> String {
    let l = segs.filter { $0.end > from && $0.id < to }
    if l.isEmpty { return "" }
    var cat: [String: Int64] = [:], appMs: [String: Int64] = [:], topic: [String: Int] = [:], flips = 0
    for s in l {
      cat[s.cat, default: 0] += s.ms
      appMs[s.label, default: 0] += s.ms
      flips += s.flips
      for (k, v) in s.topics where Reader.scrollCats.contains(s.cat) { topic[k, default: 0] += v }
    }
    func mins(_ d: [String: Int64], _ name: (String) -> String) -> String {
      d.filter { $0.value >= 30_000 }.sorted { $0.value > $1.value }.prefix(6).map { "\(name($0.key)) \(max(1, Int(($0.value + 30_000) / 60_000))) 分钟" }.joined(separator: "、")
    }
    var o = [String]()
    let c = mins(cat) { Reader.catNames[$0] ?? $0 }
    if !c.isEmpty { o.append("类别：\(c)。") }
    let a = mins(appMs) { $0 }
    if !a.isEmpty { o.append("App：\(a)。") }
    let t = topic.sorted { $0.value > $1.value }.prefix(5).map(\.key).joined(separator: "、")
    if !t.isEmpty { o.append("刷到的内容多半是：\(t)。") }
    if flips > 0 { o.append("一共划了 \(flips) 下。") }
    return o.joined(separator: "\n")
  }
}
