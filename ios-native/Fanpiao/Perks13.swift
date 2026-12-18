import SwiftUI

// MARK: - 6.18 每型专属功能 · 第十三批（每型再加 1 个；从「MBTI 方案」每型 30 项里挑、和前十二批不重复，都只在手机上算）
//
// ISTJ 份量模板       ISFJ 替我决定       ESTJ 三套标准模板   ESFJ 全宿舍一起挑战
// ISTP 拼音首字母记   ISFP 外卖换法       ESTP 街边小吃怎么选 ESFP 晒图模板
// INTJ 自己的限制     INFJ 压力周保护     ENTJ 阶段测评       ENFJ 设计小组挑战
// INTP 低决策早餐     INFP 今天的一句     ENTP 每周换样子的周报 ENFP 每天不一样
// 共用的小零件在 Perks8.swift。

extension Perk {
    static let meta13: [Perk: PerkMeta6] = [
        .portionTpl: .init(owner: "ISTJ", name: "份量模板", sub: "常吃的份量存成模板，一下记好", icon: "square.on.square", glyph: "模"),
        .decide: .init(owner: "ISFJ", name: "替我决定", sub: "不想选的时候，饭票直接帮你定一个", icon: "hand.point.right", glyph: "定"),
        .templates3: .init(owner: "ESTJ", name: "三套标准模板", sub: "增肌、减脂、省钱，各一套标准的一天", icon: "rectangle.3.group", glyph: "套"),
        .dormChallenge: .init(owner: "ESFJ", name: "全宿舍一起挑战", sub: "这周全宿舍都吃够 5 天，一格格点亮", icon: "person.3.sequence", glyph: "舍"),
        .pinyin: .init(owner: "ISTP", name: "拼音首字母记", sub: "打「jd」就是鸡蛋，打字最少", icon: "character.cursor.ibeam", glyph: "拼音"),
        .takeoutSwap: .init(owner: "ISFP", name: "外卖换法", sub: "同一家店里，换一个更好、一样好吃的", icon: "arrow.triangle.swap", glyph: "替"),
        .streetFood: .init(owner: "ESTP", name: "街边小吃怎么选", sub: "夜市、校门口，哪些高蛋白又不太油", icon: "flame.circle", glyph: "街"),
        .postCard: .init(owner: "ESFP", name: "晒图模板", sub: "今天吃的做成一张好看的图，一键分享", icon: "photo.on.rectangle", glyph: "晒"),
        .limits: .init(owner: "INTJ", name: "自己的限制", sub: "自己定碳水、脂肪、钠的上限，看今天的计划超没超", icon: "slider.horizontal.below.rectangle", glyph: "限"),
        .stressWeek: .init(owner: "INFJ", name: "压力周保护", sub: "考试、比赛前，只要做到三件小事", icon: "shield.lefthalf.filled", glyph: "盾"),
        .phaseReview: .init(owner: "ENTJ", name: "阶段测评", sub: "最近四周和之前四周比，哪几项变好了", icon: "chart.bar.doc.horizontal", glyph: "阶"),
        .makeChallenge: .init(owner: "ENFJ", name: "设计小组挑战", sub: "自己出一道挑战题，做成卡片发到群里", icon: "flag", glyph: "出"),
        .easyBreakfast: .init(owner: "INTP", name: "低决策早餐", sub: "早餐只在两套里轮，起床不用想", icon: "sunrise", glyph: "早"),
        .dailyLine: .init(owner: "INFP", name: "今天的一句", sub: "每天一句接纳自己的话，喜欢的可以收起来", icon: "quote.bubble", glyph: "句"),
        .weekFormat: .init(owner: "ENTP", name: "换样子的周报", sub: "这周的数字，每周换一种写法", icon: "newspaper", glyph: "报"),
        .dailyNew: .init(owner: "ENFP", name: "每天不一样", sub: "每天推一样最近没吃过的，换换口味", icon: "sparkles", glyph: "异"),
    ]
}

struct Perk13View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .portionTpl: PortionTplView()
        case .decide: DecideView(h: h)
        case .templates3: Templates3View(h: h)
        case .dormChallenge: DormChallengeView()
        case .pinyin: PinyinLogView()
        case .takeoutSwap: TakeoutSwapView()
        case .streetFood: StreetFoodView()
        case .postCard: PostCardView(h: h)
        case .limits: LimitsView(h: h)
        case .stressWeek: StressWeekView()
        case .phaseReview: PhaseReviewView(h: h)
        case .makeChallenge: MakeChallengeView()
        case .easyBreakfast: EasyBreakfastView()
        case .dailyLine: DailyLineView()
        case .weekFormat: WeekFormatView(h: h)
        case .dailyNew: DailyNewView()
        default: EmptyView()
        }
    }
}

private let slotName13: [String: String] = ["b": "早餐", "l": "午餐", "s": "加餐", "d": "晚餐"]

private struct Head13: View {
    let big: String
    let line: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(big).font(.system(size: 30, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.3), radius: 14)
                .fixedSize(horizontal: false, vertical: true)
            Text(line).font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
    }
}

/// 列表里的一行食物
private struct FoodRow13: View {
    let id: String
    let n: String
    let sub: String
    var right = ""
    var rc: Color = .white
    var body: some View {
        HStack(spacing: 12) {
            FoodIcon(id: id, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(clean8(n)).font(.system(size: 15, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                if !sub.isEmpty { Text(sub).font(.system(size: 12)).foregroundStyle(PS.ink3).lineLimit(2) }
            }
            Spacer(minLength: 6)
            if !right.isEmpty { Text(right).font(.system(size: 14, weight: .light, design: .rounded)).foregroundStyle(rc).monospacedDigit() }
        }
        .frame(minHeight: 52)
    }
}

private func pool13(_ model: AppModel) async -> [Hist7.Food] { (await model.hist7(1))?.pool ?? [] }

// MARK: ISTJ 份量模板

struct PortionTplView: View {
    @Environment(AppModel.self) private var model
    struct Tpl: Codable, Hashable, Identifiable { var id = UUID().uuidString; var n: String; var items: [String: Double] }
    private let box = Box8<[Tpl]>(key: "fp.p13.tpl", empty: [])
    @State private var list: [Tpl] = []
    @State private var pool: [Hist7.Food] = []
    @State private var slot = slotNow12()
    @State private var done: String?
    @State private var making = false
    @State private var name = ""
    @State private var pick: [String: Double] = [:]

    private func food(_ id: String) -> Hist7.Food? { pool.first { $0.id == id } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Head13(big: list.isEmpty ? "还没有模板" : "\(list.count) 个模板", line: "每天吃的差不多？把份量存成模板，点一下就按一模一样的份数记好。")
            if !list.isEmpty {
                HStack(spacing: 8) { ForEach(["b", "l", "s", "d"], id: \.self) { s in Chip8(t: slotName13[s] ?? s, on: slot == s) { slot = s } } }
            }
            ForEach(list) { t in card(t) }
            if making { maker } else { Btn8(t: "新建一个模板", primary: false) { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { making = true } } }
            Note8(t: "模板只存在这台手机上。记的时候按模板里的份数，记成「已吃」。")
        }
        .task {
            list = box.load(); pool = await pool13(model)
            if list.isEmpty && LaunchArgs.has("-fpPerk") {
                let ids = pool.prefix(8).map(\.id)
                if ids.count >= 4 { list = [Tpl(n: "标准早餐", items: [ids[0]: 1, ids[1]: 2]), Tpl(n: "练后加餐", items: [ids[2]: 1, ids[3]: 1])] }
            }
        }
    }

    private func card(_ t: Tpl) -> some View {
        let rows = t.items.keys.sorted()
        var p: Double = 0, cash: Double = 0
        for id in rows { if let f = food(id) { p += f.p * (t.items[id] ?? 0); cash += f.price * (t.items[id] ?? 0) } }
        let isDone = done == t.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(t.n).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                Spacer()
                Text("\(Fmt.n(p))g").font(.system(size: 13, weight: .medium)).foregroundStyle(red8)
                Text("¥\(Fmt.yuan(cash))").font(.system(size: 13, weight: .medium)).foregroundStyle(blue8)
            }
            ForEach(rows, id: \.self) { id in
                FoodRow13(id: id, n: food(id)?.n ?? id, sub: food(id)?.u ?? "", right: "× \(Fmt.one(t.items[id] ?? 0))")
            }
            HStack(spacing: 8) {
                Btn8(t: isDone ? "记好了" : "记到\(slotName13[slot] ?? "")") { use(t) }
                Button { withAnimation { list.removeAll { $0.id == t.id } }; box.save(list) } label: {
                    Image(systemName: "trash").font(.system(size: 14)).foregroundStyle(PS.ink3).frame(width: 48, height: 48)
                        .background(Circle().fill(Color.white.opacity(0.06)))
                }.buttonStyle(.press(0.9))
            }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private var maker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Cap8(t: "模板名字")
            Field8(ph: "比如：标准早餐", text: $name)
            Cap8(t: "点一下加一份，长按减一份")
            FlowLayout8(spacing: 8) {
                ForEach(pool.prefix(24), id: \.id) { f in
                    let q = pick[f.id] ?? 0
                    HStack(spacing: 5) {
                        Text(clean8(f.n)).font(.system(size: 13))
                        if q > 0 { Text(Fmt.one(q)).font(.system(size: 13, weight: .semibold, design: .rounded)) }
                    }
                    .foregroundStyle(q > 0 ? .black : .white)
                    .padding(.horizontal, 11).frame(height: 32)
                    .background(Capsule().fill(q > 0 ? AnyShapeStyle(PS.done) : AnyShapeStyle(Color.white.opacity(0.06))))
                    .onTapGesture { pick[f.id] = q + 1; Tap8.go() }
                    .onLongPressGesture { pick[f.id] = q > 1 ? q - 1 : nil }
                }
            }
            Btn8(t: "存成模板") { save() }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, !pick.isEmpty else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { list.insert(Tpl(n: n, items: pick), at: 0); making = false }
        name = ""; pick = [:]; box.save(list); Tap8.go()
    }
    private func use(_ t: Tpl) {
        Tap8.go(); withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { done = t.id }
        let s = slot
        Task { for (id, q) in t.items { await model.addFood(s, id: id, qty: q, done: true) } }
    }
}

// MARK: ISFJ 替我决定

struct DecideView: View {
    let h: HomeVM
    @State private var turn = 0
    @State private var flipped = false

    private var meal: Meal? { h.meals.first { !$0.skip && !$0.items.isEmpty && $0.items.contains { !$0.done } } }
    private var options: [MealItem] { meal?.items.filter { !$0.done } ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let meal {
                VStack(spacing: 16) {
                    Text("\(meal.name)，就吃这个").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                    ZStack {
                        Circle().fill(RadialGradient(colors: [Color.white.opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: 110)).frame(width: 220, height: 220)
                        VStack(spacing: 10) {
                            HStack(spacing: -6) { ForEach(options.prefix(4)) { it in FoodIcon(id: it.id, size: 52) } }
                            Text(options.map { clean8($0.n) }.prefix(3).joined(separator: " + ")).font(.system(size: 22, weight: .thin)).foregroundStyle(.white)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .rotation3DEffect(.degrees(flipped ? 0 : 90), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                        .opacity(flipped ? 1 : 0)
                    }
                    .frame(height: 230)
                    HStack(spacing: 14) {
                        Text("\(Fmt.n(meal.sum.p))g 蛋白").foregroundStyle(red8)
                        Text("¥\(Fmt.yuan(meal.sum.cost))").foregroundStyle(blue8)
                    }
                    .font(.system(size: 13.5, weight: .medium)).monospacedDigit()
                }
                .frame(maxWidth: .infinity).padding(20).glassCard(cornerRadius: 26)
                Text(reason).font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                Btn8(t: "好，就它了") { Tap8.go() }
                Note8(t: "替你定的就是今天计划里的下一顿：蛋白、钱都已经算好了。想换的话在首页点「换一个」。")
            } else {
                Empty8(t: "今天的饭都吃完了，明天再来帮你定。")
            }
        }
        .onAppear { withAnimation(.spring(response: 0.8, dampingFraction: 0.75).delay(0.3)) { flipped = true } }
    }

    private var reason: String {
        let r = ["不用想了，这一顿蛋白够、钱也在今天能花的里面。", "照顾别人一天了，这顿不用再替谁考虑，吃就好。", "这是今天最省心的选择，吃完就能歇着。"]
        return r[weekday8() % r.count]
    }
}

// MARK: ESTJ 三套标准模板

struct Templates3View: View {
    let h: HomeVM
    @State private var pick = 0
    private let names = ["增肌", "减脂", "省钱"]

    private var w: Double { h.profile?.weight ?? 60 }
    private var rows: [(String, String)] {
        switch pick {
        case 0: return [("蛋白", "\(Fmt.n(w * 1.8)) g（每公斤 1.8 g）"), ("热量", "比平时多 10–15%"), ("每天", "4 顿，练后那顿蛋白最多"), ("钱", "每天多 ¥5–8 左右")]
        case 1: return [("蛋白", "\(Fmt.n(w * 1.6)) g（掉秤时保住肌肉）"), ("热量", "比平时少 15–20%，不要更少"), ("每天", "3 顿 + 1 个高蛋白加餐"), ("钱", "和平时差不多")]
        default: return [("蛋白", "\(Fmt.n(w * 1.2)) g（够用就好）"), ("热量", "和平时一样"), ("每天", "鸡蛋、牛奶、豆腐、食堂荤菜为主"), ("钱", "每天比平时省 ¥6–10")]
        }
    }
    private var day: [(String, String)] {
        switch pick {
        case 0: return [("早餐", "燕麦 + 2 个鸡蛋 + 牛奶"), ("午餐", "食堂米饭 1.5 份 + 两个荤菜 + 一个素菜"), ("练后", "即食鸡胸 + 香蕉"), ("晚餐", "米饭 + 一荤一素 + 酸奶")]
        case 1: return [("早餐", "鸡蛋 2 个 + 全麦面包 + 无糖豆浆"), ("午餐", "半份米饭 + 一荤两素"), ("加餐", "希腊酸奶或即食鸡胸"), ("晚餐", "粗粮 + 鱼或鸡 + 一大份蔬菜")]
        default: return [("早餐", "馒头 + 2 个鸡蛋"), ("午餐", "食堂一荤两素 + 米饭"), ("加餐", "纯牛奶一盒"), ("晚餐", "挂面煮鸡蛋 + 青菜 + 豆腐")]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 6.20 学 Norg「热门计划」：三张竖版照片卡，点一张就看那一套
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(names.indices, id: \.self) { i in
                        Button { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { pick = i } } label: {
                            PhotoTallCard(photo: ["ph_tpl_bulk", "ph_tpl_cut", "ph_tpl_save"][i], tag: "标准模板",
                                          title: names[i], line: ["蛋白吃够，多吃一点", "少吃一点，保住肌肉", "每天省 ¥6–10"][i],
                                          w: 150, selected: pick == i)
                        }
                        .buttonStyle(.press(0.97))
                    }
                }
                .padding(.horizontal, 2).padding(.vertical, 2)
            }
            .scrollClipDisabled()
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                    HStack(alignment: .firstTextBaseline) {
                        Text(r.0).font(.system(size: 13)).foregroundStyle(PS.ink3).frame(width: 44, alignment: .leading)
                        Text(r.1).font(.system(size: 15)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 11)
                    if i < rows.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .padding(.horizontal, 16).glassCard(cornerRadius: 22)
            VStack(alignment: .leading, spacing: 10) {
                Cap8(t: "标准的一天")
                ForEach(Array(day.enumerated()), id: \.offset) { _, d in
                    HStack(alignment: .top, spacing: 12) {
                        Text(d.0).font(.system(size: 12.5, weight: .medium)).foregroundStyle(PS.ink2).frame(width: 36, alignment: .leading)
                        Text(d.1).font(.system(size: 14.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            .id(pick).transition(.opacity)
            Note8(t: "按你现在 \(Fmt.n(w)) 公斤算的标准量，只是参考。真的要换目标，去「我的」页面里的「目标」改，排餐会跟着变。")
        }
    }
}

// MARK: ESFJ 全宿舍一起挑战

struct DormChallengeView: View {
    struct St: Codable, Equatable { var week: String; var goal: Int; var people: [String]; var marks: [String: [Int]] }
    private let box = Box8<St>(key: "fp.p13.dorm", empty: St(week: "", goal: 5, people: ["我"], marks: [:]))
    @State private var s = St(week: "", goal: 5, people: ["我"], marks: [:])
    @State private var person = ""

    private var doneAll: Bool { s.people.allSatisfy { (s.marks[$0] ?? []).count >= s.goal } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(doneAll ? "全宿舍都做到了" : "这周全宿舍都吃够 \(s.goal) 天").font(.system(size: 26, weight: .thin)).foregroundStyle(.white)
                    .shadow(color: .white.opacity(doneAll ? 0.6 : 0.2), radius: doneAll ? 20 : 10)
                Text("谁今天蛋白吃够了，就点亮那一格。一起完成更有劲。").font(.system(size: 14)).foregroundStyle(PS.ink2)
                Stepper("目标 \(s.goal) 天", value: $s.goal, in: 3...7).font(.system(size: 14)).foregroundStyle(.white).padding(.top, 4)
            }
            .padding(18).glassCard(cornerRadius: 24)
            VStack(spacing: 12) {
                HStack(spacing: 0) {
                    Text("").frame(width: 58, alignment: .leading)
                    ForEach(0..<7, id: \.self) { d in Text(weekNames8[d]).font(.system(size: 11)).foregroundStyle(d == weekday8() ? .white : PS.ink3).frame(maxWidth: .infinity) }
                }
                ForEach(s.people, id: \.self) { p in row(p) }
            }
            .padding(16).glassCard(cornerRadius: 22)
            HStack(spacing: 8) {
                Field8(ph: "加一个室友", text: $person)
                Button { add() } label: { Image(systemName: "plus").foregroundStyle(.black).frame(width: 40, height: 40).background(Circle().fill(PS.done)) }.buttonStyle(.press(0.9))
            }
            ShareBtn13(t: "发到宿舍群", text: shareText)
        }
        .onAppear {
            s = box.load()
            if s.week != weekKey8() { s.week = weekKey8(); s.marks = [:] }
            if LaunchArgs.has("-fpPerk") && s.people.count < 2 {
                s.people = ["我", "小王", "阿杰", "小林"]
                s.marks = ["我": [0, 1, 2], "小王": [0, 2], "阿杰": [0, 1, 2], "小林": [1]]
            }
        }
        .onChange(of: s) { _, v in box.save(v) }
    }

    private func row(_ p: String) -> some View {
        let m = s.marks[p] ?? []
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 1) {
                Text(p).font(.system(size: 14, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                Text("\(m.count) 天").font(.system(size: 10.5)).foregroundStyle(m.count >= s.goal ? .white : PS.ink3)
            }
            .frame(width: 58, alignment: .leading)
            ForEach(0..<7, id: \.self) { d in
                let on = m.contains(d)
                Circle().fill(on ? Color.white : Color.white.opacity(d <= weekday8() ? 0.1 : 0.04))
                    .frame(width: 18, height: 18)
                    .shadow(color: .white.opacity(on ? 0.8 : 0), radius: 6)
                    .frame(maxWidth: .infinity).frame(height: 30)
                    .contentShape(Rectangle())
                    .onTapGesture { toggle(p, d) }
            }
        }
    }

    private func toggle(_ p: String, _ d: Int) {
        var m = s.marks[p] ?? []
        if let i = m.firstIndex(of: d) { m.remove(at: i) } else { m.append(d) }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { s.marks[p] = m }
        Tap8.go()
    }
    private func add() {
        let n = person.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, !s.people.contains(n) else { return }
        withAnimation { s.people.append(n) }; person = ""
    }
    private var shareText: String {
        "宿舍挑战：这周每人吃够 \(s.goal) 天蛋白\n" + s.people.map { "\($0)：\((s.marks[$0] ?? []).count)/\(s.goal)" }.joined(separator: "\n") + "\n冲！（饭票）"
    }
}

private struct ShareBtn13: View {
    let t: String
    let text: String
    var body: some View {
        ShareLink(item: text) {
            Text(t).font(.system(size: 15, weight: .semibold)).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
        }
        .buttonStyle(.press(0.97))
    }
}

// MARK: ISTP 拼音首字母记

struct PinyinLogView: View {
    @Environment(AppModel.self) private var model
    @State private var pool: [(Hist7.Food, String)] = []
    @State private var q = ""
    @State private var done: String?
    @FocusState private var focus: Bool

    private var hits: [Hist7.Food] {
        let k = q.lowercased().filter { $0.isLetter }
        guard !k.isEmpty else { return [] }
        return pool.filter { $0.1.hasPrefix(k) || $0.1.contains(k) }.sorted { a, b in
            let pa = a.1.hasPrefix(k), pb = b.1.hasPrefix(k)
            return pa != pb ? pa : a.1.count < b.1.count
        }.prefix(8).map { $0.0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text(q.isEmpty ? "jd" : q).font(.system(size: 40, weight: .thin, design: .monospaced)).foregroundStyle(q.isEmpty ? PS.ink3 : .white)
                Spacer()
                Text("\(hits.count) 个").font(.system(size: 13)).foregroundStyle(PS.ink3)
            }
            .padding(.horizontal, 18).frame(height: 76).glassCard(cornerRadius: 22)
            .overlay(TextField("", text: $q).focused($focus).keyboardType(.asciiCapable).autocorrectionDisabled().textInputAutocapitalization(.never).opacity(0.02))
            .onTapGesture { focus = true }
            VStack(spacing: 0) {
                ForEach(Array(hits.enumerated()), id: \.element.id) { i, f in
                    Button { log(f) } label: {
                        HStack(spacing: 12) {
                            FoodIcon(id: f.id, size: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(clean8(f.n)).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                                Text(initials(f.n).uppercased()).font(.system(size: 11, design: .monospaced)).foregroundStyle(PS.ink3)
                            }
                            Spacer()
                            Image(systemName: done == f.id ? "checkmark.circle.fill" : "plus.circle").font(.system(size: 22, weight: .light)).foregroundStyle(.white)
                        }
                        .frame(minHeight: 54).contentShape(Rectangle())
                    }
                    .buttonStyle(.press(0.98))
                    if i < hits.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
                if hits.isEmpty { Text(q.isEmpty ? "打每个字拼音的第一个字母：鸡蛋 jd、牛奶 nn、米饭 mf。" : "没找到，换几个字母试试。").font(.system(size: 13.5)).foregroundStyle(PS.ink3).padding(.vertical, 16).frame(maxWidth: .infinity, alignment: .leading) }
            }
            .padding(.horizontal, 14).padding(.vertical, 4).glassCard(cornerRadius: 22)
            Note8(t: "点一下记 1 份到现在这一顿（\(slotName13[slotNow12()] ?? "")），记成「已吃」。")
        }
        .task {
            let ps = await pool13(model)
            pool = ps.map { ($0, initials($0.n)) }
            if LaunchArgs.has("-fpPerk") { q = "jx" } else { focus = true }
        }
    }

    private func initials(_ n: String) -> String {
        let core = clean8(n).components(separatedBy: CharacterSet(charactersIn: "（(/ ")).first ?? n
        let latin = core.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false) ?? core
        return latin.split(separator: " ").compactMap { $0.first }.map { String($0).lowercased() }.joined()
    }

    private func log(_ f: Hist7.Food) {
        Tap8.go(); withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { done = f.id }
        let s = slotNow12()
        Task { await model.addFood(s, id: f.id, qty: 1, done: true) }
    }
}

// MARK: ISFP 外卖换法

struct TakeoutSwapView: View {
    struct Sw: Identifiable { let id: String; let from: String; let to: String; let why: String; let p0: Int; let p1: Int }
    private let all: [Sw] = [
        Sw(id: "hmj", from: "黄焖鸡米饭（大份）", to: "黄焖鸡米饭（小份）+ 加一份青菜", why: "鸡肉一样多，少半碗饭和半勺油，饱腹感差不多。", p0: 32, p1: 30),
        Sw(id: "mlt", from: "麻辣烫多放丸子", to: "麻辣烫改夹鸡胸、豆腐、蛋和蔬菜，汤少喝", why: "丸子多是淀粉和肥肉，换成鸡胸豆腐，蛋白翻一倍。", p0: 18, p1: 38),
        Sw(id: "bf", from: "炸鸡汉堡套餐", to: "烤鸡腿堡 + 无糖可乐，薯条换玉米杯", why: "同一家店，少一半油，饮料不加糖，还是那个味。", p0: 25, p1: 28),
        Sw(id: "ln", from: "牛肉面（只吃面）", to: "牛肉面 + 加肉 + 一个卤蛋", why: "多 4 块钱，蛋白从 15 克到 35 克，下午不饿。", p0: 15, p1: 35),
        Sw(id: "ky", from: "螺蛳粉 + 炸蛋", to: "螺蛳粉 + 卤蛋 + 加青菜", why: "炸蛋换卤蛋，味道照样重，油少一大截。", p0: 14, p1: 16),
        Sw(id: "gf", from: "盖浇饭（红烧肉）", to: "盖浇饭（宫保鸡丁 / 番茄炒蛋）", why: "红烧肉肥的多；鸡丁和炒蛋蛋白更高。", p0: 18, p1: 26),
        Sw(id: "nc", from: "全糖珍珠奶茶", to: "三分糖鲜奶茶，珍珠换椰果或不加", why: "糖少一大半，奶香还在。", p0: 3, p1: 8),
    ]
    @State private var open: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Head13(big: "同一家店，换一下", line: "不用戒外卖，也不用换店。点一行看为什么。")
            ForEach(all) { s in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(s.from).font(.system(size: 13.5)).foregroundStyle(PS.ink3).strikethrough(open == s.id, color: PS.ink3)
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "arrow.turn.down.right").font(.system(size: 12)).foregroundStyle(PS.ink2).padding(.top, 3)
                                Text(s.to).font(.system(size: 15.5, weight: .medium)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 4)
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(s.p1)g").font(.system(size: 18, weight: .light, design: .rounded)).foregroundStyle(.white).shadow(color: red8.opacity(0.6), radius: 8)
                            Text("原来 \(s.p0)g").font(.system(size: 12)).foregroundStyle(PS.ink3)
                        }
                    }
                    if open == s.id { Text(s.why).font(.system(size: 13.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true).transition(.opacity.combined(with: .move(edge: .top))) }
                }
                .padding(16).glassCard(cornerRadius: 20)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { open = open == s.id ? nil : s.id } }
            }
            Note8(t: "右边是一份大约有几克蛋白（估的，不同店差很多）。")
        }
        .onAppear { if LaunchArgs.has("-fpPerk") { open = "mlt" } }
    }
}

// MARK: ESTP 街边小吃怎么选

struct StreetFoodView: View {
    struct S: Identifiable { let id: String; let n: String; let p: Int; let oil: Int; let tip: String }
    private let all: [S] = [
        S(id: "a", n: "烤鸡胸 / 鸡肉串", p: 22, oil: 1, tip: "刷酱少一点"),
        S(id: "b", n: "茶叶蛋 / 卤蛋", p: 7, oil: 0, tip: "两个就够一顿的一半蛋白"),
        S(id: "c", n: "烤鱿鱼", p: 16, oil: 1, tip: "别要炸的"),
        S(id: "d", n: "手抓饼加鸡蛋加里脊", p: 14, oil: 2, tip: "少刷一层酱"),
        S(id: "e", n: "关东煮（鱼豆腐、蛋、海带）", p: 15, oil: 0, tip: "汤别喝完"),
        S(id: "f", n: "烤冷面", p: 6, oil: 2, tip: "加个蛋"),
        S(id: "g", n: "炸串 / 炸鸡排", p: 18, oil: 3, tip: "偶尔一次，配杯无糖的"),
        S(id: "h", n: "臭豆腐", p: 10, oil: 3, tip: "选蒸的比炸的好"),
        S(id: "i", n: "糖葫芦 / 炸年糕", p: 1, oil: 2, tip: "当甜点，不当饭"),
    ]
    @State private var sort = 0

    private var list: [S] {
        switch sort {
        case 1: return all.sorted { $0.oil != $1.oil ? $0.oil < $1.oil : $0.p > $1.p }
        default: return all.sorted { Double($0.p) - Double($0.oil) * 4 > Double($1.p) - Double($1.oil) * 4 }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Chip8(t: "综合最好", on: sort == 0) { withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { sort = 0 } }
                Chip8(t: "最不油", on: sort == 1) { withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { sort = 1 } }
            }
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, s in
                    HStack(spacing: 12) {
                        Text("\(i + 1)").font(.system(size: 13, weight: .light, design: .rounded)).foregroundStyle(i < 3 ? .white : PS.ink3).frame(width: 18)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(s.n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                            HStack(spacing: 10) {
                                HStack(spacing: 3) { ForEach(0..<3, id: \.self) { k in Circle().fill(k < s.oil ? orange8 : Color.white.opacity(0.1)).frame(width: 5, height: 5) } }
                                Text(s.tip).font(.system(size: 12)).foregroundStyle(PS.ink3)
                            }
                        }
                        Spacer()
                        Text("\(s.p)g").font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(.white).shadow(color: red8.opacity(0.55), radius: 7)
                    }
                    .frame(minHeight: 58)
                    if i < list.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 4).glassCard(cornerRadius: 22)
            Note8(t: "右边是一份大约多少克蛋白，橙点是油多不多（三颗最油）。都是估的，摊子和份量差很多。")
        }
    }
}

// MARK: ESFP 晒图模板

struct PostCardView: View {
    let h: HomeVM
    @State private var style = 0
    @State private var img: Image?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PostCard13(h: h, style: style).frame(height: 400).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.5), radius: 24, y: 12)
                .id(style).transition(.opacity.combined(with: .scale(scale: 0.97)))
            HStack(spacing: 8) {
                ForEach(["光", "清单", "大数字"].indices, id: \.self) { i in
                    Chip8(t: ["光", "清单", "大数字"][i], on: style == i) { withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { style = i } }
                }
            }
            if let img {
                ShareLink(item: img, preview: SharePreview("今天吃了什么", image: img)) {
                    Text("分享这张图").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
                }
                .buttonStyle(.press(0.97))
            }
            Note8(t: "图里不放体重，只放今天吃了什么。")
        }
        .onAppear { render() }
        .onChange(of: style) { _, _ in render() }
    }

    @MainActor private func render() {
        let r = ImageRenderer(content: PostCard13(h: h, style: style).frame(width: 360, height: 400))
        r.scale = 3
        if let u = r.uiImage { img = Image(uiImage: u) }
    }
}

private struct PostCard13: View {
    let h: HomeVM
    let style: Int
    static func ox(_ i: Int) -> CGFloat { let a: Double = Double(i) / 6 * 2 * Double.pi; return CGFloat(cos(a) * 92) }
    static func oy(_ i: Int) -> CGFloat { let a: Double = Double(i) / 6 * 2 * Double.pi; return CGFloat(sin(a) * 92) }
    private var items: [MealItem] { h.meals.flatMap { $0.items }.filter { $0.done } }
    private var shown: [MealItem] { items.isEmpty ? h.meals.flatMap { $0.items } : items }

    var body: some View {
        ZStack {
            Color.black
            RadialGradient(colors: [Color.white.opacity(0.16), .clear], center: UnitPoint(x: 0.75, y: 0.1), startRadius: 0, endRadius: 320)
            switch style {
            case 1: list
            case 2: big
            default: glow
            }
            VStack { Spacer(); HStack { Text("饭票").font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.6)); Spacer(); Text(md8(h.date)).font(.system(size: 12)).foregroundStyle(.white.opacity(0.4)) } }.padding(22)
        }
    }

    private var glow: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer(minLength: 30)
            Text("今天好好吃饭了").font(.system(size: 26, weight: .thin)).foregroundStyle(.white)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 18) {
                ForEach(Array(shown.prefix(9).enumerated()), id: \.offset) { _, it in
                    VStack(spacing: 6) {
                        FoodIcon(id: it.id, size: 62).shadow(color: .white.opacity(0.18), radius: 14)
                        Text(clean8(it.n)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("今天吃了").font(.system(size: 28, weight: .thin)).foregroundStyle(.white).padding(.bottom, 6)
            ForEach(Array(shown.prefix(7).enumerated()), id: \.offset) { _, it in
                HStack(spacing: 12) {
                    FoodIcon(id: it.id, size: 30)
                    Text(clean8(it.n)).font(.system(size: 16)).foregroundStyle(.white)
                    Spacer()
                    Text(it.qtyText).font(.system(size: 13)).foregroundStyle(.white.opacity(0.5))
                }
            }
            Spacer()
        }
        .padding(.horizontal, 26).padding(.top, 34)
    }

    private var big: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            stat(Fmt.n(h.eaten.p), "克蛋白", red8)
            stat(Fmt.n(h.eaten.kcal), "千卡", green8)
            stat("\(items.count)", "样好好吃的", .white)
            Spacer()
        }
        .padding(.horizontal, 28).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stat(_ v: String, _ u: String, _ c: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(v).font(.system(size: 64, weight: .ultraLight, design: .rounded)).foregroundStyle(.white).shadow(color: c.opacity(0.7), radius: 18)
            Text(u).font(.system(size: 15, weight: .light)).foregroundStyle(.white.opacity(0.55))
        }
    }
}

// MARK: INTJ 自己的限制

struct LimitsView: View {
    let h: HomeVM
    struct L: Codable, Equatable { var cb: Double; var f: Double; var na: Double }
    private let box = Box8<L>(key: "fp.p13.limits", empty: L(cb: 250, f: 70, na: 2000))
    @State private var l = L(cb: 250, f: 70, na: 2000)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let over = [h.planned.cb > l.cb, h.planned.f > l.f, h.planned.na > l.na].filter { $0 }.count
            Head13(big: over == 0 ? "今天的计划都在线内" : "有 \(over) 项超了", line: "这里看的是今天整天的计划（已吃 + 还没吃的）。上限是你自己定的。")
            row("碳水", "g", h.planned.cb, $l.cb, 100...400, 10)
            row("脂肪", "g", h.planned.f, $l.f, 30...120, 5)
            row("钠", "mg", h.planned.na, $l.na, 1000...3500, 100)
            Note8(t: "这几个上限只是给你看的，排餐不会因为它改。中国居民膳食指南建议成年人每天钠不超过 2000 毫克（大约 5 克盐）。")
        }
        .onAppear { l = box.load() }
        .onChange(of: l) { _, v in box.save(v) }
    }

    private func row(_ n: String, _ u: String, _ v: Double, _ lim: Binding<Double>, _ r: ClosedRange<Double>, _ step: Double) -> some View {
        let over = v > lim.wrappedValue
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                Spacer()
                Text(Fmt.n(v)).font(.system(size: 24, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                Text("/ \(Fmt.n(lim.wrappedValue)) \(u)").font(.system(size: 12.5)).foregroundStyle(over ? orange8 : PS.ink3).monospacedDigit()
            }
            Bar8(v: v / max(1, lim.wrappedValue), color: over ? orange8 : .white)
            Slider(value: lim, in: r, step: step).tint(Color(hex: 0x8e8e93))
        }
        .padding(16).glassCard(cornerRadius: 20)
    }
}

// MARK: INFJ 压力周保护

struct StressWeekView: View {
    @AppStorage("fp.p13.stress") private var until = ""
    @State private var checks: Set<Int> = []
    @State private var breathe = false
    private let three = [("吃早饭", "哪怕只是一个鸡蛋一盒奶。"), ("每顿有一样蛋白", "鸡蛋、牛奶、豆腐、肉，随便一样。"), ("11 点半前放下手机", "睡够比什么都重要。")]

    private var on: Bool { !until.isEmpty && until >= AppModel.today }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    Circle().stroke(Color.white.opacity(on ? 0.5 : 0.15), lineWidth: 1).frame(width: 70, height: 70).scaleEffect(breathe ? 1.12 : 0.94)
                    Circle().fill(Color.white.opacity(on ? 0.95 : 0.4)).frame(width: 10, height: 10).shadow(color: .white.opacity(on ? 0.9 : 0.2), radius: breathe ? 16 : 6)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                Text(on ? "这周你在被保护着" : "最近压力大吗").font(.system(size: 26, weight: .thin)).foregroundStyle(.white)
                Text(on ? "到 \(md8(until)) 为止，别的都可以放一放，只要做到下面三件。" : "考试、比赛、赶 DDL 的那一周，不用每顿都完美。打开保护，这周只看三件小事。").font(.system(size: 14)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).glassCard(cornerRadius: 24)
            VStack(spacing: 0) {
                ForEach(three.indices, id: \.self) { i in
                    HStack(spacing: 14) {
                        Circle().fill(checks.contains(i) ? Color.white : Color.clear).frame(width: 20, height: 20)
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
                            .shadow(color: .white.opacity(checks.contains(i) ? 0.7 : 0), radius: 6)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(three[i].0).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                            Text(three[i].1).font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                        }
                        Spacer()
                    }
                    .frame(minHeight: 60).contentShape(Rectangle())
                    .onTapGesture { withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { if checks.contains(i) { checks.remove(i) } else { checks.insert(i) } }; Tap8.go() }
                    if i < 2 { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .padding(.horizontal, 16).glassCard(cornerRadius: 22)
            if on { Btn8(t: "压力过去了，结束保护", primary: false) { withAnimation { until = "" } } }
            else { Btn8(t: "打开 7 天保护") { withAnimation { until = Self.add7() } } }
            Note8(t: "保护只在这一页提醒你，首页和排餐照常。三件事每天打开都从头点。")
        }
        .onAppear {
            if LaunchArgs.has("-fpPerk") && until.isEmpty { until = Self.add7(); checks = [0] }
            withAnimation(.easeInOut(duration: 3.5).repeatForever(autoreverses: true)) { breathe = true }
        }
    }

    static func add7() -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let d = f.date(from: AppModel.today) ?? Date()
        return f.string(from: Calendar.current.date(byAdding: .day, value: 6, to: d) ?? d)
    }
}

// MARK: ENTJ 阶段测评

struct PhaseReviewView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct M { let n: String; let a: Double; let b: Double; let unit: String; let higherBetter: Bool }
    @State private var ms: [M]?
    @State private var shown = false
    @State private var hasBefore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let ms {
                let better = ms.filter { $0.higherBetter ? $0.b > $0.a * 1.03 : $0.b < $0.a * 0.97 }.count
                if hasBefore {
                    Head13(big: "\(better) / \(ms.count) 项变好了", line: "最近 4 周（右）和之前 4 周（左）比。")
                } else {
                    Head13(big: "这是你的第一个阶段", line: "之前 4 周还没有记录，先看最近 4 周的样子。再过 4 周，这里会帮你比一比。")
                }
                ForEach(Array(ms.enumerated()), id: \.offset) { i, m in card(m, i) }
                Note8(t: "没记的那天不算进平均。四周是一个阶段，阶段结束看一次就够，不用天天看。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(56) else { ms = []; return }
            let a = Array(hs.days.prefix(28)), b = Array(hs.days.suffix(28))
            hasBefore = a.contains { !$0.items.isEmpty }
            let goal: Double = h.T.protein * 0.95
            let m1 = metric("吃够蛋白的天数", a, b, "天", true) { (d: Hist7.Day) -> Double in Self.pOf(d) >= goal ? 1 : 0 }
            let m2 = metric("平均每天蛋白", a, b, "g", true, avg: true) { (d: Hist7.Day) -> Double in Self.pOf(d) }
            let m3 = metric("平均每天饭钱", a, b, "元", false, avg: true) { (d: Hist7.Day) -> Double in Self.cashOf(d) }
            let m4 = metric("记了的天数", a, b, "天", true) { (d: Hist7.Day) -> Double in d.items.isEmpty ? 0 : 1 }
            ms = [m1, m2, m3, m4]
            try? await Task.sleep(for: .milliseconds(150)); shown = true
        }
    }

    static func pOf(_ d: Hist7.Day) -> Double { var s: Double = 0; for x in d.items { s += x.p }; return s }
    static func cashOf(_ d: Hist7.Day) -> Double { var s: Double = 0; for x in d.items { s += x.cash }; return s }

    private func metric(_ n: String, _ a: [Hist7.Day], _ b: [Hist7.Day], _ u: String, _ hb: Bool, avg: Bool = false, _ f: @escaping (Hist7.Day) -> Double) -> M {
        func v(_ x: [Hist7.Day]) -> Double {
            let xs = x.filter { !$0.items.isEmpty || !avg }
            let s = xs.reduce(0) { $0 + f($1) }
            return avg ? (xs.isEmpty ? 0 : s / Double(xs.count)) : s
        }
        return M(n: n, a: v(a), b: v(b), unit: u, higherBetter: hb)
    }

    private func card(_ m: M, _ i: Int) -> some View {
        let top = max(1, max(m.a, m.b))
        let good = m.higherBetter ? m.b >= m.a : m.b <= m.a
        let c: Color = m.n.contains("钱") ? blue8 : red8
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(m.n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                Spacer()
                if hasBefore { Text(good ? "变好了" : "退了一点").font(.system(size: 11.5, weight: .medium)).foregroundStyle(good ? .white : PS.ink3) }
            }
            if hasBefore {
                HStack(alignment: .bottom, spacing: 0) {
                    bar(m.a, top, c.opacity(0.35), "之前", m.unit, i).frame(maxWidth: .infinity)
                    bar(m.b, top, c, "最近", m.unit, i).frame(maxWidth: .infinity)
                }
                .frame(height: 110)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(m.unit == "元" ? Fmt.yuan(m.b) : Fmt.n(m.b)).font(.system(size: 44, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: c.opacity(0.7), radius: 14)
                    Text(m.unit).font(.system(size: 14, weight: .medium)).foregroundStyle(c)
                    Spacer()
                    Text("最近 4 周").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
            }
        }
        .padding(16).glassCard(cornerRadius: 20)
    }

    private func bar(_ v: Double, _ top: Double, _ c: Color, _ t: String, _ u: String, _ i: Int) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            Capsule().fill(c).frame(width: 10, height: shown ? CGFloat(v / top) * 84 + 4 : 4)
                .shadow(color: c.opacity(0.6), radius: 5)
                .animation(.spring(response: 0.8, dampingFraction: 0.82).delay(Double(i) * 0.08), value: shown)
            VStack(alignment: .leading, spacing: 2) {
                Text(u == "元" ? Fmt.yuan(v) : Fmt.n(v)).font(.system(size: 22, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                Text("\(t) · \(u)").font(.system(size: 11)).foregroundStyle(PS.ink3)
            }
        }
    }
}

// MARK: ENFJ 设计小组挑战

struct MakeChallengeView: View {
    @State private var kind = 0
    @State private var days = 5
    @State private var name = "蛋白小分队"
    private let kinds = [("蛋白吃够", "每天蛋白吃够目标"), ("每天早饭", "每天都吃早饭"), ("一周不剩饭", "每顿光盘"), ("少喝奶茶", "这周奶茶不超过 2 杯"), ("多喝水", "每天喝够 6 杯水")]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            card.padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "挑战什么")
                FlowLayout8(spacing: 8) { ForEach(kinds.indices, id: \.self) { i in Chip8(t: kinds[i].0, on: kind == i) { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { kind = i } } } }
                Stepper("这周做到 \(days) 天", value: $days, in: 3...7).font(.system(size: 14.5)).foregroundStyle(.white)
                Cap8(t: "小队名字")
                Field8(ph: "起个名字", text: $name)
            }
            .padding(16).glassCard(cornerRadius: 22)
            ShareLink(item: "【\(name)】本周挑战：\(kinds[kind].1)，做到 \(days) 天！\n规则：每天在群里报一声，做不到也不罚，下周接着来。\n来吗？扣 1～（饭票）") {
                Text("发到群里").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
            }
            .buttonStyle(.press(0.97))
            Note8(t: "挑战卡只发文字，不会发任何人的数据。做不到不罚，是饭票的规矩。")
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(name.isEmpty ? "小队" : name).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                Spacer()
                Text("本周挑战").font(.system(size: 11, weight: .medium)).foregroundStyle(.black).padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(PS.done))
            }
            Text(kinds[kind].1).font(.system(size: 28, weight: .thin)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    Capsule().fill(i < days ? Color.white : Color.white.opacity(0.1)).frame(height: 6).shadow(color: .white.opacity(i < days ? 0.6 : 0), radius: 4)
                }
            }
            Text("一周 7 天，做到 \(days) 天就算完成").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
        }
        .padding(20).glassCard(cornerRadius: 26)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: days)
    }
}

// MARK: INTP 低决策早餐

struct EasyBreakfastView: View {
    @Environment(AppModel.self) private var model
    struct B: Codable, Equatable { var a: [String]; var b: [String] }
    private let box = Box8<B>(key: "fp.p13.bf", empty: B(a: [], b: []))
    @State private var cfg = B(a: [], b: [])
    @State private var pool: [Hist7.Food] = []
    @State private var editing = -1

    private var todayA: Bool { (Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0) % 2 == 0 }
    private func food(_ id: String) -> Hist7.Food? { pool.first { $0.id == id } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("明天早上").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                Text("吃 \(todayA ? "B" : "A") 套").font(.system(size: 40, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.3), radius: 12)
                Text("今天是 \(todayA ? "A" : "B") 套。两套一天一换，不用想。").font(.system(size: 13.5)).foregroundStyle(PS.ink3)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            set("A", cfg.a, 0, todayA)
            set("B", cfg.b, 1, !todayA)
            if editing >= 0 { picker }
            Note8(t: "选好以后，这两套只是给你看的提醒；首页的早餐还是按排餐来，想照这个吃就在早餐里换掉。")
        }
        .task {
            cfg = box.load(); pool = await pool13(model)
            if cfg.a.isEmpty && cfg.b.isEmpty {
                let bf = pool.filter { ($0.s ?? "").contains("b") }
                cfg.a = Array(bf.prefix(2).map(\.id)); cfg.b = Array(bf.dropFirst(2).prefix(2).map(\.id))
            }
        }
        .onChange(of: cfg) { _, v in box.save(v) }
    }

    private func set(_ t: String, _ ids: [String], _ k: Int, _ now: Bool) -> some View {
        var p: Double = 0, c: Double = 0
        for id in ids { if let f = food(id) { p += f.p; c += f.price } }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(t) 套").font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                if now { Text("今天").font(.system(size: 11, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(PS.done)) }
                Spacer()
                Text("\(Fmt.n(p))g").font(.system(size: 13, weight: .medium)).foregroundStyle(red8).monospacedDigit()
                Text("¥\(Fmt.yuan(c))").font(.system(size: 13, weight: .medium)).foregroundStyle(blue8).monospacedDigit()
                Button { withAnimation { editing = editing == k ? -1 : k } } label: { Text(editing == k ? "好了" : "改").font(.system(size: 13)).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 28).background(Capsule().fill(Color.white.opacity(0.08))) }.buttonStyle(.plain)
            }
            ForEach(ids, id: \.self) { id in FoodRow13(id: id, n: food(id)?.n ?? id, sub: food(id)?.u ?? "") }
        }
        .padding(16).glassCard(cornerRadius: 22)
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(now ? 0.35 : 0), lineWidth: 0.8))
    }

    private var picker: some View {
        let cur = editing == 0 ? cfg.a : cfg.b
        return VStack(alignment: .leading, spacing: 10) {
            Cap8(t: "点一下放进 / 拿出 \(editing == 0 ? "A" : "B") 套")
            FlowLayout8(spacing: 8) {
                ForEach(pool.filter { ($0.s ?? "").contains("b") || ($0.s ?? "").contains("s") }, id: \.id) { f in
                    Chip8(t: clean8(f.n), on: cur.contains(f.id)) { toggle(f.id) }
                }
            }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func toggle(_ id: String) {
        if editing == 0 { if let i = cfg.a.firstIndex(of: id) { cfg.a.remove(at: i) } else { cfg.a.append(id) } }
        else { if let i = cfg.b.firstIndex(of: id) { cfg.b.remove(at: i) } else { cfg.b.append(id) } }
    }
}

// MARK: INFP 今天的一句

struct DailyLineView: View {
    @AppStorage("fp.p13.lines") private var savedRaw = ""
    @State private var idx = 0
    @State private var glow = false
    private static let lines = [
        "你不需要先变好，才配好好吃饭。",
        "今天吃得乱一点也没关系，你还是你。",
        "饿了就吃，是在听身体说话。",
        "一顿饭说明不了什么，你比一顿饭大得多。",
        "慢慢来，你已经在照顾自己了。",
        "不完美的一天，也是值得被好好对待的一天。",
        "你可以对自己温柔一点，像对朋友那样。",
        "吃完这顿，就是新的开始。",
        "身体一直在陪着你，谢谢它。",
        "今天能坐下来好好吃一顿，就很好了。",
        "你值得被好好喂饱。",
        "累了就休息，饿了就吃饭，这不是偷懒。",
    ]
    private var saved: [String] { savedRaw.isEmpty ? [] : savedRaw.components(separatedBy: "\n") }
    private var line: String { Self.lines[idx % Self.lines.count] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 26) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [Color.white.opacity(0.35), .clear], center: .center, startRadius: 0, endRadius: 46)).frame(width: 92, height: 92).scaleEffect(glow ? 1.1 : 0.85)
                    Circle().fill(Color.white).frame(width: 14, height: 14).shadow(color: .white.opacity(0.9), radius: glow ? 22 : 10)
                }
                .frame(height: 60)
                Text(line).font(.system(size: 22, weight: .thin)).foregroundStyle(.white).multilineTextAlignment(.center).lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true).id(idx).transition(.opacity.combined(with: .offset(y: 6)))
                HStack(spacing: 22) {
                    Button { withAnimation(.easeInOut(duration: 0.6)) { idx += 1 } } label: { Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 17, weight: .light)).foregroundStyle(PS.ink2).frame(width: 44, height: 44) }.buttonStyle(.press(0.9))
                    Button { keep() } label: { Image(systemName: saved.contains(line) ? "bookmark.fill" : "bookmark").font(.system(size: 17, weight: .light)).foregroundStyle(.white).frame(width: 44, height: 44) }.buttonStyle(.press(0.9))
                }
            }
            .padding(.vertical, 40).padding(.horizontal, 24).frame(maxWidth: .infinity).glassCard(cornerRadius: 28)
            if !saved.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Cap8(t: "收起来的")
                    ForEach(saved, id: \.self) { s in Text(s).font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true) }
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
            }
            Note8(t: "每天自动换一句。难过的时候来这里翻一翻。")
        }
        .onAppear {
            idx = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
            if LaunchArgs.has("-fpPerk") && savedRaw.isEmpty { savedRaw = Self.lines[4] + "\n" + Self.lines[10] }
            withAnimation(.easeInOut(duration: 3.5).repeatForever(autoreverses: true)) { glow = true }
        }
    }

    private func keep() {
        var s = saved
        if let i = s.firstIndex(of: line) { s.remove(at: i) } else { s.insert(line, at: 0) }
        withAnimation { savedRaw = s.joined(separator: "\n") }; Tap8.go()
    }
}

// MARK: ENTP 换样子的周报

struct WeekFormatView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var st: (Int, Double, Double, Int, String)?   // 吃够天数, 平均蛋白, 花的钱, 记了几顿, 吃得最多的
    @State private var fmt = weekIndex8(4)
    private let names = ["新闻头条", "游戏战报", "天气预报", "朋友圈"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let st {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("这周的样子：\(names[fmt])").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink2)
                        Spacer()
                    }
                    Text(text(st)).font(.system(size: fmt == 1 ? 15 : 18, weight: fmt == 1 ? .regular : .light, design: fmt == 1 ? .monospaced : .default))
                        .foregroundStyle(.white).lineSpacing(6).fixedSize(horizontal: false, vertical: true)
                        .id(fmt).transition(.opacity.combined(with: .scale(scale: 0.98)))
                }
                .padding(20).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 26)
                HStack(spacing: 8) { ForEach(names.indices, id: \.self) { i in Chip8(t: names[i], on: fmt == i) { withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { fmt = i } } } }
                ShareLink(item: text(st)) {
                    Text("发出去").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(PS.done))
                }.buttonStyle(.press(0.97))
                Note8(t: "每周自动换一种写法，数字都是最近 7 天真实记的。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(7) else { return }
            var ok = 0, meals = 0; var p: Double = 0, cash: Double = 0; var cnt: [String: Int] = [:]
            var logged = 0
            for d in hs.days {
                let dp = d.items.reduce(0) { $0 + $1.p }
                if dp >= h.T.protein * 0.95 { ok += 1 }
                if !d.items.isEmpty { logged += 1; p += dp }
                cash += d.items.reduce(0) { $0 + $1.cash }
                meals += Set(d.items.map(\.slot)).count
                for it in d.items { cnt[clean8(it.n), default: 0] += 1 }
            }
            let top = cnt.max { $0.value < $1.value }?.key ?? "米饭"
            st = (ok, logged > 0 ? p / Double(logged) : 0, cash, meals, top)
        }
    }

    private func text(_ s: (Int, Double, Double, Int, String)) -> String {
        switch fmt {
        case 0: return "【本周快讯】本人 7 天里 \(s.0) 天蛋白达标，日均 \(Fmt.n(s.1)) 克。消息人士称，「\(s.4)」出场次数最多，疑似本周最佳配角。全周饭钱 ¥\(Fmt.n(s.2))。"
        case 1: return "WEEK CLEAR\n达标  \(s.0)/7\n日均  \(Fmt.n(s.1)) g\n连击  \(s.3) 顿\n消耗  ¥\(Fmt.n(s.2))\nMVP   \(s.4)"
        case 2: return "本周饭票天气：\(s.0 >= 5 ? "晴" : s.0 >= 3 ? "多云转晴" : "阴，有小雨")。蛋白气温日均 \(Fmt.n(s.1)) 度，\(s.3) 顿好饭持续输入，钱包风力 ¥\(Fmt.n(s.2)) 级。下周预计继续好转。"
        default: return "这周认真吃了 \(s.3) 顿饭，\(s.0) 天蛋白吃够 ，最常吃的是\(s.4)，花了 ¥\(Fmt.n(s.2))。下周继续～"
        }
    }
}

// MARK: ENFP 每天不一样

struct DailyNewView: View {
    @Environment(AppModel.self) private var model
    @State private var pick: Hist7.Food?
    @State private var alt: [Hist7.Food] = []
    @State private var flip = false
    @State private var loaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let f = pick {
                VStack(spacing: 14) {
                    Text("今天换换口味").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                    FoodIcon(id: f.id, size: 120)
                        .rotation3DEffect(.degrees(flip ? 0 : -180), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                        .shadow(color: .white.opacity(0.25), radius: 24)
                    Text(clean8(f.n)).font(.system(size: 30, weight: .thin)).foregroundStyle(.white)
                    HStack(spacing: 10) {
                        Text(f.u).foregroundStyle(PS.ink3)
                        Text("\(Fmt.one(f.p))g 蛋白").foregroundStyle(red8)
                        Text("¥\(Fmt.yuan(f.price))").foregroundStyle(blue8)
                    }
                    .font(.system(size: 13, weight: .medium))
                    Text("最近 2 周你都没吃过它。").font(.system(size: 14)).foregroundStyle(PS.ink2)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 26).glassCard(cornerRadius: 28)
                if !alt.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Cap8(t: "也很久没吃了")
                        ForEach(alt, id: \.id) { a in FoodRow13(id: a.id, n: a.n, sub: a.u, right: "\(Fmt.one(a.p))g", rc: red8) }
                    }
                    .padding(16).glassCard(cornerRadius: 22)
                }
                Note8(t: "每天按日期换一样，同一天打开几次都是同一个。只从你勾选过的食物里挑。")
            } else if loaded { Empty8(t: "最近两周什么都吃过了，厉害。") } else { Loading8() }
        }
        .task {
            if let hs = await model.hist7(14) {
                let eaten = Set(hs.days.flatMap { $0.items.map(\.id) })
                let fresh = hs.pool.filter { !eaten.contains($0.id) && $0.p >= 3 }.sorted { $0.id < $1.id }
                if !fresh.isEmpty {
                    let k = (Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0) % fresh.count
                    pick = fresh[k]
                    alt = Array((fresh[(k + 1)...] + fresh[..<k]).prefix(3))
                }
            }
            loaded = true
            withAnimation(.spring(response: 1.0, dampingFraction: 0.72).delay(0.2)) { flip = true }
        }
    }
}
