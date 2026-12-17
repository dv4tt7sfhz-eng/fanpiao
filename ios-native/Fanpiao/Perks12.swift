import SwiftUI
import UserNotifications

// MARK: - 6.17 每型专属功能 · 第十二批（每型再加 1 个；从「MBTI 方案」每型 30 项里挑、和前十一批不重复，都只在手机上算）
//
// ISTJ 准时提醒       ISFJ 剩饭不浪费     ESTJ 食堂菜打分     ESFJ 社团聚餐怎么点
// ISTP 常吃组合       ISFP 看天吃饭       ESTP 再来一顿       ESFP 吃播版菜单
// INTJ 食物库筛选     INFJ 一个人安静吃   ENTJ 运动员式吃法   ENFJ 合买
// INTP 熬夜后怎么吃   INFP 心情和胃口     ENTP 混搭一天       ENFP 自由周
// 共用的小零件在 Perks8.swift。

extension Perk {
    static let meta12: [Perk: PerkMeta6] = [
        .exactRemind: .init(owner: "ISTJ", name: "准时提醒", sub: "每天同一分钟提醒吃饭，不跟着饭点浮动", icon: "clock", glyph: "准"),
        .leftover: .init(owner: "ISFJ", name: "剩饭不浪费", sub: "吃不完的记下来，明天先吃它，告诉你怎么放", icon: "takeoutbag.and.cup.and.straw", glyph: "剩"),
        .dishScore: .init(owner: "ESTJ", name: "食堂菜打分", sub: "吃过的菜打个分，好吃的排前面", icon: "star.circle", glyph: "分"),
        .clubFeast: .init(owner: "ESFJ", name: "社团聚餐怎么点", sub: "几个人点几个菜、荤素怎么配、自己怎么夹", icon: "person.3", glyph: "团"),
        .combos: .init(owner: "ISTP", name: "常吃组合", sub: "自动找出你常一起吃的几样，点一下全记好", icon: "square.stack.3d.up", glyph: "组"),
        .weatherPick: .init(owner: "ISFP", name: "看天吃饭", sub: "下雨想喝汤、热天想吃清爽的，按天气挑", icon: "cloud.rain", glyph: "雨"),
        .repeatLast: .init(owner: "ESTP", name: "再来一顿", sub: "和上一顿吃一样的，一下记好", icon: "arrow.clockwise.circle", glyph: "再"),
        .mukbang: .init(owner: "ESFP", name: "吃播版菜单", sub: "今天的菜单读起来像吃播，越看越想吃", icon: "mic", glyph: "播"),
        .filterLib: .init(owner: "INTJ", name: "食物库筛选", sub: "按每元蛋白、蛋白密度、要不要开火筛", icon: "line.3.horizontal.decrease.circle", glyph: "筛"),
        .soloMeal: .init(owner: "INFJ", name: "一个人安静吃", sub: "社交累了，找食堂人少的时候和安静的吃法", icon: "person.crop.circle", glyph: "独"),
        .athlete: .init(owner: "ENTJ", name: "运动员式吃法", sub: "蛋白分到每一顿，练前练后怎么吃，按学生预算", icon: "figure.run", glyph: "训"),
        .groupBuy: .init(owner: "ENFJ", name: "合买", sub: "和朋友一起买蛋白粉、鸡胸，每人出多少、省多少", icon: "cart.badge.plus", glyph: "合"),
        .lateFix: .init(owner: "INTP", name: "熬夜后怎么吃", sub: "昨晚睡得晚，今天这样吃不那么难受", icon: "moon.stars", glyph: "夜"),
        .moodAppetite: .init(owner: "INFP", name: "心情和胃口", sub: "为什么难过时吃不下、压力大时想吃甜的", icon: "heart.circle", glyph: "绪"),
        .mixDay: .init(owner: "ENTP", name: "混搭一天", sub: "食堂、外面、宿舍混在一起排一天，摇一摇换", icon: "shuffle", glyph: "搭"),
        .freeWeek: .init(owner: "ENFP", name: "自由周", sub: "这一周这里不看数字，只看自己好好吃了几顿", icon: "leaf", glyph: "由"),
    ]
}

struct Perk12View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .exactRemind: ExactRemindView()
        case .leftover: LeftoverView()
        case .dishScore: DishScoreView()
        case .clubFeast: ClubFeastView(h: h)
        case .combos: CombosView()
        case .weatherPick: WeatherPickView()
        case .repeatLast: RepeatLastView()
        case .mukbang: MukbangView(h: h)
        case .filterLib: FilterLibView()
        case .soloMeal: SoloMealView()
        case .athlete: AthleteView(h: h)
        case .groupBuy: GroupBuyView()
        case .lateFix: LateFixView()
        case .moodAppetite: MoodAppetiteView()
        case .mixDay: MixDayView(h: h)
        case .freeWeek: FreeWeekView()
        default: Perk13View(perk: perk, h: h)
        }
    }
}

private let slotName12: [String: String] = ["b": "早餐", "l": "午餐", "s": "加餐", "d": "晚餐"]
private let slots12 = ["b", "l", "s", "d"]

/// 现在该记到哪一顿
func slotNow12() -> String {
    let hr = Calendar.current.component(.hour, from: Date())
    if hr < 10 { return "b" }
    if hr < 14 { return "l" }
    if hr < 17 { return "s" }
    return "d"
}

/// 页面最上面的一句话：细的大字 + 灰色说明
private struct Head12: View {
    let big: String
    let line: String
    var glow: Color = .white
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(big).font(.system(size: 30, weight: .thin)).foregroundStyle(.white).shadow(color: glow.opacity(0.35), radius: 14)
                .fixedSize(horizontal: false, vertical: true)
            Text(line).font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
    }
}

/// 一排「早餐 午餐 加餐 晚餐」选一个
private struct SlotPick12: View {
    @Binding var slot: String
    var body: some View {
        HStack(spacing: 8) {
            ForEach(slots12, id: \.self) { s in
                Chip8(t: slotName12[s] ?? s, on: slot == s) { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { slot = s } }
            }
        }
    }
}

/// 发到群里 / 复制的银白按钮
private struct ShareBtn12: View {
    let t: String
    let text: String
    var body: some View {
        ShareLink(item: text) {
            Text(t).font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                .frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
        }
        .buttonStyle(.press(0.97))
    }
}

/// 五颗光点打分
private struct Stars12: View {
    let v: Int
    var size: CGFloat = 9
    let tap: (Int) -> Void
    var body: some View {
        HStack(spacing: 7) {
            ForEach(1...5, id: \.self) { i in
                Circle().fill(i <= v ? Color.white : Color.white.opacity(0.12))
                    .frame(width: size, height: size)
                    .shadow(color: .white.opacity(i <= v ? 0.8 : 0), radius: 5)
                    .frame(width: 22, height: 26)
                    .contentShape(Rectangle())
                    .onTapGesture { tap(i == v ? 0 : i) }
            }
        }
    }
}

// MARK: ISTJ 准时提醒

struct ExactRemindView: View {
    struct Cfg: Codable, Equatable { var on: [String: Bool]; var min: [String: Int] }
    private let box = Box8<Cfg>(key: "fp.p12.exact", empty: Cfg(on: [:], min: ["b": 430, "l": 710, "d": 1060]))
    @State private var c = Cfg(on: [:], min: ["b": 430, "l": 710, "d": 1060])
    @State private var shown = false
    @State private var ready = false
    private let order = ["b", "l", "d"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            dial.padding(.vertical, 6)
            VStack(spacing: 0) {
                ForEach(Array(order.enumerated()), id: \.element) { i, s in
                    row(s)
                    if i < order.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
            Note8(t: "每天就在这一分钟提醒，周末也一样，不跟着你记的饭点挪。只震一下，不会催第二次。已经开了「按类型推送」的，这几条会另外再来。")
        }
        .onAppear {
            c = box.load()
            if LaunchArgs.has("-fpPerk") && c.on.isEmpty { c.on = ["b": true, "l": true, "d": false] }
            withAnimation(.spring(response: 1.1, dampingFraction: 0.8).delay(0.15)) { shown = true }
            // 打开页面时读出来的值不算「改了」：只有自己动了开关 / 时间才去排提醒（截图示例也不弹权限框）
            DispatchQueue.main.async { ready = !LaunchArgs.has("-fpPerk") }
        }
        .onChange(of: c) { _, v in guard ready else { return }; box.save(v); schedule(v) }
    }

    /// 一圈 24 小时的刻度，开着的那几个时间亮一颗光点
    private var dial: some View {
        ZStack {
            ForEach(0..<48, id: \.self) { i in
                Capsule().fill(Color.white.opacity(i % 4 == 0 ? 0.35 : 0.12))
                    .frame(width: 1.2, height: i % 4 == 0 ? 10 : 5)
                    .offset(y: -96)
                    .rotationEffect(.degrees(Double(i) * 7.5))
            }
            Circle().stroke(Color.white.opacity(0.06), lineWidth: 1).frame(width: 168, height: 168)
            ForEach(order, id: \.self) { s in
                let m = Double(c.min[s] ?? 0)
                let on = c.on[s] ?? false
                Dot8(color: on ? .white : Color.white.opacity(0.25), size: on ? 9 : 6)
                    .offset(y: -84)
                    .rotationEffect(.degrees(shown ? m / 1440 * 360 : 0))
            }
            VStack(spacing: 2) {
                Text(nextText).font(.system(size: 40, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                    .shadow(color: .white.opacity(0.3), radius: 12)
                Text(nextLabel).font(.system(size: 12.5)).foregroundStyle(PS.ink3)
            }
        }
        .frame(maxWidth: .infinity).frame(height: 220)
    }

    private var nextPair: (String, Int)? {
        let now = Calendar.current.component(.hour, from: Date()) * 60 + Calendar.current.component(.minute, from: Date())
        let ons = order.filter { c.on[$0] ?? false }.map { ($0, c.min[$0] ?? 0) }.sorted { $0.1 < $1.1 }
        return ons.first { $0.1 > now } ?? ons.first
    }
    private var nextText: String { nextPair.map { hm($0.1) } ?? "--:--" }
    private var nextLabel: String { nextPair.map { "下一次 · \(slotName12[$0.0] ?? "")" } ?? "还没开" }

    private func hm(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }

    private func row(_ s: String) -> some View {
        let date = Binding<Date>(
            get: { Calendar.current.date(bySettingHour: (c.min[s] ?? 0) / 60, minute: (c.min[s] ?? 0) % 60, second: 0, of: Date()) ?? Date() },
            set: { d in let k = Calendar.current.dateComponents([.hour, .minute], from: d); c.min[s] = (k.hour ?? 0) * 60 + (k.minute ?? 0) })
        let on = Binding<Bool>(get: { c.on[s] ?? false }, set: { c.on[s] = $0 })
        return HStack(spacing: 12) {
            Text(slotName12[s] ?? s).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
            Spacer()
            DatePicker("", selection: date, displayedComponents: .hourAndMinute).labelsHidden().colorScheme(.dark)
                .opacity((c.on[s] ?? false) ? 1 : 0.45)
            Toggle("", isOn: on).labelsHidden().tint(Color(hex: 0x8e8e93))
        }
        .frame(height: 56)
    }

    private func schedule(_ v: Cfg) {
        let ctr = UNUserNotificationCenter.current()
        ctr.removePendingNotificationRequests(withIdentifiers: order.map { "fp.exact.\($0)" })
        guard v.on.values.contains(true) else { return }
        ctr.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { return }
            for s in order where v.on[s] ?? false {
                let m = v.min[s] ?? 0
                let x = UNMutableNotificationContent()
                x.title = "\(slotName12[s] ?? "")时间到了"
                x.body = "每天这个点，准时吃饭。"
                var dc = DateComponents(); dc.hour = m / 60; dc.minute = m % 60
                ctr.add(UNNotificationRequest(identifier: "fp.exact.\(s)", content: x, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
            }
        }
    }
}

// MARK: ISFJ 剩饭不浪费

struct LeftoverView: View {
    struct Item: Codable, Hashable, Identifiable { var id = UUID().uuidString; var n: String; var d: String; var state = 0 }  // 0 还在 1 吃掉了 2 倒掉了
    private let box = Box8<[Item]>(key: "fp.p12.leftover", empty: [])
    @State private var list: [Item] = []
    @State private var name = ""

    private var open: [Item] { list.filter { $0.state == 0 }.sorted { a, b in tip(a.n).2 && !tip(b.n).2 } }
    private var savedThisMonth: Int { list.filter { $0.state == 1 && $0.d.hasPrefix(String(AppModel.today.prefix(7))) }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Head12(big: open.isEmpty ? "冰箱里没有剩的" : "明天先吃这 \(open.count) 样",
                   line: savedThisMonth > 0 ? "这个月已经把 \(savedThisMonth) 份剩饭吃掉了，一点没浪费。" : "吃不完的打包回来记一下，明天会先提醒你吃它。")
            ForEach(open) { it in card(it) }
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "这一顿剩了什么")
                HStack(spacing: 8) {
                    Field8(ph: "比如：半份米饭、红烧鸡块", text: $name)
                    Button { add() } label: { Image(systemName: "plus").foregroundStyle(.black).frame(width: 40, height: 40).background(Circle().fill(PS.done)) }.buttonStyle(.press(0.9))
                }
            }
            .padding(16).glassCard(cornerRadius: 20)
            Note8(t: "怎么放是按常见的食品安全建议写的：熟食两小时内放进冰箱，吃之前热透。拿不准、闻着不对就别吃了。")
        }
        .onAppear {
            list = box.load()
            if list.isEmpty && LaunchArgs.has("-fpPerk") {
                list = [Item(n: "半份米饭", d: AppModel.today), Item(n: "红烧鸡块", d: AppModel.today), Item(n: "清炒菠菜", d: AppModel.today), Item(n: "番茄鸡蛋", d: "2000-01-01", state: 1)]
                list[3].d = AppModel.today
            }
        }
    }

    /// 按名字猜怎么放、放多久
    private func tip(_ n: String) -> (String, String, Bool) {
        if ["菠菜", "青菜", "生菜", "油麦", "白菜", "空心菜", "绿叶"].contains(where: { n.contains($0) }) { return ("绿叶菜最好别隔夜", "叶子菜放一晚口感和营养都差不少，能吃完就今天吃完。", true) }
        if ["米饭", "炒饭", "饭"].contains(where: { n.contains($0) }) { return ("冷藏，24 小时内吃完", "米饭放室温容易长细菌，凉了就进冰箱，吃时热到冒气。", false) }
        if ["鸡", "肉", "排骨", "牛", "鱼", "虾"].contains(where: { n.contains($0) }) { return ("冷藏，1–2 天内吃完", "热透再吃，中间最好也烫手。", false) }
        if ["汤", "粥"].contains(where: { n.contains($0) }) { return ("冷藏，明天煮开再喝", "汤和粥要整锅烧开，不要只温一下。", false) }
        if ["蛋"].contains(where: { n.contains($0) }) { return ("冷藏，明天吃完", "鸡蛋做的菜别放太久，第二天就吃。", false) }
        return ("冷藏，明天先吃", "密封放冰箱，吃之前热透。", false)
    }

    private func card(_ it: Item) -> some View {
        let t = tip(it.n)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Dot8(color: t.2 ? orange8 : .white, size: 6)
                Text(it.n).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                Spacer()
                Text(it.d == AppModel.today ? "今天剩的" : md8(it.d)).font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            Text(t.0).font(.system(size: 14, weight: .semibold)).foregroundStyle(t.2 ? orange8 : PS.ink2)
            Text(t.1).font(.system(size: 13)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Btn8(t: "吃掉了") { set(it, 1) }
                Btn8(t: "没吃成", primary: false) { set(it, 2) }
            }
        }
        .padding(16).glassCard(cornerRadius: 22)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity.combined(with: .scale(scale: 0.96))))
    }

    private func set(_ it: Item, _ s: Int) {
        guard let i = list.firstIndex(where: { $0.id == it.id }) else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { list[i].state = s }
        box.save(list); Tap8.go()
    }
    private func add() {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.84)) { list.insert(Item(n: n, d: AppModel.today), at: 0) }
        name = ""; box.save(list); Tap8.go()
    }
}

// MARK: ESTJ 食堂菜打分

struct DishScoreView: View {
    @Environment(AppModel.self) private var model
    private let box = Box8<[String: Int]>(key: "fp.p12.score", empty: [:])
    struct Row: Identifiable { let id: String; let n: String; let times: Int; let gpy: Double }
    @State private var rows: [Row]?
    @State private var score: [String: Int] = [:]

    private var sorted: [Row] {
        (rows ?? []).sorted { a, b in
            let sa = score[a.id] ?? 0, sb = score[b.id] ?? 0
            return sa != sb ? sa > sb : a.times > b.times
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let rows {
                let rated = rows.filter { (score[$0.id] ?? 0) > 0 }.count
                HStack(alignment: .firstTextBaseline) {
                    Num8(text: "\(rated)", unit: "/ \(rows.count) 样打了分", size: 40)
                    Spacer()
                }
                .padding(16).glassCard(cornerRadius: 22)
                if rows.isEmpty { Empty8(t: "最近 30 天还没吃过东西，吃过的会出现在这里。") }
                VStack(spacing: 0) {
                    ForEach(Array(sorted.enumerated()), id: \.element.id) { i, r in
                        line(r, rank: i)
                        if i < sorted.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 4).glassCard(cornerRadius: 22)
                .animation(.spring(response: 0.5, dampingFraction: 0.86), value: score)
                Note8(t: "点光点打分，再点一次同一颗取消。分高的排前面，一样的分按吃得多的排。右边是每 1 块钱能吃到几克蛋白。")
            } else { Loading8() }
        }
        .task {
            score = box.load()
            guard let hs = await model.hist7(30) else { rows = []; return }
            var cnt: [String: Int] = [:], name: [String: String] = [:], gp: [String: Double] = [:]
            for d in hs.days { for it in d.items { cnt[it.id, default: 0] += 1; name[it.id] = clean8(it.n); if it.cash > 0 { gp[it.id] = it.p / it.cash } } }
            rows = cnt.keys.map { Row(id: $0, n: name[$0] ?? $0, times: cnt[$0] ?? 0, gpy: gp[$0] ?? 0) }
            if LaunchArgs.has("-fpPerk") && score.isEmpty, let r = rows {
                for (i, x) in r.sorted(by: { $0.times > $1.times }).prefix(5).enumerated() { score[x.id] = [5, 4, 4, 3, 2][i] }
            }
        }
    }

    private func sub(_ r: Row) -> String {
        let a = "吃过 \(r.times) 次"
        return r.gpy > 0 ? a + " · " + Fmt.one(r.gpy) + " g/元" : a
    }

    private func line(_ r: Row, rank: Int) -> some View {
        HStack(spacing: 10) {
            FoodIcon(id: r.id, size: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(r.n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                Text(sub(r)).font(.system(size: 11.5)).foregroundStyle(PS.ink3)
            }
            Spacer(minLength: 4)
            Stars12(v: score[r.id] ?? 0, size: 8) { v in score[r.id] = v == 0 ? nil : v; box.save(score); Tap8.go() }
        }
        .frame(minHeight: 56)
    }
}

// MARK: ESFJ 社团聚餐怎么点

struct ClubFeastView: View {
    let h: HomeVM
    @State private var people = 8
    @State private var head = 45.0

    private var dishes: Int { people + 1 }
    private var meat: Int { max(1, Int((Double(dishes) * 0.45).rounded())) }
    private var staple: Int { max(1, Int((Double(people) / 5).rounded(.up))) }
    private var soup: Int { people >= 6 ? 1 + people / 10 : 0 }
    private var veg: Int { max(1, dishes - meat - staple - soup) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) { Cap8(t: "几个人"); Num8(text: "\(people)", unit: "人", size: 40) }
                    Spacer()
                    Stepper("", value: $people, in: 3...20).labelsHidden()
                }
                HStack {
                    VStack(alignment: .leading, spacing: 4) { Cap8(t: "人均"); Num8(text: "¥\(Fmt.n(head))", glow: blue8, size: 28) }
                    Spacer()
                    Slider(value: $head, in: 20...120, step: 5).tint(blue8).frame(width: 170)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            order
            plate
            ShareBtn12(t: "把点菜方案发到群里", text: shareText)
            Note8(t: "人数 + 1 个菜是聚餐常用的点法，按荤素主食汤分好。估的是大概，不同店的份量差很多。")
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: people)
    }

    private var order: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("点 \(dishes) 个菜").font(.system(size: 24, weight: .thin)).foregroundStyle(.white)
                Spacer()
                Text("一共约 ¥\(Fmt.n(head * Double(people)))").font(.system(size: 13)).foregroundStyle(blue8).monospacedDigit()
            }
            part("荤菜", meat, "一半选蒸、炖、烤的，别全是炸的", .white)
            part("素菜", veg, "至少一个绿叶菜，一个凉菜", .white)
            part("主食", staple, "米饭、面、饼按 5 个人一份", .white)
            if soup > 0 { part("汤", soup, "先喝一碗，后面吃得更慢", .white) }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func part(_ t: String, _ n: Int, _ s: String, _ c: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            HStack(spacing: 3) {
                ForEach(0..<min(n, 8), id: \.self) { _ in Capsule().fill(c).frame(width: 4, height: 16).shadow(color: c.opacity(0.6), radius: 3) }
            }
            .frame(width: 64, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(t) \(n) 个").font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                Text(s).font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            Spacer(minLength: 0)
        }
    }

    private var plate: some View {
        VStack(alignment: .leading, spacing: 10) {
            Cap8(t: "自己的一盘")
            HStack(spacing: 16) {
                PlateDial12().frame(width: 96, height: 96)
                VStack(alignment: .leading, spacing: 6) {
                    Text("一半菜，四分之一肉，四分之一饭").font(.system(size: 14.5, weight: .medium)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    Text("肉夹两次，大约一个手掌大，蛋白就有 30 克上下。转桌转到喜欢的再多夹一次就好。").font(.system(size: 12.5)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private var shareText: String {
        var s = "\(people) 个人，人均 ¥\(Fmt.n(head))，点 \(dishes) 个菜：\n荤菜 \(meat) 个、素菜 \(veg) 个、主食 \(staple) 份"
        if soup > 0 { s += "、汤 \(soup) 个" }
        return s + "\n大家看看想吃哪些～（饭票帮算的）"
    }
}

/// 一个盘子：一半是菜（白光）、四分之一肉（蛋白红）、四分之一饭（灰）
private struct PlateDial12: View {
    @State private var on = false
    var body: some View {
        ZStack {
            Circle().fill(Color.white.opacity(0.04))
            Circle().trim(from: 0, to: on ? 0.5 : 0).stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 10, lineCap: .butt)).rotationEffect(.degrees(-90)).padding(8)
            Circle().trim(from: 0.5, to: on ? 0.75 : 0.5).stroke(red8, style: StrokeStyle(lineWidth: 10, lineCap: .butt)).rotationEffect(.degrees(-90)).padding(8).shadow(color: red8.opacity(0.7), radius: 5)
            Circle().trim(from: 0.75, to: on ? 1 : 0.75).stroke(Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 10, lineCap: .butt)).rotationEffect(.degrees(-90)).padding(8)
            Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
        }
        .onAppear { withAnimation(.spring(response: 1.2, dampingFraction: 0.85).delay(0.2)) { on = true } }
    }
}

// MARK: ISTP 常吃组合

struct CombosView: View {
    @Environment(AppModel.self) private var model
    struct Combo: Identifiable { let id: String; let items: [Hist7.Item]; let times: Int; var p: Double { items.reduce(0) { $0 + $1.p } }; var cash: Double { items.reduce(0) { $0 + $1.cash } } }
    @State private var combos: [Combo]?
    @State private var slot = slotNow12()
    @State private var done: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let combos {
                Head12(big: combos.isEmpty ? "还没找到组合" : "找到 \(combos.count) 个组合", line: combos.isEmpty ? "同样几样一起吃过两次以上，就会出现在这里。" : "最近 30 天里，这几样你总是一起吃。点一下，整组记到下面选的那一顿。")
                if !combos.isEmpty { SlotPick12(slot: $slot) }
                ForEach(combos) { c in card(c) }
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(30) else { combos = []; return }
            // 整顿一模一样的算一种组合，两样经常一起出现的也算（一顿里任意两样）
            var cnt: [String: Int] = [:], last: [String: [Hist7.Item]] = [:]
            for d in hs.days {
                for s in slots12 {
                    var its: [Hist7.Item] = []
                    for it in d.items where it.slot == s && !its.contains(where: { $0.id == it.id }) { its.append(it) }
                    guard its.count >= 2 else { continue }
                    let k = its.map(\.id).sorted().joined(separator: "+")
                    cnt[k, default: 0] += 1; last[k] = its
                    if its.count > 2 {
                        for a in 0..<its.count { for b in (a + 1)..<its.count {
                            let pk = [its[a].id, its[b].id].sorted().joined(separator: "+")
                            if pk != k { cnt[pk, default: 0] += 1; last[pk] = [its[a], its[b]] }
                        } }
                    }
                }
            }
            var picked: [Combo] = []
            for (k, v) in cnt.filter({ $0.value >= 2 }).sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key.count > $1.key.count }) {
                let ids = Set(k.split(separator: "+").map(String.init))
                if picked.contains(where: { Set($0.id.split(separator: "+").map(String.init)).isSuperset(of: ids) && $0.times >= v }) { continue }
                picked.append(Combo(id: k, items: last[k] ?? [], times: v))
                if picked.count >= 4 { break }
            }
            combos = picked
        }
    }

    private func card(_ c: Combo) -> some View {
        let isDone = done == c.id
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: -8) {
                ForEach(c.items.prefix(5), id: \.self) { it in
                    FoodIcon(id: it.id, size: 40).frame(width: 46, height: 46)
                        .background(Circle().fill(Color.black.opacity(0.5)))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
                }
                Spacer()
                Text("一起吃过 \(c.times) 次").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            Text(c.items.map { "\(clean8($0.n)) \(Fmt.one($0.qty))" }.joined(separator: " · ")).font(.system(size: 14.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 14) {
                Text("\(Fmt.n(c.p))g 蛋白").foregroundStyle(red8)
                Text("¥\(Fmt.yuan(c.cash))").foregroundStyle(blue8)
                Spacer()
            }
            .font(.system(size: 13, weight: .medium)).monospacedDigit()
            Button { log(c) } label: {
                HStack(spacing: 6) {
                    Image(systemName: isDone ? "checkmark" : "plus")
                    Text(isDone ? "记好了" : "整组记到\(slotName12[slot] ?? "")")
                }
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                .frame(maxWidth: .infinity).frame(height: 44).background(Capsule().fill(PS.done))
            }
            .buttonStyle(.press(0.97)).disabled(isDone)
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func log(_ c: Combo) {
        Tap8.go()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { done = c.id }
        let s = slot
        Task { for it in c.items { await model.addFood(s, id: it.id, qty: it.qty, done: true) } }
    }
}

// MARK: ISFP 看天吃饭

struct WeatherPickView: View {
    @Environment(AppModel.self) private var model
    enum W: String, CaseIterable { case rain = "下雨", cold = "降温", hot = "很热", humid = "闷热" }
    @State private var w: W = .rain
    @State private var pool: [Hist7.Food] = []

    private var keys: [String] {
        switch w {
        case .rain: return ["汤", "面条", "挂面", "牛肉面", "粥", "馄饨", "饺", "鸡蛋", "牛奶", "红薯", "包子", "玉米"]
        case .cold: return ["汤", "牛", "羊", "鸡腿", "红薯", "玉米", "燕麦", "豆浆", "饺", "粥"]
        case .hot: return ["酸奶", "黄瓜", "番茄", "西瓜", "香蕉", "苹果", "即食鸡胸", "荞麦", "豆腐", "牛奶"]
        case .humid: return ["绿豆", "粥", "豆腐", "黄瓜", "番茄", "鸡胸", "鱼", "荞麦", "苹果", "酸奶"]
        }
    }
    private var line: String {
        switch w {
        case .rain: return "下雨天来一碗热的，汤面、粥、饺子，再加个蛋。"
        case .cold: return "降温了身体要多一点热量，热乎的主食配一份肉。"
        case .hot: return "热天胃口小，挑清爽的，凉的酸奶、水果，蛋白别落下。"
        case .humid: return "闷热的时候吃清淡点，豆腐、鱼、绿豆粥。"
        }
    }
    private var picks: [Hist7.Food] {
        var out: [Hist7.Food] = []
        for k in keys { for f in pool where WeatherPickView.core(f.n).contains(k) && !out.contains(f) { out.append(f) } }
        return Array(out.prefix(6))
    }

    /// 名字去掉括号里的说明（「水煮蛋（外面买）」里的「面」不算面）
    static func core(_ n: String) -> String { n.components(separatedBy: CharacterSet(charactersIn: "（(")).first ?? n }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .bottomLeading) {
                WeatherLight12(w: w.rawValue).frame(height: 170)
                    // 字下面压暗一点，光不从字上穿过去
                    .mask(LinearGradient(colors: [.white, .white, .white.opacity(0.15)], startPoint: .top, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                VStack(alignment: .leading, spacing: 6) {
                    Text("今天\(w.rawValue)").font(.system(size: 30, weight: .thin)).foregroundStyle(.white)
                    Text(line).font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
            }
            .glassCard(cornerRadius: 24)
            HStack(spacing: 8) {
                ForEach(W.allCases, id: \.self) { x in Chip8(t: x.rawValue, on: w == x) { withAnimation(.easeInOut(duration: 0.5)) { w = x } } }
            }
            VStack(spacing: 0) {
                ForEach(Array(picks.enumerated()), id: \.element.id) { i, f in
                    HStack(spacing: 12) {
                        FoodIcon(id: f.id, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(clean8(f.n)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(.white)
                            Text("\(f.u) · \(Fmt.one(f.p))g 蛋白 · \(Fmt.n(f.k)) 千卡").font(.system(size: 12)).foregroundStyle(PS.ink3)
                        }
                        Spacer()
                        Text("¥\(Fmt.yuan(f.price))").font(.system(size: 14, weight: .light, design: .rounded)).foregroundStyle(blue8)
                    }
                    .frame(minHeight: 56)
                    if i < picks.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
                if picks.isEmpty { Text("食物库里暂时没有合适的，可以在「食物库」里多勾几样。").font(.system(size: 13.5)).foregroundStyle(PS.ink3).padding(.vertical, 16) }
            }
            .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
            .id(w).transition(.opacity)
            Note8(t: "手机这边拿不到天气预报，所以点一下今天是什么天。")
        }
        .task {
            if let hs = await model.hist7(1) { pool = hs.pool }
            if LaunchArgs.value("-fpWeather") == "hot" { w = .hot }
        }
    }
}

/// 天气的光：雨是一根根往下落的细光，降温是慢慢飘的光点，热是一层晃动的横光，闷是一团慢慢挪的雾
private struct WeatherLight12: View {
    let w: String
    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                WeatherLight12.draw(&ctx, Double(size.width), Double(size.height), tl.date.timeIntervalSinceReferenceDate, w)
            }
        }
        .allowsHitTesting(false)
    }

    static func draw(_ ctx: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ w: String) {
        switch w {
        case "下雨": rain(&ctx, W, H, t)
        case "降温": snow(&ctx, W, H, t)
        case "很热": heat(&ctx, W, H, t)
        default: mist(&ctx, W, H, t)
        }
    }

    private static func rain(_ ctx: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double) {
        for i in 0..<40 {
            let seed: Double = Double(i) * 12.9898
            let near: Double = sin(seed * 7) * 0.5 + 0.5          // 0 远 … 1 近：近的更长、更亮、更快
            let x: Double = (sin(seed) * 0.5 + 0.5) * W
            let sp: Double = 180 + near * 260
            let len: Double = 18 + near * 34
            let raw: Double = t * sp + Double(i) * 53
            let y: Double = raw.truncatingRemainder(dividingBy: H + 80) - 40
            var p = Path()
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x - len * 0.12, y: y + len))
            let a: Double = 0.18 + 0.5 * near
            let g = Gradient(colors: [Color.white.opacity(0), Color.white.opacity(a)])
            ctx.stroke(p, with: .linearGradient(g, startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x - len * 0.12, y: y + len)), lineWidth: 0.8 + near * 0.8)
        }
    }

    private static func snow(_ ctx: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double) {
        for i in 0..<34 {
            let seed: Double = Double(i) * 78.233
            let x: Double = (sin(seed) * 0.5 + 0.5) * W + sin(t * 0.6 + seed) * 12
            let sp: Double = 14 + Double(i % 5) * 4
            let raw: Double = t * sp + Double(i) * 29
            let y: Double = raw.truncatingRemainder(dividingBy: H + 10) - 5
            let r: Double = 1.2 + Double(i % 3) * 0.7
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(Color.white.opacity(0.35)))
        }
    }

    private static func heat(_ ctx: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double) {
        for i in 0..<7 {
            let y: Double = H * (0.15 + Double(i) * 0.11)
            var p = Path()
            for k in 0...40 {
                let x: Double = W * Double(k) / 40
                let yy: Double = y + sin(Double(k) * 0.5 + t * 2 + Double(i)) * 3
                if k == 0 { p.move(to: CGPoint(x: x, y: yy)) } else { p.addLine(to: CGPoint(x: x, y: yy)) }
            }
            let a: Double = 0.05 + 0.03 * Double(i % 3)
            ctx.stroke(p, with: .color(Color.white.opacity(a)), lineWidth: 6)
        }
        let g = Gradient(colors: [Color.white.opacity(0.22), Color.clear])
        let cx: Double = W * 0.62
        ctx.fill(Path(ellipseIn: CGRect(x: cx, y: -60, width: 200, height: 200)),
                 with: .radialGradient(g, center: CGPoint(x: cx + 100, y: 40), startRadius: 0, endRadius: 100))
    }

    private static func mist(_ ctx: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double) {
        for i in 0..<4 {
            let cx: Double = W * (0.2 + 0.25 * Double(i)) + sin(t * 0.25 + Double(i)) * 30
            let cy: Double = H * 0.3
            let g = Gradient(colors: [Color.white.opacity(0.09), Color.clear])
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 120, y: cy - 80, width: 240, height: 160)),
                     with: .radialGradient(g, center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: 120))
        }
    }
}

// MARK: ESTP 再来一顿

struct RepeatLastView: View {
    @Environment(AppModel.self) private var model
    @State private var last: (String, String, [Hist7.Item])?
    @State private var loaded = false
    @State private var slot = slotNow12()
    @State private var done = false
    @State private var flash = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let last {
                let p = last.2.reduce(0) { $0 + $1.p }, cash = last.2.reduce(0) { $0 + $1.cash }, k = last.2.reduce(0) { $0 + $1.k }
                VStack(alignment: .leading, spacing: 14) {
                    Text("上一顿 · \(last.0 == AppModel.today ? "今天" : md8(last.0)) \(slotName12[last.1] ?? "")").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                    ForEach(Array(last.2.enumerated()), id: \.offset) { _, it in
                        HStack(spacing: 12) {
                            FoodIcon(id: it.id, size: 34)
                            Text(clean8(it.n)).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                            Spacer()
                            Text("× \(Fmt.one(it.qty))").font(.system(size: 15, weight: .light, design: .rounded)).foregroundStyle(PS.ink2)
                        }
                    }
                    HStack(spacing: 18) {
                        stat(Fmt.n(p), "g 蛋白", red8); stat(Fmt.n(k), "千卡", green8); stat(Fmt.yuan(cash), "元", blue8)
                    }
                    .padding(.top, 4)
                }
                .padding(18).glassCard(cornerRadius: 24)
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(flash ? 0.6 : 0), lineWidth: 1.2).blur(radius: flash ? 0 : 6))
                Cap8(t: "记到")
                SlotPick12(slot: $slot)
                Button { go(last.2) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: done ? "checkmark" : "arrow.clockwise")
                        Text(done ? "记好了" : "一样再来一顿")
                    }
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: 54).background(Capsule().fill(PS.done))
                    .shadow(color: .white.opacity(done ? 0.4 : 0.1), radius: 16)
                }
                .buttonStyle(.press(0.96)).disabled(done)
                Note8(t: "按一下，上一顿的每一样按同样的份数记成「已吃」。记错了在首页那一顿里删掉就行。")
            } else if loaded { Empty8(t: "最近 7 天还没记过吃了什么。") } else { Loading8() }
        }
        .task {
            if let hs = await model.hist7(7) {
                outer: for d in hs.days.reversed() {
                    for s in slots12.reversed() {
                        let its = d.items.filter { $0.slot == s }
                        if !its.isEmpty { last = (d.d, s, its); break outer }
                    }
                }
            }
            loaded = true
        }
    }

    private func stat(_ v: String, _ u: String, _ c: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(v).font(.system(size: 26, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: c.opacity(0.9), radius: 12)
            Text(u).font(.system(size: 11, weight: .medium)).foregroundStyle(c)
        }
    }

    private func go(_ items: [Hist7.Item]) {
        Tap8.go()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { done = true; flash = true }
        withAnimation(.easeOut(duration: 0.9).delay(0.35)) { flash = false }
        let s = slot
        Task { for it in items { await model.addFood(s, id: it.id, qty: it.qty, done: true) } }
    }
}

// MARK: ESFP 吃播版菜单

struct MukbangView: View {
    let h: HomeVM
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Head12(big: "家人们，今天吃这些", line: "同一份菜单，换成吃播的说法。读完就想去吃饭了。")
            ForEach(Array(h.meals.filter { !$0.skip && !$0.items.isEmpty }.enumerated()), id: \.element.id) { i, m in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(m.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                        Spacer()
                        Text("\(Fmt.n(m.sum.p))g 蛋白").font(.system(size: 12, weight: .medium)).foregroundStyle(red8)
                    }
                    ForEach(m.items) { it in
                        HStack(alignment: .top, spacing: 12) {
                            FoodIcon(id: it.id, size: 34)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(clean8(it.n)).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                                Text(Self.say(it.id, it.n)).font(.system(size: 13.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                .opacity(shown ? 1 : 0).offset(y: shown ? 0 : 12)
                .animation(.spring(response: 0.55, dampingFraction: 0.86).delay(Double(i) * 0.08), value: shown)
            }
            ShareBtn12(t: "发给朋友馋一下", text: shareText)
        }
        .onAppear { shown = true }
    }

    private var shareText: String {
        let lines = h.meals.filter { !$0.skip && !$0.items.isEmpty }.map { m in "【\(m.name)】" + m.items.map { clean8($0.n) }.joined(separator: "、") }
        return "今天的菜单（吃播版）：\n" + lines.joined(separator: "\n") + "\n——来自饭票"
    }

    static func say(_ id: String, _ n: String) -> String {
        let pick: [String]
        if ["蛋"].contains(where: { n.contains($0) }) { pick = ["剥开还冒热气，蛋白嫩得一抿就化。", "蛋黄刚好不流心，一口一个，太香了。"] }
        else if ["鸡", "鸭"].contains(where: { n.contains($0) }) { pick = ["一撕全是纤维，越嚼越香，蛋白直接拉满。", "外面焦一点，里面多汁，这口必须给特写。"] }
        else if ["牛奶", "酸奶", "豆浆"].contains(where: { n.contains($0) }) { pick = ["冰冰凉凉一大口，奶香顺着喉咙下去。", "浓得挂杯，喝完嘴边一圈白胡子。"] }
        else if ["饭", "面", "馒头", "包子", "饺", "粥", "面包"].contains(where: { n.contains($0) }) { pick = ["热腾腾的一碗，米香先冲上来，扎实。", "主食就是安全感，吸满汤汁那一口最好吃。"] }
        else if ["菜", "西兰花", "番茄", "黄瓜", "菠菜", "生菜"].contains(where: { n.contains($0) }) { pick = ["脆嫩爽口，嚼起来咔嚓响，一点不腻。", "绿油油的一盘，解腻担当，必须安排。"] }
        else if ["香蕉", "苹果", "橙", "梨", "西瓜", "果"].contains(where: { n.contains($0) }) { pick = ["甜得刚刚好，汁水在嘴里爆开。", "饭后来一口，清清爽爽收尾。"] }
        else if ["肉", "牛", "猪", "鱼", "虾"].contains(where: { n.contains($0) }) { pick = ["酱汁裹得满满的，配饭能吃两碗。", "一口下去软嫩入味，真的会点头。"] }
        else { pick = ["看着普通，吃起来真的很对味。", "这口不装，就是好吃。"] }
        let k = id.unicodeScalars.reduce(0) { $0 + Int($1.value) } + weekday8()
        return pick[k % pick.count]
    }
}

// MARK: INTJ 食物库筛选

struct FilterLibView: View {
    @Environment(AppModel.self) private var model
    enum By: String, CaseIterable { case gpy = "每元蛋白", dens = "蛋白密度", p = "蛋白最多", cheap = "最便宜" }
    @State private var pool: [Hist7.Food]?
    @State private var by: By = .gpy
    @State private var ready = false
    @State private var minP = 5.0
    @State private var slot = ""

    private func metric(_ f: Hist7.Food) -> Double {
        switch by {
        case .gpy: return f.price > 0 ? f.p / f.price : 0
        case .dens: return f.k > 0 ? f.p / Double(f.k) * 100 : 0
        case .p: return f.p
        case .cheap: return f.price > 0 ? 1 / f.price : 0
        }
    }
    private func label(_ f: Hist7.Food) -> String {
        switch by {
        case .gpy: return "\(Fmt.one(metric(f))) g/元"
        case .dens: return "\(Fmt.one(metric(f))) g/百千卡"
        case .p: return "\(Fmt.one(f.p)) g"
        case .cheap: return "¥\(Fmt.yuan(f.price))"
        }
    }
    private var list: [Hist7.Food] {
        (pool ?? []).filter { f in
            f.p >= minP && (!ready || (f.ck ?? 2) == 0) && (slot.isEmpty || (f.s ?? "").contains(slot)) && f.price > 0
        }
        .sorted { metric($0) > metric($1) }
        .prefix(20).map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "排序")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(By.allCases, id: \.self) { b in Chip8(t: b.rawValue, on: by == b) { by = b } } }
                }
                Cap8(t: "条件")
                HStack(spacing: 8) {
                    Chip8(t: "不用开火", on: ready) { ready.toggle() }
                    Chip8(t: "适合早餐", on: slot == "b") { slot = slot == "b" ? "" : "b" }
                    Chip8(t: "适合加餐", on: slot == "s") { slot = slot == "s" ? "" : "s" }
                }
                HStack {
                    Text("每份至少 \(Fmt.n(minP)) g 蛋白").font(.system(size: 13.5)).foregroundStyle(.white).monospacedDigit()
                    Slider(value: $minP, in: 0...30, step: 1).tint(red8)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            if pool == nil { Loading8() } else {
                let top = max(0.0001, list.first.map(metric) ?? 1)
                HStack {
                    Text("\(list.count) 样").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                    Spacer()
                }
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, f in
                        HStack(spacing: 12) {
                            Text("\(i + 1)").font(.system(size: 12, weight: .light, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 18)
                            FoodIcon(id: f.id, size: 30)
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(clean8(f.n)).font(.system(size: 14.5, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                                    Spacer()
                                    Text(label(f)).font(.system(size: 13, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                                }
                                Bar8(v: metric(f) / top, color: by == .cheap ? blue8 : red8)
                            }
                        }
                        .frame(minHeight: 54)
                        if i < list.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                    }
                    if list.isEmpty { Text("没有符合条件的，放宽一点试试。").font(.system(size: 13.5)).foregroundStyle(PS.ink3).padding(.vertical, 16) }
                }
                .padding(.horizontal, 14).padding(.vertical, 4).glassCard(cornerRadius: 22)
                .animation(.spring(response: 0.5, dampingFraction: 0.86), value: by)
                Note8(t: "蛋白密度 = 每 100 千卡里有几克蛋白，越高越「干净」。只在你勾选过的食物里筛，价钱按你记过的实际价钱。")
            }
        }
        .task { pool = (await model.hist7(1))?.pool ?? [] }
    }
}

// MARK: INFJ 一个人安静吃

struct SoloMealView: View {
    @Environment(AppModel.self) private var model
    @State private var quiet: [Hist7.Food] = []
    @State private var breathe = false

    private var lunch: Double { Route.times.l }
    private var dinner: Double { Route.times.d }
    /// 取整到 5 分钟（12:54 → 12:55），读起来像人说的
    private func hm(_ h: Double) -> String { let m = Int((h * 12).rounded()) * 5; return String(format: "%d:%02d", m / 60, m % 60) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("今天不用陪谁说话").font(.system(size: 28, weight: .thin)).foregroundStyle(.white)
                    .shadow(color: .white.opacity(breathe ? 0.35 : 0.1), radius: breathe ? 18 : 8)
                Text("社交累了，一个人好好吃一顿，也是在照顾自己。").font(.system(size: 14.5)).foregroundStyle(PS.ink2)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Cap8(t: "食堂几点人多")
                    Spacer()
                    HStack(spacing: 5) { RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.3)).frame(width: 10, height: 10); Text("人少，去这时").font(.system(size: 11)).foregroundStyle(PS.ink3) }
                }
                CrowdCurve12(peaks: [12.0, 17.75], quiet: [(lunch - 1.25, lunch - 0.75), (lunch + 0.9, lunch + 1.4), (dinner - 1.1, dinner - 0.6), (dinner + 1, dinner + 1.5)]).frame(height: 96)
                HStack(spacing: 12) {
                    window("午饭", "\(hm(lunch - 0.75)) 前", "或 \(hm(lunch + 0.9)) 后")
                    window("晚饭", "\(hm(dinner - 0.6)) 前", "或 \(hm(dinner + 1)) 后")
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "安静的吃法")
                tip("打包回宿舍", "一份盖饭再加一个卤蛋，戴上耳机慢慢吃。")
                tip("挑靠窗的单人座", "背对人流，看着窗外吃，比在中间安静很多。")
                tip("宿舍里不用开火的", quiet.isEmpty ? "即食鸡胸、牛奶、面包，柜子里拿了就能吃。" : quiet.map { clean8($0.n) }.joined(separator: "、") + "，拿了就能吃。")
            }
            .padding(16).glassCard(cornerRadius: 22)
            Note8(t: "人多的时间是按大多数食堂的高峰估的（中午 12 点、傍晚 5 点 45 前后），早一点或晚一点都按你设的饭点算。")
        }
        .task {
            if let hs = await model.hist7(1) {
                quiet = Array(hs.pool.filter { ($0.ck ?? 2) == 0 && $0.p >= 6 }.sorted { $0.p > $1.p }.prefix(3))
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { breathe = true } }
    }

    private func window(_ t: String, _ a: String, _ b: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t).font(.system(size: 12)).foregroundStyle(PS.ink3)
            Text(a).font(.system(size: 20, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
            Text(b).font(.system(size: 12.5)).foregroundStyle(PS.ink2).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.04)))
    }

    private func tip(_ t: String, _ s: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Dot8(color: .white, size: 5).padding(.top, 7)
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                Text(s).font(.system(size: 13)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 一天里食堂人多人少：一条光的曲线，人越多越亮越高
private struct CrowdCurve12: View {
    let peaks: [Double]
    /// 人少的时段（几点到几点），画成一竖条淡光
    var quiet: [(Double, Double)] = []
    @State private var on = false
    /// 曲线下面的一层淡光
    static func area(_ peaks: [Double], _ W: Double, _ H: Double) -> Path {
        var p = curve(peaks, W, H)
        p.addLine(to: CGPoint(x: W, y: H - 14)); p.addLine(to: CGPoint(x: 0, y: H - 14)); p.closeSubpath()
        return p
    }
    static func curve(_ peaks: [Double], _ W: Double, _ H: Double) -> Path {
        var p = Path()
        for i in 0...120 {
            let x: Double = 6 + 16 * Double(i) / 120
            var v: Double = 0
            for c in peaks { let z: Double = (x - c) / 0.45; v += exp(-z * z) }
            let pt = CGPoint(x: W * Double(i) / 120, y: H - 14 - v * (H - 24))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
    var body: some View {
        GeometryReader { g in
            let path = CrowdCurve12.curve(peaks, Double(g.size.width), Double(g.size.height))
            ZStack(alignment: .bottomLeading) {
                ForEach(quiet.indices, id: \.self) { k in
                    let a: Double = (quiet[k].0 - 6) / 16, b: Double = (quiet[k].1 - 6) / 16
                    RoundedRectangle(cornerRadius: 3).fill(LinearGradient(colors: [Color.white.opacity(on ? 0.06 : 0), Color.white.opacity(on ? 0.3 : 0)], startPoint: .top, endPoint: .bottom))
                        .frame(width: max(2, g.size.width * CGFloat(b - a)), height: g.size.height - 14)
                        .offset(x: g.size.width * CGFloat(a), y: -14)
                }
                CrowdCurve12.area(peaks, Double(g.size.width), Double(g.size.height))
                    .fill(LinearGradient(colors: [Color.white.opacity(0.14), .clear], startPoint: .top, endPoint: .bottom)).opacity(on ? 1 : 0)
                path.trim(from: 0, to: on ? 1 : 0).stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, lineCap: .round)).shadow(color: .white.opacity(0.6), radius: 4)
                HStack {
                    ForEach(["6点", "10点", "14点", "18点", "22点"], id: \.self) { t in
                        Text(t).font(.system(size: 9.5)).foregroundStyle(PS.ink3)
                        if t != "22点" { Spacer() }
                    }
                }
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.4).delay(0.2)) { on = true } }
    }
}

// MARK: ENTJ 运动员式吃法

struct AthleteView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var train = true
    @State private var pool: [Hist7.Food] = []
    @State private var shown = false

    private var weight: Double { h.profile?.weight ?? 60 }
    private var total: Double { h.T.protein }
    private var parts: [(String, Double, String)] {
        let per = total / 4
        let raw: [(String, Double, String)] = train
            ? [("早餐", per * 0.9, "起床后 1 小时内"), ("午餐", per * 1.1, "练前 2–3 小时"), ("练后", per, "练完 2 小时内"), ("晚餐", per, "睡前 2 小时")]
            : [("早餐", per, "起床后 1 小时内"), ("午餐", per * 1.1, "正常吃"), ("加餐", per * 0.8, "下午 3–4 点"), ("晚餐", per * 1.1, "睡前 2 小时")]
        // 前三顿取整，最后一顿补齐，四个数加起来正好等于目标
        var out: [(String, Double, String)] = []
        var used: Double = 0
        for (i, x) in raw.enumerated() {
            let v: Double = i < raw.count - 1 ? x.1.rounded() : (total.rounded() - used)
            used += v; out.append((x.0, v, x.2))
        }
        return out
    }
    private var cheap: [Hist7.Food] {
        Array(pool.filter { $0.p >= 6 && $0.price > 0 }.sorted { $0.p / $0.price > $1.p / $1.price }.prefix(4))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Num8(text: Fmt.n(total), unit: "g 蛋白 / 天", glow: red8, size: 44)
                    Spacer()
                    Text("约 \(Fmt.one(total / max(1, weight))) g/公斤").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                }
                Text("运动员的做法不是吃得更多，是分得更匀：每顿 \(Fmt.n(weight * 0.3))–\(Fmt.n(weight * 0.4)) 克，隔 3–5 小时一次。").font(.system(size: 13.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).glassCard(cornerRadius: 24)
            HStack(spacing: 8) {
                Chip8(t: "今天练", on: train) { withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { train = true } }
                Chip8(t: "休息日", on: !train) { withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { train = false } }
            }
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(parts.enumerated()), id: \.offset) { i, x in column(x, i) }
            }
            .frame(height: 210).padding(16).glassCard(cornerRadius: 22)
            if !cheap.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Cap8(t: "按学生预算，最划算的蛋白")
                    ForEach(cheap, id: \.id) { f in
                        HStack(spacing: 12) {
                            FoodIcon(id: f.id, size: 30)
                            Text(clean8(f.n)).font(.system(size: 14.5)).foregroundStyle(.white)
                            Spacer()
                            Text("\(Fmt.one(f.p))g · ¥\(Fmt.yuan(f.price))").font(.system(size: 13, weight: .light, design: .rounded)).foregroundStyle(PS.ink2).monospacedDigit()
                        }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
            Note8(t: "每顿 0.3–0.4 g/公斤、全天 1.6 g/公斤左右是运动营养里常用的建议（国际运动营养学会）。你的总目标还是按「目标」里设的算。")
        }
        .task {
            pool = (await model.hist7(1))?.pool ?? []
            try? await Task.sleep(for: .milliseconds(120)); shown = true
        }
    }

    private func column(_ x: (String, Double, String), _ i: Int) -> some View {
        let top = max(1, parts.map { $0.1 }.max() ?? 1)
        return VStack(spacing: 6) {
            Text(Fmt.n(x.1)).font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
            Capsule().fill(LinearGradient(colors: [red8, red8.opacity(0.25)], startPoint: .top, endPoint: .bottom))
                .frame(width: 10, height: shown ? CGFloat(x.1 / top) * 110 : 4)
                .shadow(color: red8.opacity(0.6), radius: 6)
                .animation(.spring(response: 0.8, dampingFraction: 0.8).delay(Double(i) * 0.08), value: shown)
                .animation(.spring(response: 0.6, dampingFraction: 0.85), value: train)
            Text(x.0).font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
            Text(x.2).font(.system(size: 10)).foregroundStyle(PS.ink3).multilineTextAlignment(.center).lineLimit(2).frame(height: 28, alignment: .top)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: ENFJ 合买

struct GroupBuyView: View {
    struct Buy: Codable, Hashable, Identifiable { var id = UUID().uuidString; var n: String; var total: Double; var parts: Double; var solo: Double; var people: Int }
    private let box = Box8<[Buy]>(key: "fp.p12.buy", empty: [])
    @State private var list: [Buy] = []
    @State private var n = ""
    @State private var total = ""
    @State private var parts = ""
    @State private var solo = ""
    @State private var people = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let b = list.first { hero(b) }
            ForEach(list.dropFirst()) { b in small(b) }
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "发起一次合买")
                Field8(ph: "买什么，比如：乳清蛋白粉 5 磅", text: $n)
                HStack(spacing: 8) {
                    Field8(ph: "合买总价", text: $total, num: true)
                    Field8(ph: "一共几份", text: $parts, num: true)
                    Field8(ph: "单买一份", text: $solo, num: true)
                }
                HStack {
                    Text("\(people) 个人分").font(.system(size: 14.5)).foregroundStyle(.white)
                    Spacer()
                    Stepper("", value: $people, in: 2...12).labelsHidden()
                }
                Btn8(t: "算一下", primary: false) { add() }
            }
            .padding(16).glassCard(cornerRadius: 22)
            Note8(t: "每人出 = 总价 ÷ 人数；省下的 = (单买一份 − 合买一份) × 每人分到的份数。")
        }
        .onAppear {
            list = box.load()
            if list.isEmpty && LaunchArgs.has("-fpPerk") {
                list = [Buy(n: "乳清蛋白粉 5 磅", total: 399, parts: 75, solo: 8.6, people: 3), Buy(n: "即食鸡胸 30 袋", total: 108, parts: 30, solo: 4.5, people: 4)]
            }
        }
    }

    private func calc(_ b: Buy) -> (Double, Double, Double) {
        let each = b.total / Double(max(1, b.people))
        let per = b.parts > 0 ? b.total / b.parts : 0
        let mine = b.parts / Double(max(1, b.people))
        return (each, per, max(0, (b.solo - per) * mine))
    }

    private func hero(_ b: Buy) -> some View {
        let c = calc(b)
        return VStack(alignment: .leading, spacing: 14) {
            Text(b.n).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) { Cap8(t: "每人出"); Num8(text: "¥\(Fmt.n(c.0))", glow: blue8, size: 40).shadow(color: blue8.opacity(0.5), radius: 10) }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) { Cap8(t: "每人省下"); Text("¥\(Fmt.n(c.2))").font(.system(size: 28, weight: .light, design: .rounded)).foregroundStyle(blue8).shadow(color: blue8.opacity(0.7), radius: 10) }
            }
            HStack(spacing: 4) {
                ForEach(0..<b.people, id: \.self) { _ in Capsule().fill(blue8.opacity(0.85)).frame(height: 5).shadow(color: blue8.opacity(0.6), radius: 3) }
            }
            Text("合买一份 ¥\(Fmt.yuan(c.1))，单买 ¥\(Fmt.yuan(b.solo))；每人分 \(Fmt.one(b.parts / Double(max(1, b.people)))) 份").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
            ShareBtn12(t: "发到群里拉人", text: "一起合买 \(b.n)！总价 ¥\(Fmt.n(b.total))，\(b.people) 个人每人 ¥\(Fmt.n(c.0))，比单买每人省 ¥\(Fmt.n(c.2))。要的扣 1～（饭票算的）")
        }
        .padding(18).glassCard(cornerRadius: 24)
    }

    private func small(_ b: Buy) -> some View {
        let c = calc(b)
        return HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(b.n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                Text("\(b.people) 人 · 每人省 ¥\(Fmt.n(c.2))").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            Spacer()
            Text("¥\(Fmt.n(c.0))").font(.system(size: 20, weight: .thin, design: .rounded)).foregroundStyle(.white)
            Button { withAnimation { list.removeAll { $0.id == b.id } }; box.save(list) } label: { Image(systemName: "xmark").font(.system(size: 11)).foregroundStyle(PS.ink3).frame(width: 28, height: 28) }.buttonStyle(.plain)
        }
        .padding(16).glassCard(cornerRadius: 20)
    }

    private func add() {
        let name = n.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, n8(total) > 0 else { return }
        let b = Buy(n: name, total: n8(total), parts: max(1, n8(parts)), solo: n8(solo), people: people)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.84)) { list.insert(b, at: 0) }
        n = ""; total = ""; parts = ""; solo = ""; box.save(list); Tap8.go()
    }
}

// MARK: INTP 熬夜后怎么吃

struct LateFixView: View {
    @State private var slept = 2   // 0 十二点 1 一点 2 两点 3 三点以后 4 通宵
    private let names = ["12 点", "1 点", "2 点", "3 点后", "通宵"]
    @State private var shown = false

    private var steps: [(String, String, String)] {
        var s: [(String, String, String)] = [
            ("起床", "先喝一大杯水", "睡少了容易轻微脱水，头昏有一部分是渴。"),
            ("早餐", "鸡蛋或牛奶 + 燕麦 / 全麦面包", "蛋白 + 慢一点的碳水，上午不容易犯困。证据：中"),
            ("上午", "咖啡最多一杯，\(slept >= 3 ? "11 点前" : "下午 2 点前")喝完", "咖啡因要 5 小时左右才代谢掉一半，喝晚了今晚又睡不着。证据：强"),
            ("午饭", "正常吃，别吃到很撑", "吃太饱下午更困，七八分饱。"),
        ]
        if slept >= 2 { s.append(("午后", "能睡就睡 20 分钟", "超过 30 分钟醒来更晕。证据：中")) }
        s.append(("下午", "想吃甜的就吃一份水果", "睡不够时饥饿素会升高，特别想吃甜的高热量的，是身体的反应，不是你意志力差。证据：中"))
        s.append(("晚上", "今晚早点睡，不用补吃", "缺的觉一晚补不回来，但早睡一小时就舒服很多。"))
        return s
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "昨晚几点睡的")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(names.indices, id: \.self) { i in Chip8(t: names[i], on: slept == i) { withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { slept = i } } } }
                }
                VStack(spacing: 4) {
                    EnergyCurve12(dip: Double(slept)).frame(height: 84)
                    HStack {
                        ForEach(["起床", "中午", "下午", "晚上"], id: \.self) { t in
                            Text(t).font(.system(size: 9.5)).foregroundStyle(PS.ink3)
                            if t != "晚上" { Spacer() }
                        }
                    }
                }
                Text(slept >= 3 ? "今天精神会在下午 2–4 点最低，那时候别安排要动脑的事。" : "下午 2–3 点会有一个小低谷，正常。").font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).glassCard(cornerRadius: 22)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, x in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            Dot8(color: .white, size: 6).padding(.top, 6)
                            if i < steps.count - 1 { Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1).frame(maxHeight: .infinity) }
                        }
                        .frame(width: 10)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(x.0).font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                            Text(x.1).font(.system(size: 15.5, weight: .medium)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                            Text(x.2).font(.system(size: 12.5)).foregroundStyle(PS.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.bottom, 14)
                    }
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            .id(slept).transition(.opacity)
            Note8(t: "「证据」是说这条建议背后的研究有多扎实。熬夜偶尔一次没关系，常常这样的话，先想办法早点睡。")
        }
    }
}

/// 一天的精神曲线：睡得越晚，下午那个坑越深
private struct EnergyCurve12: View {
    let dip: Double
    static func curve(_ dip: Double, _ W: Double, _ H: Double) -> Path {
        var p = Path()
        for i in 0...100 {
            let x: Double = Double(i) / 100
            let base: Double = 0.55 + 0.25 * sin(x * Double.pi)
            let z: Double = (x - 0.55) / 0.12
            let d: Double = (0.12 + dip * 0.07) * exp(-z * z)
            let y: Double = base - d - (dip * 0.04) * x
            let pt = CGPoint(x: W * x, y: H * (1 - y))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
    var body: some View {
        GeometryReader { g in
            let path = EnergyCurve12.curve(dip, Double(g.size.width), Double(g.size.height))
            path.stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, lineCap: .round)).shadow(color: .white.opacity(0.6), radius: 5)
                .animation(.spring(response: 0.8, dampingFraction: 0.85), value: dip)
        }
    }
}

// MARK: INFP 心情和胃口

struct MoodAppetiteView: View {
    @State private var page = 0
    private let cards: [(String, String, String, String)] = [
        ("难过的时候吃不下", "伤心、紧张的时候，身体会先顾着「应付眼前的事」，消化排在后面，所以胃口一下没了。", "这很正常。能吃几口就吃几口，喝点热的，等心情缓过来，胃口也会回来。", "证据：中"),
        ("压力大时想吃甜的", "压力大的时候，身体会想要快一点的能量，甜的、油的东西最快，所以会特别想吃。", "想吃就吃一点，不用骂自己。可以先选一份水果或酸奶，慢慢吃。", "证据：中"),
        ("没睡好更容易饿", "睡得少的那天，让人觉得饿的激素会多一点、让人觉得饱的会少一点。", "所以那天多吃了一点，是身体在要能量，不是你没管住嘴。", "证据：中"),
        ("无聊的时候嘴馋", "无聊时想吃东西，很多时候是想要一点「刺激」，不一定是饿。", "先问自己一句：是肚子饿，还是心里空？两种都没关系，只是知道了更好选。", "证据：弱"),
        ("吃多了不用自责", "一顿吃多了，对身体的影响很小，反而是自责会让人想「破罐子破摔」。", "下一顿正常吃就好。你本来就很好，一顿饭说明不了什么。", "温柔提醒"),
    ]

    var body: some View {
        VStack(spacing: 14) {
            TabView(selection: $page) {
                ForEach(cards.indices, id: \.self) { i in card(i).padding(.horizontal, 2).tag(i) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 430)
            HStack(spacing: 8) {
                ForEach(cards.indices, id: \.self) { i in
                    Capsule().fill(Color.white.opacity(i == page ? 0.95 : 0.2)).frame(width: i == page ? 18 : 6, height: 6)
                        .shadow(color: .white.opacity(i == page ? 0.6 : 0), radius: 4)
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: page)
            Note8(t: "左右滑看下一张。这里不记任何东西，只是想让你知道：心情会影响胃口，这不是你的错。")
        }
        .onAppear { if LaunchArgs.has("-fpPerkDemo") { Task { for k in 1..<(cards.count * 2) { try? await Task.sleep(for: .seconds(3.2)); withAnimation(.spring(response: 0.6, dampingFraction: 0.86)) { page = k % cards.count } } } } }
    }

    private func card(_ i: Int) -> some View {
        let c = cards[i]
        return VStack(alignment: .leading, spacing: 18) {
            MoodGlow12(i: i).frame(height: 120).frame(maxWidth: .infinity)
            Text(c.0).font(.system(size: 26, weight: .thin)).foregroundStyle(.white)
            Text(c.1).font(.system(size: 15)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(3)
            Text(c.2).font(.system(size: 15, weight: .medium)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true).lineSpacing(3)
            Spacer(minLength: 0)
            Text(c.3).font(.system(size: 11.5)).foregroundStyle(PS.ink3)
        }
        .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glassCard(cornerRadius: 26)
    }
}

/// 每张卡顶上一种光，跟着卡的意思动：
/// 0 难过吃不下：一颗光慢慢往下沉、变暗，又浮上来
/// 1 压力想吃甜：一圈小光点绕着中心急促地转
/// 2 没睡好更饿：光被一片暗影慢慢遮住一半（像月食）
/// 3 无聊嘴馋：一颗光到处飘，后面拖着淡淡的尾巴
/// 4 吃多了不自责：光从中心一圈圈慢慢放开
private struct MoodGlow12: View {
    let i: Int
    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                MoodGlow12.draw(&ctx, Double(size.width), Double(size.height), tl.date.timeIntervalSinceReferenceDate, i)
            }
        }
        .allowsHitTesting(false)
    }

    private static func dot(_ ctx: inout GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ a: Double) {
        let g = Gradient(colors: [Color.white.opacity(a * 0.5), Color.white.opacity(0)])
        ctx.fill(Path(ellipseIn: CGRect(x: x - r * 5, y: y - r * 5, width: r * 10, height: r * 10)),
                 with: .radialGradient(g, center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r * 5))
        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color.white.opacity(a)))
    }

    static func draw(_ ctx: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ i: Int) {
        let cx: Double = W / 2, cy: Double = H / 2
        switch i {
        case 0:
            let k: Double = sin(t * 0.55) * 0.5 + 0.5
            dot(&ctx, cx, cy - 18 + k * 36, 7, 0.95 - k * 0.55)
        case 1:
            for j in 0..<9 {
                let ang: Double = t * 2.6 + Double(j) / 9 * 2 * Double.pi
                let rr: Double = 30 + 6 * sin(t * 9 + Double(j))
                dot(&ctx, cx + cos(ang) * rr, cy + sin(ang) * rr, 2.2, 0.75)
            }
            dot(&ctx, cx, cy, 4, 0.9)
        case 2:
            dot(&ctx, cx, cy, 11, 0.9)
            let k: Double = sin(t * 0.4) * 0.5 + 0.5
            let ox: Double = cx - 26 + k * 30
            ctx.fill(Path(ellipseIn: CGRect(x: ox - 13, y: cy - 13, width: 26, height: 26)), with: .color(Color(white: 0.07)))
        case 3:
            for j in 0..<14 {
                let tt: Double = t - Double(j) * 0.07
                let x: Double = cx + sin(tt * 0.9) * 70 + sin(tt * 2.1) * 12
                let y: Double = cy + cos(tt * 1.3) * 22
                let a: Double = j == 0 ? 0.95 : 0.35 * (1 - Double(j) / 14)
                dot(&ctx, x, y, j == 0 ? 5 : 2.5, a)
            }
        default:
            for j in 0..<3 {
                let ph: Double = (t * 0.35 + Double(j) / 3).truncatingRemainder(dividingBy: 1)
                let r: Double = 8 + ph * 52
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(Color.white.opacity(0.45 * (1 - ph))), lineWidth: 1)
            }
            dot(&ctx, cx, cy, 6, 0.95)
        }
    }
}

// MARK: ENTP 混搭一天

struct MixDayView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct Pick: Hashable { let slot: String; let f: Hist7.Food; let q: Double }
    @State private var pool: [Hist7.Food] = []
    @State private var day: [Pick] = []
    @State private var spin = 0

    private var p: Double { day.reduce(0) { $0 + $1.f.p * $1.q } }
    private var k: Double { day.reduce(0) { $0 + Double($1.f.k) * $1.q } }
    private var cash: Double { day.reduce(0) { $0 + $1.f.price * $1.q } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                stat(Fmt.n(p), "g 蛋白", red8, p / max(1, h.T.protein))
                stat(Fmt.n(k), "千卡", green8, k / max(1, h.T.kcal))
                stat(Fmt.yuan(cash), "元", blue8, cash / max(1, h.budget))
            }
            .padding(16).glassCard(cornerRadius: 22)
            ForEach(slots12, id: \.self) { s in
                let ps = day.filter { $0.slot == s }
                if !ps.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(slotName12[s] ?? s).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                        ForEach(ps, id: \.self) { x in
                            HStack(spacing: 12) {
                                FoodIcon(id: x.f.id, size: 32)
                                Text(clean8(x.f.n)).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                                Text(where12(x.f)).font(.system(size: 11, weight: .medium)).foregroundStyle(PS.ink2)
                                    .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5))
                                Spacer()
                                Text("× \(Fmt.one(x.q))").font(.system(size: 14, weight: .light, design: .rounded)).foregroundStyle(PS.ink2)
                            }
                        }
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 14)), removal: .opacity))
                    .id("\(s)-\(spin)")
                }
            }
            Btn8(t: "再摇一次") { roll() }
            Note8(t: "每顿从不同的地方挑：食堂、外面买的、宿舍里的，尽量凑够今天的蛋白、不超今天的饭钱。只是给你看看，不会改今天的计划。")
        }
        .task {
            pool = (await model.hist7(1))?.pool ?? []
            roll()
        }
    }

    private func where12(_ f: Hist7.Food) -> String {
        if f.id.hasPrefix("c_") { return "食堂" }
        if f.id.hasPrefix("o_") { return "外面" }
        return "宿舍"
    }

    private func stat(_ v: String, _ u: String, _ c: Color, _ r: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(v).font(.system(size: 26, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().contentTransition(.numericText())
                Text(u).font(.system(size: 10.5)).foregroundStyle(PS.ink3)
            }
            Bar8(v: r, color: r > 1.08 && c == blue8 ? orange8 : c)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func roll() {
        guard !pool.isEmpty else { return }
        var best: [Pick] = []; var bestScore = -1e9
        for _ in 0..<160 {
            var d: [Pick] = []
            var used = Set<String>()
            for s in slots12 {
                let fit = pool.filter { ($0.s ?? "").contains(s) && !used.contains($0.id) }
                let n = s == "s" ? 1 : 2
                for _ in 0..<n {
                    guard let f = fit.filter({ !used.contains($0.id) }).randomElement() else { break }
                    used.insert(f.id); d.append(Pick(slot: s, f: f, q: f.p >= 15 ? 1 : (f.p >= 6 ? 2 : 1)))
                }
            }
            var pp: Double = 0, cc: Double = 0
            for x in d { pp += x.f.p * x.q; cc += x.f.price * x.q }
            let kinds: Double = Double(Set(d.map { where12($0.f) }).count)
            let over: Double = max(0, cc - h.budget)
            let sc: Double = -abs(pp - h.T.protein) - over * 4 + kinds * 8
            if sc > bestScore { bestScore = sc; best = d }
        }
        Tap8.go()
        withAnimation(.spring(response: 0.55, dampingFraction: 0.84)) { day = best; spin += 1 }
    }
}

// MARK: ENFP 自由周

struct FreeWeekView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("fp.p12.free") private var start = ""
    @State private var days: [Hist7.Day] = []
    @State private var glow = false

    private var dayN: Int {
        guard !start.isEmpty, let a = Self.f.date(from: start), let b = Self.f.date(from: today) else { return 0 }
        return (Calendar.current.dateComponents([.day], from: a, to: b).day ?? 0) + 1
    }
    private static let f: DateFormatter = { let x = DateFormatter(); x.dateFormat = "yyyy-MM-dd"; x.locale = Locale(identifier: "en_US_POSIX"); return x }()
    /// 用引擎自己的「今天」（截图示例数据时引擎的日期和手机不一样）
    private var today: String { days.last?.d ?? AppModel.today }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if start.isEmpty || dayN > 7 || dayN < 1 { intro } else { running }
        }
        .task {
            days = (await model.hist7(7))?.days ?? []
            if LaunchArgs.has("-fpPerk") {
                start = Self.f.string(from: Calendar.current.date(byAdding: .day, value: -3, to: Self.f.date(from: today) ?? Date()) ?? Date())
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { glow = true } }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 14) {
            Circle().fill(Color.white).frame(width: 14, height: 14).shadow(color: .white.opacity(0.9), radius: glow ? 22 : 8)
                .frame(maxWidth: .infinity).padding(.vertical, 26)
            Text(dayN > 7 ? "自由周结束了" : "给自己放一周假").font(.system(size: 28, weight: .thin)).foregroundStyle(.white)
            Text(dayN > 7 ? "这一周你照样好好吃了饭。想再来一周，随时开始。" : "这一页 7 天里不出现任何数字：不看克数、不看千卡、不看钱，只看你好好吃了几顿。").font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            Btn8(t: dayN > 7 ? "再来一周" : "开始自由周") { withAnimation(.spring(response: 0.6, dampingFraction: 0.85)) { start = today } }
        }
        .padding(20).glassCard(cornerRadius: 26)
    }

    private var running: some View {
        let byDate = Dictionary(days.map { ($0.d, $0) }, uniquingKeysWith: { a, _ in a })
        let base = Self.f.date(from: start) ?? Date()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("自由周 · 第 \(dayN) 天").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                Text("今天也好好吃饭了吗").font(.system(size: 28, weight: .thin)).foregroundStyle(.white)
                    .shadow(color: .white.opacity(glow ? 0.3 : 0.08), radius: 14)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let d = Calendar.current.date(byAdding: .day, value: i, to: base) ?? base
                    let ds = Self.f.string(from: d)
                    let slotsEaten = Set((byDate[ds]?.items ?? []).map(\.slot))
                    VStack(spacing: 8) {
                        VStack(spacing: 7) {
                            ForEach(slots12.reversed(), id: \.self) { s in
                                Circle().fill(slotsEaten.contains(s) ? Color.white : Color.white.opacity(i < dayN ? 0.1 : 0.04))
                                    .frame(width: 9, height: 9)
                                    .shadow(color: .white.opacity(slotsEaten.contains(s) ? 0.85 : 0), radius: 6)
                            }
                        }
                        Text("\(i + 1)").font(.system(size: 11, weight: i + 1 == dayN ? .semibold : .regular)).foregroundStyle(i + 1 == dayN ? .white : PS.ink3)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 18).glassCard(cornerRadius: 22)
            Note8(t: "每一颗光是一顿好好吃了的饭（从下往上：早餐、午餐、加餐、晚餐）。首页的数字照常，这一页只是给你一个不用算的角落。")
            Btn8(t: "提前结束", primary: false) { withAnimation { start = "" } }
        }
    }
}
