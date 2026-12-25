// 三条路、识别规则、看守的测试，加上真的用苹果识字认假屏幕。在 GitHub 的苹果电脑上跑：见 .github/workflows/benwo-ios.yml
import AppKit
import Foundation
import Vision

var bad = 0, total = 0
func ok(_ c: Bool, _ name: String, _ more: @autoclosure () -> String = "") {
  total += 1
  if !c { bad += 1; print("❌ \(name) \(more())") }
}
let MIN = Roads.min, H = Roads.hour, D = Roads.day
let t0 = Int64(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))!.timeIntervalSince1970 * 1000)
func state(_ stage: Int = 1, _ amount: Int = 0) -> Roads.State {
  var s = Roads.State(); s.started = t0 - 10 * D; s.buildAt = t0 - 7 * D; s.tightenAt = t0
  for i in s.roads.indices { s.roads[i].stage = stage; s.roads[i].stageAt = t0 - D; s.roads[i].amount = amount }
  return s
}
let T = Roads.tired, B = Roads.bored, A = Roads.avoid

// ---------------- 三条路 ----------------
do {
  let s = Roads.State()
  func r(_ m: Int, _ f: (inout Roads.Sig) -> Void = { _ in }) -> Roads.Guess { var g = Roads.Sig(minute: m); f(&g); return Roads.recognise(s, g, t0) }
  ok(r(23 * 60).road == T && r(23 * 60 - 1).road == B && r(389).road == T && r(390).road == B, "睡觉时间跨半夜")
  ok(r(900) { $0.study = 90 }.road == T && r(900) { $0.study = 89 }.road == B, "学 90 分钟算累")
  ok(r(900) { $0.screen = 45 }.road == T && r(900) { $0.screen = 44 }.road == B, "用 45 分钟手机算累")
  ok(r(900) { $0.pending = true; $0.switches5 = 12 }.road == A && !r(900) { $0.pending = true; $0.switches5 = 12 }.unsure, "切得多算躲")
  ok(r(900) { $0.pending = true; $0.switches5 = 11; $0.pickups30 = 9 }.unsure, "有事但安静：问一句")
  var x = s
  let g = Roads.Sig(minute: 900)
  Roads.correct(&x, g, B, A)
  ok(Roads.recognise(x, g, t0).road == A && x.wrongs == 1, "改过一次就记住")
}
do {
  var s = state()
  for i in 0..<3 { Roads.record(&s, T, "new", "p", t0 + Int64(i) * H) }
  ok(s[T].amount == 1, "连着 3 次加一点")
  Roads.record(&s, T, "old", "p", t0 + 4 * H)
  ok(s[T].amount == 0 && s[T].okRow == 0, "没做到减半")
  s = state(1, 4)
  Roads.record(&s, T, "left", "p", t0); Roads.record(&s, T, "left", "p", t0 + 2 * MIN)
  ok(s[T].hits.count == 1, "5 分钟里反复伸手只算一次")
  Roads.record(&s, T, "old", "p", t0 + 4 * MIN)
  ok(s[T].hits.count == 1 && s[T].hits[0].r == "old" && s[T].amount == 2, "走开又进去，算旧路", "\(s[T])")
  s = state()
  Roads.record(&s, T, "new", "p", t0); Roads.record(&s, T, "old", "p", t0 + MIN)
  ok(s[T].hits.map(\.r) == ["new", "old"], "先做完再进去，两次都算")
  s = state()
  for i in 0..<5 { Roads.record(&s, B, "old", "p", t0 + Int64(i) * H) }
  ok(s[B].swap, "连着 5 次没走新路，建议换")
  s = state()
  Roads.record(&s, B, "self", "", t0); Roads.record(&s, B, "self", "", t0 + 29 * MIN)
  ok(s[B].hits.count == 1, "自己走的半小时算一次")
}
do {
  var s = Roads.State()
  Roads.advance(&s, t0)
  Roads.advance(&s, t0 + 3 * D - 1)
  ok(s[T].stage == 0, "差一点满 3 天还在观察")
  Roads.advance(&s, t0 + 3 * D)
  ok(s.roads.allSatisfy { $0.stage == 1 } && !s.notice.isEmpty, "满 3 天开始出手")
  ok(Roads.gate(s, T, t0)?.auto == true && Roads.gate(s, T, t0)?.enter == 0 && Roads.gate(s, B, t0)?.auto == false, "门")
  var f = state(); f.tightenAt = 0
  for id in [T, B] { f[id].stageAt = t0 - 8 * D; for i in 0..<10 { f[id].hits.append(.init(t: t0 - Int64(20 - i) * H, r: i < 7 ? "new" : "old")) } }
  Roads.advance(&f, t0)
  ok(f.roads.filter { $0.stage == 2 }.count == 1, "一周最多收紧一条")
  Roads.advance(&f, t0 + 7 * D)
  ok(f.roads.filter { $0.stage == 2 }.count == 2, "下一周再收一条")
  let j = try! JSONDecoder().decode(Roads.State.self, from: JSONEncoder().encode(f))
  ok(j[T].hits.count == 10 && j.roads.count == 3, "存了再读一样")
}
do {
  var s = state()
  ok(Roads.planCalm(&s, t0 + 60 * MIN, t0 + 120 * MIN, t0) == "", "安心刷提前 1 小时可以")
  ok(Roads.calmNow(s, t0 + 61 * MIN) != nil && Roads.gate(s, T, t0 + 61 * MIN) == nil, "安心刷时不出手")
  ok(Roads.planCalm(&s, t0 + 3 * H, t0 + 4 * H, t0) != "", "一天一段")
  var q = state()
  ok(Roads.planCalm(&q, t0 + 30 * MIN, t0 + H, t0) != "" && Roads.planCalm(&q, t0 + 2 * H, t0 + 4 * H + MIN, t0) != "", "太近、太长都不行")
  ok(Roads.soften(&q, t0) && Roads.soften(&q, t0 + D) && !Roads.soften(&q, t0 + 2 * D), "放轻一周两次")
}

// ---------------- 当天的事、第一步、到点提醒、安心刷值吗、删记录 ----------------
do {
  let now = Date(timeIntervalSince1970: Double(t0) / 1000) // 12-07 12:00
  let goal: [String: Any] = ["days": [
    ["date": "2026-12-07", "tasks": [["id": "b", "t": "背单词", "at": "19:30", "min": 10, "cue": "", "done": false], ["id": "a", "t": "跑步", "at": "08:00", "min": 0, "cue": "起床", "done": false],
                                     ["id": "n", "t": "整理", "at": "", "done": false], ["id": "z", "t": "夜里的事", "at": "23:30", "done": false]]],
    ["date": "2026-12-08", "tasks": [["id": "c", "t": "读书", "at": "07:00", "min": 5, "cue": "早饭后", "done": false], ["id": "d", "t": "做完了", "at": "09:00", "done": true]]],
  ]]
  let days = Today.parse(goal), l = Today.tasks(days, now)!
  let ids: [String] = l.map(\.id), head: String = Today.next(l)
  ok(ids == ["a", "b", "z", "n"], "今天的事按时间排", "\(l)")
  ok(head == "08:00 跑步", "下一件现算", head)
  ok(Today.overdue(l, 720) && !Today.overdue(l, 480), "过没过点现算")
  let tomorrow = Today.tasks(days, now.addingTimeInterval(86400)), later = Today.tasks(days, now.addingTimeInterval(5 * 86400))
  ok(tomorrow?.first?.id == "c", "按今天的日期取")
  ok(later?.isEmpty == true, "过了三天就没有清单")
  ok(Today.tasks([], now) == nil, "没推过清单")
  let old = Today.parse(["date": "2026-12-07", "tasks": [["time": "09:00", "title": "旧的", "done": false, "skip": false], ["time": "10:00", "title": "跳过", "done": false, "skip": true]]])
  ok(old.count == 1 && old[0].tasks.map(\.t) == ["旧的"] && Today.parse([:]).isEmpty, "没有 days 就用旧字段", "\(old)")
  var a = AppSide(); a.days = days
  ok(a.pending(now), "过了点没做算有事")
  let j = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(AppSide())) as! [String: Any]
  ok(j["days"] == nil && (try? JSONDecoder().decode(AppSide.self, from: JSONSerialization.data(withJSONObject: j))) != nil, "旧的 app.json 还读得出")

  let r = Today.reminders(days, now: t0, sleep: 23 * 60, wake: 390, focus: (0, 0), sent: [:])
  let keys: [String] = r.map(\.key), words: [String] = r.map { $0.title + "/" + $0.body }
  ok(keys == ["2026-12-07|b", "2026-12-08|c"], "只排以后的、没做的、醒着的", "\(r)")
  ok(words == ["该背单词了/10 分钟就好。", "该读书了/早饭后"], "提醒只说做什么", "\(words)")
  ok(Today.reminders(days, now: t0, sleep: 23 * 60, wake: 390, focus: (t0 + 7 * H, t0 + 8 * H), sent: [:]).map(\.key) == ["2026-12-08|c"], "专注中的不排")
  ok(Today.reminders(days, now: t0, sleep: 23 * 60, wake: 390, focus: (0, 0), sent: ["2026-12-07|b": t0 - MIN]).count == 1, "响过的不再排")
  let many = [DayList(date: "2026-12-08", tasks: (0..<80).map { DayTask(id: "\($0)", t: "事", at: 600 + $0) })]
  ok(Today.reminders(many, now: t0, sleep: 23 * 60, wake: 390, focus: (0, 0), sent: [:]).count == 50, "总数有上限")

  let long = String(repeating: "字", count: 40)
  ok(Today.firstStep("  打开文档\n别的 ") == "打开文档", "第一步只留第一行")
  ok(Today.firstStep("一") == nil, "一个字不算")
  ok(Today.firstStep(long)?.count == 24, "最多 24 字")

  var s = state()
  s.calms = [.init(s: t0 - 3 * H, e: t0 - 2 * H)]
  Roads.priceCalm(&s, 0, t0)
  ok(s.calms[0].w == 0 && s.calms[0].a, "安心刷过了半小时再答也记得住")

  var side = AppSide(); side.forgetBefore = t0
  var out = ShareSide(); out.base = [3: [1, 2, 50]]
  let w = Watcher(app: side, out: out)
  w.apply(side)
  ok(w.out.base.isEmpty && w.out.forgot == t0, "删记录把学到的也清掉")
  w.out.base = [3: [1, 2, 1]]; w.apply(side)
  ok(!w.out.base.isEmpty, "同一次删除只清一回")
}

// ---------------- 改了原因，门不变松；到点提醒带编号；心跳 ----------------
do {
  var s = state()
  s[T].stage = Roads.hold
  let night = Roads.Sig(minute: 23 * 60 + 30)
  Roads.correct(&s, night, T, B)
  let chosen = Roads.recognise(s, night, t0).road, was = Roads.natural(s, night, t0)
  ok(chosen == B && was == T, "学到的时段不改原本认成哪条")
  let g = Roads.gate(s, B, t0, floor: [was])
  ok(g?.road == B && g?.enter == 2 && g?.stage == Roads.hold, "改成松的路，门照紧的来")
  s[B].paused = true
  ok(Roads.gate(s, B, t0, floor: [T])?.enter == 2, "停着的路不能直接放行")
  ok(Roads.gate(s, B, t0) == nil, "没有原本那条时照旧")
  s[B].paused = false; s[B].stage = Roads.hold; s[T].stage = Roads.build
  ok(Roads.gate(s, B, t0, floor: [T])?.enter == 2, "改成紧的路，就照紧的")

  let day = [DayList(date: "2026-12-08", tasks: [DayTask(id: "k1", t: "读书", at: 600), DayTask(id: "", t: "旧的", at: 660)])]
  let r = Today.reminders(day, now: t0, sleep: 23 * 60, wake: 390, focus: (0, 0), sent: [:])
  let routes: [String] = r.map { Today.route($0.id) }
  ok(routes == ["focus:k1", "focusNew"], "点提醒打开那一件", "\(routes)")

  var share = ShareSide(); share.on = true; share.beat = t0
  ok(share.alive(t0 + 90_000) && !share.alive(t0 + 90_001), "90 秒没写时间就算没在看")
}

// ---------------- 看懂屏幕（直接给字） ----------------
func L(_ s: String, _ x: Double, _ y: Double, _ h: Double = 0.016) -> TextLine { TextLine(s: s, x: x, y: y, w: 0.1, h: h) }
let douyin = [L("推荐", 0.6, 0.06), L("关注", 0.45, 0.06), L("团购", 0.3, 0.06), L("首页", 0.05, 0.94), L("朋友", 0.25, 0.94), L("消息", 0.7, 0.94), L("我", 0.9, 0.94),
              L("@老王讲航拍", 0.03, 0.8), L("新手航拍一定要会的三个运镜 电话13800138000", 0.03, 0.84), L("3.2万", 0.9, 0.5)]
do {
  let a = Reader.read(douyin)
  ok(a.app == "douyin" && a.cat == "shortvideo" && a.topic == "航拍影视", "抖音", "\(a)")
  ok(a.title.contains("运镜") && !a.title.contains("138"), "标题去掉号码", a.title)
  let w = Reader.read([L("微信", 0.1, 0.94), L("通讯录", 0.35, 0.94), L("发现", 0.6, 0.94), L("我", 0.9, 0.94), L("妈妈：晚上回家吃饭吗", 0.2, 0.3)])
  ok(w.cat == "chat" && w.title.isEmpty && w.topic.isEmpty, "聊天不留内容", "\(w)")
  let p = Reader.read([L("请输入支付密码", 0.3, 0.4), L("¥ 35.00", 0.4, 0.5), L("淘宝", 0.4, 0.2)])
  ok(p.skipped && p.title.isEmpty && p.app.isEmpty, "付款页不记", "\(p)")
  ok(Reader.read([L("输入验证码", 0.3, 0.4), L("转账 100 元", 0.3, 0.3), L("招商银行", 0.3, 0.2)]).skipped, "三个弱词也不记")
  let b = Reader.read([L("首页", 0.1, 0.94), L("动态", 0.3, 0.94), L("会员购", 0.6, 0.94), L("我的", 0.85, 0.94), L("高等数学 第九讲 函数的微分 课程", 0.05, 0.4)])
  ok(b.app == "bili" && b.cat == "study", "B 站网课算学习", "\(b)")
  let h = Reader.read([L("微信", 0.1, 0.2), L("设置", 0.3, 0.2), L("相机", 0.5, 0.2), L("抖音", 0.7, 0.2), L("天气", 0.1, 0.3), L("照片", 0.3, 0.3)])
  ok(h.home, "桌面", "\(h)")
  ok(Reader.read([L("新闻：警方通报扫黄行动", 0.1, 0.4), L("色情", 0.1, 0.5)]).cat != "adult", "扫黄新闻不算")
  ok(Reader.clean("加我 vx abc@qq.com https://a.b/c 6222 0212 3456 7890") == "加我 vx … … …", "号码都去掉", Reader.clean("加我 vx abc@qq.com https://a.b/c 6222 0212 3456 7890"))
}

// ---------------- 看守 ----------------
func watcher(_ stage: Int) -> Watcher {
  var a = AppSide(); a.state = state(stage)
  return Watcher(app: a, out: ShareSide())
}
let dy = Seen(app: "douyin", label: "抖音", cat: "shortvideo", topic: "搞笑", title: "标题")
let home = Seen(home: true)
@discardableResult func run(_ w: Watcher, _ s: Seen, _ from: Int64, _ sec: Int64, step: Int64 = 20) -> [Nudge] {
  var o = [Nudge](), t = from
  while t < from + sec * 1000 { w.frame(t); if let n = w.saw(s, t) { o.append(n) }; t += step * 1000 }
  return o
}
do {
  var w = watcher(0)
  ok(run(w, dy, t0, 600).isEmpty && w.out.happens.count == 1 && w.out.happens[0].r == "seen", "观察期只记不提醒", "\(w.out.happens)")
  ok(w.out.segments.count == 1 && w.out.segments[0].ms >= 570_000, "连成一段")
  w = watcher(1)
  var n = run(w, dy, t0, 60)
  ok(n.count == 1, "伸手提醒一次", "\(n)")
  run(w, home, t0 + 60_000, 20)
  ok(w.out.happens.map(\.r) == ["left"], "提醒后离开", "\(w.out.happens)")
  w = watcher(1)
  n = run(w, dy, t0, 25 * 60)
  ok(w.out.happens.first?.r == "old", "提醒后接着刷算旧路")
  if case .worth = n[1] {} else { ok(false, "10 分钟后问值不值", "\(n)") }
  ok(n.count == 3, "再过 10 分钟重新提醒", "\(n.count)")
  w = watcher(1)
  w.app.allowUntil = t0 + 10 * MIN; w.app.allowKind = "pass"; w.app.allowRoad = B
  n = run(w, dy, t0, 12 * 60)
  if n.count == 1, case .worth = n[0] {} else { ok(false, "放行时不吵，到点问值不值", "\(n)") }
  w = watcher(1)
  run(w, dy, t0, 40)
  w.app.handledAt = t0 + 30_000
  run(w, home, t0 + 60_000, 20)
  ok(w.out.happens.isEmpty, "App 自己处理过的不重复记")
  w = watcher(1)
  run(w, Seen(skipped: true), t0, 100)
  ok(w.out.segments.isEmpty, "不记的页面没有记录")
  w = watcher(1)
  w.frame(t0)
  for i in 0..<6 { w.flip(t0 + Int64(i) * 5000) }
  _ = w.saw(Seen(), t0 + 31_000)
  ok(w.out.segments.last?.cat == "shortvideo", "认不出字但一直往上划，算短视频")
  let txt = DayText.lines(w.out.segments, from: t0 - H, to: t0 + H)
  ok(!txt.contains("标题"), "一天的文字里没有原文")
}

// ---------------- 数划动 ----------------
do {
  let c = FlipCounter.cols, r = FlipCounter.rows
  // 每次跑都是同一串随机数：真随机时几十次里会碰巧错一次
  struct Dice: RandomNumberGenerator {
    var s: UInt64 = 7
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s &* 0x2545_F491_4F6C_DD1D }
  }
  var dice = Dice()
  func page() -> [[UInt8]] { (0..<r).map { _ in let b = UInt8.random(in: 20...220, using: &dice); return (0..<c).map { _ in UInt8(max(0, min(255, Int(b) + Int.random(in: -30...30, using: &dice)))) } } }
  var f = FlipCounter(), t = 0.0, n = 0, cur = page()
  for _ in 1...10 {
    for _ in 0..<12 { if f.feed(cur.flatMap { $0 }, at: t) { n += 1 }; t += 0.08 }
    let nx = page(), long = cur + nx
    for o in [6, 14, 22, 28] { if f.feed(Array(long[o..<(o + r)]).flatMap { $0 }, at: t) { n += 1 }; t += 0.08 }
    cur = nx
  }
  ok((9...10).contains(n), "划 10 下数出来差不多", "\(n)")
  var g = FlipCounter(), m = 0
  for k in 0..<30 { if g.feed(page().flatMap { $0 }, at: Double(k) * 0.4) { m += 1 } }
  ok(m <= 1, "视频自己切镜头不算划", "\(m)")
}

// ---------------- 真的识字：画几张假屏幕，走和手机上一样的缩小、灰度 ----------------
func draw(_ l: [(String, CGFloat, CGFloat, CGFloat)], dark: Bool) -> CGImage {
  let W = 720, Hh = 1565
  let c = CGContext(data: nil, width: W, height: Hh, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
  c.setFillColor(gray: dark ? 0.08 : 0.97, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: W, height: Hh))
  NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
  for (s, x, y, z) in l {
    let a: [NSAttributedString.Key: Any] = [.font: NSFont(name: "PingFang SC", size: z * 1.85) ?? .systemFont(ofSize: z * 1.85), .foregroundColor: NSColor(white: dark ? 1 : 0.1, alpha: 1)]
    (s as NSString).draw(at: NSPoint(x: x * CGFloat(W), y: (1 - y) * CGFloat(Hh) - z), withAttributes: a)
  }
  return c.makeImage()!
}
func foot() -> Double {
  var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4)
  _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
  return Double(i.phys_footprint) / 1_048_576
}
func see(_ g: CGImage) -> [TextLine] {
  let r = VNRecognizeTextRequest()
  r.recognitionLevel = .accurate; r.recognitionLanguages = ["zh-Hans", "en-US"]; r.usesLanguageCorrection = false; r.minimumTextHeight = 0.011
  try? VNImageRequestHandler(cgImage: g, options: [:]).perform([r])
  return (r.results ?? []).compactMap { o in o.topCandidates(1).first.map { TextLine(s: $0.string, x: o.boundingBox.minX, y: 1 - o.boundingBox.maxY, w: o.boundingBox.width, h: o.boundingBox.height) } }
}
do {
  let tests: [(String, CGImage, (Seen) -> Bool)] = [
    ("抖音推荐页", draw([("团购", 0.2, 0.07, 16), ("关注", 0.4, 0.07, 16), ("商城", 0.55, 0.07, 16), ("推荐", 0.72, 0.07, 17), ("首页", 0.06, 0.955, 16), ("朋友", 0.26, 0.955, 16), ("消息", 0.68, 0.955, 16), ("我", 0.9, 0.955, 16),
                       ("@小李爱拍照", 0.04, 0.82, 17), ("无人机航拍的三个运镜 新手必看", 0.04, 0.85, 15), ("12.6万", 0.86, 0.5, 12)], dark: true), { $0.app == "douyin" && $0.topic == "航拍影视" }),
    ("小红书发现页", draw([("关注", 0.3, 0.07, 16), ("发现", 0.47, 0.07, 17), ("附近", 0.64, 0.07, 16), ("大阪三天两晚攻略", 0.05, 0.4, 14), ("宿舍电煮锅食谱", 0.55, 0.45, 14), ("首页", 0.07, 0.955, 16), ("市集", 0.27, 0.955, 16), ("消息", 0.67, 0.955, 16), ("我", 0.89, 0.955, 16)], dark: false), { $0.app == "xhs" && $0.cat == "feed" }),
    ("B站网课", draw([("简介", 0.1, 0.13, 16), ("评论 312", 0.28, 0.13, 16), ("点我发弹幕", 0.65, 0.13, 13), ("高等数学 第九讲 函数的微分", 0.05, 0.42, 17), ("考研数学基础课程 期末复习", 0.05, 0.47, 13), ("投币", 0.45, 0.55, 12), ("收藏", 0.65, 0.55, 12)], dark: false), { $0.app == "bili" && $0.cat == "study" }),
    ("微信聊天列表", draw([("微信(3)", 0.42, 0.07, 17), ("班级群", 0.2, 0.2, 17), ("明天交作业", 0.2, 0.225, 13), ("微信", 0.08, 0.96, 12), ("通讯录", 0.31, 0.96, 12), ("发现", 0.58, 0.96, 12), ("我", 0.86, 0.96, 12)], dark: false), { $0.cat == "chat" && $0.title.isEmpty }),
    ("付款页", draw([("确认付款", 0.4, 0.4, 18), ("¥35.00", 0.4, 0.46, 30), ("付款方式 零钱", 0.1, 0.55, 15), ("请输入支付密码", 0.35, 0.62, 15)], dark: false), { $0.skipped }),
  ]
  print("识字前占内存 \(Int(foot())) MB")
  for (n, g, f) in tests {
    let a = Date(), l = see(g), s = Reader.read(l)
    ok(f(s), "识字：\(n)", "\(s) \(l.map(\.s))")
    print("\(n)：\(Int(Date().timeIntervalSince(a) * 1000)) 毫秒，\(l.count) 行，现在占 \(Int(foot())) MB")
  }
}
// ---------------- 省内存的认法：只看底下那一排字 ----------------
do {
  let r = TabReader()
  func strip(_ l: [(String, CGFloat)], y: CGFloat, size: CGFloat, dark: Bool, icons: Bool = false, noise: Int = 0, pick: Int = 0) -> [TextLine] {
    let W = 720, Hh = 1565
    let c = CGContext(data: nil, width: W, height: Hh, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    c.setFillColor(gray: dark ? 0.03 : 0.98, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: W, height: Hh))
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
    for (i, (s, x)) in l.enumerated() {
      let k: CGFloat = i == pick ? (dark ? 1 : 0.05) : (dark ? 0.62 : 0.5)
      let a: [NSAttributedString.Key: Any] = [.font: NSFont(name: i == pick ? "PingFangSC-Semibold" : "PingFangSC-Regular", size: size)!, .foregroundColor: NSColor(white: k, alpha: 1)]
      let z = (s as NSString).size(withAttributes: a)
      (s as NSString).draw(at: NSPoint(x: x * CGFloat(W) - z.width / 2, y: (1 - y) * CGFloat(Hh) - z.height / 2), withAttributes: a)
      if icons { c.setStrokeColor(gray: k, alpha: 1); c.setLineWidth(3); c.strokeEllipse(in: CGRect(x: x * CGFloat(W) - 17, y: (1 - y) * CGFloat(Hh) + 16, width: 34, height: 34)) }
    }
    c.setFillColor(gray: dark ? 1 : 0, alpha: 1); c.fill(CGRect(x: 230, y: 14, width: 260, height: 8)) // 底下那条横杠
    let p = c.data!.assumingMemoryBound(to: UInt8.self), y0 = Int(Double(Hh) * 0.87)
    var o = [UInt8](); o.reserveCapacity(W * (Hh - y0))
    for j in y0..<Hh { for i in 0..<W { o.append(UInt8(max(0, min(255, Int(p[j * W + i]) + (noise > 0 ? Int.random(in: -noise...noise) : 0))))) } }
    return r.read(o, W, Hh - y0, top: 0.87)
  }
  let m0 = foot()
  let tests: [(String, [TextLine], String)] = [
    ("抖音", strip([("首页", 0.1), ("朋友", 0.3), ("消息", 0.7), ("我", 0.9)], y: 0.945, size: 29, dark: true, noise: 6), "douyin"),
    ("抖音商城版", strip([("首页", 0.1), ("商城", 0.3), ("消息", 0.7), ("我", 0.9)], y: 0.94, size: 31, dark: true, pick: 3), "douyin"),
    ("小红书", strip([("首页", 0.1), ("市集", 0.3), ("消息", 0.7), ("我", 0.9)], y: 0.945, size: 30, dark: false), "xhs"),
    ("快手", strip([("首页", 0.1), ("精选", 0.3), ("消息", 0.7), ("我", 0.9)], y: 0.945, size: 30, dark: true), "kuaishou"),
    ("B站", strip([("首页", 0.1), ("动态", 0.3), ("会员购", 0.7), ("我的", 0.9)], y: 0.957, size: 19, dark: false, icons: true), "bili"),
    ("微信", strip([("微信", 0.12), ("通讯录", 0.37), ("发现", 0.62), ("我", 0.87)], y: 0.957, size: 19, dark: false, icons: true), "wechat"),
    ("微博", strip([("微博", 0.1), ("视频", 0.3), ("发现", 0.5), ("消息", 0.7), ("我", 0.9)], y: 0.957, size: 19, dark: false, icons: true, pick: 2), "weibo"),
    ("淘宝", strip([("首页", 0.1), ("视频", 0.3), ("消息", 0.5), ("购物车", 0.7), ("我的淘宝", 0.9)], y: 0.957, size: 19, dark: false, icons: true), "taobao"),
    ("知乎", strip([("首页", 0.1), ("关注", 0.3), ("会员", 0.5), ("消息", 0.7), ("我的", 0.9)], y: 0.957, size: 19, dark: true, icons: true), "zhihu"),
  ]
  for (n, l, want) in tests { let s = Reader.read(l); ok(s.app == want, "底栏：\(n)", "\(s.app) \(l.map(\.s))") }
  let t = Date(); _ = strip([("首页", 0.1), ("朋友", 0.3), ("消息", 0.7), ("我", 0.9)], y: 0.945, size: 29, dark: true)
  print("底栏认法：\(Int(Date().timeIntervalSince(t) * 1000)) 毫秒，多占 \(Int(foot() - m0)) MB")
  var g = [UInt8](); for _ in 0..<(720 * 204) { g.append(UInt8.random(in: 0...255)) }
  ok(Reader.read(r.read(g, 720, 204, top: 0.87)).app.isEmpty, "乱七八糟的画面不会认错")
}
// ---------------- 换路页的镜头 ----------------
do {
  typealias P = TripPath
  let home = P.Spot.place("now"), book = P.Spot.place("bored"), lamp = P.Spot.place("avoid"), rain = P.Spot.place("tired")
  ok(P.next(home, rain) == .ride(shot: "trip_now_tired", from: 0, to: 1, seconds: P.ride), "从小屋推窗过去")
  ok(P.lamp(0, 0.02, ready: false) == 0, "小屋没备好，光球停在湖上等")
  ok(abs(P.lamp(0, 0.028, ready: true) - 0.01) < 1e-9 && P.lamp(0.5, 3, ready: true) < 0.52 && P.lamp(0.999, 0.05, ready: true) == 1, "光球飞进屋：卡一下不跳，到头就停")
  var w = P.Patience(), t = 0.0
  while t < 11.9 { ok(!w.wait(t), "没到 12 秒先等着", "\(t)"); t += 0.1 }
  ok(!w.wait(t + 300) && w.sum < 12, "切走 5 分钟再回来，那 5 分钟不算在等")
  ok({ var n = 0; while n < 20 { n += 1; if w.wait(t + 300 + Double(n) * 0.1) { return true } }; return false }(), "真的等满 12 秒才放弃")
  w.reset(); ok(!w.wait(0) && w.sum == 0, "备好了就从头数")
  ok(P.lampNeeds.count == 4 && P.lampNeeds.first == .fx("lamp_in"), "开头那段先备着色器，再备三张湖")
  ok(P.next(book, lamp) == .ride(shot: P.page, from: 0, to: 1, seconds: 2.7), "书和纸之间正着走")
  ok(P.next(lamp, book) == .ride(shot: P.page, from: 1, to: 0, seconds: 2.7), "倒着走")
  ok(P.next(rain, lamp) == .dip(to: "avoid", seconds: 0.7), "没有直接的镜头就暗一下")
  ok(P.next(book, .paper("bored")) == .ride(shot: P.page, from: 0, to: 0.47, seconds: 2.3), "读书推到书页占满")
  ok(P.next(lamp, .paper("avoid")) == .ride(shot: P.page, from: 1, to: 1 - 0.47, seconds: 2.3), "写字推到纸占满")
  ok(P.next(.paper("bored"), book) == .ride(shot: P.page, from: 0.47, to: 0, seconds: 2), "读完退回来")
  ok(P.next(home, home) == nil && P.next(.paper("avoid"), .paper("avoid")) == nil, "到了就不走")
  for g in [rain, book, lamp, .paper("bored"), .paper("avoid")] {
    for a in [home, rain, book, lamp, .paper("bored"), .paper("avoid")] {
      var s = a, n = 0
      while let m = P.next(s, g), n < 5 { s = P.end(m); n += 1 }
      ok(s == g, "走得到", "\(a) → \(g)")
    }
  }
  ok(P.art("trip_now_bored") == ["now", "now_aux", "bored", "bored_aux", "cloud"] && P.art("place_tired") == ["tired", "tired_aux"], "贴图顺序")
  ok(P.needs(from: home, to: rain).contains(.fx("place_tired")), "目的地也先备好")
  ok(P.smooth(0) == 0 && P.smooth(0.5) == 0.5 && P.smooth(2) == 1 && P.dipExpo(0, 0.7) == 1 && P.dipExpo(0.35, 0.7) == 0, "快慢")
  ok([3.0, 6, 12, 18, 22].map(P.sky) == ["now", "now_dawn", "now_day", "now_dusk", "now"], "小屋按钟点换")
  ok(P.scale(pixels: 1_000_000, quality: 1) == 1, "小屏画满")
  ok(abs(P.scale(pixels: 6_400_000, quality: 1) - 0.5) < 1e-9, "大屏约 160 万像素")
  ok(P.scale(pixels: 6_400_000, quality: 0.3) == 0.4, "最小 0.4")
}
// ---------------- 镜头真的走一遍：备图快、备图慢、图坏了、切走再回来 ----------------
MainActor.assumeIsolated {
  /// 一帧一帧走。have：现在备好了哪些；draws：画面什么时候开始出得来
  final class Trip {
    let cam: RoadCamera
    var have = Set<TripPath.Res>(), all = false
    var near = [TripPath.Spot](), landed = [TripPath.Spot](), t = 100.0
    /// 从小屋去一条路；page：在那条路的地方，推到纸上
    @MainActor init(_ road: String, still: Bool = false, page: Bool = false) {
      cam = RoadCamera(at: .place(page ? road : "now"), fast: false, still: still, lamp: !page)
      cam.ready = { [unowned self] l in self.all || l.allSatisfy { self.have.contains($0) } }
      cam.poke = { [weak self] in DispatchQueue.main.async { if let self { self.cam.step(self.t, 0) } } } // 真的画面也是这样接的（TripCanvas.sync）
      cam.near = { [unowned self] in self.near.append($0) }
      cam.landed = { [unowned self] in self.landed.append($0) }
      cam.head(page ? .paper(road) : .place(road), close: false, then: [])
    }
    @MainActor func run(_ seconds: Double, dt: Double = 1.0 / 60) {
      let end = t + seconds
      while t < end { t += dt; cam.step(t, min(0.05, dt)) }
      RunLoop.main.run(until: Date().addingTimeInterval(0.02)) // 「快到了」「到了」是排队说的
    }
  }
  let rain = TripPath.Spot.place("tired"), home = TripPath.Spot.place("now")
  var a = Trip("tired")
  a.all = true
  a.run(1)
  ok(a.cam.intro == 0 && a.cam.at == home, "光球还没画出来，先不动身")
  a.cam.lit = a.t
  a.run(0.3)
  ok(a.cam.intro == 0, "亮起来以后先看清光球")
  a.run(1.5)
  ok(a.cam.intro > 0.3 && a.cam.intro < 1 && a.cam.move == nil, "光球在飞，镜头还没出发", "\(a.cam.intro)")
  a.run(2)
  ok(a.cam.intro == 1 && a.cam.move == TripPath.next(home, rain) && a.near.isEmpty, "光球进了窗，镜头接着推过去")
  a.run(4)
  ok(a.cam.at == rain && a.near == [rain] && a.landed == [rain], "到了，只说一次", "\(a.near) \(a.landed)")

  a = Trip("bored")
  a.have = Set(TripPath.lampNeeds); a.cam.lit = a.t
  a.run(5)
  ok(a.cam.intro == 0 && !a.cam.failed, "小屋没备好，光球在湖上等")
  a.run(120, dt: 120)
  ok(!a.cam.failed, "等的时候切走两分钟再回来，接着等")
  a.all = true
  a.run(9)
  ok(a.cam.at == .place("bored") && !a.cam.failed && a.near == [.place("bored")], "备好了照样走到")

  a = Trip("avoid")
  a.have = Set(TripPath.lampNeeds); a.cam.lit = a.t
  a.run(13)
  ok(a.cam.failed && a.cam.intro == 1 && a.cam.at == .place("avoid") && a.near == [.place("avoid")], "一直备不好：换成静止的照片，字照样出来")

  a = Trip("tired")
  a.have = Set(TripPath.needs(from: home, to: rain))
  a.run(1)
  a.cam.skipLamp()
  ok(!a.cam.wanted.contains(.fx(TripPath.lampFx)), "湖的图坏了：不再等它")
  a.run(5)
  ok(a.cam.at == rain && !a.cam.failed && a.near == [rain], "直接从小屋出发")

  a = Trip("tired", still: true)
  a.all = true
  a.run(0.1)
  ok(a.cam.intro == 1 && a.cam.at == rain && a.landed == [rain], "关了动画：不飞，直接到")

  // 读书页、写字页的字要等「到了」才出来：关了动画、一秒才画一次，也一定要说
  for road in ["bored", "avoid"] {
    let page = TripPath.Spot.paper(road)
    for still in [true, false] {
      a = Trip(road, still: still, page: true)
      a.have = Set(TripPath.needs(.place(road)))
      a.run(3, dt: still ? 1 : 1.0 / 60)
      ok(a.landed.isEmpty && !a.cam.failed, "纸还没备好，字先不出", "\(road) \(still)")
      a.have = Set(TripPath.needs(from: .place(road), to: page))
      a.cam.step(a.t, 0); a.run(still ? 0.01 : 3)
      ok(a.landed == [page] && a.cam.at == page && !a.cam.failed, "纸备好了，字马上出来", "\(road) \(still) \(a.landed)")
      a = Trip(road, still: still, page: true)
      a.run(7, dt: still ? 1 : 1.0 / 60)
      ok(a.landed == [page] && a.cam.failed, "纸一直备不好：5 秒后换成白纸，字照样出来", "\(road) \(still) \(a.landed)")
    }
  }
}

print(bad == 0 ? "✅ \(total) 项全过" : "\(bad)/\(total) 项没过")
exit(bad == 0 ? 0 : 1)
