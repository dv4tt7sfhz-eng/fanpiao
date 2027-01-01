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
check(s.todayPlan?.id == "legs", "周三是臀腿"); check(s.upcoming(3).map { $0.p.id } == ["push", "pull", "legs"], "接下来"); check(s.trainingDays == 6, "6 天")
s.start(s.template(s.todayPlan!.id)!); check(s.active?.session.items.count == 9, "9 个动作")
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
var r = s.recovery; check((2...3).contains(r[.leg]!.days) && (2...3).contains(r[.glute]!.days), "腿歇 2 天 \(r[.leg]!)"); check(r[.chest]!.days == 0, "胸没练"); check(s.fit.t?.id != "legs", "今天不再练腿")
now = day(2026, 12, 26, 19); check(s.recovery[.leg]!.days == 0, "周六腿歇好"); check(s.fit.t?.id == "legs", "周六练腿")
s.start(s.template(s.todayPlan!.id)!); s.logSet(); let two = s.finish()!; check(two.records == ["squat"], "破纪录 \(two.records)"); check(two.items.count == 1, "没做的不记")
let c = Engine.curve(sq, s.data.sessions); check(c.points.map(\.v) == [20, 22.5], "曲线"); check(Engine.headline("深蹲", c.points, c.kind) == ("深蹲这几天", "多了 2.5 公斤"), "\(Engine.headline("深蹲", c.points, c.kind))")
s.start(s.template(s.todayPlan!.id)!); check(s.finish() == nil && s.active == nil, "一组没做不存")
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
// ===== 1.1：老数据、日历、有氧、市场、导入 =====
let old = Store(file: URL(fileURLWithPath: CommandLine.arguments[1])); check(!old.broken, "1.0.0 的数据读得出来"); check(old.data.sessions.count == 13 && old.active?.session.items[0].done.count == 1 && old.data.avoid == .knee && old.data.custom.count == 1 && old.data.settings.aiRead && old.data.settings.voice && old.data.next["squat"] == 60, "老数据一样都不少 \(old.data.sessions.count)")
for c in Cardio.all { check(!c.phases.isEmpty && c.phases.allSatisfy { ($0.seconds > 0) != ($0.km > 0) && (1...4).contains($0.level) }, c.name) }
check(Set(Cardio.all.map(\.id)).count == Cardio.all.count, "课编号"); check(Cardio.map["r-fartlek"]!.minutes == 33 && Cardio.map["r-60"]!.minutes == 60, "分钟 \(Cardio.map["r-fartlek"]!.minutes)")
for x in Market.singles { check(x.items.count >= 5 && x.items.allSatisfy { Catalog.map[$0.ex] != nil }, x.name); print(x.name, Engine.minutes(x.items) { Catalog.map[$0] }, "分钟") }
for g in Market.programs { check(g.weeks.allSatisfy { $0.count == 7 }, g.name); for w in g.weeks { for id in w.compactMap({ $0 }) { check(Market.map[id] != nil || Cardio.map[id] != nil || Catalog.templates.contains { $0.id == id }, "\(g.name) 里的 \(id)") } }; print(g.name, g.weeks.count, "周，每周", g.perWeek) }
check(Catalog.map["bridge"]!.photo == "mat" && Catalog.map["pushup"]!.photo == "push", "照片")
now = day(2026, 12, 23, 19)
let p = Store(file: nil); p.clock = { now }
check(p.trainingDays == 6 && p.plan(on: day(2026, 12, 21)) == nil, "每周安排"); p.set("r-60", on: day(2026, 12, 27)); check(p.plan(on: day(2026, 12, 27))?.name == "长慢跑一小时" && p.plan(on: day(2027, 1, 3))?.id == "push", "只改一天"); p.set(nil, on: now); check(p.todayPlan == nil && p.trainingDays == 5, "今天改成休息")
p.set("legs", every: 2); check(p.todayPlan?.id == "legs", "每周改了就盖掉"); check(p.plan(on: day(2026, 12, 27))?.id == "r-60", "别的日子不动"); p.unset(on: day(2026, 12, 27)); check(p.plan(on: day(2026, 12, 27))?.id == "push", "改回去")
check(Store.key(p.week(-1)[0]) == "2026-12-14" && Store.key(p.week(1)[6]) == "2027-01-03" && Store.key(p.nextMonday) == "2026-12-28", "上周下周")
let g3 = Market.programs.first { $0.id == "g-3to5" }!; p.follow(g3, from: p.nextMonday); check(p.plan(on: day(2026, 12, 28))?.id == "r-wake" && p.plan(on: day(2026, 12, 29)) == nil && p.plan(on: day(2027, 2, 7))?.id == "r-5k", "跟计划"); check(p.following?.week == 1, "第一周"); now = day(2027, 1, 6); check(p.following?.week == 2 && p.following?.done == false, "第二周"); now = day(2027, 2, 8); check(p.following?.done == true, "跟完了"); now = day(2026, 12, 23, 19); p.unfollow(); check(p.plan(on: day(2026, 12, 28)) == nil, "不跟了")
p.follow(Market.programs.first { $0.id == "g-ul4" }!, from: p.nextMonday); check(p.template("m-upA") != nil && p.template("m-squat") != nil, "用到的训练加进来"); p.unfollow()
// 有氧
p.startCardio(Cardio.map["r-30"], kind: .run, outdoors: true); now += 600; p.editCardio { $0.pausedAt = now }; now += 300; check(p.data.cardio!.elapsed(now) == 600, "暂停不算"); p.editCardio { $0.paused += now.timeIntervalSince($0.pausedAt!); $0.pausedAt = nil }; now += 600; check(p.data.cardio!.elapsed(now) == 1200, "接着算")
let rs = p.finishCardio(km: 3.5, effort: 2)!; check(rs.run!.minutes == 20 && rs.run!.km == 3.5 && p.data.cardio == nil && rs.effort == 2, "有氧存下来"); check(p.todayDone == nil && p.finished(on: now) != nil, "安排的是力量，跑步不算练完"); check(p.streak == 1, "连着 1 天")
for c in Market.challenges { p.join(c) }; check(p.progress(Market.challenges[2])!.now == 3.5 && p.progress(Market.challenges[0])!.now == 1 && p.progress(Market.challenges[1])!.now == 0, "活动进度")
// 认文字
let (fi, le) = PlanText.parse("臀腿日\n深蹲 4×8 60kg\n1. 罗马尼亚硬拉 4组 每组10次 50公斤\n臀推 10次x4组\n哑铃侧平举 ３＊１２\n平板支撑 3组 45秒\n龙门架夹胸 4x12\n哑铃卧推 12 x 3\n引体向上 做到力竭\n今天状态不错", Catalog.all)
print(fi.map { "\($0.ex) \($0.sets)x\($0.reps) \($0.kg ?? 0)" }, le)
check(fi.map(\.ex) == ["squat", "rdl", "hipthrust", "lateral", "plank", "cablemid", "dbbench", "pullup"], "认动作"); check(fi[0].sets == 4 && fi[0].reps == 8 && fi[0].kg == 60, "深蹲"); check(fi[1].sets == 4 && fi[1].reps == 10 && fi[1].kg == 50, "硬拉"); check(fi[2].sets == 4 && fi[2].reps == 10, "次在前"); check(fi[3].sets == 3 && fi[3].reps == 12, "全角"); check(fi[4].sets == 3 && fi[4].reps == 45, "秒"); check(fi[6].sets == 3 && fi[6].reps == 12, "12x3"); check(le.isEmpty, "不认识的留下 \(le)")
// 分享口令来回一趟
let cu = Exercise(id: "my-1", name: "壶铃摇摆", part: .leg, what: "臀", main: [.glute], gear: .dumbbell, photo: "db", start: 5, step: 1, custom: true)
let st = Template(id: "a", name: "我的腿", look: "legs", items: [PlanItem(ex: "squat", sets: 5, reps: 5, rest: 120), PlanItem(ex: "my-1", sets: 3, reps: 15, rest: 60)])
let code = ShareCode.make(st) { $0 == "my-1" ? cu : Catalog.map[$0] }; print(code); let back = ShareCode.read("哥们看这个\n" + code + "\n不错吧")!; check(back.t.name == "我的腿" && back.t.items.map(\.ex) == ["squat", "my-1"] && back.t.items[0].rest == 120 && back.custom.first?.name == "壶铃摇摆", "口令"); check(ShareCode.read("SG1-乱写") == nil && ShareCode.read("SG1-abcd") == nil && ShareCode.read("") == nil, "乱口令")
let nid = p.add(back.t, custom: back.custom); check(p.template(nid)?.items.count == 2 && p.ex("my-1") != nil && p.items(p.template(nid)!).count == 2, "加进来")
let one1 = try! AIPlan.readOne(#"{"name":"练肩","items":[{"id":"dbpress","sets":4,"reps":10},{"id":"lateral","sets":3,"reps":15},{"id":"xx","sets":1,"reps":1}]}"#, avoid: nil, all: Catalog.all); check(one1.items.count == 2 && one1.name == "练肩", "AI 一套"); let one2 = try! AIPlan.readOne("好的，给你：\n深蹲 4x8\n臀推 3x12\n", avoid: nil, all: Catalog.all); check(one2.items.count == 2 && one2.look == "legs", "AI 回普通字也行")
// ===== 1.3：身体 =====
now = day(2026, 12, 23, 18); let h = Store(file: nil); h.clock = { now }
h.setLog { $0.bed = 23 * 60 + 40; $0.wake = 7 * 60 + 10 }; check(h.slept(on: now)!.hours == 7.5 && h.slept(on: now)!.mine, "睡了 7.5"); check(Vital.hours(7.5) == "7 小时 30 分" && Vital.hours(8) == "8 小时" && Vital.hours(0.5) == "30 分钟", "时间怎么说")
h.setLog { $0.bed = nil; $0.wake = nil }; check(h.data.days.isEmpty, "清掉就不留空的"); h.merge([Store.key(now): ["sleep": 6, "steps": 5000]]); check(h.slept(on: now)!.hours == 6 && !h.slept(on: now)!.mine, "用健康的"); h.merge([Store.key(now): ["steps": 6000]]); check(h.health(.sleep, on: now) == 6 && h.health(.steps, on: now) == 6000, "合并")
h.merge([Store.key(day(2026, 5, 1)): ["steps": 1]]); check(h.data.health.count == 1, "太久的不留")
let n8 = Vital.nights([(day(2026, 12, 22, 23), day(2026, 12, 23, 3)), (day(2026, 12, 23, 2), day(2026, 12, 23, 7)), (day(2026, 12, 22, 23), day(2026, 12, 23, 1)), (day(2026, 12, 23, 13), day(2026, 12, 23, 14))]); check(n8.count == 1 && n8["2026-12-23"]!.hours == 9 && n8["2026-12-23"]!.bed == 23 * 60 && n8["2026-12-23"]!.wake == 7 * 60, "睡觉合起来 \(n8)")
check(Vital.nights([(day(2026, 12, 23, 1), day(2026, 12, 23, 8)), (day(2026, 12, 23, 23), day(2026, 12, 24, 6))]).count == 2, "两晚")
let z = Vital.zones(age: 20, rest: 60, max: nil); check(z.count == 5 && z[0].lo == 127 && z[4].hi == 194 && zip(z, z.dropFirst()).allSatisfy { $0.hi + 1 == $1.lo }, "心率区间 \(z.map { "\($0.lo)-\($0.hi)" })"); check(Vital.zones(age: 20, rest: nil, max: 200)[4].hi == 200, "自己测的")
h.weigh(70, on: day(2026, 12, 1)); h.weigh(69.8, on: day(2026, 12, 2)); h.weigh(69, on: now); h.weigh(68.9, on: now); check(h.data.weighs.count == 3 && h.data.weighs.last!.kg == 68.9, "一天一次"); check(h.weighWords.contains("少了 1 公斤"), h.weighWords); h.change { $0.body = BodyInfo() }; h.weigh(68); check(h.data.body!.kg == 68, "身体数据跟着变")
h.memo("  今天很顺  "); check(h.data.memos.first?.text == "今天很顺", "手记"); h.memo("", id: h.data.memos[0].id); check(h.data.memos.isEmpty, "清空就是删"); h.memo("   "); check(h.data.memos.isEmpty, "空的不记")
let l0 = Vital.load([], now: now); check(l0.usual == nil && Vital.words(l0).0.contains("再练"), "没数据")
func ses(_ ago: Int, _ m: Int, _ e: Int?) -> Session { let t = now.addingTimeInterval(-Double(ago) * 86400 - 3600); return Session(name: "x", look: "legs", start: t.addingTimeInterval(-Double(m) * 60), end: t, effort: e) }
let l1 = Vital.load([ses(0, 60, 3), ses(8, 60, 2), ses(15, 60, 2)], now: now); check(l1.week == 420 && l1.usual == 300 && abs(l1.ratio! - 1.4) < 0.001 && l1.days[6] == 420 && Vital.words(l1).0.contains("多一点"), "负荷 \(l1)"); check(Vital.words(Vital.load([ses(0, 90, 4), ses(1, 60, 4), ses(8, 60, 2), ses(15, 60, 2)], now: now)).0.contains("多太多"), "多太多")
// 手表的训练：重复的、删掉过的不再加
let w1 = Session(name: "跑步", look: "run", start: now.addingTimeInterval(-3600), end: now.addingTimeInterval(-1800), run: RunLog(km: 5, minutes: 30, kind: .run), from: "手表"); check(h.bring([w1]) == 1 && h.bring([w1]) == 0, "带进来一次"); var w2 = w1; w2.id = UUID(); check(h.bring([w2]) == 0, "同一段时间"); h.removeSession(w1.id); check(h.data.sessions.isEmpty && h.bring([w1]) == 0, "删掉就不再来")
// 提醒
let al = Store(file: nil); al.clock = { now }; check(al.alerts.isEmpty, "没开"); al.change { $0.remind = Remind(train: 17 * 60, weigh: 450, bed: true); $0.goals.sleep = 20 }
let as1 = al.alerts; check(as1.count < 64 && !as1.contains { $0.id == "train-0" } && as1.first { $0.id == "bed" }!.minute == 1430, "提醒 \(as1.count)"); check(as1.filter { $0.id.hasPrefix("train") }.allSatisfy { $0.date! > now && al.plan(on: $0.date!) != nil }, "只在练的日子")
let dh = Store.demo(now: day(2026, 12, 23, 18)); print(dh.highs.map { "\($0.title) \($0.value)，\($0.text)" }.joined(separator: "\n")); print(dh.weighWords, Vital.words(Vital.load(dh.data.sessions, now: day(2026, 12, 23, 18)))); check(dh.highs.count >= 5, "亮点")
for t in Trend.allCases { for n in [28, 84, 182] { let s = dh.series(t, days: n); check(s.count == (n == 28 ? 28 : n / 7) && s.contains { $0.v != nil }, "趋势 \(t.rawValue) \(n)") } }
check(Set(Metric.allCases.map(\.group)) == Set(Metric.groups), "分组"); check(old.data.weighs.isEmpty && old.data.remind == Remind() && old.data.person.years == 0, "老数据没有身体也行")
h.setLog { $0.mood = 1 }; for k in 1...2 { h.setLog(on: now.addingTimeInterval(-86400 * Double(k))) { $0.mood = 2 } }; check(h.coach.first!.contains("信得过的人"), "连着难受")
// ===== 1.4：点头、摇头、步频 =====
func head(_ secs: Double, _ f: (Double) -> (Double, Double)) -> [HeadSense.Kind] { var s = HeadSense(), o: [HeadSense.Kind] = []; for i in 0..<Int(secs * 25) { let t = Double(i) / 25, v = f(t); if let k = s.feed(pitch: v.0, yaw: v.1, at: t) { o.append(k) } }; return o }
func nods(_ t: Double, _ from: Double, _ n: Double, _ hz: Double, _ deg: Double) -> Double { let u = t - from; return u >= 0 && u < n / hz ? -deg * (1 - cos(2 * .pi * hz * u)) / 2 : 0 }
check(head(6) { t in (nods(t, 2, 2, 2, 22), 0) } == [.nod], "点两下 \(head(6) { t in (nods(t, 2, 2, 2, 22), 0) })"); check(head(6) { t in (nods(t, 2, 3, 2.4, 18), 3 * sin(t * 5)) } == [.nod], "点三下也只算一次")
check(head(6) { t in (nods(t, 2, 1, 1.6, 25), 0) }.isEmpty, "点一下不算"); check(head(6) { t in (0, t > 2 && t < 3.2 ? 25 * sin(2 * .pi * 2 * (t - 2)) : 0) } == [.shake], "摇头")
check(head(40) { t in (-25 * (1 - cos(2 * .pi * 0.35 * t)) / 2, 0) }.isEmpty, "慢慢做深蹲不算"); check(head(30) { t in (4 * sin(2 * .pi * 2.7 * t), 5 * sin(2 * .pi * 1.35 * t)) }.isEmpty, "跑步颠着不算"); check(head(10) { t in (0, t < 5 ? 0 : 80) }.isEmpty, "转头看一眼不算"); check(head(6) { t in (0, 179 + (t > 2 && t < 3.2 ? 25 * sin(2 * .pi * 2 * (t - 2)) : 0) > 180 ? 179 + 25 * sin(2 * .pi * 2 * (t - 2)) - 360 : 179 + (t > 2 && t < 3.2 ? 25 * sin(2 * .pi * 2 * (t - 2)) : 0)) } == [.shake], "角度跳过去也认得")
check(head(12) { t in (nods(t, 2, 2, 2, 22) + nods(t, 7, 2, 2, 22), 0) } == [.nod, .nod], "两组")
for spm in [150.0, 165, 172, 180, 195] { var s = StepSense(); var g = SystemRandomNumberGenerator(); let f = spm / 60, A = 0.04 * pow(2 * Double.pi * f, 2) / 9.81; for i in 0..<250 { let t = Double(i) / 25; s.feed(A * cos(2 * .pi * f * t) + 0.25 * cos(4 * .pi * f * t) + Double.random(in: -0.15...0.15, using: &g), at: t) }; let r = s.now; check(r != nil && abs(r!.rate - spm) < 4 && abs(r!.bounce - 8) < 1.5, "步频 \(spm) → \(String(describing: r))") }
var still = StepSense(); for i in 0..<250 { still.feed(Double.random(in: -0.03...0.03), at: Double(i) / 25) }; check(still.now == nil, "站着不动")
// ===== 1.4：超级组、每组单独改、暂停 =====
now = day(2026, 12, 23, 18); let ss = Store(file: nil); ss.clock = { now }
let twoT = Template(id: "s2", name: "超级组", look: "push", items: [PlanItem(ex: "bench", sets: 3, reps: 8, rest: 90, link: true), PlanItem(ex: "row", sets: 3, reps: 8, rest: 90), PlanItem(ex: "plank", sets: 2, reps: 30, rest: 60)])
ss.add(twoT); ss.start(ss.data.templates.last!); check(Store.group(ss.active!.session.items, 0) == 0...1 && Store.group(ss.active!.session.items, 2) == 2...2, "分组")
check(!ss.logSet() && ss.active!.index == 1, "超级组不歇，马上下一个"); check(ss.logSet() && ss.active!.restUntil != nil, "一轮做完才歇"); ss.afterRest(); check(ss.active!.index == 0, "回到第一个")
for _ in 0..<2 { _ = ss.logSet(); _ = ss.logSet(); ss.afterRest() }; check(ss.active!.index == 2 && ss.active!.session.items[0].full && ss.active!.session.items[1].full, "两个都做满，去下一个 \(ss.active!.index)")
now += 30; ss.setPlan(0) { $0.reps = 45 }; ss.setPlan(1) { $0.reps = 20 }; check(ss.active!.session.items[2].plan(1).reps == 20 && ss.active!.session.items[2].doing == 45, "每组单独改"); _ = ss.logSet(); check(ss.active!.session.items[2].doing == 20 && ss.active!.session.items[2].done[0].reps == 45, "下一组用改过的"); ss.setPlan(0) { $0.reps = 44 }; check(ss.active!.session.items[2].done[0].reps == 44, "做完的也能改")
check(ss.undoSet() && ss.active!.session.items[2].doing == 44 && ss.active!.session.items[2].plan(1).reps == 20, "撤回来数字还在")
now += 600; ss.pause(); now += 300; check(ss.active!.elapsed(now) == 630, "暂停不走 \(ss.active!.elapsed(now))"); ss.unpause(); now += 60; check(ss.active!.elapsed(now) == 690, "接着走")
_ = ss.logSet(); let u0 = ss.active!.restUntil!; ss.pause(); now += 100; ss.unpause(); check(abs(ss.active!.restUntil!.timeIntervalSince(u0) - 100) < 0.01, "暂停时不算歇"); ss.moreRest(-15); check(abs(ss.active!.restUntil!.timeIntervalSince(u0) - 85) < 0.01, "少歇 15 秒"); ss.moreRest(-9999); check(ss.active!.restUntil! > now, "减过头也不会倒着走")
ss.addToActive(["squat", "curl"].filter { ss.ex($0) != nil }); let cnt = ss.active!.session.items.count; check(cnt >= 4, "一次加好几个"); ss.swap(cnt - 1, "frontsquat"); check(ss.active!.session.items[cnt - 1].ex == "frontsquat", "换动作"); ss.swap(0, "frontsquat"); check(ss.active!.session.items[0].ex == "bench", "做过的不换"); ss.removeFromActive(cnt - 1); check(ss.active!.session.items.count == cnt - 1, "不做了")
let fin = ss.finish()!; check(fin.paused == 400 && fin.minutes == Int(((fin.end.timeIntervalSince(fin.start) - 400) / 60).rounded()) && fin.items.allSatisfy { $0.later == nil }, "暂停的不算时间 \(fin.minutes)")
// 递增的练法下次照着来
ss.start(ss.data.templates.last!); for (i, w) in [40.0, 45, 50].enumerated() { ss.go(0); ss.edit { $0.session.items[0].kg = w; $0.session.items[0].doing = 8 }; _ = ss.logSet(); _ = i }; ss.finish(); now += 86400 * 2; ss.start(ss.data.templates.last!); let wv = ss.active!.session.items[0]; print("递增", wv.kg, wv.later ?? [:]); check(wv.kg == 42.5 && wv.plan(1).kg == 47.5 && wv.plan(2).kg == 52.5, "递增照着来，都做满加 2.5"); ss.cancel()
// ===== 1.4：和饭票互通 =====
now = day(2026, 12, 23, 10); let lk = Store(file: nil); lk.clock = { now }; lk.change { $0.body = BodyInfo(kg: 70) }
let o1 = lk.linkOut; print("给饭票", o1.name ?? "休息", o1.minutes, o1.kcal, o1.usual); check(o1.day == "2026-12-23" && o1.name != nil && !o1.done && o1.kcal > 100 && o1.kcal < 600 && o1.usual > 50 && o1.usual < o1.kcal, "今天要练的"); check(lk.linkOut.kg.isEmpty, "没称过")
var fz = FromFanpiao(); fz.at = now.timeIntervalSince1970; fz.day = "2026-12-23"; fz.kcal = 800; fz.kcalGoal = 2100; fz.p = 40; fz.pGoal = 120; fz.kg = ["2026-12-22": LinkValue(v: 70.4, at: day(2026, 12, 22, 7).timeIntervalSince1970)]; fz.mood = ["2026-12-23": LinkValue(v: 4, at: now.timeIntervalSince1970)]
check(lk.linkIn(fz) && lk.data.weighs.last?.kg == 70.4 && lk.data.weighs.last?.from == "饭票" && lk.todayLog.mood == 4 && lk.eaten?.p == 40, "收到饭票的"); check(!lk.linkIn(fz), "一样的不重复收")
now += 3600; lk.weigh(70.1, on: day(2026, 12, 22, 9)); lk.setMood(2); fz.at += 7200; check(lk.linkIn(fz) && lk.data.weighs.last?.kg == 70.1 && lk.todayLog.mood == 2, "自己后改的不被盖掉"); check(lk.linkOut.kg["2026-12-22"]?.v == 70.1 && lk.linkOut.mood["2026-12-23"]?.v == 2, "再给回去")
lk.unweigh(lk.data.weighs.last!.id); fz.at += 10; check(lk.linkIn(fz) && lk.data.weighs.isEmpty, "删掉的不会又回来"); fz.kg["2026-12-22"] = LinkValue(v: 71, at: now.timeIntervalSince1970 + 60); fz.at += 10; lk.linkIn(fz); check(lk.data.weighs.last?.kg == 71, "后来又记的要收"); fz.at = 1; check(!lk.linkIn(fz), "旧的不收")
now = day(2026, 12, 24, 10); check(lk.eaten == nil, "昨天的不当今天的"); check(Link.unpack(FromFanpiao.self, Link.pack(fz)) == fz && Link.unpack(FromFanpiao.self, "乱的") == nil, "放进链接再取出来")
check(abs(Vital.burn(.run, minutes: 30, km: 5, kg: 70) - 332.5) < 1 && Vital.burn(nil, minutes: 60, km: 0, kg: 70) == 280, "用掉多少")
let oldw = try! JSONDecoder().decode(AppData.self, from: Data(#"{"widgets":["left","water","coach","streak","muscle","caffeine","receipt","rings","supp","hours"],"eats":[]}"#.utf8)); check(oldw.widgets == ["coach", "streak", "muscle", "rings", "hours", "fanpiao", "sleep", "load"], "老的小组件换成新的 \(oldw.widgets)")
// 撤回一组
let un = Store(file: nil); un.clock = { now }; un.start(un.template("legs")!); check(!un.undoSet(), "没做过没得撤"); un.logSet(); now += 60; un.endRest(); un.go(1); un.logSet(); check(un.undoSet() && un.active!.index == 1 && un.active!.session.items[1].done.isEmpty && un.active!.restUntil == nil, "撤回最后那组"); check(un.undoSet() && un.active!.index == 0 && un.active!.session.setCount == 0, "再撤一组")
var called = 0; un.changed = { called += 1 }; un.like("x"); check(called == 1, "改了会通知")
// 小组件过了零点
var sn = Snap(); sn.at = day(2026, 12, 23, 22); sn.move = 30; sn.p = 50; sn.done = "臀腿"; sn.streak = 4; sn.week = [true, true, true, false, false, false, false]; sn.days = (0..<7).map { .init(key: Snap.key(day(2026, 12, 23 + $0)), name: "第\($0)天", line: "", look: "legs") }
check(sn.on(day(2026, 12, 23, 23)) == sn, "同一天不变"); let s1 = sn.on(day(2026, 12, 24, 1)); check(s1.p == 0 && s1.move == 0 && s1.done == nil && s1.streak == 4 && s1.week[2] && s1.day(day(2026, 12, 24, 1))?.name == "第1天", "第二天"); check(sn.on(day(2026, 12, 28)).week.allSatisfy { !$0 } && sn.on(day(2026, 12, 28)).streak == 0, "下周一"); check(!sn.on(day(2027, 1, 20)).week.contains(true) && sn.day(day(2027, 1, 20)) == nil, "很久没开")
let wd = WristData(snap: sn, lifts: [.init(id: "squat", name: "深蹲", sets: 4, reps: 8, kg: 60, done: 4)], train: true); let wl = WristData.Lift(id: "x", name: "x", sets: 3, reps: 8, kg: 0, done: 0, mul: 0.5, add: 1); check(wl.fixed(20) == 11, "手表上也补"); check(try! JSONDecoder().decode(WristData.self, from: JSONEncoder().encode(wd)) == wd && wd.lifts[0].full, "手表数据")
// ===== 1.6：十六块肌肉的恢复 =====
check(Catalog.all.allSatisfy { Catalog.flesh[$0.id] != nil } && Catalog.flesh.count == Catalog.all.count, "每个动作都写了练到哪块")
for e in Catalog.all { let f = Catalog.flesh(e); check(!f.main.isEmpty && Set(f.main).isDisjoint(with: f.also) && Set(f.main + f.also).count == f.main.count + f.also.count, "没有重复 \(e.id)") }
now = day(2026, 12, 23, 20); let hl = Store(file: nil); hl.clock = { now }; check(hl.heal.count == 16 && hl.heal.allSatisfy { $0.percent == 100 && $0.days == 0 && $0.last == nil && $0.by.isEmpty }, "没练过就是全好")
hl.start(hl.template("legs")!); for i in hl.active!.session.items.indices { hl.go(i); while !hl.active!.session.items[i].full { hl.logSet(); hl.endRest() } }; hl.finish()
func hp(_ f: Flesh) -> Engine.Heal { hl.heal[f.rawValue] }
print("练完腿", hl.heal.filter { $0.percent < 100 }.map { "\($0.flesh.name)\($0.percent)" }.joined(separator: " ")); check(hp(.quad).percent < 30 && (2...3).contains(hp(.quad).days) && hp(.quad).last == 0 && hp(.chest).percent == 100 && hp(.biceps).percent == 100, "刚练完腿"); check(hp(.quad).by.first == "squat" || hp(.quad).by.contains("squat"), "写得出是哪几个动作")
var seen = hp(.quad).percent; for _ in 0..<50 { now += 3600; let p = hp(.quad).percent; check(p >= seen && p < 100, "一点一点回来 \(p)"); seen = p }; now += 7300 + 20 * 3600; check(hp(.quad).percent == 100 && hp(.quad).days == 0, "三天以后全好"); check(hp(.quad).last == 3, "几天前练的")
hl.addRun(km: 6, minutes: 38, on: now); check(hp(.calf).percent < 70 && hp(.calf).by.first?.hasPrefix("跑步") == true && hp(.chest).percent == 100, "跑步练到小腿")
now += 3600; let was1 = hp(.quad).percent; hl.addRun(km: 6, minutes: 38, on: now); check(hp(.quad).percent < was1, "接着练会更累")
if let md = try? Data(contentsOf: URL(fileURLWithPath: "Resources/flesh.bin")) { let u = { (o: Int) in Int(md.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: UInt32.self) }) }; check(md.prefix(4) == Data("SGM1".utf8) && u(12) == Flesh.allCases.count && md.count == 16 + u(12) * 48 + u(4) * 22 + u(8) * 12, "模型文件对得上") } else { check(false, "没有模型文件") }
// ===== 1.6：热身 =====
func wm(_ id: String, _ kg: Double, _ hot: Bool = false) -> [String] { Engine.warm(Catalog.map[id]!, kg: kg, bar: 20, hot: hot).map { "\(Engine.num($0.kg))x\($0.reps)" } }
print("热身", wm("squat", 60), wm("squat", 100), wm("bench", 45), wm("deadlift", 100), wm("deadlift", 40), wm("dbbench", 20), wm("pulldown", 50), wm("legext", 30), wm("lateral", 4))
check(wm("squat", 60) == ["20x10", "30x5", "40x3", "50x1"], "60 公斤热身"); check(wm("squat", 100) == ["20x10", "50x5", "70x3", "85x1"], "100 公斤热身"); check(wm("bench", 45) == ["20x10", "30x4"], "45 公斤"); check(wm("squat", 25) == ["20x10"] && wm("squat", 22.5).isEmpty && wm("squat", 20).isEmpty, "轻的不用")
check(wm("rdl", 60, true) == ["35x5"] && wm("rdl", 30, true).isEmpty && wm("legext", 40, true).isEmpty, "前面练过这块肉，少热一点"); check(wm("lateral", 4).isEmpty && wm("pullup", 10).isEmpty && wm("plank", 0).isEmpty, "小重量、自重不用")
for e in Catalog.all { for k in stride(from: e.start, through: 200, by: max(0.5, e.step)) { for hot in [true, false] { let w = Engine.warm(e, kg: k, bar: 20, hot: hot); check(w.allSatisfy { $0.kg > 0 && $0.kg <= k * 0.86 && $0.reps > 0 } && zip(w, w.dropFirst()).allSatisfy { $0.kg < $1.kg && $0.reps > $1.reps } && w.count <= 4 && (e.gear != .barbell || w.allSatisfy { $0.kg >= 20 && ($0.kg / 2.5).truncatingRemainder(dividingBy: 1) == 0 }), "\(e.id) \(k) \(w)") } } }
now = day(2026, 12, 23, 19); let hw = Store.demo(now: now); hw.clock = { now }; hw.start(hw.template("legs")!)
check(hw.active!.session.items[0].warm?.count == 4 && hw.active!.session.items[1].warm?.count == 1, "深蹲热四组，硬拉热一组 \(hw.active!.session.items.map { $0.warm?.count ?? 0 })"); check(hw.active!.session.items[3].warm == nil, "腿屈伸不用")
check(hw.logSet() && hw.active!.session.items[0].warmDone == 1 && hw.active!.session.setCount == 0 && hw.active!.restTotal == 40, "热身不算组数"); hw.endRest(); hw.setPlan(0) { $0.kg = 80 }; check(hw.active!.session.items[0].warm!.map(\.kg) == [20, 40, 55, 67.5], "改了重量，热身跟着变 \(hw.active!.session.items[0].warm!.map(\.kg))"); hw.setPlan(0) { $0.kg = 60 }
now += 60; hw.logSet(); check(hw.undoSet() && hw.active!.session.items[0].warmDone == 1, "撤回热身"); for _ in 0..<3 { now += 60; hw.logSet(); hw.endRest() }; check(hw.active!.session.items[0].warmNow == nil && hw.active!.session.setCount == 0, "热完了")
now += 60; hw.logSet(); check(hw.active!.session.items[0].done.count == 1 && hw.active!.session.items[0].done[0].kg == 60, "正式第一组"); hw.endRest(); hw.go(1); hw.skipWarm(); check(hw.active!.session.items[1].warm == nil, "跳过热身"); hw.go(2); let hasW = hw.active!.session.items[2].warmNow != nil; hw.logSet(work: true); check(hw.active!.session.items[2].done.count == 1 && hw.active!.session.items[2].warmNow == nil, "手表记的是正式组 \(hasW)")
now += 60; let wf = hw.finish()!; check(wf.setCount == 2 && wf.items.allSatisfy { $0.warm == nil && $0.warmed == nil } && hw.kg("squat") == 60, "热身不影响下次加重"); check(wf.left?.count == 7, "剩下 7 个没练到 \(wf.left?.count ?? 0)")
hw.change { $0.settings.warm = false }; hw.start(hw.template("push")!); check(hw.active!.session.items.allSatisfy { $0.warm == nil }, "关了就没有"); hw.cancel(); hw.change { $0.settings.warm = true }
// ===== 1.6：没练到的先补 =====
now = day(2026, 12, 24, 19); let pushT = hw.template("push")!, lf = hw.left(for: pushT); check(lf.count == 3 && !lf.contains { i in pushT.items.contains { $0.ex == i.ex } }, "补三个 \(lf.map(\.ex))"); check(hw.left(for: hw.template("legs")!).isEmpty, "同一套里已经有了，不用问")
hw.start(pushT, lead: lf); check(hw.active!.session.items.prefix(3).map(\.ex) == lf.map(\.ex) && hw.active!.session.items.count == pushT.items.count + 3, "排在最前面"); hw.cancel(); hw.leftAsked(); check(hw.left(for: pushT).isEmpty, "问过就不问了"); hw.change { $0.leftSeen = nil }; now = day(2027, 1, 2, 19); check(hw.left(for: pushT).isEmpty, "过了一周不问")
// ===== 1.6：忘了点结束 =====
now = day(2026, 12, 24, 19); let fg = Store.demo(now: now); fg.clock = { now }; let kg0 = fg.kg("squat"); fg.start(fg.template("legs")!); fg.skipWarm(); for _ in 0..<4 { now += 120; fg.logSet(); fg.endRest() }; let lastAt = now
now += 44 * 60; check(fg.idle == .no && fg.quiet == 44, "44 分钟不问"); now += 61; check(fg.idle == .ask(lastAt.addingTimeInterval(50 * 60)), "45 分钟问 \(fg.idle)"); fg.stay(); check(fg.idle == .no, "接着练"); now += 45 * 60; check(fg.idle != .no, "又没动静"); now += 5 * 60; check(fg.idle == .over, "该收工了")
let ae = fg.autoEnd()!; check(ae.end == lastAt && ae.setCount == 4 && fg.active == nil && fg.data.forgot?.id == ae.id, "算到最后一组"); check(fg.kg("squat") == kg0 + 2.5, "照样加重"); now += 3600; check(fg.canReopen && fg.reopen(), "接着练"); check(fg.active?.session.setCount == 4 && fg.kg("squat") == kg0 && !fg.data.sessions.contains { $0.id == ae.id } && fg.idle == .no, "还回去了"); check(abs(fg.active!.elapsed(now) - 8 * 60 - 45 * 60 - 105 * 0) < 3600 , "没练的时间不算 \(fg.active!.elapsed(now) / 60)")
now += 60; fg.go(1); fg.logSet(work: true); let ag = fg.finish()!; check(ag.setCount == 5 && ag.id == ae.id && fg.data.sessions.filter { $0.id == ae.id }.count == 1, "接着练完只有一份"); check(ag.minutes < 70, "时间没多算太多 \(ag.minutes)")
fg.start(fg.template("push")!); now += 60 * 60; check(fg.idle == .over && fg.autoEnd() == nil && fg.active == nil && fg.data.forgot == nil, "一组没做就不记"); fg.start(fg.template("push")!); fg.change { $0.settings.forget = 0 }; now += 9 * 3600; check(fg.idle == .no, "关了就不问"); fg.change { $0.settings.forget = 45 }; fg.cancel()
fg.start(fg.template("push")!); fg.skipWarm(); now += 60; fg.logSet(); now += 30; fg.pause(); now += 3600; check(fg.idle == .over, "暂停着忘了也算"); let pz = fg.autoEnd()!; check(pz.minutes == 1, "暂停的时间不算 \(pz.minutes)"); now += 25 * 3600; check(!fg.canReopen, "过了一天不能接着练")
let enc = Store(file: nil); check(enc.restore(fg.export()) && enc.data.forgot?.id == fg.data.forgot?.id, "存得下来")
// ===== 1.6：换一个动作 =====
for e in Catalog.all { let o = Engine.others(for: e, all: Catalog.all, used: [e.id], avoid: nil); print(e.name, "→", o.map { "\($0.e.name)（\($0.why)）" }.joined(separator: "，")); check(o.count >= 1 || ["calf", "sideplank"].contains(e.id), "\(e.name) 有得换"); check(Set(o.map(\.id)).count == o.count && o.allSatisfy { !Set(Catalog.flesh($0.e).main).isDisjoint(with: Catalog.flesh(e).main) }, "练同一块肉") }
check(Engine.others(for: Catalog.map["bench"]!, all: Catalog.all, used: ["dbbench"], avoid: .shoulder).allSatisfy { $0.id != "dbbench" && !$0.e.stress.contains(.shoulder) }, "练过的、不舒服的不给")
now = day(2026, 12, 24, 19); let rp = Store.demo(now: now); rp.clock = { now }; rp.start(rp.template("legs")!); rp.replace(0, "frontsquat"); check(rp.active!.session.items[0].ex == "frontsquat" && rp.active!.session.items.count == 9, "没做过就整个换"); rp.skipWarm(); now += 60; rp.logSet(); rp.logSet(work: true); let tot = rp.active!.session.items[0].sets; rp.replace(0, "airsquat"); check(rp.active!.session.items[0].ex == "frontsquat" && rp.active!.session.items[0].done.count == 2 && rp.active!.session.items[0].full && rp.active!.session.items[1].ex == "airsquat" && rp.active!.session.items[1].sets == tot - 2 && rp.active!.index == 1 && rp.active!.session.items.count == 10, "做过的留着")
// ===== 1.6：很久没练 =====
let sd = Store.demo(now: day(2026, 12, 23, 18)); print("很久没练", sd.stale.map { "\($0.flesh.name)\($0.last ?? -1)" }.joined(separator: " ")); check(!sd.stale.isEmpty && sd.stale.allSatisfy { ($0.last ?? 99) >= 7 && $0.percent == 100 }, "七天以上"); check(Store(file: nil).stale.isEmpty, "刚开始用不说"); for f in Flesh.allCases { check(!sd.moves(for: f).isEmpty || [.trap, .calf, .side].contains(f), "\(f.name) 有动作练") }
// ===== 1.7：会变的课表 =====
func show(_ s: Store) -> String { s.week(0).map { d in String(Engine.dayNames[Engine.weekday(d)].dropFirst()) + (s.plan(on: d).map { $0.name + String($0.id.suffix(1)) } ?? "歇") + (s.finished(on: d) != nil ? "✓" : "") }.joined(separator: " ") }
// 每一种选法都排得出来，而且合理
for n in 3...5 { for m in [30, 45, 60] { for pl in Place.allCases { for lv in 0...2 {
    now = day(2026, 12, 21, 9); let g = Store(file: nil); g.clock = { now }; g.begin(days: n, minutes: m, place: pl, level: lv); let id = "\(n) 天 \(m) 分 \(pl.rawValue) \(lv)"
    check(g.lessons.count == n && g.weekCount == n && g.flow != nil, "\(id) 节数 \(show(g))")
    for l in g.lessons { check(l.items.count >= 2 && Set(l.items.map(\.ex)).count == l.items.count && l.items.allSatisfy { i in let e = Catalog.map[i.ex]!; return pl.has(e) && (2...4).contains(i.sets) && Engine.band(e).contains(i.reps) }, "\(id) \(l.name) \(l.items.map { "\($0.ex)\($0.sets)x\($0.reps)" })"); check(g.mins(l.items) <= m, "\(id) \(l.name) 超时 \(g.mins(l.items))") }
    // 大块的每周至少练两次（空手的背只有一个动作，也排两次）
    for z in [0, 1, 2, 5] { let c = g.lessons.filter { Engine.zone(z, Engine.volume($0.items.map { ($0.ex, $0.sets) }, g.ex)) > 0 }.count; check(c >= 2 || m == 30, "\(id) \(Engine.zones[z].name) 一周 \(c) 次") }
    // 同一块地方不会连着两天
    let ks = (0..<7).map { k in g.plan(on: g.week(0)[k]).map { g.kind($0.id) } }; for k in 0..<6 { if let a = ks[k], let b = ks[k + 1] { check(!Flow.clash(a, b), "\(id) 连着 \(show(g))") } }
    let v0 = Engine.volume(g.lessons.flatMap { $0.items.map { ($0.ex, $0.sets) } }, g.ex); if m == 45 { print(id, g.data.flow!.sets, g.lessons.map { g.mins($0.items) }, Engine.zones.indices.map { "\(Engine.zones[$0].name)\(Engine.num(Engine.zone($0, v0)))" }.joined(separator: " ")) }
    // 每周全练完，练十二周：组数一点点加，加到够就停，时间不超
    var sums = [g.data.flow!.sets[0]]
    for w in 0..<12 { for k in 0..<7 { now = day(2026, 12, 21 + w * 7 + k, 9); g.roll(); if case .t(let t)? = g.todayPlan { now = day(2026, 12, 21 + w * 7 + k, 19); g.start(t); for i in g.active!.session.items.indices { g.go(i); while !g.active!.session.items[i].full { now += 100; g.logSet(work: true); g.endRest() } }; g.finish() } }; now = day(2026, 12, 21 + w * 7 + 7, 9); g.roll(); sums.append(g.data.flow!.sets.last!) }
    check(zip(sums, sums.dropFirst()).allSatisfy { $1 - $0 <= 4 && $0 - $1 <= 10 } && sums[12] >= sums[0] - 16, "\(id) 组数 \(sums)"); if m == 45 { print("    十二周", sums) }; check(g.lessons.allSatisfy { g.mins($0.items) <= m + 5 && $0.items.allSatisfy { $0.sets <= 4 } }, "\(id) 十二周以后 \(g.lessons.map { g.mins($0.items) })")
    check(g.data.flow!.sets.count == 13 && g.data.sessions.count == n * 12, "\(id) 一次都没漏 \(g.data.sessions.count)")
} } } }
// 例图里的那个人：第 4 周，周二没来，昨晚睡了 5 小时 20 分
let ft = day(2026, 12, 24, 18); let fl = Store.demoFlow(now: ft); print(show(fl)); print(fl.data.flow!.sets, fl.data.sessions.count, "次", fl.arcs.map { "\($0.from)→\($0.to)" })
for l in fl.lessons { print(l.name, fl.mins(fl.items(l)), "分钟", fl.items(l).map { i in let w = fl.was(i, l.id); return "\(Catalog.map[i.ex]!.name) \(w.map { "(\(Engine.num($0.kg))x\($0.reps)x\($0.sets ?? 0))" } ?? "") \(Engine.num(fl.kg(i.ex)))x\(i.reps)x\(i.sets) \(fl.data.note[i.ex] ?? "")" }.joined(separator: "；")) }
for x in fl.shifts { print("  ", x.why, "｜", x.old ?? "", x.new) }; print(fl.weekly.map { "\($0.name)\(Engine.num($0.done))/\(Engine.num($0.want))" }.joined(separator: " "), fl.weeklySets)
check(fl.arcs.map { [$0.from, $0.to] } == [[1, 3], [3, 4], [5, 6]] && fl.weekCount == 4 && fl.missed.count == 1, "三次往后挪"); check(fl.shifts.map(\.id) == ["miss", "sleep", "up"] && fl.shifts[2].old == "57.5" && fl.shifts[2].new == "加到 60 公斤", "改了三处")
check(fl.weekly.first { $0.name == "胸" }!.done == 4 && fl.weekly.first { $0.name == "屁股" }!.done == 0 && fl.weeklySets.count == 4 && fl.weeklySets[3].done == 17, "这周练够了没有")
let snap0 = fl.export()
// 照原来的，再改回来
fl.keepOriginal(); check(show(fl) == "一上半身0✓ 二下半身1 三歇 四上半身2 五歇 六下半身3 日歇" && fl.shifts.isEmpty && fl.arcs.isEmpty && !fl.loose("flow-2") && fl.kg("fly") == 7, "照原来的 \(show(fl))"); fl.roll(); check(fl.arcs.isEmpty, "点了照原来的就不再挪")
fl.undoOriginal(); check(show(fl) == "一上半身0✓ 二下半身1 三歇 四下半身1 五上半身2 六歇 日下半身3" && fl.kg("squat") == 60 && fl.arcs.count == 3, "还是改 \(show(fl))")
fl.keepOriginal(); now = day(2026, 12, 25, 9); fl.clock = { now }; fl.roll(); check(fl.data.flow!.before == nil && fl.data.flow!.hold == "" && fl.data.flow!.lost.contains("flow-1") && !(fl.today..<7).contains { fl.plan(on: fl.week(0)[$0])?.id == "flow-1" }, "第二天接着变，没来的那次不补 \(show(fl)) \(fl.data.flow!.lost)"); print("照原来的第二天", show(fl), fl.shifts.map { $0.why + "｜" + $0.new }); now = ft; check(fl.restore(snap0), "还原")
// 今天不练了：再往后挪，排不下的不补
fl.skipToday(); print("不练", show(fl), fl.arcs.map { "\($0.from)→\($0.to)" }, fl.data.flow!.lost, fl.shifts.map { $0.why + "｜" + $0.new }); check(fl.todayPlan == nil && fl.lessons.map(\.id).filter { i in (4..<7).contains { fl.plan(on: fl.week(0)[$0])?.id == i } }.count == 3, "周五六日排三次"); check(fl.restore(snap0), "还原")
// 只有半小时，膝盖酸
let lt = fl.template("flow-1")!, a1 = Listen.read("今天只有半小时，膝盖有点酸"); check(a1 == Ask(minutes: 30, joint: .knee), "听懂 \(a1)"); let f1 = fl.fit(lt, a1)
print(f1.over.items.map { "\(Catalog.map[$0.ex]!.name) \($0.sets)x\($0.reps) \(f1.over.note[$0.ex] ?? "")" }, f1.over.gone.map { Catalog.map[$0.ex]!.name + $0.why }, f1.swap?.items.map { Catalog.map[$0.ex]!.name } ?? [], fl.mins(f1.over.items))
check(f1.over.items.allSatisfy { !Catalog.map[$0.ex]!.stress.contains(.knee) } && fl.mins(f1.over.items) <= 30 && f1.over.items[0].ex == "hipthrust" && f1.over.was["hipthrust"] == "squat" && f1.over.items[0].reps == 12, "换成臀推"); check(f1.swap?.id == "flow-3" && f1.swap!.items.contains { $0.ex == "squat" && $0.sets == 4 } && !f1.swap!.items.contains { $0.ex == "hipthrust" }, "深蹲去周日")
fl.use(lt, f1.over, f1.swap); check(fl.items(lt).map(\.ex) == f1.over.items.map(\.ex) && fl.items(fl.template("flow-3")!).contains { $0.ex == "squat" } && fl.template("flow-1")!.items == lt.items, "只改这一次"); check(fl.start(lt) == () && fl.active!.session.items.count == f1.over.items.count, "照改过的练")
for i in fl.active!.session.items.indices { fl.go(i); while !fl.active!.session.items[i].full { fl.logSet(work: true); fl.endRest() } }; let fz1 = fl.finish()!; check(fl.data.over["flow-1"] == nil && fl.data.over["flow-3"] != nil && fl.items(fl.template("flow-1")!).map(\.ex) == lt.items.map(\.ex), "练完就回到原来的"); check(fl.template("flow-3")!.items.first { $0.ex == "hipthrust" }!.reps == 8 && fl.kg("hipthrust") == 70, "做满 12 次就加重 \(fl.kg("hipthrust"))")
fl.setEffort(fz1.id, 4); check(fl.kg("rdl") == 47.5 && fl.template("flow-1")!.items[1].reps == 11, "说很吃力就稳一稳"); fl.setEffort(fz1.id, 1); check(fl.kg("rdl") == 50 && fl.template("flow-1")!.items[1].reps == 8, "说轻松就直接加重"); fl.setEffort(fz1.id, 2); check(fl.kg("rdl") == 47.5 && fl.template("flow-1")!.items[1].reps == 12, "改回适中又重算"); check(fl.restore(snap0), "还原")
// 每种改法都合理
for pl in Place.allCases { for n in 3...5 { now = day(2026, 12, 21, 9); let g = Store(file: nil); g.clock = { now }; g.begin(days: n, minutes: 45, place: pl, level: 1)
    for l in g.lessons { for m in [nil, 10, 15, 20, 30, 45, 90] as [Int?] { for j in [nil, .knee, .waist, .shoulder] as [Joint?] { for q in [nil, .dumbbell, .body] as [Place?] { for tr in [false, true] {
        let a = Ask(minutes: m, joint: j, place: q, tired: tr), r = g.fit(l, a), id = "\(pl.rawValue) \(n) \(l.name) \(a)"
        check(!r.over.items.isEmpty && Set(r.over.items.map(\.ex)).count == r.over.items.count && r.over.items.allSatisfy { $0.sets >= 2 && $0.sets <= 4 }, "\(id) \(r.over.items.map(\.ex))")
        check(r.over.items.allSatisfy { i in let e = Catalog.map[i.ex]!; return !(j.map { e.stress.contains($0) } ?? false) && (q?.has(e) ?? true) }, "\(id) 换得不对 \(r.over.items.map(\.ex))"); if let m, m >= 20 { check(g.mins(r.over.items) <= m, "\(id) 超时 \(g.mins(r.over.items))") }
        if let s = r.swap { check(Set(s.items.map(\.ex)).count == s.items.count, "\(id) 后面那节重复") } } } } } } } }
// 听话
for (t, a) in [("我就二十分钟", Ask(minutes: 20)), ("一个半小时都行", Ask(minutes: 90)), ("今天能练1小时", Ask(minutes: 60)), ("一小时二十分钟", Ask(minutes: 80)), ("赶时间", Ask(minutes: 30)), ("昨晚只睡了五个小时", Ask(tired: true)), ("昨晚只睡了五小时，今天只有40分钟", Ask(minutes: 40, tired: true)), ("好累啊", Ask(tired: true)), ("一点都不累", Ask()), ("腰有点不舒服", Ask(joint: .waist)), ("肩膀扭了一下", Ask(joint: .shoulder)), ("想练肩", Ask()), ("膝盖已经好了", Ask()), ("今天在宿舍练", Ask(place: .body)), ("只有哑铃", Ask(place: .dumbbell)), ("感冒了", Ask(sick: true)), ("胸口有点闷疼", Ask(sick: true)), ("今天没空，不练了", Ask(skip: true)), ("随便", Ask())] { check(Listen.read(t) == a, "听错「\(t)」\(Listen.read(t))") }
check(Listen.parse("好的\n{\"minutes\":25,\"joint\":\"腰\",\"place\":null,\"tired\":true}") == Ask(minutes: 25, joint: .waist, tired: true) && Listen.parse("不知道") == nil && Listen.parse("{\"joint\":\"手腕\"}") == Ask(), "AI 听的"); check(Listen.number("四十五") == 45 && Listen.number("十") == 10 && Listen.number("二十") == 20 && Listen.number("十五") == 15, "数字")
// 没来的各种情况：哪天开始不来都行，同一块地方不连着，来过的不动
for n in 3...5 { for miss in 0..<128 { now = day(2026, 12, 14, 9); let g = Store(file: nil); g.clock = { now }; g.begin(days: n, minutes: 45, place: .gym, level: 1); var got = 0
    for k in 0..<14 { now = day(2026, 12, 14 + k, 9); g.roll(); let ks = (g.today..<7).map { i in g.plan(on: g.week(0)[i]).map { g.kind($0.id) } }; for i in ks.indices.dropLast() { if let a = ks[i], let b = ks[i + 1] { check(!Flow.clash(a, b), "\(n) \(miss) 第 \(k) 天连着 \(show(g))") } }
        let ids = (g.today..<7).compactMap { g.plan(on: g.week(0)[$0])?.id }; check(Set(ids).count == ids.count, "\(n) \(miss) 排重 \(show(g))"); check(ids.allSatisfy { i in !(0..<g.today).contains { d in g.data.sessions.contains { $0.template == i && cal.isDate($0.end, inSameDayAs: g.week(0)[d]) } } }, "\(n) \(miss) 练过的又排 \(show(g))")
        if case .t(let t)? = g.todayPlan, miss >> (k % 7) & 1 == 0 { now = day(2026, 12, 14 + k, 19); g.start(t); g.logSet(work: true); g.finish(); got += 1; check(g.todayDone != nil, "今天练完了") } }
    check(got >= 1 || miss == 127 || miss.nonzeroBitCount >= 4, "\(n) \(miss) 一次都没练") } }
// 歇了三周回来先轻一点；连着拼尽全力就轻一周；一周没练完不加组
now = day(2027, 1, 18, 9); fl.clock = { now }; let kg1 = fl.kg("squat"), set1 = fl.data.flow!.sets.last!; fl.roll(); check(fl.data.flow!.away == 4 && fl.kg("squat") < kg1 && fl.data.flow!.sets.count == 8 && fl.data.flow!.sets.last! == set1 && fl.shifts.first?.id == "away", "歇了四周 \(fl.data.flow!.away) \(fl.kg("squat")) \(fl.shifts)"); check(fl.restore(snap0), "还原"); now = ft
for k in 0..<4 { now = day(2026, 12, 24 + k, 19); fl.roll(); if case .t(let t)? = fl.todayPlan { fl.start(t); for i in fl.active!.session.items.indices { fl.go(i); while !fl.active!.session.items[i].full { fl.logSet(work: true); fl.endRest() } }; let x = fl.finish()!; fl.setEffort(x.id, 4) } }
now = day(2026, 12, 28, 9); fl.roll(); check(fl.data.flow!.light && fl.data.flow!.sets.count == 5 && fl.data.flow!.sets[4] < 69 && fl.items(fl.lessons[0]).reduce(0) { $0 + $1.sets } < fl.lessons[0].items.reduce(0) { $0 + $1.sets } && fl.shifts.first?.id == "light", "轻一周 \(fl.data.flow!.sets)"); now = day(2027, 1, 4, 9); fl.roll(); check(!fl.data.flow!.light && fl.data.over.isEmpty && fl.data.flow!.sets.last! >= 69, "下周恢复 \(fl.data.flow!.sets)")
// 从半中间开始用：这周剩下几天能排几次排几次，过去的不算没来；自己改的日子不动；换别的排法就停
now = day(2026, 12, 24, 10); let mf = Store(file: nil); mf.clock = { now }; mf.begin(days: 4, minutes: 45, place: .gym, level: 0); print("周四开始", show(mf)); check(mf.todayPlan?.id == "flow-0" && mf.missed.isEmpty && mf.shifts.isEmpty && mf.arcs.isEmpty && mf.weekCount >= 3, "周四开始 \(show(mf)) \(mf.weekCount)"); now = day(2026, 12, 28, 10); mf.roll(); check(show(mf).hasPrefix("一上半身0 二下半身1 三歇 四上半身2") && mf.weekCount == 4, "下周照常 \(show(mf))")
mf.set("r-30", on: day(2026, 12, 31)); now = day(2026, 12, 30, 10); mf.roll(); print("周四去跑步", show(mf)); check(mf.plan(on: day(2026, 12, 31))?.id == "r-30", "自己改的不动"); mf.apply(WeekDraft(why: "", week: Engine.schedule(days: 3, goal: .all), made: [], byAI: false), avoid: nil); check(mf.flow == nil && mf.lessons.isEmpty && mf.trainingDays > 0, "换别的排法就停"); mf.begin(days: 3, minutes: 30, place: .body, level: 0); mf.endFlow(); check(mf.flow == nil && mf.trainingDays >= 3 && mf.data.templates.filter { $0.name == "全身" }.count == 3, "不用了课还在 \(show(mf))")
let fe = Store(file: nil); check(fe.restore(fl.export()) && fe.data.flow == fl.data.flow && fe.data.over == fl.data.over, "存得下来")
// 加重的门槛：轻哑铃多做几次再加
check(Engine.peak(Catalog.map["squat"]!, kg: 57.5) == 12 && Engine.peak(Catalog.map["lateral"]!, kg: 3) == 20 && Engine.peak(Catalog.map["bulgarian"]!, kg: 12) == 14, "几次加重")
// 1.8 手表数次数
do {
    now = day(2026, 12, 24, 19); let c = Store(file: nil); c.clock = { now }; c.start(Catalog.templates.first { $0.id == "push" }!); let id = c.active!.session.items[0].ex; c.skipWarm()
    c.logSet(work: true); c.note(id, RepNote(raw: 9, each: [2, 2, 2.1, 2.2, 2.6], line: [0, 100, 0], tops: [1])); c.refix(id, 10); c.spare(id, 1); let d = c.active!.session.items[0].done[0]
    check(d.reps == 10 && d.note?.raw == 9 && d.spare == 1 && abs((d.note?.slow ?? 0) - 0.3) < 0.001, "手表记一组 \(d)"); check(c.justDone?.ex == id && c.justDone?.nth == 1, "刚做完的"); c.spare(id, nil); check(c.active!.session.items[0].done[0].spare == nil, "不说了"); c.spare(id, 9); check(c.active!.session.items[0].done[0].spare == 3, "最多三次以上")
    let back = try! Store.decoder.decode(AppData.self, from: c.export()); check(back.active!.session.items[0].done[0].note == d.note && back.settings.hand, "存得下来")
    func one(_ ex: String, _ x: [(Int, Int, Double, Int?)]) -> Session { Session(name: "x", look: "push", start: now, end: now, items: [ExLog(ex: ex, sets: x.count, reps: 10, rest: 60, kg: 5, doing: 10, done: x.map { SetLog(kg: 5, reps: $0.1, at: now, note: RepNote(raw: $0.0, each: [2, 2, 2, 2, 2 * (1 + $0.2)], line: [], tops: []), spare: $0.3) })]) }
    check(Counting.fix("lateral", [one("lateral", [(10, 10, 0, nil), (10, 10, 0, nil), (9, 10, 0, nil)])]) == .init(), "偶尔差一次不改"); check(Counting.fix("lateral", [one("lateral", [(9, 10, 0, nil), (9, 10, 0, nil), (11, 12, 0, nil)])]) == .init(add: 1), "老是少一次就补上")
    check(Counting.fix("lunge", [one("lunge", [(20, 10, 0, nil), (22, 11, 0, nil), (19, 10, 0, nil)])]) == .init(mul: 0.5), "老是多一倍"); check(Counting.Fix(mul: 0.5).of(21) == 11 && Counting.Fix(add: -3).of(2) == 1, "补上以后"); check(Counting.fix("lateral", [one("squat", [(9, 10, 0, nil), (9, 10, 0, nil), (9, 10, 0, nil)])]) == .init(), "别的动作不算")
    let near = (0..<5).map { (10, 10, 0.3 + Double($0) / 100, Optional(1)) }, far = (0..<5).map { (10, 10, 0.05 + Double($0) / 100, Optional(3)) }
    let lim = Counting.limit([one("lateral", near + far)]); check(lim != nil && lim! > 0.1 && lim! < 0.3, "学会了 \(String(describing: lim))"); check(Counting.limit([one("lateral", near)]) == nil && Counting.limit([one("lateral", near + near.map { ($0.0, $0.1, $0.2, 3) })]) == nil, "看不出规律就不提醒")
    let mk = Counting.marks([one("lateral", [(10, 10, 0, nil), (9, 10, 0, nil)]), one("squat", [(8, 8, 0, nil)])]); check(mk.map(\.ex) == ["lateral", "squat"] && mk[0].same == 1 && mk[0].sets == 2, "数得准吗")
    check(Counting.marks([Session(name: "x", look: "push", start: now, end: now, items: [ExLog(ex: "lateral", sets: 1, reps: 10, rest: 60, kg: 5, doing: 10, done: [SetLog(kg: 5, reps: 10, at: now, note: RepNote(raw: 9, said: 10, each: [], line: [], tops: []))])])])[0].same == 1, "补上的不算改过")
    let sm = Counting.small((0..<500).map { Float(sin(Double($0) / 25) * 0.5 + 0.5) }, [39, 196]); check(sm.line.count == 120 && sm.tops == [9, 47] && sm.line[9] >= 99, "压小 \(sm.tops)"); check(Counting.small([], []).line.isEmpty, "空的")
    check(Counting.way(Catalog.map["plank"]!) == .no && Counting.way(Catalog.map["legext"]!) == .no && Counting.way(Catalog.map["lunge"]!) == .steps && Counting.way(Catalog.map["dbrow"]!) == .arm && Counting.way(Catalog.map["bulgarian"]!) == .sides && Counting.way(Catalog.map["squat"]!) == .whole, "怎么数"); check(Counting.still.union(Counting.untried).allSatisfy { Catalog.map[$0] != nil }, "名单里的动作都在")
    // 还能做几次，会改下次的重量
    let e = Catalog.map["bench"]!; func log(_ n: Int?) -> ExLog { ExLog(ex: "bench", sets: 3, reps: 10, rest: 90, kg: 40, doing: 10, done: (0..<3).map { SetLog(kg: 40, reps: 10, at: now, spare: $0 == 2 ? n : nil) }) }
    check(Engine.climb(log(3), e, slip: 0, last: nil, loose: false, effort: nil, bar: 20)!.kg == 42.5 && Engine.climb(log(3), e, slip: 0, last: nil, loose: false, effort: 4, bar: 20)!.kg == 42.5, "还能做三次以上就加"); check(Engine.climb(log(0), e, slip: 0, last: nil, loose: false, effort: nil, bar: 20)!.aim == 10, "做不动了就稳一稳"); check(Engine.climb(log(1), e, slip: 0, last: nil, loose: false, effort: nil, bar: 20)! == Engine.climb(log(nil), e, slip: 0, last: nil, loose: false, effort: nil, bar: 20)!, "刚刚好就照常")
}
// 模型：一个真人做 10 次侧平举，前后都有走动（微软公开数据里的一段）
if CommandLine.arguments.count > 3, let net = RepNet(try? Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))), let raw = try? Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3])) {
    let v = raw.withUnsafeBytes { p in (0..<(raw.count / 2)).map { Float(p.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self)) / 1000 } }
    // 手表怎么戴、左手右手，数出来都一样
    let mn = MoveNet(try? Data(contentsOf: URL(fileURLWithPath: "Watch/moves.bin"))), arms = ["dbcurl", "lateral", "ohp", "bench", "dbrow", "pulldown"]
    for turn in 0..<4 { var c = RepCounter(net), sets: [RepCounter.Reps] = [], seen: [Int] = [], line = 0, early: [String] = []
        for i in 0..<(v.count / 6) { var a = SIMD3(v[i * 6], v[i * 6 + 1], v[i * 6 + 2]), g = SIMD3(v[i * 6 + 3], v[i * 6 + 4], v[i * 6 + 5]); if turn & 1 == 1 { a = SIMD3(a.y, -a.x, a.z); g = SIMD3(g.y, -g.x, g.z) }; if turn & 2 == 2 { a = -a }
            switch c.feed(Double(i) * 0.08 + 0.01, a, g) { case .count(let n): seen.append(n); line = max(line, c.now.line.count); if turn == 0, [3, 5, 8].contains(n), let k = mn?.look(c.recent) { early.append(Knower().rank(k, mn!, among: arms)[0].id) }; case .done(let r): sets.append(r); default: break } }
        if case .done(let r) = c.finish() { sets.append(r) }
        check(sets.count == 1 && abs(sets[0].n - 10) <= 1, "数侧平举 \(turn) \(sets.map(\.n)) \(seen)"); check(seen == seen.sorted() && line > 20, "一边做一边数 \(seen)")
        // 数完的这一段直接拿去认：是侧平举，做到第 3 次就看得出来
        if turn == 0, let r = sets.first, let mn, let k = mn.look(r.rows) { let g = Knower().rank(k, mn, among: mn.ids); check(g[0].id == "lateral", "认出侧平举 \(g.prefix(3))"); check(!early.isEmpty && early.allSatisfy { $0 == "lateral" }, "做到一半就认出来 \(early)"); check(Knower().decide(k, mn, now: "dbcurl", others: arms) == .to("lateral") && Knower().decide(k, mn, now: "lateral", others: arms) == .same, "换过去"); print("认出", g.prefix(3).map { "\($0.id) \(Int($0.p * 100))%" }, "一半的时候", early) }
        if turn == 0, let r = sets.first { print("数到 \(r.n)，每一次", r.each.map { ($0 * 100).rounded() / 100 }); check(r.each.isEmpty || (r.each.count == r.n && r.each.allSatisfy { $0 > 0.5 && $0 < 8 }), "每一次几秒 \(r.each)"); check(r.tops.allSatisfy { r.wave.indices.contains($0) } && r.wave.allSatisfy { $0 >= 0 && $0 <= 1 }, "线") }
    }
} else { check(false, "没有模型") }
// AI 连接
do {
    var a = AppData(); check(a.linked.isEmpty && a.aiLog.isEmpty && a.settings.aiRead && a.settings.aiWrite, "一开始没连，能读能写")
    a.linked = [Linked(app: .claude, at: wed)]; a.aiLog = [AIEvent(app: .claude, at: wed, what: "读了记录")]; a.settings.aiWrite = false
    let b = try! JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(a)); check(b.linked == a.linked && b.aiLog == a.aiLog && !b.settings.aiWrite && b.settings.aiRead, "连接记录存得下来")
    check(try! JSONDecoder().decode(Settings.self, from: Data("{\"aiName\":\"Kimi\",\"ais\":[]}".utf8)).aiWrite, "以前带密钥设置的存档照样打得开")
    check(AIApp.allCases.map(\.name) == ["Claude", "豆包", "元宝", "千问", "ChatGPT", "DeepSeek", "Kimi", "Gemini"], "八家")
    var d = AppData(); d.avoid = .knee; let map = Dictionary(uniqueKeysWithValues: Catalog.all.map { ($0.id, $0) }); check(AITalk.brief(d, all: map, ask: "", now: wed).contains("没有训练记录"), "空的")
    d.sessions = (0..<30).map { i in Session(name: "胸肩三头", look: "push", start: wed.addingTimeInterval(Double(-i) * 86400 - 3000), end: wed.addingTimeInterval(Double(-i) * 86400), items: [ExLog(ex: "bench", sets: 1, reps: 8, rest: 90, kg: 40, doing: 8, done: [SetLog(kg: 40, reps: 8, at: wed)])]) }
    let t = AITalk.brief(d, all: map, ask: "卧推不涨", now: wed); check(t.components(separatedBy: "胸肩三头").count == 13 && t.contains("卧推：40 公斤 8 次") && t.contains("膝盖不太舒服") && t.hasSuffix("我的问题：卧推不涨"), "整理成一段话 \(t.prefix(200))")
}
// 3D 人：每个动作都有，教程从头放到尾画面都正常
do {
    let dir = URL(fileURLWithPath: "Resources"), book = (try? Data(contentsOf: dir.appendingPathComponent("fig.bin"))).flatMap(FigBook.init), words = (try? Data(contentsOf: dir.appendingPathComponent("lessons.json"))).flatMap { try? JSONDecoder().decode(FigWords.self, from: $0) }
    check(book != nil, "3D 人的文件"); check(words != nil, "教程的文件")
    if let book, let words {
        check(Catalog.all.allSatisfy { book.moves[$0.id] != nil }, "每个动作都有 3D 人"); check(Catalog.all.allSatisfy { e in words.lessons.contains { $0.id == e.id } }, "每个动作都有教程"); check(words.sides.count == book.groups.count && words.names.count == book.groups.count, "肉的名字")
        check(FigBook(book.data.prefix(book.data.count / 2)) == nil && FigBook(Data()) == nil, "坏文件不会崩")
        // 和电脑上算的位置一样
        struct Ref: Decodable { var x: Float, p: [[Float]], j: [Int] }
        let ref = try! JSONDecoder().decode([String: Ref].self, from: Data(contentsOf: URL(fileURLWithPath: "Tests/fig-check.json")))
        for (id, r) in ref { let s = book.pose(book.moves[id]!, r.x); for (k, j) in r.j.enumerated() { let d = s.p[j] - V3(r.p[k][0], r.p[k][1], r.p[k][2]); check(dot3(d, d).squareRoot() < 0.002, "\(id) 第 \(j) 个关节差 \(dot3(d, d).squareRoot())") } }
        for (id, m) in book.moves where id != "stand" {
            // 一次动作从头到尾，关节不会突然跳
            var was = book.pose(m, m.at(0)), top: Float = 0
            for i in 1...Int(m.period * 60) { let s = book.pose(m, m.at(Float(i) / 60)); if !(m.stride > 0 && i == Int(m.period * 60)) { for j in s.p.indices { let d = s.p[j] - was.p[j]; top = max(top, dot3(d, d).squareRoot()) } }; was = s }
            check(top < (id == "burpee" ? 0.16 : 0.12), "\(id) 一帧里跳了 \(top) 米")
            check(m.at(0) == m.start && m.main.count > 0 && book.heat(m.main).contains { $0 > 200 }, "\(id) 开头和红的地方")
            let r = FigReel(id, book: book, words: words)!, ks = r.steps.map(\.k)
            check(ks.first == "find" && ks.filter { $0 == "cue" }.count == 1 && Array(ks.suffix(2)) == ["rep", "wrong"] && ks.filter { $0 == "set" }.count >= 2, "\(id) 教程的顺序 \(ks)")
            check(r.total > 25 && r.total < 62, "\(id) 教程 \(r.total) 秒")
            var c = r.frame(0).cam, fast: Float = 0, low: Float = 9
            for i in 0..<Int(r.total * 30) {
                let f = r.frame(Float(i) / 30), d = f.cam.at - c.at; check(f.cam.dist > 0.7 && f.cam.dist < 6.5 && f.cam.pitch >= 0 && f.cam.pitch < 60 && f.x >= 0 && f.x <= 1 && f.pose.p.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "\(id) 第 \(Float(i) / 30) 秒的镜头")
                if f.dim > 0.98, f.i == r.step(Float(max(0, i - 1)) / 30) { fast = max(fast, dot3(d, d).squareRoot()) }; c = f.cam; low = min(low, f.cam.at.y + sin(f.cam.pitch * .pi / 180) * f.cam.dist)
            }
            check(fast < (id == "burpee" ? 0.16 : 0.12) || m.stride > 0, "\(id) 镜头一帧走了 \(fast) 米"); check(low > 0.02, "\(id) 镜头跑到地下 \(low)")
            for s in r.steps { for t in (s.tags ?? []) { check(t.a < words.anchors.count && !t.s.isEmpty, "标签") }; if s.k == "wrong" { check((s.fix?.count ?? 0) == 2, "\(id) 感觉不对怎么办") } else { check(!s.line.isEmpty, "\(id) \(s.title)") } }
        }
        print("3D 人：\(book.moves.count) 套动作，\(words.lessons.count) 套教程，\(book.nv) 个点")
    }
}
// 2.0 教程片子：每个动作一条，六段连着放，和电脑上算的一样（电脑上取最近的一格，差一点点正常）
do {
    let dir = URL(fileURLWithPath: "Resources"), read = { (n: String) in try? Data(contentsOf: dir.appendingPathComponent(n)) }
    let book = read("fig.bin").flatMap(FigBook.init), words = read("lessons.json").flatMap { try? JSONDecoder().decode(FigWords.self, from: $0) }, films = read("films.json").flatMap { try? JSONDecoder().decode(FilmCase.self, from: $0) }
    check(films != nil, "片子的文件"); let body = FilmBody(read("film.bin")); check(body != nil && body!.nv == book!.nv && body!.ns > 500 && body!.ni > 1000 && body!.bare > 1000, "鞋袜和抹平的肌肉"); check(FilmBody(Data()) == nil && FilmBody(read("film.bin")!.prefix(5000)) == nil, "坏的鞋袜文件不会崩")
    if let book, let words, let films {
        check(Set(films.films.map(\.id)) == Set(Catalog.all.map(\.id)) && films.films.count == Catalog.all.count, "每个动作都有片子，不多不少")
        struct Ref: Decodable { var t: Float, i: Int, x: Float, cam: [Float], a: [Float], b: [Float], r: [Float] }
        let ref = try! JSONDecoder().decode([String: [Ref]].self, from: Data(contentsOf: URL(fileURLWithPath: "Tests/film-check.json")))
        for (id, l) in ref { let f = FilmReel(id, book: book, words: words, films: films)!; for r in l {
            let s = f.frame(r.t), c = s.cam, d = s.a - V3(r.a[0], r.a[1], r.a[2]), e = s.b - V3(r.b[0], r.b[1], r.b[2])
            check(s.i == r.i && abs(s.x - r.x) < 0.004, "\(id) \(r.t) 秒的姿势 \(s.x) \(r.x)"); check(zip([c.at.x, c.at.y, c.at.z, c.dist], r.cam).allSatisfy { abs($0 - $1) < 0.012 } && abs(c.yaw - r.cam[4]) < 0.2 && abs(c.pitch - r.cam[5]) < 0.2, "\(id) \(r.t) 秒的镜头 \(c) \(r.cam)")
            check(dot3(d, d).squareRoot() < 0.045 && dot3(e, e).squareRoot() < 0.045, "\(id) \(r.t) 秒亮的地方 \(s.a) \(r.a)"); check(zip([s.r, s.on, s.heat, s.dim], r.r).allSatisfy { abs($0 - $1) < 0.01 }, "\(id) \(r.t) 秒的灯 \([s.r, s.on, s.heat, s.dim]) \(r.r)")
        } }
        for e in Catalog.all { guard let f = FilmReel(e.id, book: book, words: words, films: films) else { check(false, "\(e.id) 的片子打不开"); continue }
            check(f.tape.shots.count == 6 && f.total > 24 && f.total < 34, "\(e.id) 几段、多长 \(f.total)"); check(f.tape.shots.allSatisfy { !$0.title.isEmpty && !$0.sub.isEmpty && $0.title.count <= 9 && $0.sub.count <= 20 }, "\(e.id) 的字 \(f.tape.shots.map { "\($0.title.count)-\($0.sub.count)" })")
            check(f.tape.shots.last!.rep == 1 && f.tape.shots.contains { $0.ch == "找发力" }, "\(e.id) 有找发力、最后完整做一次")
            var was = f.frame(0), fast: Float = 0, turn: Float = 0, jump: Float = 0
            for i in 1..<Int(f.total * 30) { let s = f.frame(Float(i) / 30), c = s.cam
                check(c.dist > 0.6 && c.dist < 7 && c.at.x.isFinite && c.yaw.isFinite && s.x >= 0 && s.x <= 1 && s.r > 0 && s.dim >= 0 && s.dim <= 1 && s.words >= 0 && s.words <= 1 && s.a.x.isFinite && s.b.y.isFinite, "\(e.id) 第 \(Float(i) / 30) 秒")
                check(c.at.y + sin(c.pitch * .pi / 180) * c.dist > 0.02, "\(e.id) 镜头跑到地下 第 \(Float(i) / 30) 秒")
                if s.i == was.i, f.move.stride == 0 { let d = c.at - was.cam.at; fast = max(fast, dot3(d, d).squareRoot()); turn = max(turn, abs(c.yaw - was.cam.yaw)); for j in s.pose.p.indices { let q = s.pose.p[j] - was.pose.p[j]; jump = max(jump, dot3(q, q).squareRoot()) } }; was = s }
            check(fast < 0.12 && turn < 5.5 && jump < (e.id == "burpee" ? 0.26 : 0.16), "\(e.id) 片子里跳了一下：镜头 \(fast)、转 \(turn)、身体 \(jump)")
            for q in f.tape.shots { for m in q.marks { check(m.u.count == 2 && m.u[0] < m.u[1], "\(e.id) 亮的时间"); for l in m.l { check(l.a < words.anchors.count + films.extra.count && l.b < words.anchors.count + films.extra.count && ["sole", "line", "body", "trail"].contains(l.k), "\(e.id) 亮的线"); if l.k == "trail" { check(f.path(0, l).count == 28 && l.g?.count == 2, "\(e.id) 手走过的路") } }; if let t = m.tag { check(!t.s.isEmpty && t.d.count == 2, "\(e.id) 亮的字") } } }
        }
        print("教程片子：\(films.films.count) 条，一共 \(Int(films.films.reduce(0) { $0 + $1.shots.reduce(0) { $0 + $1.dur } })) 秒")
    }
}
// 1.10 随便练：不按课表，做什么记什么
do {
    let g = dir.appendingPathComponent("loose.json"), t = Store(file: g); var now = Date(timeIntervalSince1970: 1_766_600_000); t.clock = { now }; let hist = t.data.sessions.count
    t.startLoose(); check(t.isLoose && t.data.active!.session.items.isEmpty, "随便练开始"); t.startLoose(); check(t.data.active!.session.items.isEmpty, "点两次没事")
    t.addLoose("dbcurl"); check(t.data.active!.session.items.count == 1 && t.data.active!.index == 0, "加动作")
    for _ in 0..<3 { now += 90; t.logSet(); t.endRest() }
    check(t.data.active!.session.items[0].done.count == 3 && !t.data.active!.session.items[0].full && t.data.active!.index == 0, "做几组都还有下一组 \(t.data.active!.session.items[0].done.count) \(t.data.active!.session.items[0].sets)")
    t.addLoose("dbrow"); now += 90; t.logSet(); t.addLoose("dbcurl"); check(t.data.active!.session.items.count == 2 && t.data.active!.index == 0, "同一个动作不加两遍")
    // 认错了挪过去：没有的动作会加上，空了的会去掉
    check(t.moveSet("dbrow", to: "pulldown"), "挪"); check(t.data.active!.session.items.map(\.ex) == ["dbcurl", "pulldown"] && t.data.active!.session.items[1].done.count == 1, "挪完 \(t.data.active!.session.items.map(\.ex))")
    check(t.moveSet("dbcurl", to: "pulldown") && t.data.active!.session.items[0].done.count == 2 && t.data.active!.session.items[1].done.count == 2, "再挪一组")
    check(!t.moveSet("squat", to: "bench") && !t.moveSet("dbcurl", to: "dbcurl") && !t.moveSet("dbcurl", to: "没有的"), "乱挪不动")
    let again = Store(file: g); check(again.isLoose && again.data.active!.session.items.count == 2, "关掉再开还在随便练")
    now += 60; let done = t.finish(); check(t.data.active == nil && t.data.sessions.count == hist + 1, "练完"); check(done == nil || !done!.name.isEmpty, "名字"); let l = t.data.sessions.max { $0.end < $1.end }!
    check(l.name == "背和手臂" || l.name == "手臂和背", "按练的地方起名：\(l.name)"); check(l.items.allSatisfy { !$0.done.isEmpty && $0.sets == $0.done.count }, "没做的不留 \(l.items.map { ($0.sets, $0.done.count) })")
    check(l.left == nil, "随便练没有「没练完」")
    // 什么都没做就结束
    t.startLoose(); _ = t.finish(); check(t.data.sessions.count == hist + 1 && t.data.active == nil, "空的不记")
    // 照计划练的时候认错了
    t.startLoose(); t.addLoose("bench"); t.edit { $0.loose = nil }; now += 60; t.logSet(); check(t.moveSet("bench", to: "incline") && t.data.active!.session.items.map(\.ex) == ["bench", "incline"] && t.data.active!.session.items[0].done.isEmpty, "照计划练：原来那个留着"); t.cancel()
    // 手表认得准吗
    var z = Session(name: "x", look: "pull", start: now, end: now, items: [ExLog(ex: "dbrow", sets: 3, reps: 10, rest: 60, kg: 20, doing: 10)])
    for w in ["dbrow", "dbrow", "pulldown"] { var q = z.items[0].done.first ?? SetLog(kg: 20, reps: 10, at: now); q.note = RepNote(raw: 10, each: [], line: [], tops: [], saw: w); z.items[0].done.append(q) }
    check(Counting.knows([z]) == [Counting.Know(ex: "dbrow", sets: 3, right: 2)], "准不准")
}
// 1.10 手表认动作：手表上算的和电脑上教出来的一样
do {
    let file = URL(fileURLWithPath: "Watch/moves.bin"), net = MoveNet(try? Data(contentsOf: file)); check(net != nil, "认动作的文件")
    check(MoveNet(Data()) == nil && MoveNet(Data("SGM1xxxxxxxxxxxxxxxx".utf8)) == nil && MoveNet((try? Data(contentsOf: file))?.dropLast(4)) == nil, "坏文件不会崩")
    if let net, let k = try? Data(contentsOf: URL(fileURLWithPath: "Tests/moves-check.bin")) {
        let ids = Set(Catalog.all.map(\.id)); check(net.ids.allSatisfy(ids.contains) && Set(net.ids) == Set(Catalog.base.map(\.id)), "认的动作都在动作库里 \(net.ids.count)")
        // 没教过的动作：再像别的也不自己换
        var lp = [Float](repeating: -9, count: net.ids.count + 1); lp[net.ids.firstIndex(of: "bench")!] = -0.05; let odd = (look: [Float](repeating: 0.1, count: 8), logp: lp); var fresh = Knower()
        check(fresh.decide(odd, net, now: "smithbench", others: ["bench", "row"]) == .same, "史密斯卧推不会变成卧推"); check(fresh.decide(odd, net, now: "row", others: ["bench", "smithbench"]) == .to("bench"), "教过的照样换"); fresh.learn("smithbench", [1, 0, 0, 0, 0, 0, 0, 0]); check(fresh.decide(odd, net, now: "smithbench", others: ["bench"]) != .same, "练过一次以后才比"); check(net.real.count == 14, "真人教过的 \(net.real.count)")
        let u: (Int) -> Int = { i in Int(k.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: i, as: UInt32.self) }) }, f: (Int) -> Float = { i in k.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 8 + i * 4, as: Float.self) } }
        let n = u(0), N = u(4), W = MoveNet.window; var worst: Float = 0, xs: [[SIMD8<Float>]] = []
        for i in 0..<n {
            let x = (0..<W).map { t -> SIMD8<Float> in var v = SIMD8<Float>(); for c in 0..<6 { v[c] = f((i * W + t) * 6 + c) }; return v }; xs.append(x)
            let y = net.run(x[...]); for o in 0..<N { worst = max(worst, abs(y.logp[o] - f(n * W * 6 + i * N + o))) }; check(y.look.count == 80, "长相")
        }
        check(worst < 0.01, "和电脑上差 \(worst)"); print("认动作：\(net.ids.count) 个动作，和电脑上最多差 \(worst)")
        check(net.look(Array(xs[0].prefix(20))) == nil && net.look(Array(xs[0].prefix(40))) != nil, "太短不看")
        let t0 = Date(); for _ in 0..<20 { _ = net.run(xs[0][...]) }; print("看一眼 \(Date().timeIntervalSince(t0) / 20 * 1000) 毫秒")
        // 自己的记录：记过一次就认得出来
        let a = net.look(xs[0])!, b = net.look(xs[1])!, am = ["fly", "hammer", "dbrow", "lateral", "squat"]; var kn = Knower(); kn.learn("fly", a.look); kn.learn("hammer", b.look)
        check(kn.rank(a, net, among: am).first!.id == "fly" && kn.rank(b, net, among: am).first!.id == "hammer", "记过就认得"); check(kn.decide(a, net, now: "fly", others: am) == .same && kn.decide(b, net, now: "fly", others: am) == .to("hammer"), "换过去 \(kn.rank(b, net, among: am))")
        for _ in 0..<9 { kn.learn("fly", a.look) }; check(kn.mine["fly"]!.count == Knower.keep, "只留最近几组"); for _ in 0..<9 { kn.forget("fly") }; check(kn.mine["fly"] == nil, "忘掉"); check(kn.rank(a, net, among: []).isEmpty && kn.decide(a, net, now: "fly", others: []) == .same, "没得选")
        let c = try! JSONDecoder().decode(Knower.self, from: JSONEncoder().encode(kn)); check(c == kn, "存得住"); print("你的记录每个动作 \((try! JSONEncoder().encode(kn)).count) 字节")
        // 戴哪只手、表冠朝哪边都一样
        let v = SIMD8<Float>(0.3, -0.5, 0.8, 1, -2, 3, 0, 0); check(WristWay(left: false, crownRight: true).turn(v) != v || WristWay(left: false, crownRight: false).turn(v) == v, "戴法")
        for l in [true, false] { for r in [true, false] { let w = WristWay(left: l, crownRight: r).turn(v); check(abs((w * w).sum() - (v * v).sum()) < 1e-4, "转了还是一样长") } }
    }
}
// 1.11 器材：只推荐凑得出来的
do {
    var g = Gym(); g.plates = ["10": 1, "5": 1, "2.5": 1]; g.bells = [5, 10, 15]
    check(g.weights(.barbell) == [20, 25, 30, 35, 40, 45, 50, 55], "杠铃凑得出 \(g.weights(.barbell)!)"); check(g.weights(.machine) == nil && g.weights(.body) == nil, "器械不管")
    let ws = g.weights(.barbell); check(Engine.fitDown(42.5, ws) == 40 && Engine.fitDown(5, ws) == 20 && Engine.fitDown(99, ws) == 55 && Engine.fitDown(33, nil) == 33, "往轻的凑")
    check(Engine.land(42.5, from: 40, ws).kg == 45 && Engine.land(42.5, from: 40, ws).note != nil && Engine.land(57.5, from: 55, ws).kg == 55 && Engine.land(36, from: 40, ws).kg == 35 && Engine.land(45, from: 40, ws).note == nil, "加到下一个有的")
    for w in ws! { let p = Engine.plates(w, bar: 20, stock: g); check(p.left == 0 && abs(20 + 2 * p.side.reduce(0) { $0 + $1.kg } - w) < 0.001, "片 \(w)"); for k in Engine.plateKinds { check(p.side.filter { $0.kg == k }.count <= g.pairs(k), "片够不够") } }
    var h = Gym(); h.plates = ["15": 1, "10": 2]; check(Engine.plates(60, bar: 20, stock: h).side.map(\.kg) == [10, 10], "15 凑不出就换 10"); check(Engine.plates(57.5, bar: 20, stock: h).left > 0, "差多少"); check(Engine.plates(60, bar: 20, stock: nil).side.map(\.kg) == [20], "没填就当都有")
    var big = Gym(); for k in Engine.plateKinds { big.plates[Engine.num(k)] = 10 }; let t0 = Date(); _ = big.weights(.barbell); _ = Engine.plates(498.75, bar: 20, stock: big); check(Date().timeIntervalSince(t0) < 0.4, "算得慢 \(Date().timeIntervalSince(t0))")
    let s = Store(file: dir.appendingPathComponent("gym.json")); g.bar = 15; s.save(g); check(s.here?.id == g.id && s.data.settings.bar == 15, "第一家就用上"); s.change { $0.next["dbcurl"] = 12; $0.next["bench"] = 41 }
    check(s.kg("dbcurl") == 10 && s.kg("bench") == 40, "推荐的重量 \(s.kg("dbcurl")) \(s.kg("bench"))"); check(s.nudge(10, s.ex("dbcurl")!, up: true) == 15 && s.nudge(15, s.ex("dbcurl")!, up: true) == 15 && s.nudge(5, s.ex("dbcurl")!, up: false) == 5, "一格一格")
    let again = Store(file: dir.appendingPathComponent("gym.json")); check(again.here == s.here, "存得住"); s.go(gym: nil); check(s.kg("dbcurl") == 12, "不限制"); s.go(gym: g.id); s.remove(gym: g.id); check(s.here == nil && s.data.gyms.isEmpty, "删掉")
    // 会变的课表：加重也只加到有的
    let f = Store(file: dir.appendingPathComponent("gymflow.json")); var now = wed; f.clock = { now }; f.begin(days: 3, minutes: 45, place: .dumbbell, level: 1); g.bells = [4, 8, 12, 20]; f.save(g)
    for _ in 0..<14 { if case .t(let t)? = f.todayPlan, f.todayDone == nil { f.start(t); while let i = f.data.active!.session.items.firstIndex(where: { !$0.full }) { f.go(i); f.skipWarm(); now += 60; f.logSet(work: true); f.endRest() }; f.finish(); for (k, v) in f.data.next where f.ex(k)?.gear == .dumbbell { check([4, 8, 12, 20].contains(v), "\(k) 推荐了没有的 \(v)") } }; now += 86400; f.roll() }
    check(f.data.sessions.count >= 5, "练了 \(f.data.sessions.count) 次")
}
// 1.11 和上次比、最大重量、力量水平
do {
    let n = Date(); func s(_ k: Double, _ r: Int, _ p: Int? = nil) -> SetLog { var x = SetLog(kg: k, reps: r, at: n); x.spare = p; return x }
    check(Engine.versus(s(60, 8), s(57.5, 10)) == 1 && Engine.versus(s(60, 8), s(60, 9)) == -1 && Engine.versus(s(0, 9), s(0, 9)) == 0, "和上次比")
    check(abs(Engine.most(s(80, 8))! - 101.33) < 0.01 && Engine.most(s(100, 1)) == 100 && Engine.most(s(60, 12)) == nil && Engine.most(s(0, 5)) == nil && abs(Engine.most(s(60, 6, 2))! - 76) < 0.01 && Engine.most(s(60, 9, 2)) == nil, "最多举多重")
    let a = Strong.spot("squat", most: 70, body: 70, male: true)!; check(a.beat == 0 && abs(a.next! - 122.5) < 0.01 && a.share < 0.3, "比最轻的一成还轻 \(a)"); let b = Strong.spot("bench", most: 109.2, body: 70, male: true)!; check(b.beat == 5 && b.share > 0.6, "中间 \(b)")
    check(Strong.spot("squat", most: 300, body: 70, male: true)!.next == nil && Strong.spot("row", most: 60, body: 70, male: true) == nil, "顶上和没有数据的")
    for t in [Strong.men, Strong.women] { for (k, v) in t { check(v.count == 9 && zip(v, v.dropFirst()).allSatisfy { $0 < $1 }, k); var was = -1.0; for x in stride(from: 5.0, through: 300, by: 1) { let q = Strong.spot(k, most: x, body: 60, male: t["bench"]![0] > 1)!.share; check(q >= was - 1e-9 && q <= 1, "往右走"); was = q } } }
}
// 1.11 左右分开、减重接着做、歇过头、一组一组改
do {
    let s = Store(file: dir.appendingPathComponent("sides.json")); var now = wed; s.clock = { now }
    s.add(Template(id: "my-a", name: "左右", look: "pull", items: [PlanItem(ex: "dbrow", sets: 3, reps: 10, rest: 60), PlanItem(ex: "squat", sets: 2, reps: 8, rest: 90), PlanItem(ex: "pushup", sets: 2, reps: 12, rest: 60)])); s.change { $0.settings.warm = false }; let t = s.data.templates.last!; s.start(t)
    s.setRight(8); s.logSet(); var l = s.data.active!.session.items[0]; check(l.done[0].sides == [10, 8] && l.done[0].reps == 8 && s.data.active!.right == nil, "右边少 \(l.done)")
    now += 61; s.afterRest(); check(s.data.active!.over != nil, "歇过头"); s.logSet(); check(s.data.active!.over == nil && s.data.active!.session.items[0].done[1].sides == nil, "做了一组就不数了"); s.setSide(1, 1, 9); check(s.data.active!.session.items[0].done[1].sides == [10, 9] && s.data.active!.session.items[0].done[1].reps == 9, "改右边"); s.setSide(1, 1, 10); check(s.data.active!.session.items[0].done[1].sides == nil, "改回一样")
    s.rest(for: 120); check(s.data.active!.restTotal == 120, "直接选"); s.afterRest(); check(s.data.active!.over == nil, "提前不歇不算")
    // 减重接着做
    s.go(1); s.edit { $0.session.items[1].kg = 60 }; s.logSet(); check(s.canDrop, "能减"); s.startDrop(); check(s.data.active!.drop == SetPlan(kg: 47.5, reps: 6) && s.data.active!.restUntil == nil, "减到 \(s.data.active!.drop as Any)"); check(s.logSet() && s.data.active!.drop == nil && s.data.active!.restUntil != nil, "接着歇")
    l = s.data.active!.session.items[1]; check(l.done.count == 1 && l.done[0].drops == [SetPlan(kg: 47.5, reps: 6)], "算在那一组里"); s.startDrop(); check(s.data.active!.drop!.kg == 37.5, "再减一次"); s.undoSet(); check(s.data.active!.drop == nil && s.data.active!.session.items[1].done.count == 1, "不减了"); check(l.top == 60 && l.done[0].kg == 60, "最重的还是 60")
    s.endRest(); s.againSet(0); check(s.data.active!.session.items[1].sets == 3, "再来一组"); s.removeSet(2); s.removeSet(0); check(s.data.active!.session.items[1].done.isEmpty && s.data.active!.session.items[1].sets == 1, "删掉"); s.removeSet(0); check(s.data.active!.session.items[1].sets == 1, "至少一组")
    s.go(0); s.setRight(7); s.logSet(); s.go(1); s.edit { $0.session.items[1].sets = 2 }; s.logSet(); s.endRest(); s.logSet()
    // 练完改计划：俯卧撑没做，多了侧平举
    s.go(1); s.addToActive(["lateral"]); s.go(2); while !s.data.active!.session.items[2].full { s.logSet(); s.endRest() }; s.removeFromActive(3); let x = s.finish()!
    let d = s.drift(x); check(d != nil && d!.lines == ["俯卧撑换成了哑铃侧平举"] && d!.items.map(\.ex) == ["dbrow", "squat", "lateral"], "改计划 \(d as Any)"); s.keep(d!); check(s.drift(x) == nil && s.template(t.id)!.items.count == 3, "存进去就不问了")
    now += 86400 * 2; s.start(s.template(t.id)!); s.setRight(7); s.logSet(); s.endRest(); s.setRight(8); s.logSet(); let y = s.finish()!; check(s.weak("dbrow")?.side == 1 && s.weak("squat") == nil, "右边弱 \(s.weak("dbrow") as Any)"); check(s.drift(y) == nil, "没练完不算改计划")
    // 撑时间、换更难
    s.add(Template(id: "my-p", name: "撑", look: "pushup", items: [PlanItem(ex: "plank", sets: 2, reps: 60, rest: 30), PlanItem(ex: "airsquat", sets: 2, reps: 20, rest: 30)])); now += 86400; let p = s.data.templates.last!; s.start(p); for i in 0..<2 { s.go(i); for _ in 0..<2 { s.logSet(); s.endRest() } }; s.finish(); check(s.data.note["plank"] == "上次都撑满 60 秒，这次试试 65 秒", s.data.note["plank"] ?? "")
    now += 86400; s.start(p); check(s.data.active!.session.items[0].doing == 65 && s.data.active!.session.items[0].reps == 60, "多撑 5 秒"); check(s.harder(s.data.active!.session.items[0])?.id == "sideplank" && s.harder(s.data.active!.session.items[1])?.id == "bwlunge", "换更难的"); s.cancel()
    let again = Store(file: dir.appendingPathComponent("sides.json")); check(again.data.sessions.count == s.data.sessions.count && again.data.sessions[0].items[0].done[0].sides == [10, 8], "存得住")
}
// 1.11 改以前的、补忘了记的
do {
    let s = Store(file: dir.appendingPathComponent("past.json")); var now = wed; s.clock = { now }; s.change { $0.settings.warm = false; $0.settings.bar = 20 }
    s.add(Template(id: "my-b", name: "推", look: "push", items: [PlanItem(ex: "bench", sets: 3, reps: 8, rest: 90)])); let t = s.data.templates.last!
    for w in [40.0, 45, 42.5] { s.start(t); s.edit { $0.session.items[0].kg = w }; for _ in 0..<3 { now += 60; s.logSet(); s.endRest() }; s.finish(); now += 86400 * 3 }
    check(s.data.sessions.map(\.records) == [[], ["bench"], []], "纪录 \(s.data.sessions.map(\.records))"); check(s.kg("bench") == 45, "下次 \(s.kg("bench"))")
    var x = s.data.sessions[0]; for i in 0..<3 { x.items[0].done[i].kg = 50 }; s.keep(x); check(s.data.sessions.map(\.records) == [[], [], []] && s.kg("bench") == 45, "改了第一次，后面的纪录没了"); check(s.data.sessions.map(\.id).count == 3, "没有多出来")
    var z = s.data.sessions[2]; z.items[0].done[2].reps = 5; s.keep(z); check(s.kg("bench") == 42.5, "最近一次没做满，下次不加 \(s.kg("bench"))"); z.items[0].done[2].reps = 8; s.keep(z); check(s.kg("bench") == 45, "改回来")
    // 补记：夹在中间，重量按那天以前的
    let mid = s.data.sessions[1].end.addingTimeInterval(86400), b = s.blank(t, on: mid); check(b.items[0].done.count == 3 && b.items[0].kg == 45 && b.end < now && b.minutes >= 20, "填好 \(b.items[0].kg) \(b.minutes)"); s.keep(b); check(s.data.sessions[2].id == b.id && s.data.sessions.count == 4 && s.kg("bench") == 45, "插在中间，下次的重量不变")
    var e = b; e.items = []; s.keep(e); check(s.data.sessions.count == 4, "空的不存"); check(zip(s.data.sessions, s.data.sessions.dropFirst()).allSatisfy { $0.end <= $1.end }, "按时间排"); s.addRun(km: 3, minutes: 20, on: mid.addingTimeInterval(3600)); check(zip(s.data.sessions, s.data.sessions.dropFirst()).allSatisfy { $0.end <= $1.end }, "跑步也按时间插")
    s.removeSession(s.data.sessions[0].id); check(s.data.sessions[0].records.isEmpty, "删了重新算")
    // 会变的课表：改刚练完的那次
    let f = Store(file: dir.appendingPathComponent("pastflow.json")); f.clock = { now }; f.begin(days: 3, minutes: 45, place: .gym, level: 1); for _ in 0..<7 { if case .t(let l)? = f.todayPlan { f.start(l); while let i = f.data.active!.session.items.firstIndex(where: { !$0.full }) { f.go(i); f.skipWarm(); now += 50; f.logSet(work: true); f.endRest() }; f.finish(); break }; now += 86400; f.roll() }
    if var q = f.data.sessions.last { let id = q.items[0].ex, up = f.data.flow!.aim[id] ?? 0; for i in q.items[0].done.indices { q.items[0].done[i].reps = 4 }; f.keep(q); check((f.data.flow!.aim[id] ?? 0) <= up && f.data.sessions.last!.items[0].done[0].reps == 4, "课表跟着改过的算") } else { check(false, "没练") }
    // 写过的话
    s.change { $0.sessions[0].items[0].memo = "座椅第 4 格"; $0.memos = [Memo(at: now, text: "今天很顺")] }; check(s.said.count == 2 && s.said[0].text == "今天很顺" && s.said[1].from == "卧推" && s.said[1].session != nil, "手记放一起")
}
// 1.11 轮着练
do {
    let s = Store(file: dir.appendingPathComponent("turn.json")); var now = wed; s.clock = { now }; s.change { $0.settings.warm = false }
    s.startTurn(["push", "没有的", "pull", "legs"]); check(s.data.turn == ["push", "pull", "legs"] && s.todayPlan?.id == "push", "从第一个开始"); check(s.upcoming(3).map(\.p.id) == ["pull", "legs", "push"], "后面的 \(s.upcoming(3).map(\.p.id))")
    func train() { guard case .t(let t)? = s.todayPlan else { return }; s.start(t); s.logSet(); s.finish() }
    train(); check(s.todayPlan?.id == "push" && s.todayDone != nil && s.upcoming(2).map(\.p.id) == ["pull", "legs"], "今天练完了 \(s.upcoming(2).map(\.p.id))"); now += 86400 * 4; check(s.todayPlan?.id == "pull" && s.todayDone == nil, "隔几天都行"); s.skipTurn(); check(s.todayPlan?.id == "legs", "跳过"); train(); now += 86400; check(s.todayPlan?.id == "push", "转一圈"); check(s.plan(on: now.addingTimeInterval(86400)) == nil && s.trainingDays >= 1, "明天不排死")
    s.set("legs", on: now); check(s.todayPlan?.id == "legs", "单独改过听单独的"); let again = Store(file: dir.appendingPathComponent("turn.json")); check(again.data.turn == s.data.turn && again.data.turnAt == s.data.turnAt, "存得住"); s.stopTurn(); check(!s.turning, "停掉")
    s.begin(days: 4, minutes: 45, place: .gym, level: 1); let ids = s.data.templates.filter { Flow.isLesson($0.id) }.map(\.id); s.startTurn(ids); check(s.data.flow == nil && s.turning && s.data.turn!.count == 4 && s.turnNext() != nil && !s.data.turn!.contains { Flow.isLesson($0) }, "课表的课也能轮着练"); s.begin(days: 3, minutes: 45, place: .gym, level: 1); check(!s.turning, "排了课表就不轮了")
}
// 1.11 哑铃先加次数再加重；删错了放回去
do {
    let d = Catalog.map["dbpress"]!, lat = Catalog.map["lateral"]!
    check(d.gear == .dumbbell && d.step > 0, "哑铃推举是哑铃")
    let top = Engine.cap(d, 10, reps: 8); check(top != nil && top! > 8 && top! <= 12, "10 公斤先加次数 \(top ?? 0)")
    check(Engine.cap(d, 80, reps: 8) == nil, "很重的时候加一格不算多"); check(Engine.cap(sq, 20, reps: 8) == nil, "杠铃不用"); check(Engine.cap(d, 10, [5, 10], reps: 8) == nil, "没有更重的")
    var l = log("dbpress", 10, [8, 8, 8, 8]); var p = Engine.progress(l, d, fails: 0, bar: 20)!; check(p.kg == 10 && p.note.contains("多做 1 次"), "先多做一次 \(p.note)"); check(Engine.more(l, d, kg: 10, reps: 8) == 9, "下次 9 次"); check(Engine.more(l, d, kg: 12, reps: 8) == nil, "换了重量就从头")
    l = log("dbpress", 10, [9, 9, 10, 9]); check(Engine.more(l, d, kg: 10, reps: 8) == 10, "下次 10 次")
    l = log("dbpress", 10, [9, 8, 7, 7]); check(Engine.progress(l, d, fails: 0, bar: 20)!.fails == 1 && Engine.more(l, d, kg: 10, reps: 8) == nil, "没做满不加")
    l = log("dbpress", 10, Array(repeating: top!, count: 4)); p = Engine.progress(l, d, fails: 0, bar: 20)!; check(p.kg == 10 + d.step, "到顶加重 \(p)"); check(Engine.more(l, d, kg: 10, reps: 8) == nil, "到顶不再多做")
    l = log("dbpress", 10, [8, 8, 8, 8]); l.done[3].spare = 3; check(Engine.progress(l, d, fails: 0, bar: 20)!.kg == 10 + d.step, "还能多做三次就直接加重")
    check(Engine.more(log("dbpress", 10, [14, 14, 14, 14]), d, kg: 10, [5, 10], reps: 8) == 15, "没有更重的，一直加次数")
    // 从头练到加重：每次都做到打算的次数，迟早会加，次数回到 8
    let x = Store(file: dir.appendingPathComponent("rep.json")); var now = wed; x.clock = { now }; x.change { $0.settings.warm = false; $0.next["lateral"] = 5 }
    let id = x.data.templates.first { $0.items.contains { $0.ex == "lateral" } }!.id; var seen: [String] = []
    for _ in 0..<8 {
        x.start(x.template(id)!); let i = x.active!.session.items.firstIndex { $0.ex == "lateral" }!; x.go(i); seen.append("\(Engine.num(x.active!.session.items[i].kg))×\(x.active!.session.items[i].doing)")
        while !x.active!.session.items[i].full { x.logSet(work: true); x.endRest() }; x.finish(); now += 3 * 86400
    }
    check(Set(seen.map { $0.split(separator: "×")[0] }).count >= 2 && seen[0] == "5×12" && seen[1] == "5×13", "侧平举 \(seen)"); check(lat.step > 0 && x.data.sessions.count == 8, "练了 8 次"); print("侧平举先加次数再加重", seen)
    // 删一组、删一个动作，放回去和原来一样
    x.start(x.template(id)!); x.logSet(work: true); x.endRest(); let a = x.active!.session.items; x.removeSet(0); check(x.active!.session.items != a, "删了"); x.putBack(a[0], at: 0); check(x.active!.session.items == a && x.active!.index == 0, "放回去")
    x.go(2); x.removeFromActive(2); check(x.active!.session.items.count == a.count - 1, "去掉一个"); x.putBack(a[2], at: 2); check(x.active!.session.items == a && x.active!.index == 2, "动作放回去")
    x.go(a.count - 1); x.removeFromActive(a.count - 1); x.putBack(a[a.count - 1], at: a.count - 1); check(x.active!.session.items == a, "最后一个放回去"); x.change { $0.settings.alive = false }; check(Store(file: dir.appendingPathComponent("rep.json")).data.settings.alive == false, "不动也存得住")
}
// 1.11 练到哪里
do {
    let t = Catalog.templates.first { $0.id == "legs" }!, h = Engine.hits(t.items.map { ($0.ex, $0.sets) }) { Catalog.map[$0] }; check(h[.quad] == 1 && h[.glute] == 1 && h[.chest] == nil && (h[.calf] ?? 0) > 0.5, "臀腿练到哪里 \(h)")
    let p = Catalog.templates.first { $0.id == "push" }!, q = Engine.hits(p.items.map { ($0.ex, $0.sets) }) { Catalog.map[$0] }; check(q[.chest] == 1 && q[.triceps] != nil && q[.quad] == nil, "胸肩三头 \(q)"); check(Engine.hits([], { Catalog.map[$0] }).isEmpty && Engine.hits([("没有这个", 3)], { Catalog.map[$0] }).isEmpty, "空的"); check(h.values.allSatisfy { $0 > 0.3 && $0 <= 1 }, "深浅")
}
// 1.11 体重
do {
    let s = Store(file: nil); let now = wed; s.clock = { now }; s.change { $0.body = BodyInfo(male: true, cm: 175, kg: 70, age: 20, move: 1, aim: 0) }
    for (k, w) in [(21, 71.0), (14, 70.6), (7, 70.4), (0, 70.0)] { s.weigh(w, on: now.addingTimeInterval(Double(-k) * 86400)) }
    check(s.odd(7, on: now) != nil && s.odd(68, on: now) == nil && s.odd(90, on: now.addingTimeInterval(86400)) == 70, "写错会问"); check(abs(s.pace! + 0.32) < 0.03, "一周 \(s.pace!)"); s.aim(40); check(s.data.goalKg == 57, "不能太低 \(s.data.goalKg!)"); s.aim(68); check(s.goalWords == "离 68 公斤还差 2，最近一周少 0.32，照这样大约还要 7 周", s.goalWords ?? ""); s.aim(75); check(s.goalWords!.hasSuffix("少 0.32"), "方向反了不算几周"); s.aim(70.1); check(s.goalWords == "到目标了，保持就好", "到了"); s.aim(nil); check(s.goalWords == nil, "不设")
    s.weigh(68, on: now); s.aim(60); check(s.goalWords!.contains("掉得有点快"), s.goalWords!); check(s.moved == 0, "这周没动"); s.addRun(km: 2, minutes: 15, on: now); check(s.moved == 1, "动了一天")
}
// 存坏了也不丢
try! Data("坏的".utf8).write(to: f); let b = Store(file: f); check(b.broken && b.data.sessions.isEmpty, "坏文件"); check((try! FileManager.default.contentsOfDirectory(atPath: dir.path)).contains { $0.hasPrefix("读不出来") }, "留一份")
check(b.restore(s.export()) && b.data.sessions.count == s.data.sessions.count, "导入"); check(!b.restore(Data("x".utf8)), "乱导入")
// 2.3：点错了都能退回来
do {
    var now = day(2026, 12, 28, 18); let s = Store(file: nil); s.clock = { now }; s.change { $0.settings.warm = false }; s.start(s.template("legs")!)
    let k = s.active!.index; s.setPlan(0) { $0.kg = 60; $0.reps = 8 }; s.logSet(); now += 60; s.endRest(); s.setPlan(1) { $0.kg = 70; $0.reps = 6 }; s.logSet(); now += 5
    let two = s.active!; check(two.session.items[k].done.map(\.kg) == [60, 70], "先做两组")
    s.undoable("取消") { s.untick(1) }; var l = s.active!.session.items[k]
    check(l.done.map(\.kg) == [60] && l.kg == 70 && l.doing == 6 && s.active!.restUntil == nil, "取消最后一组，数字还在，不歇了"); s.logSet(); check(s.active!.session.items[k].done.map(\.kg) == [60, 70] && s.active!.session.items[k].done[1].reps == 6, "再勾上一样")
    s.change { $0.active = two }; s.untick(0); l = s.active!.session.items[k]; check(l.done.map(\.kg) == [70] && l.kg == 60 && l.doing == 8 && s.active!.restUntil == two.restUntil, "取消中间一组，接着歇"); check(l.sets == two.session.items[k].sets, "组数不变")
    s.change { $0.active = two }; s.undoable("不歇了") { s.afterRest() }; check(s.active!.restUntil == nil, "不歇了"); check(Undo.shared.undo() && s.active == two, "撤回，接着歇")
    s.undoable("不歇了") { s.afterRest() }; s.setPlan(2) { $0.reps = 3 }; check(!Undo.shared.undo() && s.active!.restUntil == nil, "后来又改了，就不撤")
    s.change { $0.active = two }; s.undoable("不要了") { s.cancel() }; check(s.active == nil && Undo.shared.undo() && s.active == two, "不要了也能撤")
    let b = s.data; let f = s.finish()!; check(s.active == nil && s.data.sessions.count == 1 && b.active!.session.id == f.id, "收工"); s.setEffort(f.id, 3); s.unfinish(b); check(s.data.sessions.isEmpty && s.active!.session.items == two.session.items && s.data.next == b.next, "点错了接着练")
    for i in s.active!.session.items.indices { s.go(i); while !s.active!.session.items[i].full { now += 60; s.logSet(); s.endRest() } }
    let full = s.data, n = s.active!.session.setCount; s.finish(); s.unfinish(full); check(s.active!.session.setCount == n - 1, "最后一组误点，勾也拿掉")
    s.finish(); let id = s.data.sessions[0].id; s.undoableAll("删") { s.removeSession(id) }; check(s.data.sessions.isEmpty && Undo.shared.undo() && s.data.sessions.count == 1, "删记录能撤")
    s.change { $0.settings.warm = true }; s.start(s.template("legs")!); s.edit { $0.session.items[0].warm = [SetPlan(kg: 20, reps: 5)] }; s.logSet(); check(s.active!.session.items[0].warmNow == nil, "热完"); s.unwarm(); check(s.active!.session.items[0].warmNow != nil && s.active!.restUntil == nil, "热身退回来")
    print("撤回：过了")
}
// 2.3：每个动作的「…」
do {
    var now = day(2026, 12, 28, 18); let s = Store(file: nil); s.clock = { now }; s.change { $0.settings.warm = false }; s.start(s.template("legs")!)
    func l(_ i: Int) -> ExLog { s.active!.session.items[i] }; let ids = s.active!.session.items.map(\.ex)
    s.setPlan(0) { $0.kg = 60; $0.reps = 8 }; s.setPlan(2) { $0.kg = 80; $0.reps = 5 }; s.syncSets(0, SetPlan(kg: 60, reps: 8)); check((0..<4).allSatisfy { l(0).plan($0) == SetPlan(kg: 60, reps: 8) }, "同步全部组")
    let k1 = l(1).kg; s.syncAll(0, reps: 7); check(l(1).doing == 7 && l(1).kg == k1 && l(0).doing == 7, "次数同步，重量不动")
    s.climb(0, add: 5); check((0..<4).map { l(0).plan($0).kg } == [60, 65, 70, 75], "每组加 5"); s.climb(0, add: 10, percent: true); check((0..<4).map { l(0).plan($0).kg } == [60, 65, 72.5, 80], "每组加 10% \((0..<4).map { l(0).plan($0).kg })")
    s.move(from: 0, to: 3); check(s.active!.session.items.map(\.ex).prefix(3) == [ids[1], ids[2], ids[0]] && s.active!.index == 2, "排序，正在做的还是它"); s.move(from: 2, to: 0); check(s.active!.session.items.map(\.ex) == ids && s.active!.index == 0, "排回来")
    s.pair(0, 4); check(l(1).ex == ids[4] && l(0).link == true && l(1).link == nil && Store.group(s.active!.session.items, 0) == 0...1, "超级组"); s.move(from: 1, to: 5); check(l(0).link == nil, "拖开就不连了"); s.pair(0, 4); s.unpair(0); check(l(0).link == nil && s.active!.session.items.count == ids.count, "拆开")
    s.cut(3); check(s.active!.session.items.count == ids.count - 1 && s.active!.index == 0, "去掉别的")
    // 递减：最后一组做完自己开始，减两次
    s.syncSets(0, SetPlan(kg: 60, reps: 8)); s.setFall(0, Fall(cut: 20, times: 2)); for _ in 0..<3 { s.logSet(); check(s.active!.drop == nil && s.active!.restUntil != nil, "前面照样歇"); now += 60; s.endRest() }
    s.logSet(); check(s.active!.drop?.kg == 47.5 && s.active!.restUntil == nil, "减到 \(s.active!.drop?.kg ?? 0)"); s.logDrop(); check(s.active!.drop?.kg == 37.5, "再减"); s.logDrop(); check(s.active!.drop == nil && s.active!.restUntil != nil && l(0).done[3].drops?.count == 2, "减完歇")
    // 按时间记：不混进次数的记录
    s.go(1); let id = l(1).ex; check(s.canTime(1), "能换"); s.setTimed(1, true); check(l(1).doing == 30 && s.ex(l(1))!.seconds && !s.ex(id)!.seconds, "按秒"); s.setPlan(0) { $0.reps = 45 }; s.logSet(); check(!s.canTime(1), "做过就不能换"); s.setTail(Tail(kind: .run)); now += 60
    let nx = s.data.next[id]; let f = s.finish()!; check(f.items.contains { $0.ex == id && $0.timed == true } && s.last(id) == nil && s.lastTimed(id)?.done[0].reps == 45 && Engine.best(id, in: s.data.sessions) == nil && s.data.next[id] == nx && !f.records.contains(id), "秒数单独放")
    now += 86400 * 3; s.start(s.template("legs")!); s.likeLast(0); check(l(0).sets == 4 && l(0).kg == 60 && l(0).doing == 8, "沿用上次")
    // 磅
    s.setPound("squat", true); check(s.shown(60, "squat") == "132.5" && s.unit("squat") == "磅" && s.shown(60, "rdl") == "60", "60 公斤是 132.5 磅"); let e = s.ex("squat")!; var w = s.typed(135, "squat"); w = s.nudge(w, e, up: true); check(s.shown(w, "squat") == "140", "加 5 磅"); w = s.nudge(w, e, up: false); check(s.shown(w, "squat") == "135", "减 5 磅")
    let d = try! JSONDecoder().decode(ExLog.self, from: JSONEncoder().encode(l(0))); check(d == l(0), "存得下")
    print("动作菜单：过了")
}
// 2.5：连 AI
do {
    var now = day(2026, 12, 29, 20); let s = Store(file: nil); s.clock = { now }
    func todo(_ kind: String, _ body: String, _ id: UUID = UUID(), app: String = "doubao") -> AITodo { try! JSONDecoder().decode(AITodo.self, from: Data("{\"id\":\"\(id.uuidString)\",\"app\":\"\(app)\",\"kind\":\"\(kind)\",\"body\":\(body),\"at\":\(now.timeIntervalSince1970)}".utf8)) }
    let a = UUID(); let w = todo("workout", #"{"date":"2026-12-29","name":"胸","minutes":45,"effort":3,"items":[{"move":"bench","sets":[[60,8],[60,8],[62.5,6]]}]}"#, a)
    let k0 = s.data.next["bench"]
    check(s.aiDo(w).first?.ok == true && s.data.sessions.count == 1 && s.data.sessions[0].id == a && s.data.sessions[0].items[0].done.count == 3 && s.data.sessions[0].minutes == 45, "记一次")
    check(s.aiDo(w).first?.ok == true && s.data.sessions.count == 1, "再来一遍不会记两次")
    check(s.data.aiLog.first?.canUndo == true, "能撤")
    var j = s.aiSnap(); check(JSONSerialization.isValidJSONObject(j), "能变成 JSON"); let tr = j["train"] as! [String: Any]; check(((tr["sessions"] as! [[String: Any]])[0]["by"] as? String) == "豆包", "知道是谁记的"); check(j["body"] == nil, "身体默认不给")
    check(s.aiUndo(a.uuidString) && s.data.sessions.isEmpty && s.data.next["bench"] == k0 && s.data.aiLog[0].undone == true && !s.aiUndo(a.uuidString), "撤回")
    // 改过以后不能撤
    let b = UUID(); s.aiDo(todo("workout", #"{"date":"2026-12-28","name":"胸","minutes":30,"items":[{"move":"bench","sets":[[60,8]]}]}"#, b)); let e = UUID()
    check(s.aiDo(todo("edit_workout", "{\"target\":\"\(b.uuidString)\",\"date\":\"2026-12-28\",\"name\":\"胸\",\"minutes\":30,\"items\":[{\"move\":\"bench\",\"sets\":[[65,8]]}]}", e)).first?.ok == true && s.data.sessions[0].items[0].done[0].kg == 65 && s.data.sessions.count == 1, "改一次")
    check(!s.aiUndo(b.uuidString), "后来改过，前面那次撤不了"); check(s.aiUndo(e.uuidString) && s.data.sessions[0].items[0].done[0].kg == 60, "改的撤了"); check(s.aiUndo(b.uuidString) && s.data.sessions.isEmpty, "再撤前面那次")
    // 体重
    s.weigh(66); let c = UUID(); check(s.aiDo(todo("weight", #"{"date":"2026-12-29","kg":65.2}"#, c)).first?.ok == true && s.data.weighs.count == 1 && s.data.weighs[0].kg == 65.2 && s.data.weighs[0].id == c, "记体重"); check(s.aiUndo(c.uuidString) && s.data.weighs.count == 1 && s.data.weighs[0].kg == 66, "撤了回到原来的")
    // 健康来的不给
    s.weigh(70, on: now.addingTimeInterval(-86400 * 3), from: "健康"); s.change { $0.settings.aiBody = true; $0.health[Store.key(now)] = ["steps": 9999, "sleep": 7] }; s.setLog { $0.mood = 4; $0.bed = 1380; $0.wake = 420 }
    j = s.aiSnap(); let bd = j["body"] as! [String: Any]; check((bd["weights"] as! [Any]).count == 1 && (bd["sleep"] as! [Any]).count == 1 && (bd["mood"] as! [Any]).count == 1, "只给自己记的"); let txt = String(data: try! JSONSerialization.data(withJSONObject: j), encoding: .utf8)!; check(!txt.contains("9999"), "步数没出去")
    s.change { $0.settings.aiRead = false }; check(s.aiSnap()["train"] == nil, "关了就不给训练")
    // 模板、排日子、删
    let t = UUID(); check(s.aiDo(todo("template", #"{"id":"aip-x1","name":"上肢","items":[{"move":"bench","sets":4,"reps":8,"rest":120,"kg":55},{"move":"row","sets":3,"reps":10,"rest":90}]}"#, t)).first?.ok == true && s.template("aip-x1")?.items.count == 2 && s.data.next["bench"] == 55, "加一套")
    let d = UUID(); check(s.aiDo(todo("days", #"{"days":{"2026-12-30":"aip-x1","2026-12-31":"rest"}}"#, d)).first?.ok == true && s.plan(on: day(2026, 12, 30))?.id == "aip-x1" && s.plan(on: day(2026, 12, 31)) == nil, "排日子")
    check(s.aiDo(todo("delete", #"{"type":"template","target":"legs"}"#)).first?.ok == false && s.template("legs") != nil, "不是它写的不能删")
    let x = UUID(); check(s.aiDo(todo("delete", #"{"type":"template","target":"aip-x1"}"#, x)).first?.ok == true && s.template("aip-x1") == nil && s.data.dates["2026-12-30"] == nil, "删它自己的"); check(s.aiUndo(x.uuidString) && s.template("aip-x1") != nil && s.data.dates["2026-12-30"] == "aip-x1", "删了也能撤")
    let u = UUID(); let r = s.aiDo(todo("undo", "{\"target\":\"\(d.uuidString)\"}", u)); check(r.count == 2 && r[1].undone == true && s.data.dates["2026-12-31"] == nil, "AI 说撤也能撤")
    // 设置
    let g = UUID(); let old = s.data.settings.warm; check(s.aiDo(todo("setting", "{\"key\":\"warm\",\"value\":\(!old)}", g)).first?.ok == true && s.data.settings.warm == !old && s.aiUndo(g.uuidString) && s.data.settings.warm == old, "设置"); check(s.aiDo(todo("setting", #"{"key":"forget","value":45}"#)).first?.ok == true && s.data.settings.forget == 45, "数字的设置")
    s.change { $0.body = BodyInfo(male: true, cm: 170, kg: 65, age: 20) }; let gl = UUID(); check(s.aiDo(todo("setting", #"{"key":"goal","value":620}"#, gl)).first?.ok == true && s.data.goalKg == 62 && s.aiUndo(gl.uuidString) && s.data.goalKg == nil, "目标体重"); check(s.aiDo(todo("setting", #"{"key":"goal","value":450}"#)).first?.ok == false && s.data.goalKg == nil, "太低不给设")
    let hh = UUID(); check(s.aiDo(todo("workout", #"{"date":"2026-12-27","start":"18:30","name":"腿","minutes":40,"items":[{"move":"squat","sets":[[60,8]]}]}"#, hh)).first?.ok == true && s.data.sessions.first { $0.id == hh }.map { Engine.cal.component(.hour, from: $0.start) == 18 && Engine.cal.component(.hour, from: $0.end) == 19 } == true, "几点练的"); check(s.aiDo(todo("workout", #"{"date":"2026-12-29","start":"23:30","name":"腿","minutes":40,"items":[{"move":"squat","sets":[[60,8]]}]}"#)).first?.ok == false, "还没到的时间")
    s.change { $0.sessions.removeAll { $0.id == hh } }
    // 开关关了、不认识的
    s.change { $0.settings.aiNote = false }; check(s.aiDo(todo("workout", #"{"date":"2026-12-29","name":"胸","items":[{"move":"bench","sets":[[60,8]]}]}"#)).first?.ok == false && s.data.sessions.isEmpty, "关了就不记"); s.change { $0.settings.aiNote = true }
    check(s.aiDo(todo("workout", #"{"date":"2026-12-29","name":"胸","items":[{"move":"nope","sets":[[60,8]]}]}"#)).first?.ok == false && s.aiDo(todo("fly", "{}")).first?.ok == false, "乱来的不做")
    s.aiHeard([AIEvent(app: .doubao, at: now, what: "看了训练记录"), AIEvent(app: .doubao, at: now, what: "加了一套训练：上肢", wrote: true, act: t.uuidString)]); check(s.data.aiLog.filter { $0.act == t.uuidString }.count == 1 && s.data.aiLog.first { $0.act == t.uuidString }?.what == "加了一套训练：上肢" && s.data.aiLog.first { $0.act == t.uuidString }?.canUndo == true, "记录对得上")
    now += 86400 * 40; s.aiHeard([AIEvent(app: .claude, at: now, what: "看了计划")]); check(s.data.aiLog.allSatisfy { !$0.canUndo }, "一个月后不留")
    let back = try! JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(s.data)); check(back.aiLog == s.data.aiLog && back.settings.aiBody, "存得下")
    if let f = ProcessInfo.processInfo.environment["SG_SNAP"] {      // 给服务器的测试用：真的一份
        let z = Store(file: nil); z.clock = { day(2026, 12, 29, 20) }; z.change { $0.settings.aiBody = true }; z.weigh(65); z.start(z.template("legs")!); for _ in 0..<4 { z.logSet() }; _ = z.finish()
        try! JSONSerialization.data(withJSONObject: z.aiSnap()).write(to: URL(fileURLWithPath: f))
    }
    print("连 AI：过了")
}
// 2.6：固定器械、龙门架、找发力感
do {
    check(Catalog.all.count == 103 && Catalog.more.count == 48 && Set(Catalog.after.values.flatMap { $0 }) == Set(Catalog.more.map(\.id)), "103 个动作，新的 48 个都排进去了")
    check(Catalog.all.filter { $0.shelf == .machine }.count == 34 && Catalog.all.filter { $0.shelf == .cable }.count == 22, "固定器械 34 个、龙门架 22 个")
    let gs = FeelGuide.read((try? Data(contentsOf: URL(fileURLWithPath: "Resources/feel.json"))) ?? Data()); check(Set(gs.keys) == Set(Catalog.all.map(\.id)), "每个动作都写了找发力感")
    check(gs.values.allSatisfy { $0.set.count == 3 && $0.ask.count == 3 && $0.wrongs.count == 3 && !$0.empty.isEmpty && !$0.hold.isEmpty && !$0.long.isEmpty && !$0.work.isEmpty && !$0.peak.isEmpty && (0...1).contains($0.x) }, "七步都有字")
    if let b = FigBook((try? Data(contentsOf: URL(fileURLWithPath: "Resources/fig.bin"))) ?? Data()) {
        for (id, g) in gs { guard let m = b.moves[id], !m.loop else { continue }; let x = m.at(g.stop(m)), want: Float = m.downFirst ? 1 - m.start : g.x; check(abs(x - want) < 0.03, "\(id) 停的地方 \(x)") }
    }
    for p in Place.allCases where p != .gym { check(Catalog.more.allSatisfy { !p.has($0) }, "\(p.rawValue) 做不了器械") }
    for (w, id) in [("蝴蝶机 4x12", "pecdeck"), ("哈克深蹲 4x8", "hacksquat"), ("绳索侧平举 3x15", "cablelat"), ("史密斯卧推 4x10", "smithbench"), ("高位下拉 4x12", "pulldown"), ("腿弯举 3x12", "legcurl"), ("俯卧腿弯举 3x12", "pronecurl"), ("辅助引体向上 3x8", "assistpull"), ("引体向上 3x8", "pullup"), ("杠铃卧推 5x5", "bench"), ("侧平举 3x12", "lateral"), ("器械侧平举 3x12", "latraisem"), ("龙门架侧平举 3x12", "cablelat")] { check(PlanText.find(w, Catalog.all)?.id == id, "\(w) → \(PlanText.find(w, Catalog.all)?.id ?? "没有")") }
    func lt(_ id: String, _ k: Double) -> String { FeelGuide.light(Catalog.map[id]!, kg: k, bar: 20, nil) }
    check(lt("squat", 30).hasPrefix("用空杆") && lt("squat", 100).contains("50 公斤") && lt("pecdeck", 40).contains("20 公斤") && lt("assistpull", 0).contains("多放两片") && lt("pushup", 0).contains("不加重量"), "试的时候用多重")
    let s = Store(file: nil); s.change { $0.felt["bench"] = Date(timeIntervalSince1970: 1_800_000_000) }; let d = try! JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(s.data)); check(d.felt == s.data.felt, "找到过的日子存得下")
    print("2.6：过了")
}
print("对 \(good) 个，不对 \(bad) 个"); exit(bad == 0 ? 0 : 1)

