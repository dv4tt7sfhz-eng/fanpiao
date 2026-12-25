import Foundation

/// 「一个动作，三条路」的判断程序：照安卓 3.0 的 Roads.kt 一条一条搬过来，规则完全一样。
/// 主 App 和共享屏幕的扩展共用这一份。时间都是毫秒，和安卓一致。
///
/// 1. 走哪条路，听现在的状态（recognise）；
/// 2. 做多少，听最近的你（record：做到就加一点，做不到就减半）；
/// 3. 门有多紧，听这条路走得多稳（advance：只会变紧，一周最多收紧一条）。
enum Roads {
  static let tired = "tired", bored = "bored", avoid = "avoid"
  static let all = [tired, bored, avoid]
  static let names = [tired: "累", bored: "无聊", avoid: "躲事"]

  static let observe = 0, build = 1, firm = 2, hold = 3
  static let stages = ["观察", "建立", "巩固", "守住"]

  /// 每次伸手的结果：自己走的 / 拦下后走了新路 / 直接离开 / 走了旧路；seen = 观察期里只记录
  static let selfGo = "self", new = "new", left = "left", old = "old", seen = "seen"

  static let min: Int64 = 60_000
  static let hour: Int64 = 60 * min
  static let day: Int64 = 24 * hour

  static let observeDays: Int64 = 3
  static let stageDays: Int64 = 7
  static let passMin = 10
  static let workMin = 5
  static let calmAheadMin: Int64 = 60
  static let calmMaxMin: Int64 = 120
  static let softPerWeek = 2

  static func nowMs() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

  struct Habit {
    let k: String, kind: String, name: String, unit: String
    let ladder: [Int]
    let say: (Int) -> String
  }

  static let habits: [String: [Habit]] = [
    tired: [
      Habit(k: "rain", kind: "sound", name: "听雨声", unit: "分钟", ladder: [1, 2, 3, 5, 10]) { "听 \($0) 分钟雨声" },
      Habit(k: "eyes", kind: "timer", name: "闭眼休息", unit: "分钟", ladder: [1, 2, 3, 5, 10]) { "闭眼 \($0) 分钟" },
      Habit(k: "stretch", kind: "timer", name: "拉伸", unit: "分钟", ladder: [1, 2, 3, 5, 10]) { "拉伸 \($0) 分钟" },
    ],
    bored: [
      Habit(k: "read", kind: "read", name: "读书", unit: "页", ladder: [1, 2, 3, 5, 10]) { "读 \($0) 页" },
      Habit(k: "photo", kind: "camera", name: "出去拍照片", unit: "张", ladder: [1, 1, 2, 3, 5]) { "去拍 \($0) 张照片" },
      Habit(k: "app", kind: "app", name: "打开学习 App", unit: "分钟", ladder: [2, 3, 5, 8, 10]) { "学 \($0) 分钟" },
    ],
    avoid: [
      Habit(k: "start", kind: "timer", name: "只写开头", unit: "分钟", ladder: [2, 4, 6, 10, 15]) { "只写 \($0) 分钟" },
      Habit(k: "step", kind: "step", name: "写下第一步", unit: "句", ladder: [1, 1, 1, 1, 1]) { _ in "写下第一步" },
      Habit(k: "desk", kind: "timer", name: "收拾桌面", unit: "分钟", ladder: [2, 3, 4, 5, 10]) { "收拾桌面 \($0) 分钟" },
    ],
  ]

  static func habit(_ road: String, _ k: String) -> Habit {
    let l = habits[road] ?? habits[bored]!
    return l.first { $0.k == k } ?? l[0]
  }

  /// worth：-1 没问过，0 不值，1 一般，2 值；feel：-1 没问过，0 更差，1 一样，2 好一点
  struct Hit: Codable {
    var t: Int64
    var r: String
    var p = ""
    var w = -1
    var f = -1
    var good: Bool { r == Roads.selfGo || r == Roads.new || r == Roads.left }
  }

  struct Road: Codable {
    var id: String
    var habit: String
    var stage = 0
    var stageAt: Int64 = 0
    var amount = 0
    var okRow = 0
    var oldRow = 0
    var paused = false
    /// 连着 5 次没走新路：该换一个新习惯了
    var swap = false
    /// 开始出手的头一周：做到几次、一共几次（-1 = 还没满一周）
    var fg = -1
    var fa = -1
    var hits: [Hit] = []
    /// 上一次记之前的样子：5 分钟里走开又进去了，就退回来重算
    var undo: [Int]?

    init(_ id: String) {
      self.id = id
      habit = Roads.habits[id]![0].k
    }
    var h: Habit { Roads.habit(id, habit) }
    var real: [Hit] { hits.filter { $0.r != Roads.seen } }
  }

  struct Calm: Codable {
    var s: Int64
    var e: Int64
    var a = false
    /// 结束后答的「值吗」：0 不值 / 1 一般 / 2 值；没答是 nil（旧存档里没有，所以要可选）
    var w: Int?
  }

  struct State: Codable {
    var v = 1
    var started: Int64 = 0
    var buildAt: Int64 = 0
    var tightenAt: Int64 = 0
    var checked = false
    var notice = ""
    var roads: [Road] = Roads.all.map { Road($0) }
    var calms: [Calm] = []
    var softDays: [Int64] = []
    /// 你改过的原因：情境 → 原因
    var fixes: [String: String] = [:]
    /// 你自己平常的样子：时段 → [平均切换次数, 平均拿起次数, 看了几次]
    var base: [Int: [Double]] = [:]
    /// 「我来做事」没有溜号的次数
    var works: [String: Int] = [:]
    var guesses = 0
    var wrongs = 0

    subscript(_ id: String) -> Road {
      get { roads.first { $0.id == id } ?? Road(id) }
      set { if let i = roads.firstIndex(where: { $0.id == id }) { roads[i] = newValue } }
    }
  }

  // ======================= 规则一：走哪条路，听现在的状态 =======================

  struct Sig: Codable {
    /// 一天里的第几分钟
    var minute: Int
    var sleep = 23 * 60
    var wake = 6 * 60 + 30
    /// 连续用手机几分钟、连续学习几分钟
    var screen = 0
    var study = 0
    /// 有事过了时间没做
    var pending = false
    var switches5 = 0
    var pickups30 = 0
  }

  struct Guess { let road: String; let unsure: Bool; let why: String }

  static func bucket(_ minute: Int) -> Int { Swift.min(5, Swift.max(0, minute / 240)) }
  static func inWindow(_ m: Int, _ a: Int, _ b: Int) -> Bool { a <= b ? (m >= a && m < b) : (m >= a || m < b) }
  static func asleep(_ s: Sig) -> Bool { s.sleep == s.wake ? false : inWindow(s.minute, s.sleep, s.wake) }
  static func fixKey(_ s: Sig) -> String { "\(bucket(s.minute))_\(asleep(s) ? 1 : 0)_\(s.pending ? 1 : 0)" }

  /// 用满 7 天以后，「多」和「少」跟你自己平常比：高出一半才算多
  static func limits(_ st: State, _ minute: Int, _ now: Int64) -> (Int, Int) {
    guard st.started != 0, now - st.started >= 7 * day, let b = st.base[bucket(minute)], b.count == 3, b[2] >= 40 else { return (12, 10) }
    func c(_ v: Double, _ lo: Int, _ hi: Int) -> Int { Swift.min(hi, Swift.max(lo, Int((v * 1.5).rounded()))) }
    return (c(b[0], 6, 24), c(b[1], 5, 20))
  }

  static func learnBase(_ st: inout State, _ minute: Int, _ switches5: Int, _ pickups30: Int) {
    var b = st.base[bucket(minute)] ?? []
    if b.count != 3 { b = [Double(switches5), Double(pickups30), 0] }
    let a = Swift.max(0.005, 1.0 / (b[2] + 1))
    b[0] += (Double(switches5) - b[0]) * a
    b[1] += (Double(pickups30) - b[1]) * a
    b[2] += 1
    st.base[bucket(minute)] = b
  }

  /// 从上往下看，先符合哪个就算哪个：累 → 躲事 → 无聊
  static func recognise(_ st: State, _ s: Sig, _ now: Int64) -> Guess {
    if let f = st.fixes[fixKey(s)], all.contains(f) { return Guess(road: f, unsure: false, why: "你上次在差不多的时候改成了「\(names[f]!)」") }
    if asleep(s) { return Guess(road: tired, unsure: false, why: "已经过了你的睡觉时间") }
    if s.study >= 90 { return Guess(road: tired, unsure: false, why: "连续学了 \(s.study) 分钟") }
    if s.screen >= 45 { return Guess(road: tired, unsure: false, why: "连续用了 \(s.screen) 分钟手机") }
    if s.pending {
      let (sw, pk) = limits(st, s.minute, now)
      if s.switches5 >= sw { return Guess(road: avoid, unsure: false, why: "有事没做，5 分钟里切了 \(s.switches5) 次 App") }
      if s.pickups30 >= pk { return Guess(road: avoid, unsure: false, why: "有事没做，30 分钟里拿起手机 \(s.pickups30) 次") }
      return Guess(road: avoid, unsure: true, why: "有事还没做")
    }
    return Guess(road: bored, unsure: false, why: "没有别的事，却点开了")
  }

  /// 你点了一下，把原因改掉：记住这种情境
  static func correct(_ st: inout State, _ s: Sig, _ guessed: String, _ real: String) {
    guard all.contains(real) else { return }
    if guessed != real { st.wrongs += 1 }
    st.fixes[fixKey(s)] = real
  }

  // ======================= 出手 =======================

  /// enter：能不能选「还是进去」：0 能 / 1 做完最小的才能 / 2 不能
  struct Gate { let road: String; let stage: Int; let habit: Habit; let amount: Int; let auto: Bool; let enter: Int }

  static func calmNow(_ st: State, _ now: Int64) -> Calm? { st.calms.first { now >= $0.s && now < $0.e } }
  static func calmOver(_ st: State, _ now: Int64) -> Int? { st.calms.lastIndex { !$0.a && now >= $0.e && now - $0.e < 30 * min } }

  /// 「这段值吗」记在最近结束、还没答过的那一段上（通知可能隔很久才点）
  static func priceCalm(_ st: inout State, _ v: Int, _ now: Int64) {
    guard let i = st.calms.lastIndex(where: { now >= $0.e && now - $0.e < day && $0.w == nil }) else { return }
    st.calms[i].a = true
    st.calms[i].w = v
  }

  /// 不看学到的时段，本来会认成哪条
  static func natural(_ st: State, _ s: Sig, _ now: Int64) -> String {
    var x = st
    x.fixes = [:]
    return recognise(x, s, now).road
  }

  /// 几条路里最紧的阶段；停着的不算
  static func tightest(_ st: State, _ roads: [String]) -> Int { roads.reduce(observe) { st[$1].paused ? $0 : Swift.max($0, st[$1].stage) } }

  /// floor：这一次原本认成的路。改成别的路，门照两边更紧的那个来，停着的路也不能直接放行
  static func gate(_ st: State, _ road: String, _ now: Int64, floor: [String] = []) -> Gate? {
    if calmNow(st, now) != nil { return nil }
    let r = st[road], stage = tightest(st, floor + [road])
    if stage == observe { return nil }
    let h = r.h
    return Gate(road: road, stage: stage, habit: h, amount: h.ladder[amountIdx(st, r, now)], auto: road == tired && h.kind != "app",
                enter: stage == build ? 0 : (stage == firm ? 1 : 2))
  }

  /// 观察期里「试一次」：按建立阶段的样子出来，只做最小的
  static func trial(_ st: State, _ road: String) -> Gate {
    let h = st[road].h
    return Gate(road: road, stage: build, habit: h, amount: h.ladder[0], auto: road == tired && h.kind != "app", enter: 0)
  }

  static func amountIdx(_ st: State, _ r: Road, _ now: Int64) -> Int { softToday(st, now) ? 0 : Swift.min(r.amount, r.h.ladder.count - 1) }

  // ======================= 规则二：做多少，听最近的你 =======================

  /// 记一次结果，返回这次记录的时间（以后用它找回这一条）。
  /// 5 分钟里反复伸手又走开，只算一次；先走开、后来还是进去了，就改成走了旧路。
  @discardableResult
  static func record(_ st: inout State, _ road: String, _ result: String, _ pkg: String, _ now: Int64) -> Int64 {
    var r = st[road]
    defer { st[road] = r }
    if let last = r.hits.last, now >= last.t, now - last.t < 5 * min, last.r != seen, result != seen {
      let i = r.hits.count - 1
      if last.r == left && result == old {
        r.hits[i].r = old
        if let u = r.undo { r.amount = u[0]; r.okRow = u[1]; r.oldRow = u[2] }
        r.undo = nil
        if counts(st, r, now) { missed(&r) }
        return last.t
      }
      if last.good && (result == left || result == new) {
        if last.r == left && result == new { r.hits[i].r = new }
        return last.t
      }
    }
    // 自己走的，半小时里只算一次
    if result == selfGo, let x = r.hits.last(where: { $0.r == selfGo }), now >= x.t, now - x.t < 30 * min { return x.t }
    let h = Hit(t: now, r: result, p: pkg)
    r.hits.append(h)
    if r.hits.count > 240 { r.hits.removeFirst(r.hits.count - 240) }
    r.undo = [r.amount, r.okRow, r.oldRow]
    if result != seen && counts(st, r, now) { if h.good { done(&r) } else { missed(&r) } }
    return now
  }

  /// 观察期、停着的路、「今天放轻」的日子：只记录，不改数量
  private static func counts(_ st: State, _ r: Road, _ now: Int64) -> Bool { r.stage != observe && !r.paused && !softToday(st, now) }

  private static func done(_ r: inout Road) {
    r.okRow += 1
    r.oldRow = 0
    if r.okRow >= 3 {
      r.okRow = 0
      if r.amount < r.h.ladder.count - 1 { r.amount += 1 }
    }
  }

  private static func missed(_ r: inout Road) {
    r.okRow = 0
    r.oldRow += 1
    r.amount /= 2
    if r.oldRow >= 5 { r.swap = true }
  }

  static func setHabit(_ st: inout State, _ road: String, _ k: String) {
    var r = st[road]
    r.habit = habit(road, k).k
    r.amount = 0; r.okRow = 0; r.oldRow = 0; r.swap = false; r.undo = nil
    st[road] = r
  }

  // ======================= 规则三：门有多紧，听这条路走得多稳 =======================

  private static func good(_ l: some Sequence<Hit>) -> Int { l.reduce(0) { $0 + ($1.good ? 1 : 0) } }
  private static func own(_ l: some Sequence<Hit>) -> Int { l.reduce(0) { $0 + ($1.r == selfGo ? 1 : 0) } }

  static func ready(_ r: Road, _ now: Int64) -> Bool {
    if r.paused || r.stage == observe || r.stage == hold || now - r.stageAt < stageDays * day { return false }
    let here = r.real.filter { $0.t >= r.stageAt }
    if r.stage == build { let l = here.suffix(10); return l.count >= 10 && good(l) >= 7 }
    let l = here.suffix(20)
    return l.count >= 20 && good(l) >= 16 && own(l) >= 8
  }

  private static func score(_ r: Road) -> Double {
    let l = r.real.filter { $0.t >= r.stageAt }.suffix(20)
    return l.isEmpty ? 0 : (Double(good(l)) + 0.5 * Double(own(l))) / Double(l.count)
  }

  /// 每天、每次记录后看一次：观察满 3 天就开始出手；一周最多收紧一条；第三周检查一次
  static func advance(_ st: inout State, _ now: Int64) {
    if st.started == 0 { st.started = now }
    if st.buildAt == 0 && now - st.started >= observeDays * day {
      st.buildAt = now
      for i in st.roads.indices where st.roads[i].stage == observe { st.roads[i].stage = build; st.roads[i].stageAt = now }
      st.notice = "看了 3 天，从今天开始，你伸手的时候它会出现。"
    }
    if now - st.tightenAt >= 7 * day {
      let c = st.roads.indices.filter { ready(st.roads[$0], now) }
      if let i = c.max(by: { score(st.roads[$0]) < score(st.roads[$1]) }) {
        st.roads[i].stage += 1
        st.roads[i].stageAt = now
        st.tightenAt = now
        let n = names[st.roads[i].id]!
        st.notice = st.roads[i].stage == firm ? "「\(n)」这条路走稳了。以后先做完最小的，才能选「还是进去」。" : "「\(n)」这条路守住了。这个时候，刷的 App 打不开。"
      }
    }
    if st.buildAt > 0 && now - st.buildAt >= 7 * day {
      for i in st.roads.indices where st.roads[i].fa < 0 {
        let a = st.roads[i].real.filter { $0.t >= st.buildAt && $0.t < st.buildAt + 7 * day }
        st.roads[i].fa = a.count
        st.roads[i].fg = good(a)
      }
    }
    // 记录太少（一共不到 10 次）看不出好坏：先不检查，攒够了再看
    if !st.checked && st.buildAt > 0 && now - st.buildAt >= 21 * day {
      let n = st.roads.reduce(0) { $0 + $1.real.filter { $0.t >= st.buildAt }.count }
      if n >= 10 {
        st.checked = true
        if !st.roads.contains(where: { $0.stage >= firm || improved($0, st.buildAt, now) }) {
          let c = st.roads.filter { !$0.real.isEmpty }
          let keep = c.max(by: { score($0) < score($1) })?.id ?? bored
          for i in st.roads.indices where st.roads[i].id != keep { st.roads[i].paused = true }
          st.notice = "三条一起换有点多。先只留「\(names[keep]!)」这一条，另外两条只记录。"
        }
      }
    }
  }

  /// 变好 = 最近一周走新路的比例，比开始出手的头一周高出一成
  static func improved(_ r: Road, _ from: Int64, _ now: Int64) -> Bool {
    let b = r.real.filter { $0.t >= now - 7 * day }
    let a = r.real.filter { $0.t >= from && $0.t < from + 7 * day }
    let n = r.fa >= 0 ? r.fa : a.count
    let ok = r.fa >= 0 ? r.fg : good(a)
    if b.isEmpty { return n > ok }
    if n == 0 { return good(b) * 2 >= b.count }
    return Double(good(b)) / Double(b.count) >= Double(ok) / Double(n) + 0.1 - 1e-9
  }

  // ======================= 对账 =======================

  static func worth(_ r: Road) -> (n: Int, bad: Int, fine: Int) {
    let l = r.hits.filter { $0.r == old && $0.w >= 0 }.suffix(5)
    return (l.count, l.filter { $0.w == 0 }.count, l.filter { $0.w == 2 }.count)
  }

  static func worthLine(_ r: Road) -> String {
    let w = worth(r)
    if w.n < 2 { return "" }
    if w.fine * 2 > w.n { return "上 \(w.n) 次进去，\(w.fine) 次你说值\(w.bad > 0 ? "，\(w.bad) 次不值" : "")。可以改成安心刷。" }
    if w.bad > 0 { return "上 \(w.n) 次进去，\(w.bad) 次你说不值\(w.fine > 0 ? "，\(w.fine) 次值" : "")。" }
    if w.fine > 0 { return "上 \(w.n) 次进去，\(w.fine) 次你说值，其余一般。" }
    return "上 \(w.n) 次进去，你都说一般。"
  }

  // ======================= 安心刷、今天放轻 =======================

  static func dayStart(_ now: Int64) -> Int64 {
    Int64(Calendar.current.startOfDay(for: Date(timeIntervalSince1970: Double(now) / 1000)).timeIntervalSince1970 * 1000)
  }

  /// 定一段安心刷。成功返回空字符串，不行就返回原因
  static func planCalm(_ st: inout State, _ start: Int64, _ end: Int64, _ now: Int64) -> String {
    if start <= now + (calmAheadMin - 1) * min { return "至少提前 1 小时定。" }
    if end <= start { return "结束时间要比开始晚。" }
    if end - start > calmMaxMin * min { return "一段最多 2 小时。" }
    if start > now + 7 * day { return "最多提前 7 天定。" }
    if st.calms.contains(where: { dayStart($0.s) == dayStart(start) }) { return "那天已经定过一段了，一天一段。" }
    if st.calms.contains(where: { abs($0.s - start) < 12 * hour }) { return "离另一段太近了，隔开半天再定。" }
    st.calms.append(Calm(s: start, e: end))
    st.calms.sort { $0.s < $1.s }
    if st.calms.count > 40 { st.calms.removeFirst(st.calms.count - 40) }
    return ""
  }

  static func cancelCalm(_ st: inout State, _ start: Int64, _ now: Int64) -> Bool {
    let n = st.calms.count
    st.calms.removeAll { $0.s == start && now < $0.s }
    return st.calms.count < n
  }

  static func softToday(_ st: State, _ now: Int64) -> Bool { st.softDays.contains(dayStart(now)) }
  static func softLeft(_ st: State, _ now: Int64) -> Int { Swift.max(0, softPerWeek - st.softDays.filter { $0 > now - 7 * day }.count) }
  static func soften(_ st: inout State, _ now: Int64) -> Bool {
    if softToday(st, now) { return true }
    if softLeft(st, now) == 0 { return false }
    st.softDays.append(dayStart(now))
    if st.softDays.count > 20 { st.softDays.removeFirst() }
    return true
  }

  /// 换环境：新习惯从最小的重新练，门不变松
  static func moved(_ st: inout State) {
    for i in st.roads.indices { st.roads[i].amount = 0; st.roads[i].okRow = 0; st.roads[i].oldRow = 0; st.roads[i].undo = nil }
  }

  // ======================= 我来做事 =======================

  static func workKey(_ p: String, _ minute: Int) -> String { "\(p)@\(bucket(minute))" }
  static func oftenWorks(_ st: State, _ p: String, _ minute: Int) -> Bool { (st.works[workKey(p, minute)] ?? 0) >= 3 }
  static func workDone(_ st: inout State, _ p: String, _ minute: Int, slipped: Bool) {
    let k = workKey(p, minute)
    st.works[k] = slipped ? 0 : (st.works[k] ?? 0) + 1
  }

  // ======================= 给界面看的 =======================

  static func nextText(_ st: State, _ r: Road, _ now: Int64) -> String {
    if r.paused { return "先停一停，只记录。" }
    if r.stage == observe {
      let d = observeDays - (now - (st.started == 0 ? now : st.started)) / day
      return d > 0 ? "再看 \(d) 天，它才会出现。" : "马上开始。"
    }
    if r.stage == hold { return "一直守着。" }
    let here = r.real.filter { $0.t >= r.stageAt }
    let days = stageDays - (now - r.stageAt) / day
    let l = here.suffix(r.stage == build ? 10 : 20)
    var parts = [r.stage == build ? "最近 10 次里有 7 次走新路（现在 \(good(l)) 次）" : "最近 20 次里有 16 次走新路、8 次自己走（现在 \(good(l)) 次、\(own(l)) 次）"]
    if days > 0 { parts.append("还要满 \(days) 天") }
    return parts.joined(separator: "，") + "，门会紧一点。"
  }

  static func week(_ r: Road, _ now: Int64, back: Int64 = 0) -> [String: Int] {
    let to = now - back * 7 * day
    var o = [selfGo: 0, new: 0, left: 0, old: 0, seen: 0]
    for h in r.hits where h.t > to - 7 * day && h.t <= to { o[h.r, default: 0] += 1 }
    return o
  }

  /// 软件出手的次数（目标是一周比一周少）
  static func steps(_ st: State, _ now: Int64, back: Int64 = 0) -> Int {
    st.roads.reduce(0) { let w = week($1, now, back: back); return $0 + w[new]! + w[left]! + w[old]! }
  }
}
