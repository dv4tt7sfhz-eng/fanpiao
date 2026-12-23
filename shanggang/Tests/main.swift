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
var r = s.recovery; check(r[.leg]!.days == 3 && r[.glute]!.days == 3, "腿歇 3 天 \(r[.leg]!)"); check(r[.chest]!.days == 0, "胸没练"); check(s.fit.t?.id != "legs", "今天不再练腿")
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
let old = Store(file: URL(fileURLWithPath: CommandLine.arguments[1])); check(!old.broken, "1.0.0 的数据读得出来"); check(old.data.sessions.count == 13 && old.active?.session.items[0].done.count == 1 && old.data.avoid == .knee && old.data.custom.count == 1 && old.data.settings.aiModel == "x" && old.data.settings.voice && old.data.next["squat"] == 60, "老数据一样都不少 \(old.data.sessions.count)")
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
check(fi.map(\.ex) == ["squat", "rdl", "hipthrust", "lateral", "plank", "dbbench", "pullup"], "认动作"); check(fi[0].sets == 4 && fi[0].reps == 8 && fi[0].kg == 60, "深蹲"); check(fi[1].sets == 4 && fi[1].reps == 10 && fi[1].kg == 50, "硬拉"); check(fi[2].sets == 4 && fi[2].reps == 10, "次在前"); check(fi[3].sets == 3 && fi[3].reps == 12, "全角"); check(fi[4].sets == 3 && fi[4].reps == 45, "秒"); check(fi[5].sets == 3 && fi[5].reps == 12, "12x3"); check(le == ["龙门架夹胸 4x12"], "不认识的留下 \(le)")
// 分享口令来回一趟
let cu = Exercise(id: "my-1", name: "壶铃摇摆", part: .leg, what: "臀", main: [.glute], gear: .dumbbell, photo: "db", start: 5, step: 1, custom: true)
let st = Template(id: "a", name: "我的腿", look: "legs", items: [PlanItem(ex: "squat", sets: 5, reps: 5, rest: 120), PlanItem(ex: "my-1", sets: 3, reps: 15, rest: 60)])
let code = ShareCode.make(st) { $0 == "my-1" ? cu : Catalog.map[$0] }; print(code); let back = ShareCode.read("哥们看这个\n" + code + "\n不错吧")!; check(back.t.name == "我的腿" && back.t.items.map(\.ex) == ["squat", "my-1"] && back.t.items[0].rest == 120 && back.custom.first?.name == "壶铃摇摆", "口令"); check(ShareCode.read("SG1-乱写") == nil && ShareCode.read("SG1-abcd") == nil && ShareCode.read("") == nil, "乱口令")
let nid = p.add(back.t, custom: back.custom); check(p.template(nid)?.items.count == 2 && p.ex("my-1") != nil && p.items(p.template(nid)!).count == 2, "加进来")
let one1 = try! AIPlan.readOne(#"{"name":"练肩","items":[{"id":"dbpress","sets":4,"reps":10},{"id":"lateral","sets":3,"reps":15},{"id":"xx","sets":1,"reps":1}]}"#, avoid: nil, all: Catalog.all); check(one1.items.count == 2 && one1.name == "练肩", "AI 一套"); let one2 = try! AIPlan.readOne("好的，给你：\n深蹲 4x8\n臀推 3x12\n", avoid: nil, all: Catalog.all); check(one2.items.count == 2 && one2.look == "legs", "AI 回普通字也行")
// ===== 1.2：吃喝 =====
let foods = Eat.load(try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8)); check(foods.count > 1700 && Set(foods.map(\.id)).count == foods.count, "食物 \(foods.count)")
check(foods.allSatisfy { $0.k >= 0 && $0.k <= 1000 && $0.p >= 0 && !$0.name.isEmpty }, "数值")
func hr(_ s: String) -> [String] { let r = Eat.hear(s, foods); return r.found.map { "\($0.food.name)\(Engine.num($0.n))" } + r.left.map { "?" + $0 } }
for (s, w) in [("中午吃了一碗米饭，两个鸡蛋和200克鸡胸肉，喝了一杯拿铁", ["米饭1", "鸡蛋2", "鸡胸肉2", "拿铁1"]), ("早上两个包子一杯豆浆", ["肉包子2", "无糖豆浆1"]), ("半碗米饭、一根香蕉、500毫升水", ["米饭0.5", "香蕉1", "水2"]), ("黄焖鸡", ["黄焖鸡米饭1"]), ("三个半鸡蛋", ["鸡蛋3.5"]), ("一杯美式，西红柿两个", ["美式咖啡1", "番茄2"]), ("今天吃了火星石头", ["?今天吃了火星石头"]), ("十二个饺子", ["速冻水饺1.2"]), ("一份盖浇饭加一瓶可乐", ["盖浇饭1", "可乐1"]), ("鸡腿两个米饭一碗", ["鸡腿2", "米饭1"])] { let r = hr(s); print(s, "→", r); if !w.isEmpty { check(r == w, "听懂：\(s) \(r)") } }
check(Eat.hear("晚上吃了一个苹果", foods).found.first?.meal == .night, "哪一顿")
let rice = Eat.find("米饭", foods)!; check(rice.id == "rice" && Eat.make(rice, 2, at: wed).k == 348, "两碗米饭"); let lib = foods.first { $0.id == "L3" }!; check(Eat.make(lib, 50, at: wed).k == lib.k / 2, "按克")
let lab = Eat.label("营养成分表\n项目 每100克(g) NRV%\n能量 1580千焦(kJ) 19%\n蛋白质 7.5克(g) 13%\n脂肪 12.0克(g) 20%\n碳水化合物 58.6克(g) 20%\n钠 320毫克(mg) 16%")!; check(abs(lab.k - 377.6) < 0.5 && lab.p == 7.5 && lab.f == 12 && lab.c == 58.6 && lab.na == 320 && lab.basis == "每 100 克" && !Eat.odd(lab), "成分表 \(lab)")
let lab2 = Eat.label("每份(30g)\n热量 120kcal\n蛋白质 23g\n碳水化合物 3g\n脂肪 1.5g")!; check(lab2.k == 120 && lab2.basis.contains("30") , "每份 \(lab2)"); check(Eat.label("随便的字 123") == nil, "不是成分表")
let g1 = Eat.goals(BodyInfo(male: true, cm: 175, kg: 70, age: 20, move: 1, aim: -1), keep: Goals()); print("目标", g1.g.k!, g1.g.p, g1.g.c, g1.g.f, g1.g.ml); check(g1.g.k! > 1700 && g1.g.k! < 2500 && g1.note == nil, "减脂不会太低"); check(abs(g1.g.p * 4 + g1.g.c * 4 + g1.g.f * 9 - g1.g.k!) < 12, "三样加起来对得上")
check(Eat.goals(BodyInfo(male: false, cm: 165, kg: 47, age: 20, move: 1, aim: -1), keep: Goals()).note != nil, "偏瘦不减"); check(Eat.goals(BodyInfo(male: true, cm: 170, kg: 80, age: 16, move: 1, aim: -1), keep: Goals()).note != nil, "没满 18 不减")
for m in [true, false] { for kg in stride(from: 40.0, through: 120, by: 10) { let x = Eat.goals(BodyInfo(male: m, cm: 165, kg: kg, age: 20, move: 0, aim: -1), keep: Goals()).g; check(x.k! >= 10 * kg + 6.25 * 165 - 100 + (m ? 5 : -161) - 6, "不低于基础代谢 \(kg)") } }
now = day(2026, 12, 23, 16); let e = Store(file: nil); e.clock = { now }; e.drink(250); e.drink(250); check(e.sum(e.todayEats).ml == 500, "喝水"); e.drink(-250); check(e.sum(e.todayEats).ml == 250, "减一杯"); e.drink(-250); e.drink(-250); check(e.todayEats.isEmpty, "减到没有")
e.eat([Eat.make(foods.first { $0.name == "美式咖啡" }!, 1, at: day(2026, 12, 23, 13))]); let left = Eat.caffeine(e.data.eats, at: day(2026, 12, 23, 18)); check(abs(left - 75) < 0.1, "五小时少一半 \(left)"); check(e.caffeineAtBed < 40 && e.caffeineAtBed > 30, "睡觉时 \(e.caffeineAtBed)")
let sp = Supp(id: "a", name: "肌酸", dose: "5 克"); e.take(sp); check(e.took(sp) != nil, "吃了补剂"); e.take(sp); check(e.took(sp) == nil, "再点取消")
e.eat([Eat.make(rice, 1, at: now), Eat.make(rice, 2, at: now)]); check(e.recent(often: true).map(\.name) == ["米饭"] && e.recent(often: false).count == 2, "常吃"); check(e.again(e.recent(often: true)[0]).id != e.recent(often: true)[0].id, "再记一次")
let ai = Eat.readAI("好的 {\"items\":[{\"name\":\"红烧肉\",\"grams\":150,\"k\":600,\"p\":15,\"c\":8,\"f\":56},{\"name\":\"米饭\",\"k\":99999}]}", at: now)!; check(ai.count == 2 && ai[0].k == 600 && ai[1].k == 3000, "AI 认菜"); check(Eat.readAI("不知道", at: now) == nil, "AI 乱回")
Store.demoFoods = foods; let dm = Store.demo(now: day(2026, 12, 23, 18)); print("示例今天", dm.sum(dm.todayEats)); print(dm.coach.prefix(4).joined(separator: "\n")); check(!dm.coach.isEmpty && !Store(file: nil).coach.isEmpty, "便签")
check(old.data.eats.isEmpty && old.data.widgets == AppData.allWidgets, "老数据没有吃喝也行")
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
let al = Store(file: nil); al.clock = { now }; check(al.alerts.isEmpty, "没开"); al.change { $0.remind = Remind(train: 17 * 60, water: true, supp: 480, weigh: 450, bed: true); $0.goals.sleep = 20 }
let as1 = al.alerts; check(as1.count < 64 && !as1.contains { $0.id == "train-0" } && !as1.contains { $0.id == "supp" } && as1.first { $0.id == "bed" }!.minute == 1430, "提醒 \(as1.count)"); check(as1.filter { $0.id.hasPrefix("train") }.allSatisfy { $0.date! > now && al.plan(on: $0.date!) != nil }, "只在练的日子")
let dh = Store.demo(now: day(2026, 12, 23, 18)); print(dh.highs.map { "\($0.title) \($0.value)，\($0.text)" }.joined(separator: "\n")); print(dh.weighWords, Vital.words(Vital.load(dh.data.sessions, now: day(2026, 12, 23, 18)))); check(dh.highs.count >= 7, "亮点")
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
// 撤回一组
let un = Store(file: nil); un.clock = { now }; un.start(un.template("legs")!); check(!un.undoSet(), "没做过没得撤"); un.logSet(); now += 60; un.endRest(); un.go(1); un.logSet(); check(un.undoSet() && un.active!.index == 1 && un.active!.session.items[1].done.isEmpty && un.active!.restUntil == nil, "撤回最后那组"); check(un.undoSet() && un.active!.index == 0 && un.active!.session.setCount == 0, "再撤一组")
var called = 0; un.changed = { called += 1 }; un.drink(250); check(called == 1, "改了会通知")
// 小组件过了零点
var sn = Snap(); sn.at = day(2026, 12, 23, 22); sn.ml = 900; sn.p = 50; sn.done = "臀腿"; sn.streak = 4; sn.week = [true, true, true, false, false, false, false]; sn.days = (0..<7).map { .init(key: Snap.key(day(2026, 12, 23 + $0)), name: "第\($0)天", line: "", look: "legs") }
check(sn.on(day(2026, 12, 23, 23)) == sn, "同一天不变"); let s1 = sn.on(day(2026, 12, 24, 1)); check(s1.ml == 0 && s1.done == nil && s1.streak == 4 && s1.week[2] && s1.day(day(2026, 12, 24, 1))?.name == "第1天", "第二天"); check(sn.on(day(2026, 12, 28)).week.allSatisfy { !$0 } && sn.on(day(2026, 12, 28)).streak == 0, "下周一"); check(!sn.on(day(2027, 1, 20)).week.contains(true) && sn.day(day(2027, 1, 20)) == nil, "很久没开")
let wd = WristData(snap: sn, lifts: [.init(id: "squat", name: "深蹲", sets: 4, reps: 8, kg: 60, done: 4)], train: true); check(try! JSONDecoder().decode(WristData.self, from: JSONEncoder().encode(wd)) == wd && wd.lifts[0].full, "手表数据")
// 存坏了也不丢
try! Data("坏的".utf8).write(to: f); let b = Store(file: f); check(b.broken && b.data.sessions.isEmpty, "坏文件"); check((try! FileManager.default.contentsOfDirectory(atPath: dir.path)).contains { $0.hasPrefix("读不出来") }, "留一份")
check(b.restore(s.export()) && b.data.sessions.count == s.data.sessions.count, "导入"); check(!b.restore(Data("x".utf8)), "乱导入")
print("对 \(good) 个，不对 \(bad) 个"); exit(bad == 0 ? 0 : 1)
