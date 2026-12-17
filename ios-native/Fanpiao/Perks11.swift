import SwiftUI

// MARK: - 6.16 每型专属功能 · 第十一批（每型再加 1 个；从「MBTI 方案」每型 30 项里挑、和前十批不重复，都只在手机上算）
//
// ISTJ 记录核对       ISFJ 家的味道       ESTJ 目标加码       ESFJ 宿舍零食柜
// ISTP 打字就记       ISFP 口感偏好       ESTP 多练多吃       ESFP 活动日方案
// INTJ 方案评分       INFJ 心情和吃饭     ENTJ 考试周作战     ENFJ 投票选店
// INTP 漏饭预测       INFP 只要一顿好的   ENTP 饭桌辩论       ENFP 周末聚会方案
// 共用的小零件在 Perks8.swift。

extension Perk {
    static let meta11: [Perk: PerkMeta6] = [
        .checkLog: .init(owner: "ISTJ", name: "记录核对", sub: "今天记的和平时差很多时，问一句是不是记错了", icon: "checkmark.seal", glyph: "核"),
        .homeTaste: .init(owner: "ISFJ", name: "家的味道", sub: "记下家里常吃的菜，想家时找学校里最像的", icon: "house.and.flag", glyph: "家"),
        .levelUp: .init(owner: "ESTJ", name: "目标加码", sub: "连着两周都吃够了，建议把目标往上调一点", icon: "arrow.up.right.circle", glyph: "加"),
        .snackShelf: .init(owner: "ESFJ", name: "宿舍零食柜", sub: "大家一起买的零食，谁吃了几份、该出多少钱", icon: "basket", glyph: "零"),
        .typeLog: .init(owner: "ISTP", name: "打字就记", sub: "打「鸡胸 200」，回车就记好", icon: "keyboard", glyph: "打"),
        .texture: .init(owner: "ISFP", name: "口感偏好", sub: "喜欢脆的、软的还是有嚼劲的，按口感挑", icon: "hand.tap", glyph: "口"),
        .burnEat: .init(owner: "ESTP", name: "多练多吃", sub: "今天练掉的热量，换算成能多吃多少", icon: "flame", glyph: "燃"),
        .eventDay: .init(owner: "ESFP", name: "活动日方案", sub: "演唱会、运动会那天，什么时候吃、吃什么", icon: "calendar.badge.clock", glyph: "演"),
        .tierScore: .init(owner: "INTJ", name: "方案评分", sub: "三档按营养、价钱、方便打分，看综合哪档最好", icon: "star.leadinghalf.filled", glyph: "评"),
        .moodFood: .init(owner: "INFJ", name: "心情和吃饭", sub: "心情低的那几天吃得怎么样，看见自己的规律", icon: "waveform.path.ecg", glyph: "察"),
        .examMode: .init(owner: "ENTJ", name: "考试周作战", sub: "再忙蛋白也不掉：最省时间的吃法", icon: "pencil.and.list.clipboard", glyph: "考"),
        .vote: .init(owner: "ENFJ", name: "投票选店", sub: "一起吃饭去哪家，发到群里大家投", icon: "hand.raised.fingers.spread", glyph: "投"),
        .missPredict: .init(owner: "INTP", name: "漏饭预测", sub: "按最近的记录，猜今天最可能漏哪一顿", icon: "clock.badge.questionmark", glyph: "漏"),
        .oneGood: .init(owner: "INFP", name: "只要一顿好的", sub: "状态不好的日子，只要好好吃一顿就够了", icon: "moon.circle", glyph: "一"),
        .debate: .init(owner: "ENTP", name: "饭桌辩论", sub: "夜宵该不该吃？两边的理由和靠谱的办法", icon: "bubble.left.and.bubble.right", glyph: "辩"),
        .weekendOut: .init(owner: "ENFP", name: "周末聚会方案", sub: "火锅、烧烤、自助……开心吃又不过头", icon: "fork.knife.circle", glyph: "周"),
    ]
}

struct Perk11View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .checkLog: CheckLogView(h: h)
        case .homeTaste: HomeTasteView()
        case .levelUp: LevelUpView(h: h)
        case .snackShelf: SnackShelfView()
        case .typeLog: TypeLogView()
        case .texture: TextureView()
        case .burnEat: BurnEatView(h: h)
        case .eventDay: StepsPerk11(sets: Steps11.events, head: "有活动的那天", line: "活动那天最怕两件事：饿着去、散场后乱吃。提前垫一口，结束后好好吃一顿。")
        case .tierScore: TierScoreView()
        case .moodFood: MoodFoodView(h: h)
        case .examMode: ExamModeView(h: h)
        case .vote: VoteView()
        case .missPredict: MissPredictView(h: h)
        case .oneGood: OneGoodView(h: h)
        case .debate: DebateView()
        case .weekendOut: StepsPerk11(sets: Steps11.weekend, head: "周末出去吃", line: "和朋友吃饭是开心的事。不用补偿，也不用饿一天，第二天正常吃就好。")
        default: Perk12View(perk: perk, h: h)
        }
    }
}

private let slotName11: [String: String] = ["b": "早餐", "l": "午餐", "s": "加餐", "d": "晚餐"]
private func p11(_ d: Hist7.Day) -> Double { d.items.reduce(0) { $0 + $1.p } }

/// 页面最上面的一句话卡片：细的大字 + 灰色说明
private struct Head11: View {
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

// MARK: ISTJ 记录核对

struct CheckLogView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct Row: Identifiable { let id: String; let n: String; let slot: String; let qty: Double; let usual: Double; let cash: Double; let usualCash: Double
        var odd: Bool { (usual > 0 && (qty >= usual * 1.4 || qty <= usual * 0.6)) || (usualCash > 0.5 && cash >= usualCash * 2.5) }
    }
    @State private var rows: [Row]?
    @State private var dayK: (Double, Double) = (0, 0)
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let rows {
                let odd = rows.filter(\.odd)
                Head11(big: rows.isEmpty ? "今天还没记" : odd.isEmpty ? "都对得上" : "有 \(odd.count) 样要看一眼",
                       line: rows.isEmpty ? "记了以后，这里会和你最近 30 天的习惯对一对。" : odd.isEmpty ? "今天记的每一样，份数和价钱都和平时差不多。" : "下面标了光点的，和你平时差得比较多，是不是多按了一下？")
                if !rows.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                            line(r).opacity(shown ? 1 : 0).offset(y: shown ? 0 : 8)
                                .animation(.spring(response: 0.5, dampingFraction: 0.86).delay(Double(i) * 0.05), value: shown)
                            if i < rows.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
                    if dayK.1 > 0 {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) { Cap8(t: "今天一共"); Num8(text: Fmt.n(dayK.0), unit: "千卡", glow: green8, size: 30) }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) { Cap8(t: "平时一天"); Num8(text: Fmt.n(dayK.1), unit: "千卡", size: 22).opacity(0.7); Text(dayK.0 < dayK.1 * 0.75 ? "今天还没吃完，晚点再看" : dayK.0 > dayK.1 * 1.3 ? "比平时多不少" : "差不多").font(.system(size: 11.5)).foregroundStyle(dayK.0 > dayK.1 * 1.3 ? orange8 : PS.ink3) }
                        }
                        .padding(16).glassCard(cornerRadius: 20)
                    }
                }
                Note8(t: "多四成或少四成以上会亮橙点。只是提醒，不会改你的记录。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(30), let today = hs.days.last else { rows = []; return }
            var qs: [String: [Double]] = [:], cs: [String: [Double]] = [:]
            var ks: [Double] = []
            for d in hs.days.dropLast() where !d.items.isEmpty {
                ks.append(d.items.reduce(0) { $0 + $1.k })
                for it in d.items { qs[it.id, default: []].append(it.qty); cs[it.id, default: []].append(it.cash) }
            }
            func med(_ a: [Double]?) -> Double { guard let a, !a.isEmpty else { return 0 }; let s = a.sorted(); return s[s.count / 2] }
            rows = today.items.enumerated().map { i, it in
                Row(id: "\(it.id)-\(i)", n: clean8(it.n), slot: it.slot, qty: it.qty, usual: med(qs[it.id]), cash: it.cash, usualCash: med(cs[it.id]))
            }
            dayK = (today.items.reduce(0) { $0 + $1.k }, ks.isEmpty ? 0 : ks.reduce(0, +) / Double(ks.count))
            try? await Task.sleep(for: .milliseconds(120)); shown = true
        }
    }

    private func line(_ r: Row) -> some View {
        HStack(spacing: 12) {
            Dot8(color: r.odd ? orange8 : Color.white.opacity(0.35), size: r.odd ? 7 : 5).frame(width: 12)
            VStack(alignment: .leading, spacing: 3) {
                Text(r.n).font(.system(size: 15.5, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                Text(r.usual > 0 ? "\(slotName11[r.slot] ?? "") · 平时 \(Fmt.one(r.usual)) 份" : "\(slotName11[r.slot] ?? "") · 第一次记").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(Fmt.one(r.qty)) 份").font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                if r.odd { Text(r.qty >= r.usual * 1.4 || r.cash >= r.usualCash * 2.5 ? "比平时多不少" : "比平时少不少").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(orange8) }
            }
        }
        .padding(.vertical, 11)
    }
}

// MARK: ISFJ 家的味道

struct HomeTasteView: View {
    private let box = Box8<[String]>(key: "fp.p11.home", empty: [])
    @State private var dishes: [String] = []
    @State private var input = ""
    @State private var open: String?

    static let map: [(k: [String], school: String, dorm: String)] = [
        (["番茄", "西红柿"], "食堂番茄炒蛋、番茄牛腩", "鸡蛋 + 番茄，电锅煮个番茄蛋汤"),
        (["饺子", "馄饨", "云吞"], "食堂水饺窗口、馄饨", "速冻水饺，煮 8 分钟，配醋和蒜"),
        (["排骨", "汤", "炖"], "食堂的炖汤、砂锅", "冬瓜 / 玉米 + 即食鸡胸，电锅炖一锅"),
        (["红烧", "肉"], "食堂红烧肉，挑瘦的那几块", "卤蛋 + 即食鸭腿，配米饭"),
        (["鱼"], "食堂清蒸鱼、酸菜鱼（少喝汤）", "金枪鱼罐头拌饭"),
        (["豆腐"], "食堂麻婆豆腐、家常豆腐", "北豆腐切块，电锅加酱油蒸一下"),
        (["面", "面条"], "牛肉面、番茄鸡蛋面", "挂面 + 鸡蛋 + 青菜，一锅煮"),
        (["粥", "稀饭"], "早餐的小米粥、皮蛋瘦肉粥", "燕麦片冲热牛奶，加一个鸡蛋"),
        (["包子", "馒头", "花卷"], "早餐的肉包子、馒头", "速冻包子，电锅蒸 15 分钟"),
        (["鸡"], "食堂宫保鸡丁、白切鸡", "即食鸡胸切片，配一碗热汤"),
        (["青菜", "炒菜", "白菜"], "食堂素菜窗口挑绿叶菜", "娃娃菜，电锅加蒜蒸 5 分钟"),
        (["蛋"], "食堂炒蛋、茶叶蛋", "电锅煮两个鸡蛋，10 分钟"),
    ]
    static func match(_ d: String) -> (String, String) {
        for m in map where m.k.contains(where: { d.contains($0) }) { return (m.school, m.dorm) }
        return ("食堂找带「\(d.prefix(2))」的菜，配一碗热汤", "问问家里怎么做的，挑一样宿舍能做的步骤")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Head11(big: "想家的时候", line: "写下家里常做的菜。饭票帮你找学校里最像的那一口，和宿舍能做的简单版本。")
            HStack(spacing: 8) {
                Field8(ph: "比如：外婆的红烧肉", text: $input)
                Button { add() } label: {
                    Image(systemName: "plus").font(.system(size: 16, weight: .medium)).foregroundStyle(.black)
                        .frame(width: 44, height: 44).background(Circle().fill(PS.done))
                }
                .buttonStyle(.press(0.9)).disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if dishes.isEmpty { Empty8(t: "还没写。想到一道就写一道。") }
            ForEach(dishes, id: \.self) { d in card(d) }
            Note8(t: "味道比不上家里，但热乎、有蛋白，吃完会好受一点。（只存在这台手机上）")
        }
        .onAppear {
            dishes = box.load()
            if dishes.isEmpty && LaunchArgs.has("-fpPerk") { dishes = ["妈妈做的番茄炒蛋", "过年包的饺子", "排骨汤"]; open = dishes.first }
        }
    }

    private func add() {
        let t = input.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !dishes.contains(t) else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) { dishes.insert(t, at: 0); open = t }
        input = ""; box.save(dishes); Tap8.go()
    }

    private func card(_ d: String) -> some View {
        let on = open == d
        let m = Self.match(d)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(d).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .medium)).foregroundStyle(PS.ink3).rotationEffect(.degrees(on ? 180 : 0))
            }
            if on {
                VStack(alignment: .leading, spacing: 10) {
                    pair("在食堂", m.0, "fork.knife")
                    pair("在宿舍", m.1, "house")
                    Button {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { dishes.removeAll { $0 == d }; open = nil }
                        box.save(dishes)
                    } label: { Text("删掉这道").font(.system(size: 12.5)).foregroundStyle(PS.ink3) }
                    .buttonStyle(.plain)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { open = on ? nil : d } }
    }

    private func pair(_ t: String, _ v: String, _ icon: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 13, weight: .light)).foregroundStyle(.white).frame(width: 20).shadow(color: .white.opacity(0.6), radius: 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(PS.ink3)
                Text(v).font(.system(size: 14.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: ESTJ 目标加码

struct LevelUpView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var weeks: [[Bool?]]?
    @State private var shown = false

    var body: some View {
        let goal = max(1, h.T.protein)
        let next = (goal * 1.05 / 5).rounded() * 5
        VStack(alignment: .leading, spacing: 12) {
            if let weeks {
                let a = weeks[0].compactMap { $0 }.filter { $0 }.count, b = weeks[1].compactMap { $0 }.filter { $0 }.count
                let ready = a >= 5 && b >= 5
                VStack(alignment: .leading, spacing: 14) {
                    Cap8(t: ready ? "两周都稳住了" : "还差一点")
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Num8(text: Fmt.n(goal), unit: "g", glow: red8, size: ready ? 34 : 48).opacity(ready ? 0.55 : 1)
                        if ready {
                            Image(systemName: "arrow.right").font(.system(size: 16, weight: .light)).foregroundStyle(PS.ink2)
                            Num8(text: Fmt.n(next), unit: "g", glow: red8, size: 48)
                        }
                    }
                    Text(ready ? "连着两周每周都有 5 天以上吃够蛋白。可以试试把每天的蛋白目标提高到 \(Fmt.n(next)) 克（多 5%）。" : "每周吃够 5 天、连着两周，就可以考虑加码。上周 \(a) 天，这周 \(b) 天。")
                        .font(.system(size: 14.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)

                VStack(alignment: .leading, spacing: 14) {
                    week("上周", weeks[0], 0)
                    week("这周", weeks[1], 1)
                }
                .padding(16).glassCard(cornerRadius: 22)
                Note8(t: ready ? "想改的话：我的 → 目标。只是建议，不加也完全可以；考试周、生病时先别加。" : "吃够 = 当天蛋白到目标的 95%。光点亮的是吃够的天，暗圈是没吃够，没有圈是没记。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(14) else { weeks = [[], []]; return }
            let g = max(1, h.T.protein) * 0.95
            let v: [Bool?] = hs.days.suffix(14).map { $0.items.isEmpty ? nil : p11($0) >= g }
            let pad = Array(repeating: Bool?.none, count: max(0, 14 - v.count)) + v
            weeks = [Array(pad.prefix(7)), Array(pad.suffix(7))]
            try? await Task.sleep(for: .milliseconds(150)); shown = true
        }
    }

    private func week(_ t: String, _ v: [Bool?], _ row: Int) -> some View {
        HStack(spacing: 0) {
            Text(t).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3).frame(width: 40, alignment: .leading)
            ForEach(0..<7, id: \.self) { i in
                let x: Bool?? = i < v.count ? v[i] : nil
                ZStack {
                    if case .some(.some(let ok)) = x {
                        if ok { Dot8(color: red8, size: 10) } else { Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.8).frame(width: 10, height: 10) }
                    } else { Circle().fill(Color.white.opacity(0.05)).frame(width: 4, height: 4) }
                }
                .frame(maxWidth: .infinity, minHeight: 22)
                .scaleEffect(shown ? 1 : 0.3).opacity(shown ? 1 : 0)
                .animation(.spring(response: 0.5, dampingFraction: 0.7).delay(Double(row * 7 + i) * 0.03), value: shown)
            }
        }
    }
}

// MARK: ESFJ 宿舍零食柜

struct SnackShelfView: View {
    struct Snack: Codable, Hashable { var n: String; var price: Double; var eat: [String: Int] }
    struct Shelf: Codable { var people: [String]; var snacks: [Snack] }
    private let box = Box8<Shelf>(key: "fp.p11.shelf", empty: Shelf(people: ["我"], snacks: []))
    @State private var s = Shelf(people: ["我"], snacks: [])
    @State private var name = ""
    @State private var price = ""
    @State private var person = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            owe
            ForEach(Array(s.snacks.enumerated()), id: \.offset) { i, x in snackCard(i, x) }
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "加一样大家一起买的")
                HStack(spacing: 8) {
                    Field8(ph: "比如：一箱牛奶", text: $name)
                    Field8(ph: "总价", text: $price, num: true).frame(width: 84)
                }
                Btn8(t: "放进零食柜", primary: false) { addSnack() }
            }
            .padding(16).glassCard(cornerRadius: 20)
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "宿舍的人")
                FlowLayout8(spacing: 8) {
                    ForEach(s.people, id: \.self) { p in
                        Text(p).font(.system(size: 13.5)).foregroundStyle(.white).padding(.horizontal, 12).frame(height: 32)
                            .background(Capsule().fill(Color.white.opacity(0.06)))
                    }
                }
                HStack(spacing: 8) {
                    Field8(ph: "名字", text: $person)
                    Button { addPerson() } label: { Image(systemName: "plus").foregroundStyle(.black).frame(width: 40, height: 40).background(Circle().fill(PS.done)) }.buttonStyle(.press(0.9))
                }
            }
            .padding(16).glassCard(cornerRadius: 20)
            Note8(t: "每样零食按谁吃了几份分钱：总价 ÷ 一共几份 × 你吃的份数。点名字 +1 份，长按 −1。")
        }
        .onAppear {
            s = box.load()
            if s.snacks.isEmpty && LaunchArgs.has("-fpPerk") {
                s = Shelf(people: ["我", "小王", "阿杰", "小林"], snacks: [
                    Snack(n: "纯牛奶一箱", price: 52, eat: ["我": 6, "小王": 4, "阿杰": 2, "小林": 4]),
                    Snack(n: "每日坚果", price: 39.9, eat: ["我": 3, "小王": 5, "阿杰": 7, "小林": 0]),
                ])
            }
        }
    }

    private var owe: some View {
        let totals: [(String, Double)] = s.people.map { p in
            (p, s.snacks.reduce(0) { acc, x in
                let all = x.eat.values.reduce(0, +)
                return all > 0 ? acc + x.price * Double(x.eat[p] ?? 0) / Double(all) : acc
            })
        }
        let top = max(1, totals.map(\.1).max() ?? 1)
        return VStack(alignment: .leading, spacing: 12) {
            Cap8(t: "每人该出多少")
            ForEach(totals.indices, id: \.self) { k in
                let p = totals[k].0, v = totals[k].1
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(p).font(.system(size: 14.5)).foregroundStyle(.white)
                        Spacer()
                        Text("¥\(Fmt.yuan(v))").font(.system(size: 18, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                    }
                    Bar8(v: v / top, color: blue8)
                }
            }
            if !s.snacks.isEmpty {
                ShareLink(item: "宿舍零食柜结算：\n" + totals.map { "\($0.0) ¥\(Fmt.yuan($0.1))" }.joined(separator: "\n") + "\n（按每人吃了几份算，来自饭票）") {
                    Text("发到宿舍群").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 44).background(Capsule().fill(PS.done))
                }
                .buttonStyle(.press(0.97))
            }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func snackCard(_ i: Int, _ x: Snack) -> some View {
        let all = x.eat.values.reduce(0, +)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(x.n).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                Spacer()
                Text("¥\(Fmt.one(x.price)) · \(all) 份").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                Button { withAnimation { _ = s.snacks.remove(at: i) }; box.save(s) } label: { Image(systemName: "xmark").font(.system(size: 11)).foregroundStyle(PS.ink3).frame(width: 26, height: 26) }.buttonStyle(.plain)
            }
            FlowLayout8(spacing: 8) {
                ForEach(s.people, id: \.self) { p in
                    let n = x.eat[p] ?? 0
                    HStack(spacing: 6) {
                        Text(p).font(.system(size: 13))
                        Text("\(n)").font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                    }
                    .foregroundStyle(n > 0 ? .white : PS.ink3)
                    .padding(.horizontal, 11).frame(height: 32)
                    .background(Capsule().fill(Color.white.opacity(n > 0 ? 0.12 : 0.04)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
                    .onTapGesture { bump(i, p, 1) }
                    .onLongPressGesture { bump(i, p, -1) }
                }
            }
        }
        .padding(16).glassCard(cornerRadius: 20)
    }

    private func bump(_ i: Int, _ p: String, _ d: Int) {
        guard i < s.snacks.count else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { s.snacks[i].eat[p] = max(0, (s.snacks[i].eat[p] ?? 0) + d) }
        box.save(s); Tap8.go()
    }
    private func addSnack() {
        let n = name.trimmingCharacters(in: .whitespaces); let v = n8(price)
        guard !n.isEmpty, v > 0 else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.84)) { s.snacks.insert(Snack(n: n, price: v, eat: [:]), at: 0) }
        name = ""; price = ""; box.save(s); Tap8.go()
    }
    private func addPerson() {
        let n = person.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, !s.people.contains(n) else { return }
        withAnimation { s.people.append(n) }; person = ""; box.save(s)
    }
}

// MARK: ISTP 打字就记

struct TypeLogView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var hit: LibHit?
    @State private var grams: Double = 0
    @State private var slot = "s"
    @State private var done: String?
    @State private var searching = false
    @FocusState private var focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text(">").font(.system(size: 20, weight: .light, design: .monospaced)).foregroundStyle(PS.ink3)
                    TextField("鸡胸 200", text: $text)
                        .font(.system(size: 22, weight: .light, design: .monospaced)).foregroundStyle(.white)
                        .focused($focus).submitLabel(.done).autocorrectionDisabled().textInputAutocapitalization(.never)
                        .onSubmit { Task { if hit != nil { await save() } } }
                }
                .padding(.horizontal, 16).frame(height: 58)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.05)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(focus ? 0.35 : 0.12), lineWidth: 0.7))
                Text("名字 + 克数，中间空一格。不写克数按 100 克。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            .padding(16).glassCard(cornerRadius: 22)

            HStack(spacing: 8) {
                ForEach(["b", "l", "s", "d"], id: \.self) { k in Chip8(t: slotName11[k] ?? k, on: slot == k) { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { slot = k } } }
            }

            if let hit {
                let f = grams / 100
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(hit.n).font(.system(size: 17, weight: .medium)).foregroundStyle(.white).lineLimit(2)
                        Spacer()
                        Text("\(Fmt.n(grams)) 克").font(.system(size: 15, weight: .light, design: .rounded)).foregroundStyle(PS.ink2)
                    }
                    HStack(spacing: 0) {
                        stat(Fmt.one(hit.p * f), "g 蛋白", red8)
                        stat(Fmt.n(hit.k * f), "千卡", green8)
                        stat(Fmt.one(hit.cb * f), "g 碳水", .white)
                    }
                    Btn8(t: done ?? "记到\(slotName11[slot] ?? "")") { Task { await save() } }
                }
                .padding(18).glassCard(cornerRadius: 22)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            } else if searching {
                Loading8()
            } else if !text.isEmpty {
                Empty8(t: "没找到。换个说法试试，比如「鸡胸」「牛奶」「米饭」。")
            }
            Note8(t: "从《中国食物成分表》约 1700 种里找最像的一个。记好以后，后面几顿会自动重排。")
        }
        .onAppear {
            let hr = Calendar.current.component(.hour, from: Date())
            slot = hr < 10 ? "b" : hr < 14 ? "l" : hr < 17 ? "s" : "d"
            if LaunchArgs.has("-fpPerk") { text = "鸡胸 200" } else { focus = true }
        }
        .task(id: text) {
            try? await Task.sleep(for: .milliseconds(280))
            await lookup()
        }
    }

    private func stat(_ v: String, _ u: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.system(size: 28, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: c.opacity(0.5), radius: 10)
            Text(u).font(.system(size: 11)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func lookup() async {
        done = nil
        let parts = text.split(whereSeparator: { $0 == " " || $0 == "　" }).map(String.init)
        guard let first = parts.first, !first.isEmpty else { withAnimation { hit = nil }; return }
        var g = 100.0
        var nameParts = parts
        if parts.count >= 2, let v = Double(parts.last!.replacingOccurrences(of: "g", with: "").replacingOccurrences(of: "克", with: "")) { g = v; nameParts.removeLast() }
        let q = nameParts.joined()
        searching = true
        let r = await model.search(q)
        searching = false
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { hit = r.first; grams = max(1, min(2000, g)) }
    }

    private func save() async {
        guard let hit, done == nil else { return }
        await model.addLib(hit, grams: grams, slot: slot, done: true)
        Tap8.go()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { done = "记好了 ✓" }
        try? await Task.sleep(for: .milliseconds(900))
        withAnimation { text = ""; self.hit = nil; done = nil }
    }
}

// MARK: ISFP 口感偏好

struct TextureView: View {
    struct T: Hashable { let n: String; let line: String; let foods: [(String, String)]
        static func == (a: T, b: T) -> Bool { a.n == b.n }
        func hash(into h: inout Hasher) { h.combine(n) }
    }
    static let all: [T] = [
        T(n: "脆", line: "咬下去有声音的", foods: [("黄瓜、生菜沙拉", "配鸡胸，清爽"), ("炸豆腐 / 脆皮豆腐", "外脆里嫩，有蛋白"), ("苹果", "当加餐"), ("海苔、脆萝卜", "配饭一口一口很香"), ("全麦饼干", "配一盒牛奶，补上蛋白")]),
        T(n: "软糯", line: "入口就化开的", foods: [("红薯、南瓜", "当主食，又甜又软"), ("嫩豆腐 / 豆腐脑", "蛋白不少"), ("蒸蛋羹", "一碗两个蛋"), ("香蕉", "运动后吃"), ("燕麦粥", "冲热牛奶")]),
        T(n: "有嚼劲", line: "越嚼越香的", foods: [("牛肉面里的牛肉", "多加一份肉"), ("卤牛腱、鸭腿", "蛋白高"), ("荞麦面", "比白面更顶饱"), ("豆腐干", "宿舍随手吃"), ("玉米", "啃着有满足感")]),
        T(n: "嫩滑", line: "滑滑的、很嫩的", foods: [("水煮鱼片（少油）", "鱼肉嫩，蛋白高"), ("滑蛋虾仁", "食堂常有"), ("无糖酸奶", "加点水果"), ("清蒸鱼", "最嫩的一口"), ("白切鸡", "去皮吃")]),
        T(n: "绵密", line: "厚厚的、扎实的", foods: [("土豆泥", "当主食"), ("鹰嘴豆泥", "抹面包"), ("花生酱（一勺）", "配全麦面包"), ("希腊酸奶", "很稠，蛋白多一倍"), ("芋头", "蒸着吃")]),
    ]
    @AppStorage("fp.p11.texture") private var sel = 0
    @State private var shown = false

    var body: some View {
        let t = Self.all[min(max(0, sel), Self.all.count - 1)]
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                TextureWave(k: sel).stroke(LinearGradient(colors: [.white.opacity(0.1), .white, .white.opacity(0.1)], startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                    .shadow(color: .white.opacity(0.7), radius: 6)
                    .frame(height: 56)
                    .animation(.spring(response: 0.7, dampingFraction: 0.75), value: sel)
                HStack(alignment: .firstTextBaseline) {
                    Text(t.n).font(.system(size: 34, weight: .thin)).foregroundStyle(.white)
                    Text(t.line).font(.system(size: 14)).foregroundStyle(PS.ink2)
                }
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)

            HStack(spacing: 8) {
                ForEach(Array(Self.all.enumerated()), id: \.offset) { i, x in
                    Chip8(t: x.n, on: i == sel) { Tap8.go(); shown = false; withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { sel = i }; Task { try? await Task.sleep(for: .milliseconds(60)); shown = true } }
                }
            }

            VStack(spacing: 0) {
                ForEach(Array(t.foods.enumerated()), id: \.offset) { i, f in
                    HStack(alignment: .top, spacing: 12) {
                        Dot8(color: .white, size: 4).padding(.top, 8)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(f.0).font(.system(size: 15.5, weight: .medium)).foregroundStyle(.white)
                            Text(f.1).font(.system(size: 12.5)).foregroundStyle(PS.ink2)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)
                    .opacity(shown ? 1 : 0).offset(x: shown ? 0 : 12)
                    .animation(.spring(response: 0.5, dampingFraction: 0.86).delay(Double(i) * 0.05), value: shown)
                    if i < t.foods.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
            Note8(t: "选好的口感会记住。同样有蛋白，吃到喜欢的口感，才更愿意好好吃饭。")
        }
        .onAppear { shown = true }
        .task {
            guard LaunchArgs.has("-fpPerkDemo") else { return }
            for k in 1..<12 {
                try? await Task.sleep(for: .milliseconds(1700))
                shown = false
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { sel = k % Self.all.count }
                try? await Task.sleep(for: .milliseconds(60)); shown = true
            }
        }
    }

}

/// 每种口感一条光线：脆是尖的折线，软糯是缓的大波，有嚼劲是密的小波，嫩滑是一条几乎平的线，绵密是厚实的方波
struct TextureWave: Shape {
    let k: Int
    func path(in r: CGRect) -> Path {
        Path { p in
            let n = 96
            for i in 0...n {
                let x = CGFloat(i) / CGFloat(n)
                var y: CGFloat
                switch k {
                case 0: let s = (x * 9).truncatingRemainder(dividingBy: 1); y = ((s < 0.5 ? s : 1 - s) * 2 - 0.5) * 0.9
                case 1: y = sin(x * .pi * 2.2) * 0.4
                case 2: y = sin(x * .pi * 14) * 0.25 * (0.6 + 0.4 * sin(x * .pi))
                case 3: y = sin(x * .pi * 3) * 0.08
                default: y = (sin(x * .pi * 5) > 0 ? 0.3 : -0.3)
                }
                let pt = CGPoint(x: r.minX + x * r.width, y: r.midY - y * r.height * 0.8)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
        }
    }
}

// MARK: ESTP 多练多吃

struct BurnEatView: View {
    let h: HomeVM
    @State private var kcal: Double = 300
    @State private var shown = false
    static let units: [(n: String, k: Double, p: Double, icon: String, u: String)] = [("鸡腿", 180, 20, "chicken_leg", "个"), ("鸡蛋", 72, 6.3, "egg", "个"), ("纯牛奶", 135, 7.5, "milk", "盒"), ("米饭", 174, 3.9, "rice", "碗"), ("香蕉", 93, 1.1, "banana", "根")]

    var body: some View {
        let back = kcal * 0.6
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: h.x?.act.kcal != nil ? "今天手表记的运动" : "今天练掉了多少")
                Num8(text: Fmt.n(kcal), unit: "千卡", glow: green8, size: 56)
                Slider(value: $kcal, in: 50...1200, step: 10).tint(green8)
                Text("建议吃回来约 \(Fmt.n(back)) 千卡（六成）。手表算的消耗通常偏高，全吃回来容易多。").font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).glassCard(cornerRadius: 24)

            VStack(alignment: .leading, spacing: 4) {
                Cap8(t: "\(Fmt.n(back)) 千卡，任选一样").padding(.bottom, 8)
                ForEach(Array(Self.units.enumerated()), id: \.offset) { i, u in
                    let n = max(0.5, (back / u.k * 2).rounded() / 2)
                    HStack(spacing: 12) {
                        FoodIcon(id: u.icon, size: 34)
                        Text(u.n).font(.system(size: 15.5)).foregroundStyle(.white)
                        Spacer()
                        HStack(alignment: .firstTextBaseline, spacing: 2) { Text(Fmt.one(n)).font(.system(size: 22, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit(); Text(u.u).font(.system(size: 11)).foregroundStyle(PS.ink3) }.frame(width: 64, alignment: .trailing)
                    }
                    .padding(.vertical, 6)
                    .opacity(shown ? 1 : 0).offset(x: shown ? 0 : 12)
                    .animation(.spring(response: 0.55, dampingFraction: 0.86).delay(Double(i) * 0.05), value: shown)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)

            HStack(spacing: 12) {
                Image(systemName: "bolt.heart").font(.system(size: 18, weight: .light)).foregroundStyle(.white).shadow(color: red8.opacity(0.8), radius: 8)
                Text(best(back)).font(.system(size: 14.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
            Note8(t: "力量训练后最好补蛋白，跑步后可以多一点主食。用了 Apple 健康的话，今天的目标已经自动加上了。")
        }
        .onAppear {
            if let k = h.x?.act.kcal, k > 50 { kcal = (k / 10).rounded() * 10 }
            shown = true
        }
    }

    private func best(_ k: Double) -> String {
        if k < 150 { return "练后来 1 盒牛奶就够了。" }
        if k < 300 { return "最划算的吃法：1 个鸡腿，或者 1 盒牛奶 + 1 个鸡蛋。" }
        if k < 500 { return "最划算的吃法：1 个鸡腿 + 1 盒牛奶，再加半碗米饭。" }
        return "最划算的吃法：1 个鸡腿 + 1 盒牛奶 + 1 碗米饭，分成练后和晚饭两次吃。"
    }
}

// MARK: ESFP 活动日 / ENFP 周末聚会（共用：选一个，看前中后三步）

enum Steps11 {
    struct S: Hashable { let n: String; let icon: String; let steps: [(String, String)]
        static func == (a: S, b: S) -> Bool { a.n == b.n }
        func hash(into h: inout Hasher) { h.combine(n) }
    }
    static let events: [S] = [
        S(n: "演唱会", icon: "music.mic", steps: [("出发前 2 小时", "好好吃一顿：米饭 + 一份肉 + 青菜，排队几小时也不饿"), ("排队时", "包里放一个面包或蛋白棒、一瓶水（先看场馆能不能带）"), ("散场后", "很饿就吃碗面或者几个包子，别一个人干掉一整份烧烤"), ("第二天", "正常吃，多喝水，嗓子哑了吃点软的")]),
        S(n: "运动会", icon: "figure.run", steps: [("比赛前 2–3 小时", "吃好消化的：米饭、面条、鸡蛋，少油少辣"), ("比赛前 30 分钟", "半根香蕉或者几口面包，别吃太饱"), ("比完", "一盒牛奶或酸奶 + 一个鸡蛋，1 小时内补蛋白"), ("晚上", "正常一顿，主食多一点")]),
        S(n: "社团活动", icon: "person.3", steps: [("活动在饭点", "提前半小时吃，或者先吃个饭团垫一下"), ("开会很久", "带一盒牛奶，比饿着撑完强"), ("活动后聚餐", "先吃肉和菜，饮料换成无糖的"), ("回宿舍", "饿了就一个鸡蛋或一杯牛奶，别泡面加肠")]),
        S(n: "逛一整天", icon: "bag", steps: [("早上", "出门前吃早餐：鸡蛋 + 牛奶 + 面包"), ("中午", "选有肉有菜的正餐，别只喝奶茶"), ("下午", "想喝奶茶就点小杯三分糖，配一份烤串当加餐"), ("晚上", "回来饿了吃清淡的，比如番茄鸡蛋面")]),
    ]
    static let weekend: [S] = [
        S(n: "火锅", icon: "flame", steps: [("点锅底", "清汤和辣锅一半一半，番茄锅也很好"), ("先下", "肉片、虾滑、豆腐、菌菇，丸子少点几种"), ("蘸料", "醋、蒜、葱、香菜，香油和麻酱少一点"), ("第二天", "多喝水，早饭照常吃")]),
        S(n: "烧烤", icon: "smoke", steps: [("多点", "鸡胸、牛肉、羊肉串、烤鱼、玉米、韭菜"), ("少点", "五花肉、肥肠、烤馒头片刷油的"), ("喝的", "无糖茶、气泡水，啤酒一两瓶就好"), ("吃到", "七八分饱就停，剩下的打包当明天的加餐")]),
        S(n: "自助餐", icon: "fork.knife", steps: [("第一盘", "先拿蛋白：牛排、三文鱼、虾、鸡肉"), ("第二盘", "加蔬菜和一点主食"), ("甜品", "挑两三样最想吃的，每样一小块"), ("别想着吃回本", "吃到舒服就是赚到")]),
        S(n: "KTV", icon: "music.note.list", steps: [("去之前", "先吃饭，空着肚子唱歌最容易乱点零食"), ("果盘", "多吃水果，少吃爆米花和薯片"), ("喝的", "无糖茶、柠檬水，嗓子也舒服"), ("唱完", "饿了就一碗粥或者面")]),
        S(n: "奶茶 + 逛街", icon: "cup.and.saucer", steps: [("奶茶", "中杯、三分糖、少冰，加料选一种就好"), ("小吃", "鸡蛋仔、烤肠里挑一样，和朋友分着吃"), ("正餐", "选有肉有菜的，别用奶茶当饭"), ("回来", "今天甜的多了，晚上吃清淡一点")]),
    ]
}

struct StepsPerk11: View {
    let sets: [Steps11.S]
    let head: String
    let line: String
    @State private var sel = 0
    @State private var shown = false

    var body: some View {
        let s = sets[min(sel, sets.count - 1)]
        VStack(alignment: .leading, spacing: 12) {
            Head11(big: head, line: line)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(sets.enumerated()), id: \.offset) { i, x in
                        Chip8(t: x.n, on: i == sel) { Tap8.go(); shown = false; withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { sel = i }; Task { try? await Task.sleep(for: .milliseconds(60)); shown = true } }
                    }
                }
                .padding(.trailing, 24)
            }
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.88), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: s.icon).font(.system(size: 18, weight: .light)).foregroundStyle(.white).shadow(color: .white.opacity(0.7), radius: 8)
                    Text(s.n).font(.system(size: 20, weight: .light)).foregroundStyle(.white)
                }
                .padding(.bottom, 14)
                ForEach(Array(s.steps.enumerated()), id: \.offset) { i, st in
                    HStack(alignment: .top, spacing: 14) {
                        VStack(spacing: 0) {
                            Dot8(color: .white, size: i == 0 ? 9 : 7).opacity(1 - Double(i) * 0.15).padding(.top, 5)
                            if i < s.steps.count - 1 {
                                Rectangle().fill(LinearGradient(colors: [.white.opacity(0.4), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom)).frame(width: 1).frame(maxHeight: .infinity)
                            }
                        }
                        .frame(width: 12)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(st.0).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3)
                            Text(st.1).font(.system(size: 15)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.bottom, 16)
                        Spacer(minLength: 0)
                    }
                    .opacity(shown ? 1 : 0).offset(y: shown ? 0 : 10)
                    .animation(.spring(response: 0.55, dampingFraction: 0.86).delay(Double(i) * 0.07), value: shown)
                }
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            ShareLink(item: "\(s.n)那天这样吃：\n" + s.steps.map { "· \($0.0)：\($0.1)" }.joined(separator: "\n") + "\n（来自饭票）") {
                Text("发给一起去的朋友").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46)
                    .background(Capsule().fill(Color.white.opacity(0.07))).overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            }
            .buttonStyle(.press(0.97))
        }
        .onAppear { shown = true }
    }
}

// MARK: INTJ 方案评分

struct TierScoreView: View {
    @Environment(AppModel.self) private var model
    @State private var t: TiersVM?
    @State private var loaded = false
    @State private var shown = false
    struct Sc { let nut: Double; let price: Double; let conv: Double; var all: Double { nut * 0.45 + price * 0.35 + conv * 0.2 } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let t, !t.tiers.isEmpty {
                let scs = t.tiers.map { score($0, t) }
                let best = scs.indices.max { scs[$0].all < scs[$1].all } ?? 0
                ForEach(Array(t.tiers.enumerated()), id: \.offset) { i, x in card(x, scs[i], i == best, i) }
                Note8(t: "外圈营养、中圈价钱、里圈方便。综合 = 营养 45% + 价钱 35% + 方便 20%；超出今天能花的，价钱分会往下扣。")
            } else if loaded { Empty8(t: "现在算不出三档（还没设饭钱或计划）。") } else { Loading8() }
        }
        .task {
            t = await model.tiers(); loaded = true
            try? await Task.sleep(for: .milliseconds(150)); shown = true
        }
    }

    private func score(_ x: TierVM, _ t: TiersVM) -> Sc {
        let pr = max(1, t.protein), kc = max(1, t.kcal), can = max(1, t.can)
        let nut = min(1, x.p / pr) * 70 + max(0, 1 - abs(x.kcal - kc) / kc) * 30
        let price = x.cash <= can ? 100 - (x.cash / can) * 40 : max(10, 60 - (x.cash / can - 1) * 150)
        let lines = x.meals.flatMap(\.items)
        let stk = lines.isEmpty ? 0 : Double(lines.filter(\.stk).count) / Double(lines.count)
        let conv = max(0, min(100, 100 - Double(max(0, lines.count - 5)) * 6 + stk * 20 - 10))
        return Sc(nut: nut, price: price, conv: conv)
    }

    private func card(_ x: TierVM, _ s: Sc, _ best: Bool, _ i: Int) -> some View {
        HStack(spacing: 16) {
            ZStack {
                ring(s.nut, red8, 72)
                ring(s.price, blue8, 56)
                ring(s.conv, .white, 40)
                Text(Fmt.n(s.all)).font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
            }
            .frame(width: 84, height: 84)
            .animation(.spring(response: 0.9, dampingFraction: 0.82).delay(Double(i) * 0.12), value: shown)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(x.n).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                    if best { Text("综合最好").font(.system(size: 11, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(PS.done)) }
                }
                Text("¥\(Fmt.n(x.cash)) · \(Fmt.n(x.p))g 蛋白 · \(Fmt.n(x.kcal)) 千卡").font(.system(size: 12.5)).foregroundStyle(PS.ink2).monospacedDigit()
                HStack(spacing: 12) {
                    legend("营养", s.nut, red8); legend("价钱", s.price, blue8); legend("方便", s.conv, .white)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func ring(_ v: Double, _ c: Color, _ d: CGFloat) -> some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.06), lineWidth: 3)
            Circle().trim(from: 0, to: shown ? CGFloat(min(1, max(0.01, v / 100))) : 0.001)
                .stroke(c, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: c.opacity(0.7), radius: 4)
        }
        .frame(width: d, height: d)
    }

    private func legend(_ t: String, _ v: Double, _ c: Color) -> some View {
        HStack(spacing: 4) {
            Dot8(color: c, size: 4)
            Text("\(t) \(Fmt.n(v))").font(.system(size: 11.5)).foregroundStyle(PS.ink3).monospacedDigit()
        }
    }
}

// MARK: INFJ 心情和吃饭

struct MoodFoodView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct P: Identifiable { let id: String; let m: Int; let pr: Double; let kc: Double; let cost: Double }
    @State private var pts: [P]?
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let pts {
                VStack(alignment: .leading, spacing: 12) {
                    Cap8(t: "最近 30 天 · 越亮蛋白吃得越够")
                    HStack(spacing: 8) {
                        VStack { Text("很好"); Spacer(); Text("一般"); Spacer(); Text("很差") }
                            .font(.system(size: 10.5)).foregroundStyle(PS.ink3).frame(height: 158).padding(.vertical, 6)
                        VStack(spacing: 4) {
                            chart(pts).frame(height: 170).padding(.horizontal, 10)
                            HStack { Text(pts.first.map { md8($0.id) } ?? ""); Spacer(); Text(pts.last.map { md8($0.id) } ?? "") }
                                .font(.system(size: 10.5)).foregroundStyle(PS.ink3)
                        }
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
                if pts.filter({ $0.m <= 2 }).count >= 2 && pts.filter({ $0.m >= 4 }).count >= 2 { groups(pts) }
                Text(insight(pts)).font(.system(size: 15)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
                Note8(t: "心情来自「这周」页每天点的心情。只是看看规律，不是结论；心情低时吃得少或多一点，都很正常。")
            } else { Loading8() }
        }
        .task {
            guard let r = await model.records(30) else { pts = []; return }
            var arr: [P] = r.days.sorted { $0.d < $1.d }.compactMap { d in
                guard let m = d.x?.m, m > 0, d.e.kcal > 0 else { return nil }
                return P(id: d.d, m: m, pr: d.e.p / max(1, d.T.protein), kc: d.e.kcal / max(1, d.T.kcal), cost: d.e.cost)
            }
            if arr.count < 6 && LaunchArgs.has("-fpPerk") {
                // 截图用的示例：按吃够的比例给一个大概的心情（真实用户只用自己点的）
                arr = r.days.sorted { $0.d < $1.d }.filter { $0.e.kcal > 0 }.map { d in
                    let pr = d.e.p / max(1, d.T.protein)
                    let m = min(5, max(1, Int((pr * 4).rounded()) + (d.d.hasSuffix("4") || d.d.hasSuffix("9") ? -2 : 0)))
                    return P(id: d.d, m: m, pr: pr, kc: d.e.kcal / max(1, d.T.kcal), cost: d.e.cost)
                }
            }
            pts = arr
            try? await Task.sleep(for: .milliseconds(150)); shown = true
        }
    }

    private func chart(_ pts: [P]) -> some View {
        GeometryReader { g in
            let n = max(1, pts.count - 1)
            ZStack(alignment: .topLeading) {
                ForEach(1...5, id: \.self) { m in
                    Rectangle().fill(Color.white.opacity(m == 3 ? 0.08 : 0.04)).frame(height: 0.5)
                        .offset(y: y(m, g.size.height))
                }
                ForEach(Array(pts.enumerated()), id: \.element.id) { i, p in
                    let c = min(1, p.pr)
                    Circle().fill(Color.white.opacity(0.25 + 0.75 * c))
                        .frame(width: 5 + 5 * c, height: 5 + 5 * c)
                        .shadow(color: red8.opacity(c >= 0.95 ? 0.9 : 0), radius: 6)
                        .position(x: g.size.width * CGFloat(i) / CGFloat(n), y: shown ? y(p.m, g.size.height) : g.size.height * 0.5)
                        .opacity(shown ? 1 : 0)
                        .animation(.spring(response: 0.8, dampingFraction: 0.78).delay(Double(i) * 0.02), value: shown)
                }
            }
        }
    }
    private func y(_ m: Int, _ hgt: CGFloat) -> CGFloat { hgt * (1 - CGFloat(m - 1) / 4) * 0.86 + hgt * 0.07 }

    private func groups(_ pts: [P]) -> some View {
        let lo = pts.filter { $0.m <= 2 }, hi = pts.filter { $0.m >= 4 }
        func avg(_ a: [P], _ k: (P) -> Double) -> Double { a.isEmpty ? 0 : a.map(k).reduce(0, +) / Double(a.count) }
        return HStack(spacing: 10) {
            col("心情低的 \(lo.count) 天", avg(lo, \.pr), avg(lo, \.kc), avg(lo, \.cost), lo.isEmpty)
            col("心情好的 \(hi.count) 天", avg(hi, \.pr), avg(hi, \.kc), avg(hi, \.cost), hi.isEmpty)
        }
    }
    private func col(_ t: String, _ pr: Double, _ kc: Double, _ cost: Double, _ empty: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink2)
            if empty { Text("还没有").font(.system(size: 14)).foregroundStyle(PS.ink3) } else {
                line("蛋白", "\(Fmt.n(pr * 100))%", red8)
                line("热量", "\(Fmt.n(kc * 100))%", green8)
                line("饭钱", "¥\(Fmt.n(cost))", blue8)
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
    }
    private func line(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack {
            Dot8(color: c, size: 4); Text(t).font(.system(size: 12.5)).foregroundStyle(PS.ink3)
            Spacer()
            Text(v).font(.system(size: 19, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
        }
    }

    private func insight(_ pts: [P]) -> String {
        let lo = pts.filter { $0.m <= 2 }, hi = pts.filter { $0.m >= 4 }
        guard lo.count >= 2, hi.count >= 2 else { return "心情再多点几天，就能看出心情低的日子，你吃得有没有不一样。" }
        let a = lo.map(\.pr).reduce(0, +) / Double(lo.count), b = hi.map(\.pr).reduce(0, +) / Double(hi.count)
        let ka = lo.map(\.kc).reduce(0, +) / Double(lo.count), kb = hi.map(\.kc).reduce(0, +) / Double(hi.count)
        if b - a >= 0.12 { return "心情低的日子，蛋白平均少吃了 \(Fmt.n((b - a) * 100))%。那几天不用勉强，提前在柜子里放一盒牛奶、几个鸡蛋，难受的时候也能顺手吃到。" }
        if ka - kb >= 0.12 { return "心情低的日子，热量反而多了 \(Fmt.n((ka - kb) * 100))%。难过时想吃东西很正常，不用自责；可以先喝杯热的，再决定吃不吃。" }
        return "心情好坏，你吃得都差不多稳。这本身就很了不起。"
    }
}

// MARK: ENTJ 考试周作战

struct ExamModeView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var picks: [Hist7.Food] = []
    @AppStorage("fp.p11.examUntil") private var until: Double = 0
    @State private var shown = false
    static let rules: [(String, String)] = [("早餐不省", "牛奶 + 鸡蛋 + 面包，3 分钟搞定，上午脑子更清楚"), ("一顿一个蛋白", "每顿至少一样：蛋、奶、肉、豆腐"), ("柜子先囤好", "考前囤一周的牛奶、鸡蛋、即食鸡胸"), ("咖啡下午 3 点前", "晚了影响睡觉，睡不好比吃不好更伤"), ("熬夜加一餐", "11 点后饿了：牛奶或酸奶，不要泡面")]

    var body: some View {
        let gap = max(0, h.T.protein - h.eaten.p)
        let on = until > Date().timeIntervalSince1970
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: on ? "考试周进行中 · 还剩 \(daysLeft) 天" : "今天还差")
                Num8(text: Fmt.n(gap), unit: "g 蛋白", glow: red8, size: 56)
                Text(gap < 1 ? "今天的蛋白已经够了。专心复习。" : covered >= gap - 0.5 ? "不用去食堂排队，下面这几样一起吃，正好补齐。" : "下面这几样一起能补 \(Fmt.n(covered))g，剩下的晚饭吃一份肉就够。").font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)

            if !picks.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Cap8(t: "不用开火、3 分钟能吃上").padding(.bottom, 6)
                    ForEach(Array(picks.enumerated()), id: \.offset) { i, f in
                        HStack(spacing: 12) {
                            FoodIcon(id: f.id, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(clean8(f.n)).font(.system(size: 15.5)).foregroundStyle(.white)
                                Text("1 \(f.u) · ¥\(Fmt.yuan(f.price))").font(.system(size: 12)).foregroundStyle(PS.ink3)
                            }
                            Spacer()
                            Text("\(Fmt.one(f.p))g").font(.system(size: 20, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: red8.opacity(0.4), radius: 8)
                        }
                        .padding(.vertical, 8)
                        .opacity(shown ? 1 : 0).offset(x: shown ? 0 : 12)
                        .animation(.spring(response: 0.5, dampingFraction: 0.86).delay(Double(i) * 0.05), value: shown)
                    }
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
            }

            Btn8(t: on ? "考完了，关掉" : "开启考试周（7 天）", primary: !on) {
                Tap8.go()
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { until = on ? 0 : Date().addingTimeInterval(7 * 86400).timeIntervalSince1970 }
            }
            VStack(alignment: .leading, spacing: 0) {
                Cap8(t: "考试周 5 条").padding(.bottom, 6)
                ForEach(Array(Self.rules.enumerated()), id: \.offset) { i, r in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)").font(.system(size: 18, weight: .thin, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.0).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                            Text(r.1).font(.system(size: 12.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
            Note8(t: "考试周开着时，这一页顶上会显示还剩几天。")
        }
        .task {
            guard let hs = await model.hist7(1) else { return }
            let pool = hs.pool.filter { ($0.ck ?? 2) == 0 && $0.p >= 4 && $0.p / max(1, $0.k) >= 0.05 && !$0.id.hasPrefix("o_") && !$0.id.hasPrefix("c_") }.sorted { $0.p > $1.p }
            let gap = max(0, h.T.protein - h.eaten.p)
            var out: [Hist7.Food] = []; var sum = 0.0
            for f in pool where out.count < 5 { if sum >= gap && out.count >= 2 { break }; out.append(f); sum += f.p }
            picks = out
            try? await Task.sleep(for: .milliseconds(100)); shown = true
        }
    }
    private var covered: Double { picks.reduce(0) { $0 + $1.p } }
    private var daysLeft: Int { max(1, Int(ceil((until - Date().timeIntervalSince1970) / 86400))) }
}

// MARK: ENFJ 投票选店

struct VoteView: View {
    struct O: Codable, Hashable { var n: String; var v: Int }
    private let box = Box8<[O]>(key: "fp.p11.vote", empty: [])
    @State private var opts: [O] = []
    @State private var input = ""
    @State private var q = "今晚吃哪家？"

    var body: some View {
        let top = opts.map(\.v).max() ?? 0
        let all = max(1, opts.map(\.v).reduce(0, +))
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                TextField("问大家的话", text: $q).font(.system(size: 26, weight: .thin)).foregroundStyle(.white)
                Text("发到群里，大家回数字；回来点一下给那家 +1，长按 −1。").font(.system(size: 13)).foregroundStyle(PS.ink2)
            }
            .padding(18).glassCard(cornerRadius: 24)

            VStack(spacing: 10) {
                ForEach(Array(opts.enumerated()), id: \.offset) { i, o in
                    let lead = o.v > 0 && o.v == top
                    HStack(spacing: 12) {
                        Text("\(i + 1)").font(.system(size: 18, weight: .thin, design: .rounded)).foregroundStyle(lead ? .white : PS.ink3).frame(width: 16)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(o.n).font(.system(size: 16, weight: lead ? .semibold : .regular)).foregroundStyle(.white)
                                Spacer()
                                Text("\(o.v) 票").font(.system(size: 15, weight: .light, design: .rounded)).foregroundStyle(lead ? .white : PS.ink2).monospacedDigit()
                            }
                            Bar8(v: Double(o.v) / Double(all), color: .white).opacity(lead ? 1 : 0.55)
                        }
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 18, tint: lead ? Color.white.opacity(0.06) : nil)
                    .shadow(color: .white.opacity(lead ? 0.28 : 0), radius: 16)
                    .contentShape(Rectangle())
                    .onTapGesture { bump(i, 1) }
                    .onLongPressGesture { bump(i, -1) }
                }
                HStack(spacing: 8) {
                    Field8(ph: "加一家", text: $input)
                    Button { add() } label: { Image(systemName: "plus").foregroundStyle(.white).frame(width: 44, height: 44).background(Circle().fill(Color.white.opacity(0.08))).overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)) }.buttonStyle(.press(0.9))
                }
            }

            ShareLink(item: q + "\n" + opts.enumerated().map { "\($0.offset + 1). \($0.element.n)" }.joined(separator: "\n") + "\n回数字就行～") {
                Text("发到群里").font(.system(size: 16, weight: .semibold)).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(PS.done))
            }
            .buttonStyle(.press(0.97))
            Button { withAnimation { for i in opts.indices { opts[i].v = 0 } }; box.save(opts) } label: { Text("清零重新投").font(.system(size: 13)).foregroundStyle(PS.ink3).frame(maxWidth: .infinity) }.buttonStyle(.plain)
        }
        .onAppear {
            opts = box.load()
            if opts.isEmpty { opts = [O(n: "二食堂小炒", v: 0), O(n: "黄焖鸡米饭", v: 0), O(n: "麻辣烫", v: 0), O(n: "轻食沙拉", v: 0)] }
            if LaunchArgs.has("-fpPerk") && opts.allSatisfy({ $0.v == 0 }) { opts[0].v = 3; opts[1].v = 1; opts[2].v = 2 }
        }
    }
    private func bump(_ i: Int, _ d: Int) {
        guard i < opts.count else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { opts[i].v = max(0, opts[i].v + d) }
        box.save(opts); Tap8.go()
    }
    private func add() {
        let n = input.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        withAnimation { opts.append(O(n: n, v: 0)) }; input = ""; box.save(opts)
    }
}

// MARK: INTP 漏饭预测

struct MissPredictView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var miss: [String: Int] = [:]
    @State private var logged = 0
    @State private var loaded = false
    @State private var shown = false
    private let slots = ["b", "l", "d"]

    var body: some View {
        let done = Set(h.meals.filter { $0.items.contains(where: \.done) }.map(\.slot))
        let ahead = slots.filter { !done.contains($0) }
        let cand = ahead.max { (miss[$0] ?? 0) < (miss[$1] ?? 0) }
        let pick = cand.flatMap { (miss[$0] ?? 0) > 0 ? $0 : nil }
        let topAll = slots.max { (miss[$0] ?? 0) < (miss[$1] ?? 0) }.flatMap { (miss[$0] ?? 0) > 0 ? $0 : nil }
        VStack(alignment: .leading, spacing: 12) {
            if loaded {
                if logged < 5 {
                    Head11(big: "数据还不够", line: "再记几天（至少 5 天），就能看出你最容易漏哪一顿。")
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Cap8(t: pick != nil ? "今天最可能漏的" : "预测")
                        Text(pick.map { slotName11[$0] ?? "" } ?? (topAll == nil ? "最近都记得很全" : "今天应该不会漏"))
                            .font(.system(size: 44, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.4), radius: 16)
                        Text(pick.map { "最近记了的 \(logged) 天里，有 \(miss[$0] ?? 0) 天没记\(slotName11[$0] ?? "")。\(tip($0))" } ?? (topAll == nil ? "最近记了的 \(logged) 天，三顿一顿没漏。" : "最容易漏的\(slotName11[topAll!] ?? "")今天已经记了。"))
                            .font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)

                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(slots.enumerated()), id: \.offset) { i, s in
                            let r = rate(s)
                            let hot = s == (pick ?? topAll)
                            VStack(spacing: 8) {
                                Text("\(Fmt.n(r * 100))%").font(.system(size: 20, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                                ZStack(alignment: .bottom) {
                                    Capsule().fill(Color.white.opacity(0.05)).frame(width: 6, height: 120)
                                    Capsule().fill(LinearGradient(colors: [hot && pick != nil ? orange8 : .white, (hot && pick != nil ? orange8 : .white).opacity(0.2)], startPoint: .top, endPoint: .bottom))
                                        .frame(width: 6, height: max(6, 120 * CGFloat(r) * (shown ? 1 : 0)))
                                        .shadow(color: (hot && pick != nil ? orange8 : .white).opacity(0.7), radius: 6)
                                }
                                Text(slotName11[s] ?? "").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(hot ? .white : PS.ink3)
                            }
                            .frame(maxWidth: .infinity)
                            .animation(.spring(response: 0.8, dampingFraction: 0.8).delay(Double(i) * 0.08), value: shown)
                        }
                    }
                    .padding(.vertical, 18).glassCard(cornerRadius: 22)
                    Note8(t: "漏记 = 那天记了别的顿，就这一顿没有；一整天没记的不算。")
                }
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(21) else { loaded = true; return }
            var m: [String: Int] = [:]; var n = 0
            for d in hs.days.dropLast() where !d.items.isEmpty {
                n += 1
                let have = Set(d.items.map(\.slot))
                for s in slots where !have.contains(s) { m[s, default: 0] += 1 }
            }
            miss = m; logged = n; loaded = true
            try? await Task.sleep(for: .milliseconds(150)); shown = true
        }
    }
    private func rate(_ s: String) -> Double { logged > 0 ? Double(miss[s] ?? 0) / Double(logged) : 0 }
    private func tip(_ s: String) -> String {
        switch s {
        case "b": return "前一晚把牛奶和面包放在桌上，起床拿了就走。"
        case "l": return "中午忙的话，吃完拍一下就算记了。"
        default: return "晚饭后顺手点一下「吃了」，或者睡前补记。"
        }
    }
}

// MARK: INFP 只要一顿好的

struct OneGoodView: View {
    let h: HomeVM
    @AppStorage("fp.p11.oneGood") private var day = ""
    @State private var glow = false

    var body: some View {
        let meals = h.meals.filter { !$0.skip && !$0.items.isEmpty }
        let best = meals.max { $0.sum.p < $1.sum.p }
        let on = day == h.date
        VStack(alignment: .leading, spacing: 16) {
            Head11(big: on ? "今天就这样，很好" : "今天累了的话", line: on ? "今天的目标只有下面这一顿。别的吃不吃、记不记都没关系。" : "不用三顿都做到。挑一顿好好吃，就算照顾好自己了。")
            if let best {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(slotName11[best.slot] ?? best.name).font(.system(size: 22, weight: .light)).foregroundStyle(.white)
                        Spacer()
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(Fmt.n(best.sum.p)).font(.system(size: 24, weight: .thin, design: .rounded)).foregroundStyle(.white).shadow(color: red8.opacity(0.6), radius: 10)
                            Text("g 蛋白").font(.system(size: 11)).foregroundStyle(PS.ink3)
                        }
                    }
                    ForEach(best.items) { it in
                        HStack(spacing: 10) {
                            FoodIcon(id: it.id, size: 30)
                            Text(clean8(it.n)).font(.system(size: 15)).foregroundStyle(.white)
                            Spacer()
                            Text("\(it.qtyText) \(it.u.components(separatedBy: "(").first ?? it.u)").font(.system(size: 13)).foregroundStyle(PS.ink2).lineLimit(1)
                        }
                    }
                }
                .padding(20)
                .glassCard(cornerRadius: 26)
                .background(
                    RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Color.white.opacity(on ? 0.10 : 0.04))
                        .blur(radius: glow ? 26 : 16).scaleEffect(glow ? 1.04 : 1)
                )
                .onAppear { withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { glow = true } }
            }
            Btn8(t: on ? "我好一点了，回到平时" : "今天只要这一顿", primary: !on) {
                Tap8.go()
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { day = on ? "" : h.date }
            }
            Text("这是今天蛋白最多的一顿（\(Fmt.n(best?.sum.p ?? 0))g），吃完今天就有一个踏实的底。").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
        }
    }
}

// MARK: ENTP 饭桌辩论

struct DebateView: View {
    struct D { let q: String; let yes: String; let no: String; let fix: String }
    static let all: [D] = [
        D(q: "夜宵该不该吃？", yes: "晚上学到 12 点，饿着睡不着，第二天早上更容易暴食。", no: "夜宵常常是炸串、泡面，又油又咸，吃完躺下不舒服。", fix: "饿了就吃，但挑牛奶、鸡蛋、酸奶这种有蛋白、不太撑的。"),
        D(q: "早餐能不能不吃？", yes: "不饿硬塞没意思，一天总量吃够就行。", no: "不吃早餐，上午容易没精神，中午一顿吃很多。", fix: "不饿就少吃：一盒牛奶 + 一个鸡蛋，路上也能吃完。"),
        D(q: "蛋白粉是不是智商税？", yes: "一勺 20 多克蛋白，比鸡胸方便，每克蛋白也不贵。", no: "正常吃饭能吃够蛋白的话，多买就是浪费。", fix: "先看每天差多少：差得多、又没时间，一勺补上；吃饭够了就不用。"),
        D(q: "奶茶要不要戒？", yes: "一杯全糖奶茶的糖，差不多是一天建议量的两倍。", no: "戒了就馋，馋久了一次喝两杯。", fix: "不用戒：小杯、三分糖、加料选一种，一周两三杯。"),
        D(q: "吃辣会不会长痘？", yes: "有人一吃辣就冒痘，自己的感受最准。", no: "研究里辣和长痘的关系很弱，更大的是升糖快的和牛奶。", fix: "看自己：连着一周少吃辣，看看皮肤有没有变化。"),
        D(q: "一天必须三顿吗？", yes: "三顿规律，不容易饿过头，也好记。", no: "两顿吃够也行，四五顿少吃多餐也行。", fix: "顿数不重要，一天的蛋白和热量吃够、自己不难受最重要。"),
    ]
    @State private var i = 0
    @State private var side = 0   // 0 正方 1 反方 2 结论
    @Namespace private var ns

    var body: some View {
        let d = Self.all[i]
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    HStack(spacing: 6) {
                        ForEach(0..<Self.all.count, id: \.self) { k in
                            Capsule().fill(Color.white.opacity(k == i ? 1 : 0.18)).frame(width: k == i ? 16 : 5, height: 5)
                                .shadow(color: .white.opacity(k == i ? 0.7 : 0), radius: 4)
                        }
                    }
                    Spacer()
                }
                Text(d.q).font(.system(size: 30, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.3), radius: 14)
                HStack(spacing: 0) {
                    tab("正方", 0); tab("反方", 1); tab("靠谱的办法", 2)
                }
                .padding(4).background(Capsule().fill(Color.white.opacity(0.05)))
                ZStack(alignment: .topLeading) {
                    Text(side == 0 ? d.yes : side == 1 ? d.no : d.fix)
                        .font(.system(size: 17, weight: side == 2 ? .regular : .light)).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .id("\(i)-\(side)")
                        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: 18)), removal: .opacity.combined(with: .offset(x: -18))))
                }
                .frame(minHeight: 72, alignment: .topLeading)
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 26)

            HStack(spacing: 10) {
                Btn8(t: "上一题", primary: false) { go(-1) }
                Btn8(t: "下一题") { go(1) }
            }
            ShareLink(item: "【\(d.q)】\n正方：\(d.yes)\n反方：\(d.no)\n靠谱的办法：\(d.fix)\n（饭票的饭桌辩论）") {
                Text("发给朋友吵一吵").font(.system(size: 14, weight: .medium)).foregroundStyle(.white.opacity(0.85)).frame(maxWidth: .infinity)
            }
            Note8(t: "每题两边都有道理，「靠谱的办法」是按现在的营养学共识写的折中。")
        }
        .onAppear { if LaunchArgs.has("-fpPerk") && !LaunchArgs.has("-fpPerkDemo") { side = 2 } }
        .task {
            guard LaunchArgs.has("-fpPerkDemo") else { return }
            for k in 1..<10 {
                try? await Task.sleep(for: .milliseconds(1500))
                if k % 3 == 0 { go(1) } else { withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { side = k % 3 } }
            }
        }
    }

    private func tab(_ t: String, _ k: Int) -> some View {
        Button {
            Tap8.go()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { side = k }
        } label: {
            Text(t).font(.system(size: 13.5, weight: side == k ? .semibold : .regular)).foregroundStyle(side == k ? .black : PS.ink2)
                .frame(maxWidth: .infinity).frame(height: 34)
                .background {
                    if side == k { Capsule().fill(PS.done).matchedGeometryEffect(id: "tab", in: ns).shadow(color: .white.opacity(0.4), radius: 8) }
                }
        }
        .buttonStyle(.plain)
    }

    private func go(_ d: Int) {
        Tap8.go()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.84)) {
            i = (i + d + Self.all.count) % Self.all.count
            side = 0
        }
    }
}
