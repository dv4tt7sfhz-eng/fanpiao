import SwiftUI

// 4.5「此刻」：场景页共用的东西——文字、天空、顶栏、卡片、按钮、小胶囊。

let scRed = hx(0xe5404a)
let scRedGrad = LinearGradient(colors: [hx(0xff5a64), hx(0xb3262f)], startPoint: .top, endPoint: .bottom)

// MARK: - 文字

extension L {
    static let tabNow = "此刻"
    static let gateSkip = "先跳过"
    static let tabDay = "今天"
    static let scMenu = "换个场景"
    static let scMenuAuto = "按现在的钟点自动选"
    static let scSeeDay = "看今天全部"
    static let scSeeDaySub = "三餐整页、摄入明细、身体数据"
    static let scWeek = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
    static func scPart(_ h: Double) -> String {
        let x = h >= 24 ? h - 24 : h
        return x < 5 ? "凌晨" : x < 11 ? "早上" : x < 13.5 ? "中午" : x < 18 ? "下午" : "晚上"
    }
    static func scClock(_ h: Double) -> String {
        let x = h >= 24 ? h - 24 : h
        let hh = Int(x), mm = Int(((x - Double(hh)) * 60).rounded())
        return String(format: "%d:%02d", hh, min(mm, 59))
    }

    // 场景名字（换个场景的菜单里）
    static let scNames: [String: String] = [
        "plan": "规划今天", "early": "赶早八", "meal": "这顿吃什么", "fill": "补记一顿", "snack": "下午加餐",
        "feast": "饭局", "wrap": "晚上收尾", "night": "深夜饿了", "back": "欢迎回来", "payday": "发生活费", "away": "不在学校", "busy": "这周很忙"
    ]
    static let scIcons: [String: String] = [
        "plan": "sunrise.fill", "early": "figure.run", "meal": "fork.knife", "fill": "square.and.pencil", "snack": "cup.and.saucer.fill",
        "feast": "wineglass.fill", "wrap": "moon.haze.fill", "night": "moon.stars.fill", "back": "hand.wave.fill", "payday": "yensign.circle.fill",
        "away": "house.fill", "busy": "bolt.fill"
    ]

    // 钱
    static func scCan(_ v: Double) -> String { "今天能花 ¥\(Fmt.n(v))" }
    static func scMonthLeft(_ v: Double, _ days: Double) -> String { "这个月还剩 ¥\(Fmt.n(v)) · \(Fmt.n(days)) 天" }
    static func scDaily(_ v: Double) -> String { "每天饭钱 ¥\(Fmt.n(v))" }
    static let scSetMonth = "按月算"
    static let scMonthAsk = "一个月饭钱大概多少？"
    static let scMonthAskSub = "生活费按月发，按月算更准：花多了后面每天少一点，省了后面多一点"
    static let scMonthChips: [Double] = [600, 800, 1000, 1200]
    static let scMoneyState: [String: String] = ["fast": "这个月花得有点快", "tight": "月底了，钱有点紧", "spare": "这个月还有余钱"]

    // 规划今天
    static let scKickerPlan = "早上 · 规划今天"
    static let scPlanTitles: [String: String] = [
        "tight": "月底了，省着吃\n也能吃够", "fast": "前半个月花得快，\n这几天吃省一点", "spare": "这个月还有余钱，\n可以吃好一点"
    ]
    static let scPlanTitle = "早上好，\n今天怎么吃？"
    static let scPlanTitleLate = "今天怎么吃？"
    static let scPlanSub = "选一套，饭票把一整天排好。柜子里的东西已经买过，不再算钱。"
    static let scTrainAsk = "今天练吗？"
    static let scTrain: [(String, String)] = [("", "不练"), ("lift", "练力量"), ("run", "跑步")]
    static func scTierLine(_ p: Double, _ k: Double, _ n: Double) -> String {
        "蛋白 \(Fmt.n(p)) g · \(Fmt.k(k)) kcal" + (n > 0 ? " · 柜子里 \(Fmt.n(n)) 样" : "")
    }
    static let scTierBadge: [String: String] = ["save": "蛋白一样够", "even": "推荐", "treat": "点个外卖", "same": "不用想"]
    static let scTierLow = "蛋白差一点"
    static let scSame = "和昨天一样"
    static func scGo(_ cash: Double) -> String { "就这套 · ¥\(Fmt.yuan(cash))" }
    static let scTierNote = "价格按你柜子里有的、这个月还剩的钱算；选了以后随时能换。"
    static let scTierLoading = "正在按你的钱和柜子排三套……"
    static let scTierDone = "今天排好了，照着吃就行"
    static let scDiffTitle = "今天不一样"
    static let scDiffs: [(String, String)] = [("early", "赶早八"), ("feast", "晚上有饭局"), ("sick", "不舒服"), ("busy", "这周很忙"), ("away", "不在学校")]

    // 赶早八
    static let scEarlyTitle = "赶早八？\n拿了就走"
    static let scEarlySub = "早饭换成不用开火、能带着走的。其他的等下了课再说。"
    static let scEarlyGo = "带着走，吃了"
    static let scEarlyBack = "不赶了，还是选一下今天怎么吃"

    // 这顿吃什么
    static func scKickerMeal(_ slot: String) -> String { L.scPartOf(slot) + " · " + slotName(slot) }
    static func scPartOf(_ slot: String) -> String { ["b": "早上", "l": "中午", "d": "晚上", "s": "下午"][slot] ?? "" }
    static func scMealTitle(_ name: String) -> String { "\(name)吃什么？" }
    static func scMealUpcoming(_ name: String, _ h: Double) -> String { "下一顿是\(name)\n\(L.scClock(h)) 以后" }
    static func scMealSub(_ p: Double, _ can: Double) -> String {
        (p > 0 ? "今天还差蛋白 \(Fmt.n(p)) g" : "今天蛋白已经够了") + " · 还能花 ¥\(Fmt.n(max(0, can)))"
    }
    static let scWhere = "在哪吃"
    static let scModes: [(String, String)] = [("out", "食堂 / 外卖"), ("cold", "宿舍不开火"), ("cook", "自己做")]
    static let scPickThis = "就吃这个"
    static let scSkipPick = "已经吃了别的？直接记"
    static let scChosen = "这顿就吃这些"
    static let scAteIt = "吃完了 · 照这个记"
    static let scAteEarly = "提前吃了"
    static let scAteOther = "吃了别的"
    static let scChangeOpt = "换一个"
    static let scLaterTitle = "后面几顿"
    static func scOptTotal(_ cash: Double, _ p: Double, _ k: Double) -> String { "¥\(Fmt.yuan(cash)) · 蛋白 \(Fmt.n(p)) g · \(Fmt.k(k)) kcal" }
    static let scOptLoading = "正在给这一顿配几个选择……"
    static let scSickBanner = "今天不舒服：多吃热的、好消化的，今天不提超标。"

    // 补记
    static let scKickerFill = "补一下"
    static func scFillTitle(_ name: String) -> String { "\(name)吃了吗？" }
    static func scFillPlan(_ names: String) -> String { names.isEmpty ? "这一顿本来没排东西" : "原来排的是：\(names)" }
    static func scFillSteps(_ names: [String]) -> String { "先记" + names.joined(separator: "，再记") }
    static let scAsPlan = "照计划吃了"
    static let scAsPlanSub = "一下全记上，柜子里的自动扣掉"
    static let scOther = "吃了别的"
    static let scOtherSub = "不用一样样找，说个大概就行"
    static let scNone = "没吃"
    static let scNoneSub = "没关系，这一顿的量分给后面"
    static let scSize = "大概吃了多少"
    static let scSizes = ["吃得少", "正常一份", "吃得多"]
    static let scCost = "花了多少"
    static let scCostFree = "柜子里的"
    static let scCosts: [String: [Double]] = ["b": [3, 5, 8, 12], "l": [10, 13, 16, 20], "d": [10, 13, 16, 20], "s": [3, 6, 10, 15]]
    static let scWeigh = "食堂称重"
    static let scWeighSub = "刷了多少钱，饭票帮你算吃了多少肉"
    static let scWeighKinds: [(String, String)] = [("meat", "全是肉"), ("mix", "荤素一半"), ("veg", "全是素")]
    static let scRice = "米饭"
    static func scRiceN(_ n: Int) -> String { n == 0 ? "不要" : "\(n) 碗" }
    static func scWeighEst(_ g: Double, _ p: Double, _ k: Double) -> String { "约 \(Fmt.n(g)) 克 · 蛋白 \(Fmt.n(p)) g · \(Fmt.n(k)) kcal" }
    static let scSnap = "拍照识别"
    static let scLib = "从食物库选"
    static let scSave = "记下来"
    static let scLaterFixed = "记好了，后面几顿已经按你吃的调好"
    static let scSkipped = "没关系，这一顿的量分给后面了"

    // 下午加餐
    static let scKickerSnack = "下午 · 加餐"
    static let scSnackTitle = "饿了吗？"
    static let scSnackSub = "离晚饭还早，吃点抗饿的，晚上不容易乱吃。"
    static let scSnackPlanned = "排好的加餐"
    static let scFromStock = "柜子里有的"
    static let scTrainCard = "要去练？"
    static let scPreTrain = "练前 1 小时"
    static let scPostTrain = "练完 30 分钟内"
    static let scAddSnack = "放进加餐了，吃了点一下"
    static let scNoStock = "柜子里没东西了。去「排餐 → 我的柜子」记一下进货。"

    // 饭局
    static let scKickerFeast = "今天不一样 · 饭局"
    static func scFeastTitle(_ slot: String) -> String { slot == "l" ? "中午有饭局" : "今晚有饭局" }
    static let scFeastSub = "这顿不排。白天已经帮你少一点主食、多一点蛋白，放心去吃。"
    static let scFeastDay = "白天这样吃"
    static let scFeastAfter = "吃完了？说个大概"
    static let scFeastSizes = ["吃得不多", "正常", "吃得很多"]
    static let scFeastAA = "AA 了多少"
    static let scFeastAAs: [Double] = [30, 50, 80, 120]
    static let scFeastCancel = "饭局取消了"
    static let scFeastNoted = "记好了，后面帮你调轻一点"

    // 晚上收尾
    static let scKickerWrap = "晚上 · 收个尾"
    static let scWrapGood = "今天吃得刚刚好"
    static func scWrapShort(_ p: Double) -> String { "蛋白还差 \(Fmt.n(p)) g" }
    static let scWrapOver = "今天吃多了一点"
    static let scWrapLow = "今天吃得有点少"
    static let scWrapGoodSub = "蛋白够了，热量也在范围里。早点睡，明天接着来。"
    static let scWrapShortSub = "睡前补一点，不浪费今天的训练："
    static let scWrapOverSub = "没关系，一天说明不了什么。明天的饭已经帮你排轻一点。"
    static let scWrapLowSub = "吃太少第二天容易饿、容易乱吃。睡前可以补一点："
    static let scWrapMissing = "还没记的"
    static let scWrapBars = ["热量", "蛋白", "花费"]
    static func scWrapMoney(_ spent: Double, _ can: Double) -> String {
        let d = can - spent
        return "今天花了 ¥\(Fmt.yuan(spent)) · 能花 ¥\(Fmt.n(can))" + (d >= 0 ? " · 省下 ¥\(Fmt.yuan(d)) 留给这个月" : " · 多花了 ¥\(Fmt.yuan(-d))，后面每天少一点")
    }
    static let scWeekTitle = "这一周"
    static func scWeekLine(_ days: Double, _ cash: Double) -> String { "好好吃饭 \(Fmt.n(days)) 天 · 花了 ¥\(Fmt.n(cash))" }
    static let scRestock = "下周要补："
    static func scRestockItem(_ n: String, _ d: Double) -> String { "\(n)（还够 \(Fmt.n(d)) 天）" }
    static let scTomorrow = "明天"
    static let scTomorrowAsk: [(String, String)] = [("early", "早八"), ("lift", "要练"), ("feast", "有饭局")]
    static let scTomorrowPlan = "先把明天排好"
    static let scTomorrowGo = "明天就这么吃"
    static let scTomorrowOk = "明天排好了，晚安"
    static func scTomorrowLine(_ cash: Double, _ p: Double) -> String { "约 ¥\(Fmt.yuan(cash)) · 蛋白 \(Fmt.n(p)) g" }
    static let scQuickPlan = "照计划"
    static let scQuickOther = "别的"
    static let scQuickNone = "没吃"

    // 深夜
    static let scKickerNight = "深夜"
    static let scNightTitle = "饿了睡不着？"
    static let scNightSub = "吃点抗饿的，不白练。凌晨 4 点前吃的都记在今天。"
    static let scNightNoodle = "想吃泡面也行"
    static let scNightNoodleSub = "加一个蛋，多 6 g 蛋白，也更顶饱"
    static let scNightNoodleGo = "泡面加个蛋，吃了"
    static let scAte = "吃了"
    static func scLeft(_ n: Double, _ u: String) -> String { "柜子里还有 \(Fmt.n(n)) \(u)" }

    // 欢迎回来
    static let scKickerBack = "欢迎回来"
    static let scBackTitle = "好久不见，\n从现在开始"
    static func scBackSub(_ n: Double) -> String { "离开了 \(Fmt.n(n)) 天。前几天的不用补，饭票已经按今天重新排好了。" }
    static let scBackStock = "柜子里的还在吗？"
    static let scBackStockSub = "可能吃完了、也可能过期了，点一下更新"
    static let scStill = "还有"
    static let scGone = "没了"
    static let scBackGo = "从现在开始"

    // 发生活费
    static let scKickerPayday = "发生活费啦"
    static let scPaydayTitle = "这个月\n这样吃"
    static func scPaydaySub(_ m: Double, _ days: Double, _ avg: Double) -> String { "饭钱 ¥\(Fmt.n(m)) · \(Fmt.n(days)) 天 · 平均每天 ¥\(Fmt.n(avg))" }
    static let scBuyTitle = "先囤这些"
    static func scBuyQty(_ q: Double, _ u: String) -> String { "× \(Fmt.n(q)) \(u)" }
    static func scBuyTotal(_ v: Double) -> String { "一共约 ¥\(Fmt.n(v))" }
    static func scShip(_ d: Double) -> String { "快递一般 \(Fmt.n(d)) 天到，先买快吃完的" }
    static let scToStock = "去柜子里记进货"
    static let scPaydayGo = "就这么安排"
    static func scPerProtein(_ g: Double) -> String { "1 元 \(Fmt.one(g)) g 蛋白" }

    // 不在学校 / 很忙
    static let scKickerAway = "不在学校"
    static let scAwayTitle = "这几天\n先不打扰你"
    static let scAwaySub = "饭票不提醒、不算断。回来的时候点一下就好。"
    static let scAwayGo = "我回来了"
    static let scKickerBusy = "这周很忙"
    static let scBusyTitle = "照着吃就行"
    static let scBusySub = "白天不问你，晚上一起确认一次。"
    static let scBusyEnd = "这周不忙了"
    static let scBusyAte = "照这个吃了"
}

// MARK: - 天空（每个场景一种光）

struct SkySpec {
    let a: Color
    let b: Color
    let stars: Bool

    static func of(_ key: String) -> SkySpec {
        switch key {
        case "plan", "early", "meal-b": return SkySpec(a: hx(0xff8a4c), b: hx(0xffc27a), stars: false)
        case "meal-l": return SkySpec(a: hx(0xff5a4c), b: hx(0xffa05c), stars: false)
        case "meal-d", "feast": return SkySpec(a: hx(0xd0406a), b: hx(0xff7a5c), stars: false)
        case "snack", "meal-s": return SkySpec(a: hx(0xffa83c), b: hx(0xff6a5c), stars: false)
        case "fill": return SkySpec(a: hx(0xe5404a), b: hx(0xff8a6a), stars: false)
        case "wrap": return SkySpec(a: hx(0x9a4cff), b: hx(0xff4c7a), stars: true)
        case "night": return SkySpec(a: hx(0x3a5cff), b: hx(0x7a4cff), stars: true)
        case "back": return SkySpec(a: hx(0xff8ab0), b: hx(0xffc0a0), stars: false)
        case "payday": return SkySpec(a: hx(0xffb83c), b: hx(0xffe08a), stars: false)
        case "away": return SkySpec(a: hx(0x5a7aa8), b: hx(0x8a9ab8), stars: true)
        default: return SkySpec(a: hx(0x8a7a8a), b: hx(0xb08a8a), stars: false)
        }
    }
}

struct SceneSky: View {
    let key: String
    var body: some View {
        ZStack {
            hx(0x0c0a0b)
            ForEach([key], id: \.self) { k in
                SkyLayer(spec: SkySpec.of(k))
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.9), value: key)
        .ignoresSafeArea()
    }
}

private struct SkyLayer: View {
    let spec: SkySpec
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                RadialGradient(colors: [spec.a.opacity(0.62), spec.a.opacity(0.18), .clear], center: UnitPoint(x: 0.86, y: -0.04), startRadius: 0, endRadius: w * 1.15)
                    .scaleEffect(breathe ? 1.07 : 0.97, anchor: .topTrailing)
                RadialGradient(colors: [spec.b.opacity(0.32), .clear], center: UnitPoint(x: 0.02, y: 0.16), startRadius: 0, endRadius: w * 0.75)
                    .opacity(breathe ? 0.95 : 0.55)
                if spec.stars { StarField().opacity(breathe ? 0.95 : 0.55) }
                LinearGradient(colors: [.clear, hx(0x0c0a0b, 0.85), hx(0x0c0a0b)], startPoint: UnitPoint(x: 0.5, y: 0.28), endPoint: UnitPoint(x: 0.5, y: 0.78))
            }
        }
        .onAppear {
            guard !reduce else { return }
            withAnimation(.easeInOut(duration: 5.5).repeatForever(autoreverses: true)) { breathe = true }
        }
    }
}

/// 晚上和深夜的小星星（位置固定，不会每次都不一样）
private struct StarField: View {
    var body: some View {
        Canvas { ctx, size in
            var x: UInt64 = 0x9E3779B97F4A7C15
            func rnd() -> Double { x = x &* 6364136223846793005 &+ 1442695040888963407; return Double((x >> 33) % 10000) / 10000 }
            for _ in 0..<46 {
                let px = rnd() * size.width, py = rnd() * size.height * 0.42, r = 0.6 + rnd() * 1.3, a = 0.25 + rnd() * 0.6
                ctx.fill(Path(ellipseIn: CGRect(x: px, y: py, width: r * 2, height: r * 2)), with: .color(.white.opacity(a)))
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 顶栏和标题

struct SceneTopBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let h = model.hour
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                T(dateLine(), 13, .semibold, hx(0xd8cccc))
                T("\(L.scPart(h)) \(L.scClock(h))", 11.5, .regular, hx(0x9a8e90)).monospacedDigit()
            }
            Spacer(minLength: 0)
            GateSkip()
            SceneMenu()
        }
    }

    private func dateLine() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "M月d日"
        let d = AppModel.anchor
        let wd = Calendar(identifier: .gregorian).component(.weekday, from: d) - 1
        return f.string(from: d) + " " + L.scWeek[max(0, min(6, wd))]
    }
}

/// 换个场景：自己挑一套页面；「今天不一样」也在这里
struct SceneMenu: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Menu {
            Button { model.pickScene(nil) } label: { Label(L.scMenuAuto, systemImage: "clock.arrow.circlepath") }
            Section {
                item("plan")
                item("meal:" + Route.guessSlot(), key: "meal")
                item("fill:" + (model.now?.missing.first ?? Route.guessSlot()), key: "fill")
                item("snack")
                item("wrap")
                item("night")
            }
            Section(L.scDiffTitle) {
                Button { Task { await model.setFlag("early", .bool(true)); model.pickScene("early") } } label: { Label(L.scNames["early"] ?? "", systemImage: "figure.run") }
                Button { Task { await model.setFlag("feast", .str("d")) } } label: { Label(L.scDiffs[1].1, systemImage: "wineglass.fill") }
                Button { Task { await model.setFlag("sick", .bool(!(model.now?.sick ?? false))) } } label: { Label(L.scDiffs[2].1, systemImage: "thermometer.medium") }
                Button { Task { await model.setLife(["busyTo": AppModel.date(offset: 6)]) } } label: { Label(L.scDiffs[3].1, systemImage: "bolt.fill") }
                Button { Task { await model.setLife(["away": true]) } } label: { Label(L.scDiffs[4].1, systemImage: "house.fill") }
            }
            Section {
                item("back")
                item("payday")
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: L.scIcons[model.sceneKey] ?? "sparkles").font(.system(size: 12, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                T(L.scMenu, 12.5, .semibold, .white)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(hx(0xb8acac))
            }
            .padding(.horizontal, 12).frame(height: 34)
            .glassCard(cornerRadius: 17)
            .contentShape(Capsule())
        }
    }

    private func item(_ id: String, key: String? = nil) -> some View {
        let k = key ?? id
        return Button { model.pickScene(id) } label: { Label(L.scNames[k] ?? k, systemImage: L.scIcons[k] ?? "circle") }
    }
}

/// 每页最上面的大标题
struct SceneHero: View {
    let kicker: String
    let title: String
    let sub: String
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            T(kicker, 12.5, .heavy, hx(0xffb0a8), track: 0.4)
            T(title, 31, .black)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
            if !sub.isEmpty {
                T(sub, 14.5, .regular, hx(0xd8cccc))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 钱：今天能花多少、这个月还剩多少；没设每月饭钱的，点「按月算」设一下
struct MoneyStrip: View {
    let money: MoneyVM
    @Environment(AppModel.self) private var model
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "yensign.circle.fill").font(.system(size: 15)).foregroundStyle(hx(0xffc65c))
                if money.month > 0 {
                    T(L.scCan(money.can), 14, .heavy).monospacedDigit().contentTransition(.numericText(value: money.can))
                    T("· " + L.scMonthLeft(money.leftMoney, money.left), 12, .regular, hx(0xb8acac)).lineLimit(1).monospacedDigit()
                } else {
                    T(L.scDaily(money.can), 14, .heavy)
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { asking.toggle() }
                    } label: {
                        T(L.scSetMonth, 12, .semibold, hx(0xffc65c))
                            .padding(.horizontal, 10).frame(height: 26)
                            .background(Capsule().fill(hx(0xffc65c, 0.14)))
                    }
                    .buttonStyle(PressScale())
                }
                Spacer(minLength: 0)
            }
            if money.month > 0 {
                GeometryReader { g in
                    let used = money.total > 0 ? min(1, money.elapsed / money.total) : 0
                    let spent = money.month > 0 ? min(1, (money.spent + money.todayCash) / money.month) : 0
                    ZStack(alignment: .leading) {
                        Capsule().fill(hx(0x2a2426))
                        Capsule().fill(spent > used + 0.08 ? scRed : hx(0xffc65c)).frame(width: max(4, g.size.width * spent))
                        Rectangle().fill(.white.opacity(0.7)).frame(width: 2, height: 9).offset(x: g.size.width * used - 1)
                    }
                }
                .frame(height: 5)
                if let note = L.scMoneyState[money.state] { T(note, 11.5, .semibold, money.state == "spare" ? hx(0x9ccf5a) : hx(0xffb08a)) }
            }
            if asking {
                VStack(alignment: .leading, spacing: 8) {
                    T(L.scMonthAsk, 13.5, .heavy)
                    T(L.scMonthAskSub, 11.5, .regular, hx(0xa8a0a0)).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        ForEach(L.scMonthChips, id: \.self) { v in
                            Button {
                                Task { await model.setMonth(v, payday: 1) }
                            } label: {
                                T("¥\(Fmt.n(v))", 13, .bold, .white)
                                    .frame(maxWidth: .infinity).frame(height: 34)
                                    .background(Capsule().fill(hx(0x2a2224)))
                            }
                            .buttonStyle(PressScale())
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 18)
    }
}

// MARK: - 卡片、按钮、胶囊

extension View {
    /// 场景页的一块：深色底 + 细边
    func sceneCard(_ r: CGFloat = 22, selected: Bool = false) -> some View {
        self
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(selected
                          ? AnyShapeStyle(LinearGradient(colors: [hx(0x3a1418), hx(0x1c1213)], startPoint: .topLeading, endPoint: .bottomTrailing))
                          : AnyShapeStyle(LinearGradient(colors: [hx(0x1d1819, 0.92), hx(0x141112, 0.92)], startPoint: .top, endPoint: .bottom)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(selected ? scRed : Color.white.opacity(0.07), lineWidth: selected ? 1.6 : 1)
            )
            .shadow(color: selected ? scRed.opacity(0.28) : .clear, radius: 14, y: 4)
    }
}

/// 红色大按钮
struct SceneButton: View {
    let title: String
    var icon: String = "checkmark"
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 15, weight: .bold))
                T(title, 16, .heavy, .white)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity).frame(height: 56)
            .background(Capsule().fill(scRedGrad))
            .shadow(color: scRed.opacity(0.45), radius: 14, y: 5)
        }
        .buttonStyle(PressScale())
    }
}

/// 灰色小按钮（次要的事）
struct SceneLink: View {
    let title: String
    var icon: String = ""
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if !icon.isEmpty { Image(systemName: icon).font(.system(size: 11, weight: .bold)) }
                T(title, 13, .semibold, hx(0xd0c4c4))
            }
            .foregroundStyle(hx(0xd0c4c4))
            .padding(.horizontal, 14).frame(height: 36)
            .background(Capsule().fill(hx(0x221c1e)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PressScale())
    }
}

struct Chip: Identifiable, Hashable {
    let id: String
    let label: String
}

/// 一排小胶囊，选中的那个是红色，红底会滑过去
struct ChipRow: View {
    let chips: [Chip]
    let selected: String?
    var onTap: (String) -> Void
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 7) {
            ForEach(chips) { c in
                let on = selected == c.id
                Button {
                    onTap(c.id)
                } label: {
                    T(c.label, 13, on ? .heavy : .medium, on ? .white : hx(0xc8bcbc))
                        .lineLimit(1)
                        .padding(.horizontal, 13).frame(height: 36)
                        .frame(maxWidth: .infinity)
                        .background {
                            if on {
                                Capsule().fill(scRedGrad).matchedGeometryEffect(id: "chip", in: ns)
                            } else {
                                Capsule().fill(hx(0x1f1a1c))
                            }
                        }
                }
                .buttonStyle(PressScale())
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.84), value: selected)
    }
}

/// 小标签：柜子里、推荐……
struct SceneTag: View {
    let text: String
    var color: Color = hx(0xff8a90)
    var body: some View {
        T(text, 10.5, .bold, color)
            .padding(.horizontal, 7).frame(height: 19)
            .background(Capsule().fill(color.opacity(0.14)))
    }
}

/// 一顿饭里吃什么（不能点的那种，给选择卡片用）
struct PlanLinesView: View {
    let meal: PlanMeal
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(meal.items.enumerated()), id: \.offset) { _, x in
                HStack(spacing: 8) {
                    Circle().fill(x.done ? scRed : hx(0x5a5052)).frame(width: 5, height: 5)
                    T(x.n, 14, .semibold, hx(0xf0e8e8)).lineLimit(1)
                    T("× \(x.qtyText) \(x.u)", 11.5, .regular, hx(0x8a8285)).lineLimit(1)
                    Spacer(minLength: 4)
                    if x.stk { SceneTag(text: "柜子里", color: hx(0x9ccf5a)) }
                    T("\(Fmt.n(x.kcal)) kcal", 11.5, .regular, hx(0xa8a0a0)).monospacedDigit()
                }
            }
        }
    }
}

/// 小标题（每一块上面）
struct SceneSection: View {
    let title: String
    var trailing: String = ""
    var body: some View {
        HStack {
            T(title, 15, .heavy)
            Spacer(minLength: 0)
            if !trailing.isEmpty { T(trailing, 12, .regular, hx(0x9a8e90)) }
        }
        .padding(.top, 24).padding(.bottom, 10)
    }
}

/// 页尾：去看今天全部（旧的今日页）
struct SceneFooter: View {
    @Environment(UIState.self) private var ui
    var body: some View {
        Button {
            if ui.tab != 0 { ui.tab = 0 }
            ui.gateFinish()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(hx(0x2a1417))
                    Image(systemName: "calendar").font(.system(size: 14, weight: .semibold)).foregroundStyle(scRed)
                }
                .frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 2) {
                    T(L.scSeeDay, 14.5, .heavy)
                    T(L.scSeeDaySub, 11.5, .regular, hx(0x9a8e90))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(hx(0x8a8285))
            }
            .sceneCard(20)
        }
        .buttonStyle(PressScale())
        .padding(.top, 30)
    }
}

/// 加载中：一块会呼吸的灰卡片
struct SceneLoading: View {
    let text: String
    @State private var on = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(0..<3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(hx(0x1d1819))
                    .frame(height: i == 1 ? 96 : 76)
                    .opacity(on ? 0.9 : 0.45)
                    .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true).delay(Double(i) * 0.15), value: on)
            }
            HStack(spacing: 8) {
                ProgressView().tint(.white)
                T(text, 12.5, .regular, hx(0xa8a0a0))
            }
        }
        .onAppear { on = true }
    }
}
