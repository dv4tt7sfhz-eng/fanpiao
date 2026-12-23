import Foundation
var bad = 0, good = 0
func check(_ c: Bool, _ m: String, line: Int = #line) { if c { good += 1 } else { bad += 1; print("不对（第 \(line) 行）：\(m)") } }
let cal = Engine.cal
func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }
let wed = day(2026, 12, 23)
// 日子
check(Engine.weekday(wed) == 2, "周三"); check(Engine.weekday(day(2026, 12, 27)) == 6, "周日"); check(Engine.weekday(day(2026, 12, 21)) == 0, "周一")
// 杠铃片：20 到 300 每 0.5 公斤都要对得上
for k in stride(from: 20.0, through: 300, by: 0.5) { let p = Engine.plates(k, bar: 20); let t = 20 + p.side.reduce(0) { $0 + $1.kg } * 2 + p.left; check(abs(t - k) < 0.001, "片 \(k) → \(t)"); check(p.left < 2.5, "剩太多 \(k)") }
check(Engine.plates(60, bar: 20).side.map(\.kg) == [20], "60"); check(Engine.plates(15, bar: 20).side.isEmpty, "比杆轻")
check(Engine.num(57.5) == "57.5" && Engine.num(60) == "60" && Engine.num(1.25) == "1.25" && Engine.num(100) == "100", "数字")
// 动作库
check(Set(Catalog.all.map(\.id)).count == Catalog.all.count, "编号重复"); check(Catalog.all.allSatisfy { $0.how.count == 3 }, "每个动作三步")
for t in Catalog.templates { check(t.items.allSatisfy { Catalog.map[$0.ex] != nil }, t.name); print(t.name, t.items.count, "个动作", Engine.minutes(t.items) { Catalog.map[$0] }, "分钟") }
// 加重
let sq = Catalog.map["squat"]!
func log(_ e: String, _ kg: Double, _ r: [Int], sets: Int = 4, reps: Int = 8) -> ExLog { ExLog(ex: e, sets: sets, reps: reps, rest: 90, kg: kg, doing: reps, done: r.map { SetLog(kg: kg, reps: $0, at: wed) }) }
check(Engine.progress(log("squat", 60, [8, 8, 8, 8]), sq, fails: 0, bar: 20)?.kg == 62.5, "做满加")
check(Engine.progress(log("squat", 60, [8, 8, 7, 6]), sq, fails: 0, bar: 20) == .init(kg: 60, fails: 1, note: "上次 60 公斤没做满，这次还用这个重量"), "没做满")
check(Engine.progress(log("squat", 60, [8, 8, 8]), sq, fails: 2, bar: 20)?.kg == 52.5, "三次退")
check(Engine.progress(log("squat", 20, [3]), sq, fails: 5, bar: 20)?.kg == 20, "不低于空杆")
check(Engine.progress(log("squat", 60, []), sq, fails: 0, bar: 20) == nil, "没做")
var mix = log("squat", 60, [8, 8, 8]); mix.done.insert(SetLog(kg: 40, reps: 8, at: wed), at: 0)
check(Engine.progress(mix, sq, fails: 0, bar: 20)?.kg == 60, "热身组不算")
let pu = Catalog.map["pullup"]!
check(Engine.progress(log("pullup", 0, [6, 6, 6, 6], reps: 6), pu, fails: 0, bar: 20)?.kg == 0, "引体没到 12 不挂重"); check(Engine.progress(log("pullup", 0, [12, 12, 12, 12], reps: 12), pu, fails: 0, bar: 20)?.kg == 2.5, "引体到 12 挂重")
// 避开
for j in Joint.allCases { for t in Catalog.templates { let r = Engine.avoid(t.items, j, all: Catalog.all); check(r.allSatisfy { !Catalog.map[$0.ex]!.stress.contains(j) }, "\(j) \(t.name)"); check(Set(r.map(\.ex)).count == r.count && r.count >= 4, "\(j) \(t.name) 剩 \(r.count)"); print(j.rawValue, t.name, r.map { Catalog.map[$0.ex]!.name }.joined(separator: "、")) } }
// 按规则排：任何选法都不连着练同一套
for n in 3...6 { for g in Engine.Goal.allCases { let w = Engine.schedule(days: n, goal: g); check(w.compactMap { $0 }.count == n, "\(n) \(g)"); for d in 0..<6 { check(w[d] == nil || w[d] != w[d + 1], "连着 \(n) \(g)") } } }
// 整场走一遍
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sg-\(UUID())"); let f = dir.appendingPathComponent("上杠.json")
var now = day(2026, 12, 23, 19)
let s = Store(file: f); s.clock = { now }
check(s.todayPlan?.id == "legs", "周三是臀腿"); check(s.upcoming(3).map { $0.t.id } == ["push", "pull", "legs"], "接下来"); check(s.trainingDays == 6, "6 天")
s.start(s.todayPlan!); check(s.active?.session.items.count == 9, "9 个动作")
check(s.logSet(), "要歇"); check(s.active?.restUntil == now.addingTimeInterval(90), "歇 90 秒")
s.moreRest(30); check(s.active?.restUntil == now.addingTimeInterval(120) && s.active?.restTotal == 120, "多歇")
s.endRest(); now += 60
let re = Store(file: f); check(re.active?.session.items[0].done.count == 1, "关掉再开还在"); check(re.data.templates == s.data.templates, "模板一样")
var guardN = 0
while let a = s.active, guardN < 200 { guardN += 1
    if a.session.items[a.index].full { guard let n = s.nextIndex else { break }; s.go(n); continue }
    let r = s.logSet(); now += 90; let left = s.active!.session.items.contains { !$0.full }; check(r == left, "最后一组不歇"); s.endRest() }
check(s.nextIndex == nil, "都做完了")
let one = s.finish()!; check(one.setCount == 31, "31 组，得到 \(one.setCount)"); check(one.records.isEmpty, "第一次不算纪录"); check(s.active == nil, "收工"); check(s.kg("squat") == 22.5, "下次 22.5"); check(s.finished(on: now) != nil, "今天练完")
var r = s.recovery; check(r[.leg]!.days == 3 && r[.glute]!.days == 3, "腿歇 3 天 \(r[.leg]!)"); check(r[.chest]!.days == 0, "胸没练"); check(s.fit.t?.id != "legs", "今天不再练腿")
now = day(2026, 12, 26, 19); check(s.recovery[.leg]!.days == 0, "周六腿歇好"); check(s.fit.t?.id == "legs", "周六练腿")
s.start(s.todayPlan!); s.logSet(); let two = s.finish()!; check(two.records == ["squat"], "破纪录 \(two.records)"); check(two.items.count == 1, "没做的不记")
let c = Engine.curve(sq, s.data.sessions); check(c.points.map(\.v) == [20, 22.5], "曲线"); check(Engine.headline("深蹲", c.points, c.kind) == ("深蹲这几天", "多了 2.5 公斤"), "\(Engine.headline("深蹲", c.points, c.kind))")
s.start(s.todayPlan!); check(s.finish() == nil && s.active == nil, "一组没做不存")
s.addRun(km: 5, minutes: 30, on: now); check(s.data.sessions.count == 3 && s.finished(on: day(2026, 12, 27)) == nil, "跑步")
// 演示数据和设计稿对得上
let demo = Store.demo(now: wed); let dc = Engine.curve(sq, demo.data.sessions); check(Engine.headline("深蹲", dc.points, dc.kind).0 == "深蹲三周", Engine.headline("深蹲", dc.points, dc.kind).0)
let dr = demo.recovery; print(Muscle.allCases.map { "\($0.rawValue)\(dr[$0]!.days)" }.joined(separator: " ")); check(dr[.back]!.days >= 1 && dr[.leg]!.days == 0, "昨天练背"); check(demo.fit.t?.id == "legs", "适合臀腿")
// AI
let okJSON = #"好的：{"why":"先练腿","week":[{"day":1,"name":"臀腿","items":[{"id":"squat","sets":4,"reps":8},{"id":"rdl","sets":9,"reps":2},{"id":"没有","sets":3,"reps":8},{"id":"hipthrust","sets":3,"reps":10}]},{"day":3,"name":"胸","items":[{"id":"bench","sets":4,"reps":8},{"id":"fly","sets":3,"reps":12},{"id":"pushdown","sets":3,"reps":12}]},{"day":5,"name":"背","items":[{"id":"row","sets":4,"reps":8},{"id":"pulldown","sets":3,"reps":10},{"id":"bbcurl","sets":3,"reps":10}]}]}"#
let dft = try! AIPlan.read(okJSON, days: 3, avoid: nil, all: Catalog.all); check(dft.week == ["ai-1", nil, "ai-3", nil, "ai-5", nil, nil], "AI 一周"); check(dft.made[0].items.count == 3 && dft.made[0].items[1].sets == 5 && dft.made[0].items[1].reps == 5, "收住范围"); check(dft.made.map(\.look) == ["legs", "push", "pull"], "照片 \(dft.made.map(\.look))")
func fails(_ t: String, _ n: Int, _ j: Joint? = nil) -> String? { do { _ = try AIPlan.read(t, days: n, avoid: j, all: Catalog.all); return nil } catch { return (error as? AIPlan.Bad)?.why } }
check(fails(okJSON, 4) != nil, "天数不对"); check(fails("不行", 3) != nil, "看不懂"); check(fails(okJSON, 3, .knee) != nil, "压膝盖"); check(fails(okJSON.replacingOccurrences(of: "\"day\":3", with: "\"day\":1"), 3) != nil, "排重")
s.apply(dft, avoid: nil); check(s.trainingDays == 3 && s.data.templates.count == 6, "用上 AI"); s.apply(dft, avoid: nil); check(s.data.templates.count == 6, "再用不重复")
s.apply(WeekDraft(why: "", week: Engine.schedule(days: 4, goal: .all), made: [], byAI: false), avoid: .knee); check(s.items(s.template("legs")!).allSatisfy { !Catalog.map[$0.ex]!.stress.contains(.knee) }, "避开膝盖")
check(!AIPlan.prompt(days: 4, goal: .leg, avoid: .knee, words: "", sessions: s.data.sessions, all: Catalog.all, now: now).contains("squat=深蹲"), "提示词里没有深蹲")
// 存坏了也不丢
try! Data("坏的".utf8).write(to: f); let b = Store(file: f); check(b.broken && b.data.sessions.isEmpty, "坏文件"); check((try! FileManager.default.contentsOfDirectory(atPath: dir.path)).contains { $0.hasPrefix("读不出来") }, "留一份")
check(b.restore(s.export()) && b.data.sessions.count == s.data.sessions.count, "导入"); check(!b.restore(Data("x".utf8)), "乱导入")
print("对 \(good) 个，不对 \(bad) 个"); exit(bad == 0 ? 0 : 1)
