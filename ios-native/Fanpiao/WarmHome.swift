import SwiftUI
import UIKit

// MARK: - 6.26 首页换成暖色 + 整张真实照片（只改首页，其他页面不动）
//
// 6.20 的错：饭盘照片只截一角贴在卡片右上、往外淡掉，看起来像硬贴上去的；
// 首页又同时有科幻底图、冷白光、钛银、金色，没有一套统一的画风。
// 这一版首页只用一套东西：
// - 底：偏暖的近黑
// - 卡片：整张照片铺满（照片是专门照着卡片比例画的，东西在上面、下面是暗下去的空桌面，字写在暗的地方，不裁主体）
// - 点缀色只有一个琥珀黄（钠灯 / 暖灯那种黄）；数字：钱琥珀、热量鼠尾草绿、蛋白珊瑚
// 用环境变量 warmUI 只在首页打开：首页里的玻璃卡片变成暖色、科幻底图不画；弹出来的页面不受影响。

enum Warm {
    /// 截图对比用：-fpCold 看改之前的首页
    static var on: Bool { !LaunchArgs.has("-fpCold") }

    // 不用 hx()：钛银界面下 hx 会把颜色换成钛银色
    static let bg = Color(hex: 0x0e0c0a)
    static let card = Color(hex: 0x1a1612)
    static let ink = Color(hex: 0xf5efe6)
    static let ink2 = Color(hex: 0xf5efe6).opacity(0.66)
    static let ink3 = Color(hex: 0xf5efe6).opacity(0.44)
    static let line = Color(hex: 0xffe6c8).opacity(0.12)
    /// 唯一的点缀色：琥珀黄（「吃了」按钮、选中、钱）
    static let amber = Color(hex: 0xf2a93b)
    static let onAmber = Color(hex: 0x1c1206)
    static let money = amber
    /// 蛋白：珊瑚
    static let pro = Color(hex: 0xee7a55)
    /// 热量 / 做完了：鼠尾草绿
    static let kcal = Color(hex: 0xb9c98a)
    static let done = kcal
    static let onDone = Color(hex: 0x141a0a)
    /// 6.28 喝水不用冷蓝：暖白里带一点沙色（像玻璃杯里的水在暖灯下）
    static let water = Color(hex: 0xe6d6b8)
    static let caf = Color(hex: 0xd09d6a)
    /// 超了、提醒：铁锈红
    static let warn = Color(hex: 0xe2703f)

    /// 首页「下一顿」卡片用哪张照片（早 / 午 / 晚 / 加餐）
    static func meal(_ slot: String) -> String {
        switch slot {
        case "b": return "hm_b"
        case "l": return "hm_l"
        case "d": return "hm_d"
        default: return "hm_s"
        }
    }
}

private struct WarmUIKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// 首页暖色（只在首页的滚动内容里为 true）
    var warmUI: Bool {
        get { self[WarmUIKey.self] }
        set { self[WarmUIKey.self] = newValue }
    }
}

/// 首页的底：暖近黑，左上一团很淡的暖光，右下一点更淡的铁锈色（不铺任何图）
struct WarmBG: View {
    var body: some View {
        ZStack {
            Warm.bg
            RadialGradient(colors: [Color(hex: 0x3a2614).opacity(0.55), .clear], center: UnitPoint(x: 0.05, y: -0.04), startRadius: 0, endRadius: 440)
            RadialGradient(colors: [Color(hex: 0x2a1a12).opacity(0.5), .clear], center: UnitPoint(x: 1.05, y: 0.78), startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

/// 字压在照片的哪一边
enum WarmScrim { case bottom, leading }

/// 整张照片铺满卡片：照片比例和卡片差不多，按 alignment 贴边（主体在上面就贴上边），
/// 再按 scrim 把放字的那一边压暗
struct WarmPhoto: View {
    let name: String
    var alignment: Alignment = .top
    var scrim: WarmScrim = .bottom
    /// 放字那边压多暗（0…1）
    var dark: Double = 0.8
    @Environment(\.accessibilityReduceTransparency) private var reduceT

    var body: some View {
        if let ui = UIImage(named: name) {
            GeometryReader { g in
                ZStack {
                    Image(uiImage: ui).resizable().scaledToFill()
                        .frame(width: g.size.width, height: g.size.height, alignment: alignment)
                        .clipped()
                    switch scrim {
                    case .bottom:
                        LinearGradient(stops: [
                            .init(color: .black.opacity(dark * 0.32), location: 0),
                            .init(color: .black.opacity(0), location: 0.16),
                            .init(color: .black.opacity(0), location: 0.3),
                            .init(color: .black.opacity(dark * 0.62), location: 0.48),
                            .init(color: .black.opacity(dark * 0.88), location: 0.66),
                            .init(color: .black.opacity(dark), location: 1),
                        ], startPoint: .top, endPoint: .bottom)
                    case .leading:
                        LinearGradient(stops: [
                            .init(color: .black.opacity(dark), location: 0),
                            .init(color: .black.opacity(dark * 0.6), location: 0.38),
                            .init(color: .black.opacity(0), location: 0.72),
                        ], startPoint: .leading, endPoint: .trailing)
                    }
                    if reduceT { Color.black.opacity(0.35) }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension View {
    /// 卡片铺一整张照片（放在 .glassCard 前面：照片盖住卡片底色，字在照片上面），外面一圈很细的暖色描边
    @ViewBuilder
    func warmPhoto(_ name: String?, r: CGFloat, alignment: Alignment = .top, scrim: WarmScrim = .bottom, dark: Double = 0.8) -> some View {
        if let name, UIImage(named: name) != nil {
            let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
            self
                .background { WarmPhoto(name: name, alignment: alignment, scrim: scrim, dark: dark).clipShape(shape) }
                .overlay { shape.strokeBorder(Warm.line, lineWidth: 1).allowsHitTesting(false) }
        } else {
            self
        }
    }
}

/// 一条细进度条（照片卡片最下面）
struct WarmBar: View {
    let frac: Double
    let color: Color
    var height: CGFloat = 5
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule().fill(color)
                    .frame(width: max(height, g.size.width * CGFloat(max(0, min(1, frac)))))
            }
        }
        .frame(height: height)
        .animation(.spring(response: 0.6, dampingFraction: 0.85), value: frac)
    }
}

/// 照片小卡（蛋白、喝水、咖啡因、蛋白粉）：左上一行标题，照片露在中间，左下大数字 + 一行小字 + 进度条
struct WarmTile: View {
    let icon: String
    let title: String
    let color: Color
    let photo: String
    let value: String
    var numeric: Double = 0
    var unit: String = ""
    var valueColor: Color = Warm.ink
    var sub: String = ""
    var frac: Double? = nil
    var plus: (() -> Void)? = nil
    var height: CGFloat = 172

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundStyle(color)
                Text(title).font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink)
            }
            .shadow(color: .black.opacity(0.6), radius: 6)
            .frame(height: 22)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(.num(32, .black)).foregroundStyle(valueColor)
                    .contentTransition(.numericText(value: numeric))
                if !unit.isEmpty { Text(unit).font(.num(13, .bold)).foregroundStyle(Warm.ink2) }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            if !sub.isEmpty {
                Text(sub).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Warm.ink2).lineLimit(1).minimumScaleFactor(0.8)
            }
            if let frac { WarmBar(frac: frac, color: color).padding(.top, 9) }
        }
        .padding(14)
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
        .warmPhoto(photo, r: 26, alignment: .top, dark: 0.86)
        .glassCard(cornerRadius: 26)
        .overlay(alignment: .topTrailing) {
            if let plus {
                Button(action: plus) {
                    Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink)
                        .frame(width: 32, height: 32)
                        .glassIn(Circle(), interactive: true)
                }
                .buttonStyle(.press(0.85))
                .padding(10)
            }
        }
    }
}

/// 首页四块照片小卡（替换原来的「圆环 + 科幻底图」两排）
struct WarmTiles: View {
    let D: HSData
    let act: HSAct
    var body: some View {
        let d = D.d
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                WarmTile(icon: "bolt.fill", title: "蛋白", color: Warm.pro, photo: "hm_protein",
                         // 6.28 大数字和喝水、咖啡因一样是「已经吃了多少 / 目标」，还差多少写在下面
                         value: Fmt.n(D.h.eaten.p), numeric: D.h.eaten.p,
                         unit: "/\(Fmt.n(D.h.T.protein))g",
                         sub: d.proteinLeft > 0 ? "还差 \(Fmt.n(d.proteinLeft))g" : "今天够了",
                         frac: d.proteinFrac)
                if let x = D.x {
                    WarmTile(icon: "drop.fill", title: "喝水", color: Warm.water, photo: "hm_water",
                             value: Fmt.n(x.water.ml), numeric: x.water.ml, unit: "/\(Fmt.n(x.water.goal))",
                             sub: "毫升", frac: D.waterFrac, plus: act.water)
                        .popoverTip(D.drinkTip)
                }
            }
            if let x = D.x {
                HStack(spacing: 12) {
                    HSNote(D: D, act: act)
                    let over = x.caf.mg >= x.caf.max
                    WarmTile(icon: "cup.and.saucer.fill", title: "咖啡因", color: over ? Warm.warn : Warm.caf, photo: "hm_coffee",
                             value: Fmt.n(x.caf.mg), numeric: x.caf.mg, unit: "/\(Fmt.n(x.caf.max))",
                             valueColor: over ? Warm.warn : Warm.ink,
                             sub: "毫克 · \(x.caf.cut) 前喝完", frac: x.caf.max > 0 ? x.caf.mg / x.caf.max : 0,
                             plus: { act.drinks(1) })
                        .contentShape(Rectangle())
                        .onTapGesture { act.drinks(1) }
                }
            }
        }
    }
}

/// 图标单独上色的 Label（字用外面的颜色）
struct WarmIconLabel: LabelStyle {
    var color: Color?
    func makeBody(configuration: Configuration) -> some View {
        if let color {
            HStack(spacing: 6) {
                configuration.icon.foregroundStyle(color)
                configuration.title
            }
        } else {
            Label(configuration)
        }
    }
}


// MARK: - 6.28 暖色首页的头、状态栏下的暗、这周小卡

/// 首页最上面一行：今天几号（大字）+ 这周记了几天（小字，不抢「吃了」的琥珀色）
struct WarmHeader: View {
    let h: HomeVM
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            Text(PF.date(h.date)).font(.system(size: 26, weight: .bold)).foregroundStyle(Warm.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            if let w = h.week, w > 0 {
                Text("这周记了 \(Fmt.n(w)) 天").font(.system(size: 13, weight: .semibold)).foregroundStyle(Warm.ink3)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
    }
}

/// 内容滑到状态栏下面时压暗（以前字会和时间、电量叠在一起）
struct WarmTopFade: View {
    var body: some View {
        GeometryReader { g in
            LinearGradient(stops: [
                .init(color: Warm.bg, location: 0),
                .init(color: Warm.bg.opacity(0.92), location: 0.6),
                .init(color: Warm.bg.opacity(0), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .frame(height: g.safeAreaInsets.top + 20)
            .frame(maxWidth: .infinity)
        }
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}

/// 这周小卡（替换只写「19」的日历）：大字记了几天，下面一排七个点（记了的点亮）
struct WarmWeekTile: View {
    let h: HomeVM
    let act: HSAct
    var height: CGFloat = 172
    var body: some View {
        // 6.28.1 修编译：h.week 是 Double，七个点要和整数比
        let w = Int(min(7, h.week ?? 0))
        // 今天是这周第几天（周一 = 1）
        let wd = (Calendar.current.component(.weekday, from: Date()) + 5) % 7 + 1
        Button(action: act.week) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "calendar").font(.system(size: 12, weight: .bold)).foregroundStyle(Warm.ink2)
                    Text("这周").font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink)
                }
                .frame(height: 22)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(w)").font(.num(32, .black)).foregroundStyle(Warm.ink)
                    Text("/7 天").font(.num(13, .bold)).foregroundStyle(Warm.ink2)
                }
                Text("记了几天").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Warm.ink2)
                HStack(spacing: 0) {
                    ForEach(1...7, id: \.self) { i in
                        Circle()
                            .fill(i <= w ? Warm.ink.opacity(0.9) : Color.white.opacity(0.12))
                            .frame(width: 7, height: 7)
                            .overlay { if i == wd { Circle().strokeBorder(Warm.ink.opacity(0.5), lineWidth: 1).frame(width: 13, height: 13) } }
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 12)
            }
            .padding(14)
            .frame(height: height)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 26)
        }
        .buttonStyle(.press(0.97))
        .accessibilityLabel("这周记了 \(w) 天")
    }
}

// MARK: - 6.29 首页前 5 行的层次（5 版给用户挑）
//
// 用户：「首页前 5 行按钮都一个颜色、材质和透明度」——此刻、今天不一样、今天能花、音乐那排、饭票的信，全是同一种暖玻璃，分不出主次。
// 做法：每一行可以换一种「层」（实心 / 玻璃 / 只有细线框 / 什么都不铺 / 半透明 / 铺照片），
// 用环境变量 warmTier 传下去：TiGlass 在暖色首页里看到它就换成那一层；不设就是原来的暖玻璃。
// 5 版：-fpTop 1…5（截图用），手机上在首页最下面「顶部层次」那颗按钮换着看（存在 fp.warmTop）。

/// 一行卡片用哪一层
enum WarmTier: Equatable {
    /// 实心、比别的卡亮一档、浮得最高（主角）
    case solid
    /// 原来的暖玻璃
    case glass
    /// 不铺底，只有一圈细线（配角）
    case clear
    /// 什么都不铺，只剩字（最不重要）
    case ghost
    /// 玻璃但更透（0…1）
    case alpha(Double)
    /// 铺一整张照片
    case photo(String)
}

private struct WarmTierKey: EnvironmentKey { static let defaultValue: WarmTier? = nil }
private struct WarmTopVKey: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues {
    /// 这一行卡片用哪一层（nil = 原来的暖玻璃）
    var warmTier: WarmTier? {
        get { self[WarmTierKey.self] }
        set { self[WarmTierKey.self] = newValue }
    }
    /// 首页前几行用第几版层次（0 = 6.28 的排法）
    var warmTopV: Int {
        get { self[WarmTopVKey.self] }
        set { self[WarmTopVKey.self] = newValue }
    }
}

/// 某一层的底（TiGlass 在暖色首页里用它代替暖玻璃）
struct WarmTierBG: View {
    let tier: WarmTier
    let r: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        switch tier {
        case .solid:
            ZStack {
                shape.fill(LinearGradient(colors: [Color(hex: 0x3a2e23), Color(hex: 0x2a2119)], startPoint: .top, endPoint: .bottom))
                // 上沿一道暖光，像台灯照在卡片上
                shape.fill(LinearGradient(colors: [Color(hex: 0xffd9a8).opacity(0.10), .clear], startPoint: .top, endPoint: .center))
                shape.strokeBorder(LinearGradient(colors: [Warm.amber.opacity(0.55), Warm.amber.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.65), radius: 22, x: 0, y: 14)
            .shadow(color: Warm.amber.opacity(0.10), radius: 18, x: 0, y: 0)
        case .glass:
            shape.fill(Warm.card.opacity(0.94))
                .overlay(shape.strokeBorder(Warm.line, lineWidth: 1))
                .shadow(color: .black.opacity(0.5), radius: 16, x: 0, y: 10)
        case .clear:
            shape.strokeBorder(Color(hex: 0xffe6c8).opacity(0.18), lineWidth: 1)
        case .ghost:
            Color.clear
        case .alpha(let a):
            shape.fill(Warm.card.opacity(0.94 * a))
                .overlay(shape.strokeBorder(Color(hex: 0xffe6c8).opacity(0.04 + 0.12 * a), lineWidth: 1))
                .shadow(color: .black.opacity(0.5 * a), radius: 16 * a, x: 0, y: 10 * a)
        case .photo(let name):
            ZStack {
                WarmPhoto(name: name, alignment: .center, scrim: .bottom, dark: 0.92)
                shape.strokeBorder(Warm.line, lineWidth: 1)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 12)
        }
    }
}

enum WarmTop {
    static let key = "fp.warmTop"
    static let names = ["", "钱最重", "此刻最重", "透明度递减", "合成一张", "收起来"]
    /// 截图用：-fpTop 1…5
    static var forced: Int? { LaunchArgs.value("-fpTop").flatMap { Int($0) } }
}

/// 首页最上面那几行（此刻、今天不一样、今天能花、女生模式那条、音乐那排和下面的信），按第 v 版排
struct WarmTopBlock: View {
    let h: HomeVM
    let d: DayPlan
    let v: Int
    @State private var open = LaunchArgs.has("-fpTopOpen")

    var body: some View {
        VStack(spacing: 12) {
            switch v {
            case 1: money1
            case 2: scene2
            case 3: fade3
            case 4: merged4
            default: folded5
            }
        }
        .environment(\.warmTopV, v)
    }

    /// ① 钱最重：今天能花放第一行、实心发暖光；此刻是玻璃；其他三行只有细线框，字也淡一点
    @ViewBuilder private var money1: some View {
        HSMoneyStrip().environment(\.warmTier, .solid)
        HSSceneCard().environment(\.warmTier, .glass)
        HSDiffButton().environment(\.warmTier, .clear).opacity(0.85)
        HSHerStrip()
        HSPerks(h: h, d: d, chipTier: .clear, bannerTier: .clear, dim: 0.85)
    }

    /// ② 此刻最重：此刻那张卡铺一整张照片、做大；今天能花是玻璃；其他只剩字
    @ViewBuilder private var scene2: some View {
        HSSceneCard().environment(\.warmTier, .photo(WarmTop.scenePhoto))
        HSMoneyStrip().environment(\.warmTier, .glass)
        HSDiffButton().environment(\.warmTier, .ghost).opacity(0.8)
        HSHerStrip()
        HSPerks(h: h, d: d, chipTier: .ghost, bannerTier: .ghost, dim: 0.8)
    }

    /// ③ 透明度递减：顺序不变，从上往下一行比一行透、一行比一行暗
    @ViewBuilder private var fade3: some View {
        HSSceneCard().environment(\.warmTier, .solid)
        HSDiffButton().environment(\.warmTier, .alpha(0.7)).opacity(0.94)
        HSMoneyStrip().environment(\.warmTier, .alpha(0.45)).opacity(0.88)
        HSHerStrip()
        HSPerks(h: h, d: d, chipTier: .alpha(0.22), bannerTier: .clear, dim: 0.78)
    }

    /// ④ 合成一张：此刻、今天能花、今天不一样收进一张实心大卡（中间细线隔开）；音乐和信是一排细线小胶囊
    @ViewBuilder private var merged4: some View {
        VStack(spacing: 0) {
            HSSceneCard()
            Rectangle().fill(Warm.line).frame(height: 1).padding(.horizontal, 14)
            HSMoneyStrip()
            HSDiffButton(divider: true)
        }
        .environment(\.warmTier, .ghost)
        .background(WarmTierBG(tier: .solid, r: 26))
        HSHerStrip()
        HSPerks(h: h, d: d, chipTier: .clear, bannerTier: .clear, dim: 0.88)
    }

    /// ⑤ 收起来：只留今天能花的大数字（不铺卡）；此刻、今天不一样、音乐和信收进一颗「今天 3 件事」，点开才出来
    @ViewBuilder private var folded5: some View {
        HSMoneyStrip(big: true).environment(\.warmTier, .ghost)
        HSHerStrip()
        Button {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { open.toggle() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "tray.full.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(Warm.amber)
                Text("今天 3 件事").font(.system(size: 14, weight: .heavy)).foregroundStyle(Warm.ink)
                Text("此刻 · 今天不一样 · 音乐和信").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Warm.ink3).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(Warm.ink3)
                    .rotationEffect(.degrees(open ? 180 : 0))
            }
            .padding(.horizontal, 16).frame(height: 48)
            .glassCard(cornerRadius: 24, interactive: true)
        }
        .buttonStyle(.press(0.97))
        if open {
            VStack(spacing: 10) {
                HSSceneCard()
                HSDiffButton()
                HSPerks(h: h, d: d)
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
}

extension WarmTop {
    /// 此刻卡铺的照片（第 2 版）：夜里是暖灯下的空碗，其他时候也先用它
    static var scenePhoto: String { "hm_done" }
}

/// 首页最下面：换顶部层次（5 版轮着换）
struct WarmTopPicker: View {
    @AppStorage(WarmTop.key) private var v = 1
    var body: some View {
        Button {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { v = v % 5 + 1 }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.3.layers.3d").font(.system(size: 13, weight: .bold)).foregroundStyle(Warm.amber)
                Text("顶部层次 · 第 \(v) 版 · \(WarmTop.names[max(1, min(5, v))])").font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink)
                Text("换一版").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Warm.ink3)
            }
            .padding(.horizontal, 16).frame(height: 44)
            .glassCard(cornerRadius: 22, interactive: true)
        }
        .buttonStyle(.press(0.95))
        .sensoryFeedback(.selection, trigger: v)
    }
}
