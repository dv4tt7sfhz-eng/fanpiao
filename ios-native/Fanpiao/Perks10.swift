import SwiftUI
import UserNotifications

// MARK: - 6.14 每型专属功能 · 第十批（每型再加 1 个；从「MBTI 方案」每型 30 项里挑、和前九批不重复，都只在手机上算）
//
// ISTJ 同期对比       ISFJ 天冷吃热的     ESTJ 季度总结       ESFJ 节日聚餐菜单
// ISTP 最省事做法     ISFP 慢慢吃         ESTP 练后黄金一小时 ESFP 夜市健康攻略
// INTJ 计划冲突检查   INFJ 理想的一天     ENTJ 进度预测       ENFJ 别把自己累着
// INTP 深夜学习餐     INFP 一句话随心记   ENTP 跨界菜谱       ENFP 每月新目标
// 共用的小零件在 Perks8.swift。

extension Perk {
    static let meta10: [Perk: PerkMeta6] = [
        .samePeriod: .init(owner: "ISTJ", name: "同期对比", sub: "这 7 天和上个月同样的 7 天比一比", icon: "arrow.left.and.right.square", glyph: "同"),
        .warmFood: .init(owner: "ISFJ", name: "天冷吃热的", sub: "降温的日子，热乎又有蛋白的几样", icon: "thermometer.snowflake", glyph: "温"),
        .quarter: .init(owner: "ESTJ", name: "季度总结", sub: "最近 3 个月每项指标是变好还是变差", icon: "chart.bar.xaxis.ascending", glyph: "Q"),
        .festival: .init(owner: "ESFJ", name: "节日聚餐菜单", sub: "下一个节日一起吃饭，好吃又不太油腻", icon: "fireworks", glyph: "节"),
        .lazyWay: .init(owner: "ISTP", name: "最省事做法", sub: "还差的蛋白，用最少几样现成的补齐", icon: "hand.point.up.left", glyph: "懒"),
        .slowEat: .init(owner: "ISFP", name: "慢慢吃", sub: "吃饭前一句提醒，跟着光慢慢吃完这一顿", icon: "tortoise", glyph: "慢"),
        .postWorkout: .init(owner: "ESTP", name: "练后黄金一小时", sub: "刚练完点一下，一小时内提醒你补蛋白", icon: "figure.strengthtraining.traditional", glyph: "练"),
        .nightMarket: .init(owner: "ESFP", name: "夜市健康攻略", sub: "逛夜市时哪些好吃又不太伤", icon: "moon.stars", glyph: "市"),
        .conflict: .init(owner: "INTJ", name: "计划冲突检查", sub: "今天的计划超预算、营养不够时提前标出来", icon: "exclamationmark.triangle", glyph: "查"),
        .idealDay: .init(owner: "INFJ", name: "理想的一天", sub: "写下你理想中一天怎么吃，放在这里提醒自己", icon: "sun.horizon", glyph: "理"),
        .forecast: .init(owner: "ENTJ", name: "进度预测", sub: "照最近的速度，这个月、今年能吃够多少天", icon: "chart.line.uptrend.xyaxis", glyph: "测"),
        .restToo: .init(owner: "ENFJ", name: "别把自己累着", sub: "一直在照顾别人的时候，也照顾一下自己", icon: "figure.mind.and.body", glyph: "歇"),
        .studyFood: .init(owner: "INTP", name: "深夜学习餐", sub: "熬夜学习时抗饿、不太影响睡觉的吃法", icon: "lamp.desk", glyph: "熬"),
        .oneLine: .init(owner: "INFP", name: "一句话随心记", sub: "今天吃饭时的一句心情，写下来就好", icon: "text.quote", glyph: "记"),
        .crossover: .init(owner: "ENTP", name: "跨界菜谱", sub: "把爱吃的东西改成高蛋白版", icon: "arrow.triangle.merge", glyph: "跨"),
        .monthGoal: .init(owner: "ENFP", name: "每月新目标", sub: "每个月换一个新目标，保持新鲜", icon: "calendar.badge.plus", glyph: "月"),
    ]
}

struct Perk10View: View {
    let perk: Perk
    let h: HomeVM
    var body: some View {
        switch perk {
        case .samePeriod: SamePeriodView(h: h)
        case .warmFood: ListPerk10(items: Lists10.warm, head: "降温了", line: "热乎的东西让人踏实。挑一样有蛋白的，比一碗泡面强。", note: "按大部分食堂和宿舍能做到的写的。")
        case .quarter: QuarterView(h: h)
        case .festival: FestivalView()
        case .lazyWay: LazyWayView(h: h)
        case .slowEat: SlowEatView()
        case .postWorkout: PostWorkoutView()
        case .nightMarket: ListPerk10(items: Lists10.market, head: "逛夜市", line: "好吃最重要。挑带蛋白的、烤的和煮的，炸的尝一口就好。", note: "夜市热量看分量，几个人分着吃最好。")
        case .conflict: ConflictView(h: h)
        case .idealDay: IdealDayView()
        case .forecast: ForecastView(h: h)
        case .restToo: RestTooView()
        case .studyFood: ListPerk10(items: Lists10.study, head: "还要熬一会儿", line: "饿着学不进去，吃太饱又犯困。挑一样有蛋白、不太甜的，别喝太多咖啡。", note: "睡前 3 小时内少喝咖啡和浓茶。能早点睡，比吃什么都重要。")
        case .oneLine: OneLineView(h: h)
        case .crossover: ListPerk10(items: Lists10.cross, head: "跨界一下", line: "爱吃的东西不用戒，换个做法就能多吃到蛋白。", note: "宿舍没法开火的，可以照着思路去食堂、外卖里挑。")
        case .monthGoal: MonthGoalView()
        default: Perk11View(perk: perk, h: h)
        }
    }
}

private func p10(_ d: Hist7.Day) -> Double { d.items.reduce(0) { $0 + $1.p } }
private func c10(_ d: Hist7.Day) -> Double { d.items.reduce(0) { $0 + $1.cash } }

// MARK: 几页「清单」共用

enum Lists10 {
    typealias I = (n: String, how: String)
    static let warm: [I] = [("番茄鸡蛋面", "汤热、有蛋，食堂面档几乎都有"), ("豆腐煲 / 砂锅", "豆腐和汤一起，暖和又有蛋白"), ("热豆浆 + 包子", "早上冷的时候最快的一顿"), ("牛肉汤 / 羊肉汤", "肉吃掉，汤喝几口就好"), ("关东煮", "挑鸡蛋、豆腐、鱼丸、海带"), ("热牛奶", "睡前一杯，宿舍用热水烫一下")]
    static let market: [I] = [("烤鸡腿 / 烤鸡胸", "去皮吃，蛋白多"), ("铁板豆腐", "便宜，蛋白也不少"), ("烤玉米、烤红薯", "当主食，比炸的好"), ("烤鱿鱼", "蛋白高，酱少刷一点"), ("关东煮", "鸡蛋、豆腐、鱼丸"), ("炸串、臭豆腐", "想吃就尝几口，和朋友分着吃")]
    static let study: [I] = [("一盒纯牛奶", "有蛋白，温的更舒服"), ("无糖酸奶", "抗饿，不太甜"), ("一个茶叶蛋或卤蛋", "蛋白最简单的来源"), ("一小把坚果", "十几颗就够，别一袋吃完"), ("全麦面包一片", "饿得厉害时配牛奶"), ("香蕉", "比饼干、蛋糕更不容易犯困")]
    static let cross: [I] = [("健身版螺蛳粉", "粉少一点，加两个卤蛋和一份青菜"), ("高蛋白泡面", "面饼留一半，加鸡蛋、即食鸡胸和青菜，调料包放一半"), ("酸奶「冰淇淋」", "无糖酸奶冻两小时，加水果"), ("鸡胸肉卷饼", "饼皮夹鸡胸、生菜、少量酱"), ("豆腐「布丁」", "嫩豆腐淋一点蜂蜜，当甜品"), ("蛋白奶茶", "纯牛奶 + 红茶包 + 一点糖，代替奶精奶茶")]
}

struct ListPerk10: View {
    let items: [Lists10.I]
    let head: String
    let line: String
    let note: String
    @State private var show = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(head).font(.system(size: 30, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.3), radius: 14)
                Text(line).font(.system(size: 14.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { i, x in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)").font(.system(size: 20, weight: .thin, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 20)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(x.n).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                            Text(x.how).font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)
                    .opacity(show ? 1 : 0).offset(x: show ? 0 : 14)
                    .animation(.spring(response: 0.55, dampingFraction: 0.86).delay(Double(i) * 0.05), value: show)
                    if i < items.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4).frame(maxWidth: .infinity).glassCard(cornerRadius: 22)
            Note8(t: note)
        }
        .onAppear { show = true }
    }
}

// MARK: ISTJ 同期对比

struct SamePeriodView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct Side { var logged = 0; var ok = 0; var p = 0.0; var cash = 0.0 }
    @State private var now: Side?
    @State private var then = Side()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let now {
                HStack {
                    Text("上个月同期").frame(maxWidth: .infinity, alignment: .leading)
                    Text("这 7 天").frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(PS.ink3).padding(.horizontal, 4)
                row("记了几天", Double(then.logged), Double(now.logged), "天", .white)
                row("吃够蛋白", Double(then.ok), Double(now.ok), "天", red8)
                row("平均蛋白", then.logged > 0 ? then.p / Double(then.logged) : 0, now.logged > 0 ? now.p / Double(now.logged) : 0, "g", red8)
                row("饭钱", then.cash, now.cash, "元", blue8, lowerBetter: true)
                Note8(t: then.logged == 0 ? "上个月同一周还没有记录，下个月再来比就有意思了。" : "上个月同期 = 28 天前往前数 7 天。平均蛋白只算记了的天。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(35) else { now = Side(); return }
            let goal = max(1, h.T.protein) * 0.95
            func side(_ ds: ArraySlice<Hist7.Day>) -> Side {
                var s = Side()
                for d in ds where !d.items.isEmpty { s.logged += 1; s.p += p10(d); s.cash += c10(d); if p10(d) >= goal { s.ok += 1 } }
                return s
            }
            let n = hs.days.count
            now = side(hs.days[max(0, n - 7)..<n])
            then = side(hs.days[0..<min(n, 7)])
        }
    }

    private func row(_ name: String, _ a: Double, _ b: Double, _ u: String, _ c: Color, lowerBetter: Bool = false) -> some View {
        let better = lowerBetter ? b < a : b > a
        let same = abs(a - b) < 0.5
        return VStack(alignment: .leading, spacing: 8) {
            Text(name).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            HStack(alignment: .firstTextBaseline) {
                Text(Fmt.n(a)).font(.system(size: 26, weight: .thin, design: .rounded)).foregroundStyle(PS.ink2).monospacedDigit()
                Text(u).font(.system(size: 11)).foregroundStyle(PS.ink3)
                Spacer()
                Image(systemName: same ? "equal" : better ? "arrow.up.right" : "arrow.down.right").font(.system(size: 13, weight: .light)).foregroundStyle(same ? PS.ink3 : .white)
                Spacer()
                Text(Fmt.n(b)).font(.system(size: 34, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: c.opacity(0.5), radius: 12)
                Text(u).font(.system(size: 11)).foregroundStyle(PS.ink3)
            }
        }
        .padding(16).frame(maxWidth: .infinity).glassCard(cornerRadius: 20)
    }
}

// MARK: ESTJ 季度总结

struct QuarterView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    struct M: Identifiable { let key: String; var logged = 0; var ok = 0; var cash = 0.0; var id: String { key } }
    @State private var ms: [M]?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let ms, ms.count >= 1 {
                metric("记了几天", ms.map { Double($0.logged) }, "天", .white)
                metric("吃够蛋白", ms.map { Double($0.ok) }, "天", red8)
                metric("每天饭钱", ms.map { $0.logged > 0 ? $0.cash / Double($0.logged) : 0 }, "元", blue8, lowerBetter: true)
                Note8(t: "按自然月算，这个月还没过完。「每天饭钱」只算记了的天。")
            } else if ms != nil { Empty8(t: "还没有记录。") } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(92) else { ms = []; return }
            var by: [String: M] = [:], keys: [String] = []
            let goal = max(1, h.T.protein) * 0.95
            for d in hs.days {
                let k = String(d.d.prefix(7))
                if by[k] == nil { by[k] = M(key: k); keys.append(k) }
                guard !d.items.isEmpty else { continue }
                by[k]!.logged += 1; by[k]!.cash += c10(d); if p10(d) >= goal { by[k]!.ok += 1 }
            }
            ms = keys.suffix(3).compactMap { by[$0] }
        }
    }

    private func metric(_ n: String, _ v: [Double], _ u: String, _ c: Color, lowerBetter: Bool = false) -> some View {
        let top = max(1, v.max() ?? 1)
        let trend: String = {
            guard v.count >= 2, let a = v.first(where: { $0 > 0 }), let b = v.last else { return "还看不出" }
            if abs(b - a) < 0.5 { return "持平" }
            return (lowerBetter ? b < a : b > a) ? "变好" : "变差"
        }()
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) { Dot8(color: c, size: 5); Text(n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white) }
                Spacer()
                Text(trend).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(trend == "变差" ? orange8 : PS.ink2)
            }
            HStack(alignment: .bottom, spacing: 14) {
                ForEach(Array(v.enumerated()), id: \.offset) { i, x in
                    VStack(spacing: 6) {
                        Text(Fmt.n(x)).font(.system(size: i == v.count - 1 ? 24 : 16, weight: .thin, design: .rounded)).foregroundStyle(i == v.count - 1 ? .white : PS.ink2).monospacedDigit()
                        Capsule().fill(c.opacity(i == v.count - 1 ? 1 : 0.4)).frame(height: 3)
                            .frame(width: max(8, 80 * CGFloat(x / top)))
                            .shadow(color: c.opacity(i == v.count - 1 ? 0.8 : 0), radius: 4)
                        Text(monthName(i)).font(.system(size: 11)).foregroundStyle(PS.ink3)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func monthName(_ i: Int) -> String {
        guard let ms, i < ms.count else { return "" }
        return "\(Int(ms[i].key.suffix(2)) ?? 0) 月"
    }
}

// MARK: ESFJ 节日聚餐菜单

struct FestivalView: View {
    struct F: Hashable { let n: String; let m: Int; let d: Int; let picks: [String]; let tip: String }
    static let all: [F] = [
        .init(n: "元旦", m: 1, d: 1, picks: ["火锅：多下肉片、豆腐、菌菇", "清汤锅底和辣锅一半一半", "蘸料少放香油，多放醋和蒜"], tip: "火锅里的蔬菜和豆腐多下，肉别全是丸子。"),
        .init(n: "元宵节", m: 2, d: 12, picks: ["汤圆吃 3–4 个就好", "配一碗热豆浆或者蛋花汤", "芝麻、花生馅比巧克力馅好一点"], tip: "汤圆热量集中在馅和糯米，和朋友分着尝几种口味。"),
        .init(n: "端午", m: 6, d: 19, picks: ["粽子一个就够，选肉粽或蛋黄粽", "配一份青菜", "绿豆汤少糖"], tip: "两个人分一个大粽子，多尝一种口味。"),
        .init(n: "中秋", m: 9, d: 25, picks: ["月饼切成四块和室友分", "配一壶茶", "晚饭清蒸鱼、白切鸡"], tip: "一个月饼差不多一碗半米饭的热量，切开分着吃最好。"),
        .init(n: "冬至", m: 12, d: 22, picks: ["饺子选肉馅、虾仁馅", "配一碗饺子汤或豆浆", "蘸醋代替蘸酱油"], tip: "饺子 15 个左右就挺饱了，多配一盘凉拌菜。"),
        .init(n: "生日聚餐", m: 0, d: 0, picks: ["蛋糕切小块，挑水果多的", "主菜挑烤肉、蒸鱼", "饮料换成气泡水或者无糖茶"], tip: "开心最重要，第二天吃清淡一点就好。"),
    ]
    @State private var sel = 0

    var body: some View {
        let list = Self.ordered
        let f = list[min(sel, list.count - 1)]
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { ForEach(Array(list.enumerated()), id: \.offset) { i, x in Chip8(t: x.n, on: i == sel) { withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { sel = i } } } }
                    .padding(.trailing, 24)
            }
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(f.n).font(.system(size: 34, weight: .thin)).foregroundStyle(.white).shadow(color: .white.opacity(0.3), radius: 14)
                    Spacer()
                    if let dd = Self.daysTo(f) { Text(dd == 0 ? "就是今天" : "还有 \(dd) 天").font(.system(size: 13)).foregroundStyle(PS.ink2) }
                }
                ForEach(f.picks, id: \.self) { p in
                    HStack(alignment: .top, spacing: 10) { Dot8(color: .white.opacity(0.8), size: 5).padding(.top, 7); Text(p).font(.system(size: 15.5)).foregroundStyle(.white) }
                }
                Text(f.tip).font(.system(size: 13.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                ShareLink(item: "\(f.n)一起吃饭吧！\n" + f.picks.map { "· \($0)" }.joined(separator: "\n") + "\n（来自饭票）") {
                    Label("发到群里", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: 44).background(Capsule().fill(PS.done))
                }
            }
            .id(sel).transition(.opacity)
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            Note8(t: "农历节日的日期按 2026–2027 年大约的公历日子算。")
        }
    }

    /// 按离今天最近排（生日聚餐放最后）
    static var ordered: [F] {
        let fs = all.filter { $0.m > 0 }.sorted { (daysTo($0) ?? 999) < (daysTo($1) ?? 999) }
        return fs + all.filter { $0.m == 0 }
    }

    static func daysTo(_ f: F) -> Int? {
        guard f.m > 0 else { return nil }
        let c = Calendar.current, now = c.startOfDay(for: Date())
        let y = c.component(.year, from: now)
        for yy in [y, y + 1] {
            if let d = c.date(from: DateComponents(year: yy, month: f.m, day: f.d)), d >= now { return c.dateComponents([.day], from: now, to: d).day }
        }
        return nil
    }
}

// MARK: ISTP 最省事做法

struct LazyWayView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var plan: [(Hist7.Food, Int)]?

    var body: some View {
        let need = max(0, h.T.protein - h.eaten.p)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Num8(text: Fmt.n(need), unit: "g 还差", glow: red8)
                Spacer()
                if let plan { Text("\(plan.reduce(0) { $0 + $1.1 }) 样就够").font(.system(size: 14)).foregroundStyle(PS.ink2) }
            }
            .padding(16).glassCard(cornerRadius: 22)
            if let plan {
                if need < 1 { Empty8(t: "今天的蛋白已经够了，什么都不用补。") }
                else if plan.isEmpty { Empty8(t: "食物库里没有现成的高蛋白东西。") }
                else {
                    VStack(spacing: 0) {
                        ForEach(Array(plan.enumerated()), id: \.offset) { i, x in
                            HStack(spacing: 12) {
                                Text("× \(x.1)").font(.system(size: 22, weight: .thin, design: .rounded)).foregroundStyle(.white).frame(width: 52, alignment: .leading)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(clean8(x.0.n)).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                                    Text("每\(x.0.u) \(Fmt.one(x.0.p)) g · 拆开就能吃").font(.system(size: 12)).foregroundStyle(PS.ink3)
                                }
                                Spacer()
                                Text("+\(Fmt.n(x.0.p * Double(x.1))) g").font(.system(size: 14, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                            }
                            .padding(.vertical, 11)
                            if i < plan.count - 1 { Divider().overlay(Color.white.opacity(0.06)) }
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4).glassCard(cornerRadius: 22)
                    let got = plan.reduce(0) { $0 + $1.0.p * Double($1.1) }, cash = plan.reduce(0) { $0 + $1.0.price * Double($1.1) }
                    HStack(spacing: 16) {
                        HStack(spacing: 5) { Dot8(color: red8, size: 5); Text("补到 \(Fmt.n(got)) g").font(.system(size: 13)).foregroundStyle(PS.ink2) }
                        HStack(spacing: 5) { Dot8(color: blue8, size: 5); Text("约 ¥\(Fmt.one(cash))").font(.system(size: 13)).foregroundStyle(PS.ink2) }
                    }
                }
            } else { Loading8() }
            Note8(t: "只用不用开火的东西，每样最多 2 份，挑「一份蛋白最多」的先用，所以样数最少。")
        }
        .task {
            guard let hs = await model.hist7(1) else { plan = []; return }
            let need = max(0, h.T.protein - h.eaten.p)
            let ready = hs.pool.filter { ($0.ck ?? 2) == 0 && $0.p >= 5 && !$0.id.hasPrefix("c_") && !$0.id.hasPrefix("o_") }.sorted { $0.p > $1.p }
            var left = need, out: [(Hist7.Food, Int)] = []
            for f in ready where left > 0 {
                let k = min(2, Int((left / f.p).rounded(.up)))
                out.append((f, k)); left -= f.p * Double(k)
            }
            plan = out
        }
    }
}

// MARK: ISFP 慢慢吃

struct SlowEatView: View {
    @State private var start: Date?
    @State private var mins = 15
    static let cues = ["先看一眼这顿饭，闻一闻", "第一口慢一点，嚼一嚼", "放下筷子，喝一口汤", "吃到一半停一下，问问自己饱了几分", "七八分饱就可以停了"]

    var body: some View {
        VStack(spacing: 18) {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: start == nil)) { ctx in
                let el = start.map { ctx.date.timeIntervalSince($0) } ?? 0
                let total = Double(mins * 60)
                let breathe = 0.5 + 0.5 * sin(el / 4 * .pi)
                let cue = Self.cues[min(Self.cues.count - 1, Int(el / max(1, total) * Double(Self.cues.count)))]
                VStack(spacing: 22) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.07), lineWidth: 2)
                        Circle().trim(from: 0, to: CGFloat(min(1, el / total)))
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90))
                            .shadow(color: .white.opacity(0.7), radius: 5)
                        Circle().fill(RadialGradient(colors: [.white.opacity(0.55), .white.opacity(0)], center: .center, startRadius: 2, endRadius: 80))
                            .scaleEffect(0.55 + 0.25 * (start == nil ? 0.5 : breathe))
                        VStack(spacing: 4) {
                            Text(start == nil ? "\(mins)" : "\(max(0, Int(total - el)) / 60):\(String(format: "%02d", max(0, Int(total - el)) % 60))")
                                .font(.system(size: 40, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                            Text(start == nil ? "分钟" : "慢慢来").font(.system(size: 12)).foregroundStyle(PS.ink3)
                        }
                    }
                    .frame(width: 220, height: 220)
                    Text(start == nil ? "慢慢吃，好好享受这一顿。" : cue).font(.system(size: 18, weight: .light)).foregroundStyle(.white)
                        .multilineTextAlignment(.center).frame(height: 50).animation(.easeInOut(duration: 0.6), value: cue)
                }
            }
            if start == nil {
                HStack(spacing: 8) { ForEach([10, 15, 20], id: \.self) { m in Chip8(t: "\(m) 分钟", on: mins == m) { mins = m } } }
                Btn8(t: "开始吃") { withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { start = Date() } }
            } else {
                Btn8(t: "吃完了", primary: false) { withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { start = nil } }
            }
            Note8(t: "大脑感觉到饱要 15–20 分钟。吃慢一点，同样的饭更容易饱。")
        }
        .padding(.top, 6)
        .task { if LaunchArgs.has("-fpPerk") { start = Date().addingTimeInterval(-200) } }
    }
}

// MARK: ESTP 练后黄金一小时

struct PostWorkoutView: View {
    @AppStorage("fp.p8.workoutAt") private var at: Double = 0
    @Environment(AppModel.self) private var model
    @State private var picks: [Hist7.Food] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let el = at > 0 ? ctx.date.timeIntervalSince1970 - at : -1
                let active = el >= 0 && el < 3600
                VStack(spacing: 16) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.07), lineWidth: 3)
                        Circle().trim(from: 0, to: active ? CGFloat(1 - el / 3600) : 0)
                            .stroke(red8, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                            .shadow(color: red8.opacity(0.8), radius: 6)
                        VStack(spacing: 2) {
                            Text(active ? "\(Int(3600 - el) / 60)" : "60").font(.system(size: 46, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                            Text(active ? "分钟内补一顿" : "分钟").font(.system(size: 12)).foregroundStyle(PS.ink3)
                        }
                    }
                    .frame(width: 180, height: 180)
                    if active {
                        Btn8(t: "补好了", primary: false) { at = 0 }
                    } else {
                        Btn8(t: "我刚练完") { at = Date().timeIntervalSince1970; remind() }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(18).glassCard(cornerRadius: 24)
            if !picks.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Cap8(t: "练后最方便的").padding(.bottom, 4)
                    ForEach(picks, id: \.id) { f in
                        HStack {
                            Text(clean8(f.n)).font(.system(size: 15)).foregroundStyle(.white)
                            Spacer()
                            HStack(spacing: 4) { Dot8(color: red8, size: 4); Text("\(Fmt.one(f.p)) g").font(.system(size: 13, design: .rounded)).foregroundStyle(.white).monospacedDigit() }
                        }
                        .padding(.vertical, 9)
                    }
                }
                .padding(16).glassCard(cornerRadius: 22)
            }
            Note8(t: "练完 1–2 小时内吃一顿有蛋白、有主食的饭就好，不用卡分钟。按「我刚练完」会在 45 分钟后提醒一次。")
        }
        .task {
            if LaunchArgs.has("-fpPerk") && at == 0 { at = Date().timeIntervalSince1970 - 900 }
            guard let hs = await model.hist7(1) else { return }
            picks = Array(hs.pool.filter { ($0.ck ?? 2) == 0 && $0.p >= 6 && !$0.id.hasPrefix("c_") && !$0.id.hasPrefix("o_") }.sorted { $0.p > $1.p }.prefix(4))
        }
    }

    private func remind() {
        let c = UNMutableNotificationContent()
        c.title = "练完快一小时了"; c.body = "补一顿有蛋白的吧：一盒奶、一个蛋，或者去食堂。"
        let r = UNNotificationRequest(identifier: "fp.workout", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 45 * 60, repeats: false))
        UNUserNotificationCenter.current().add(r)
    }
}

// MARK: INTJ 计划冲突检查

struct ConflictView: View {
    let h: HomeVM
    struct Check: Identifiable { let id: String; let ok: Bool; let text: String }

    var body: some View {
        let cs = checks
        let bad = cs.filter { !$0.ok }.count
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Num8(text: "\(bad)", unit: bad == 0 ? "处冲突 · 计划没问题" : "处冲突", glow: bad == 0 ? .white : orange8)
                Spacer()
            }
            .padding(16).glassCard(cornerRadius: 22)
            VStack(spacing: 0) {
                ForEach(cs) { c in
                    HStack(alignment: .top, spacing: 12) {
                        if c.ok { Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(PS.done).frame(width: 16).padding(.top, 3) }
                        else { Dot8(color: orange8, size: 7).frame(width: 16).padding(.top, 6) }
                        Text(c.text).font(.system(size: 14.5)).foregroundStyle(c.ok ? PS.ink2 : .white).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 11)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4).frame(maxWidth: .infinity).glassCard(cornerRadius: 22)
            Note8(t: "按今天排好的计划（吃完全部）检查。改计划后再打开就会重新算。")
        }
    }

    private var checks: [Check] {
        let p = h.planned, T = h.T
        var out: [Check] = []
        let can = h.money?.can ?? h.budget
        out.append(.init(id: "cash", ok: p.cost <= can + 0.5, text: p.cost <= can + 0.5 ? "钱：计划 ¥\(Fmt.yuan(p.cost))，在今天能花的 ¥\(Fmt.n(can)) 以内" : "钱：计划 ¥\(Fmt.yuan(p.cost))，比今天能花的多 ¥\(Fmt.yuan(p.cost - can))"))
        out.append(.init(id: "p", ok: p.p >= T.protein * 0.95, text: p.p >= T.protein * 0.95 ? "蛋白：计划 \(Fmt.n(p.p)) g，够了" : "蛋白：计划 \(Fmt.n(p.p)) g，比目标少 \(Fmt.n(T.protein - p.p)) g"))
        let kOk = abs(p.kcal - T.kcal) <= T.kcal * 0.1
        out.append(.init(id: "k", ok: kOk, text: kOk ? "热量：计划 \(Fmt.n(p.kcal)) 千卡，和目标差不多" : "热量：计划 \(Fmt.n(p.kcal)) 千卡，目标 \(Fmt.n(T.kcal))，差得有点多"))
        out.append(.init(id: "na", ok: p.na <= T.naMax, text: p.na <= T.naMax ? "钠：在上限以内" : "钠：计划 \(Fmt.n(p.na)) mg，超过上限 \(Fmt.n(T.naMax))"))
        out.append(.init(id: "fb", ok: p.fb >= T.fbMin * 0.8, text: p.fb >= T.fbMin * 0.8 ? "纤维：差不多够" : "纤维：计划 \(Fmt.n(p.fb)) g，加一份蔬菜或水果"))
        for (i, s) in h.issues.prefix(3).enumerated() { out.append(.init(id: "i\(i)", ok: false, text: s)) }
        return out
    }
}

// MARK: INFJ 理想的一天

struct IdealDayView: View {
    @AppStorage("fp.p8.idealDay") private var raw = ""
    @State private var vals = ["", "", "", ""]
    @State private var edit = false
    static let slots = [("早餐", "sunrise"), ("午餐", "sun.max"), ("加餐", "cup.and.saucer"), ("晚餐", "moon")]
    static let ph = ["比如：燕麦牛奶，慢慢吃完再出门", "比如：和朋友去食堂，一荤两素", "比如：一个苹果，晒十分钟太阳", "比如：清淡一点，九点前吃完"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    HStack(alignment: .top, spacing: 14) {
                        VStack(spacing: 0) {
                            Image(systemName: Self.slots[i].1).font(.system(size: 14, weight: .light)).foregroundStyle(.white).frame(width: 30, height: 30)
                                .background(Circle().fill(Color.white.opacity(0.07)))
                            if i < 3 { Rectangle().fill(Color.white.opacity(0.12)).frame(width: 0.6).frame(maxHeight: .infinity) }
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text(Self.slots[i].0).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                            if edit { Field8(ph: Self.ph[i], text: $vals[i]) }
                            else {
                                Text(vals[i].isEmpty ? Self.ph[i] : vals[i]).font(.system(size: 15.5)).foregroundStyle(vals[i].isEmpty ? PS.ink3 : .white).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.bottom, 16)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(16).frame(maxWidth: .infinity).glassCard(cornerRadius: 22)
            Btn8(t: edit ? "存好" : "写我的理想一天", primary: edit) {
                if edit { raw = vals.joined(separator: "\u{1F}") }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { edit.toggle() }
            }
            Note8(t: "不用每天做到。累的时候回来看一眼，记得自己想怎么照顾自己。")
        }
        .onAppear {
            let p = raw.components(separatedBy: "\u{1F}")
            if p.count == 4 { vals = p }
            else if LaunchArgs.has("-fpPerk") { vals = ["燕麦牛奶，慢慢吃完再出门", "和朋友去二食堂，一荤两素", "", "清淡一点，九点前吃完"] }
        }
    }
}

// MARK: ENTJ 进度预测

struct ForecastView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var rate: Double?
    @State private var monthOk = 0
    @State private var yearOk = 0
    @State private var monthLeft = 0
    @State private var yearLeft = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let rate {
                VStack(alignment: .leading, spacing: 8) {
                    Cap8(t: "最近 14 天的速度")
                    Num8(text: "\(Int((rate * 100).rounded()))", unit: "% 的天吃够蛋白", glow: red8)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
                card("这个月", monthOk, monthLeft)
                card("今年", yearOk, yearLeft)
                Note8(t: "预测 = 已经吃够的天 + 剩下的天 × 最近 14 天吃够的比例。只是照现在的速度估，明天多吃一个蛋，线就会往上走。")
            } else { Loading8() }
        }
        .task {
            guard let hs = await model.hist7(366) else { rate = 0; return }
            let goal = max(1, h.T.protein) * 0.95
            let today = hs.days.last?.d ?? h.date
            let recent = hs.days.suffix(14)
            rate = Double(recent.filter { p10($0) >= goal }.count) / Double(max(1, recent.count))
            monthOk = hs.days.filter { $0.d.hasPrefix(String(today.prefix(7))) && p10($0) >= goal }.count
            yearOk = hs.days.filter { $0.d.hasPrefix(String(today.prefix(4))) && p10($0) >= goal }.count
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            let d = f.date(from: today) ?? Date(), c = Calendar.current
            let dim = c.range(of: .day, in: .month, for: d)?.count ?? 30, dom = c.component(.day, from: d)
            monthLeft = dim - dom
            let doy = c.ordinality(of: .day, in: .year, for: d) ?? 1, diy = c.range(of: .day, in: .year, for: d)?.count ?? 365
            yearLeft = diy - doy
        }
    }

    private func card(_ n: String, _ ok: Int, _ left: Int) -> some View {
        let pred = ok + Int((Double(left) * (rate ?? 0)).rounded())
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(n).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                Spacer()
                Text("预计").font(.system(size: 12)).foregroundStyle(PS.ink3)
                Text("\(pred)").font(.system(size: 34, weight: .thin, design: .rounded)).foregroundStyle(.white).monospacedDigit().shadow(color: red8.opacity(0.5), radius: 12)
                Text("天").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            GeometryReader { g in
                let total = Double(max(1, pred + (left - Int((Double(left) * (rate ?? 0)).rounded())) + 0))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.07))
                    Capsule().fill(red8.opacity(0.35)).frame(width: g.size.width * CGFloat(Double(pred) / max(total, Double(pred))))
                    Capsule().fill(red8).frame(width: g.size.width * CGFloat(Double(ok) / max(total, Double(pred)))).shadow(color: red8.opacity(0.7), radius: 4)
                }
            }
            .frame(height: 4)
            Text("已经吃够 \(ok) 天，还剩 \(left) 天").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
        }
        .padding(16).glassCard(cornerRadius: 22)
    }
}

// MARK: ENFJ 别把自己累着

struct RestTooView: View {
    struct Rec: Codable { var day = ""; var done: [Int] = [] }
    private let box = Box8<Rec>(key: "fp.p8.restToo", empty: Rec())
    static let items = ["今天这顿，选我自己想吃的", "吃饭时手机放一边，不回消息", "帮别人带饭前，先给自己留一份", "今天对一个请求说「下次吧」", "晚上留半小时只给自己"]
    @State private var rec = Rec()

    private var today: String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("你一直在照顾大家。").font(.system(size: 24, weight: .light)).foregroundStyle(.white)
                Text("今天也照顾一下自己。下面挑一两件做到就好。").font(.system(size: 14.5)).foregroundStyle(PS.ink2)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            VStack(spacing: 0) {
                ForEach(0..<Self.items.count, id: \.self) { i in
                    let on = rec.done.contains(i)
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { if on { rec.done.removeAll { $0 == i } } else { rec.done.append(i) } }
                        rec.day = today; box.save(rec); Tap8.go()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 20, weight: .light)).foregroundStyle(on ? PS.done : PS.ink3)
                                .shadow(color: on ? .white.opacity(0.6) : .clear, radius: 6)
                            Text(Self.items[i]).font(.system(size: 15)).foregroundStyle(.white)
                            Spacer()
                        }
                        .padding(.vertical, 11).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4).frame(maxWidth: .infinity).glassCard(cornerRadius: 22)
            Text(rec.done.isEmpty ? "一件都没做也没关系，看到这里就算想到自己了。" : "今天为自己做了 \(rec.done.count) 件事。").font(.system(size: 13)).foregroundStyle(PS.ink2)
        }
        .onAppear {
            var r = box.load()
            if r.day != today { r = Rec(day: today, done: []) }
            if LaunchArgs.has("-fpPerk") && r.done.isEmpty { r.done = [0] }
            rec = r
        }
    }
}

// MARK: INFP 一句话随心记

struct OneLineView: View {
    let h: HomeVM
    struct Line: Codable, Hashable { var d: String; var t: String }
    private let box = Box8<[Line]>(key: "fp.p8.oneLine", empty: [])
    @State private var lines: [Line] = []
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Cap8(t: "今天吃饭时，想说的一句")
                Field8(ph: "比如：食堂二楼的牛肉面，汤很暖", text: $draft)
                HStack {
                    Spacer()
                    Button {
                        let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else { return }
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { lines.insert(.init(d: h.date, t: t), at: 0) }
                        box.save(lines); draft = ""; Tap8.go()
                    } label: {
                        Text("记下").font(.system(size: 14, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 20).frame(height: 36).background(Capsule().fill(PS.done))
                    }
                    .buttonStyle(.press(0.95))
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lines.prefix(12), id: \.self) { l in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(md8(l.d)).font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3).frame(width: 38, alignment: .leading)
                            Text(l.t).font(.system(size: 15, weight: .light)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                    }
                }
                .padding(16).frame(maxWidth: .infinity).glassCard(cornerRadius: 22)
            }
            Note8(t: "不记吃了多少，只记那一刻。只存在这台手机上。")
        }
        .onAppear {
            lines = box.load()
            if LaunchArgs.has("-fpPerk") && lines.isEmpty {
                lines = [.init(d: h.date, t: "下雨天的番茄蛋花汤，喝完整个人都暖了"), .init(d: "2026-11-25", t: "和室友在食堂坐到很晚，聊了好多"), .init(d: "2026-11-23", t: "第一次自己煮鸡蛋，没煮破")]
            }
        }
    }
}

// MARK: ENFP 每月新目标

struct MonthGoalView: View {
    struct Rec: Codable { var month = ""; var goal = -1; var days: [Int] = [] }
    private let box = Box8<Rec>(key: "fp.p8.monthGoal", empty: Rec())
    static let goals = ["每天都吃早餐", "每天一份水果", "每周试一样新菜", "晚上九点后不吃零食", "每天喝够水", "每顿都有一样蛋白", "一周吃三次鱼或豆腐", "每天走路去食堂"]
    @State private var rec = Rec()

    private var month: String { let f = DateFormatter(); f.dateFormat = "yyyy-MM"; return f.string(from: Date()) }
    private var dom: Int { Calendar.current.component(.day, from: Date()) }
    private var dim: Int { Calendar.current.range(of: .day, in: .month, for: Date())?.count ?? 30 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if rec.goal < 0 {
                VStack(alignment: .leading, spacing: 12) {
                    Text("这个月，试一件新的事？").font(.system(size: 22, weight: .light)).foregroundStyle(.white)
                    FlowLayout8(spacing: 8) {
                        ForEach(0..<Self.goals.count, id: \.self) { i in Chip8(t: Self.goals[i], on: false) { withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) { rec.goal = i; rec.month = month }; box.save(rec) } }
                    }
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 24)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Cap8(t: "\(Int(month.suffix(2)) ?? 0) 月的目标")
                        Spacer()
                        Button("换一个") { withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { rec.goal = -1; rec.days = [] }; box.save(rec) }
                            .font(.system(size: 13)).foregroundStyle(PS.ink2)
                    }
                    Text(Self.goals[rec.goal]).font(.system(size: 28, weight: .light)).foregroundStyle(.white).shadow(color: .white.opacity(0.3), radius: 14)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                        ForEach(1...dim, id: \.self) { d in
                            let on = rec.days.contains(d)
                            Button {
                                guard d <= dom else { return }
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { if on { rec.days.removeAll { $0 == d } } else { rec.days.append(d) } }
                                box.save(rec); Tap8.go()
                            } label: {
                                Text("\(d)").font(.system(size: 12, weight: on ? .semibold : .regular, design: .rounded))
                                    .foregroundStyle(on ? .black : d <= dom ? .white : PS.ink3)
                                    .frame(maxWidth: .infinity).frame(height: 32)
                                    .background(Circle().fill(on ? Color.white : Color.white.opacity(d == dom ? 0.12 : 0.04)))
                                    .shadow(color: on ? .white.opacity(0.6) : .clear, radius: 5)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("做到了 \(rec.days.count) 天").font(.system(size: 13)).foregroundStyle(PS.ink2)
                }
                .padding(18).glassCard(cornerRadius: 24)
            }
            Note8(t: "每个月 1 号可以换一个新目标。不用每天做到，点亮几天算几天。")
        }
        .onAppear {
            var r = box.load()
            if r.month != month { r = Rec(month: month, goal: -1, days: []) }
            if LaunchArgs.has("-fpPerk") && r.goal < 0 { r.goal = 1; r.days = Array(stride(from: 1, through: max(1, Calendar.current.component(.day, from: Date())), by: 2)) }
            rec = r
        }
    }
}
