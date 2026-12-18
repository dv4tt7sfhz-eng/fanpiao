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
    static let water = Color(hex: 0x93b9c6)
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
                            .init(color: .black.opacity(0), location: 0.34),
                            .init(color: .black.opacity(dark * 0.72), location: 0.6),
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
                         value: d.proteinLeft > 0 ? Fmt.n(d.proteinLeft) : "够了", numeric: d.proteinLeft,
                         unit: d.proteinLeft > 0 ? "g" : "",
                         sub: d.proteinLeft > 0 ? "还差 · 已吃 \(Fmt.n(D.h.eaten.p)) / \(Fmt.n(D.h.T.protein))g" : "已吃 \(Fmt.n(D.h.eaten.p))g",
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
