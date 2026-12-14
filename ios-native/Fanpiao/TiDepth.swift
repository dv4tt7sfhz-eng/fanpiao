import SwiftUI

// MARK: - 6.6 钛与光 · 第 2 步：界面跟着手机动
//
// 用户 12-14 定的「钛与光」：整个 App 像黑夜里的一台钛金属仪器，会动的只有光。第 2 步让玻璃卡片「活」起来：
// 1. 光跟着手机走：玻璃边上那圈亮线最亮的地方、朝光那一半的薄亮、上沿的一道反光，手机一歪就跟着滑。
//    卡片本身几乎不动（同一时间只有一个主角），动的是光。背景的光雾往反方向挪一点（远的动得少）。
// 2. 按下去陷进去：亮线先暗下来、上沿压一道暗影，影子收短贴近桌面，然后卡片才缩、往里倒（光先动，东西后动）。
// 3. 滑到屏幕边：快滑出去的卡片往后倒、变小、变暗（越远越暗）。只看最近的上下滚动的列表，不在列表里就不动。
// 「立体效果」关掉、或系统开了「减弱动态效果」：光停在左上、不往后倒（按下去还是会陷，那不是动画）。

struct TiGlass: ViewModifier {
    let r: CGFloat
    let tint: Color?
    @Environment(\.tiPressed) private var pressed
    @Environment(\.tiInFall) private var inFall
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage(Depth.key) private var depthPref = true

    func body(content: Content) -> some View {
        let live = depthPref && !reduce && !Depth.flatArg
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        let card = content
            .background {
                ZStack {
                    // 玻璃本身 + 影子。不会动的部分单独算影子：光在动的时候不用一帧帧重算影子
                    ZStack {
                        // 6.5.3 不用系统的磨砂材质（卡片在玻璃底栏下面时，系统会把底栏变成浅色），用半透明的深灰 + 一层很淡的白
                        shape.fill(Color(hex: 0x1c1c1e).opacity(0.82))
                        shape.fill(Color.white.opacity(0.025))
                        if let tint { shape.fill(tint.opacity(0.22)) }
                    }
                    .compositingGroup()
                    // 按下去：影子收短、贴近桌面
                    .shadow(color: .black.opacity(pressed ? 0.4 : 0.55), radius: pressed ? 6 : 18, x: 0, y: pressed ? 3 : 12)
                    TiGlassLight(r: r, live: live, pressed: pressed)
                }
                // 光和影子比卡片的缩放快一拍（按钮的弹簧是 0.16 秒）：光先动
                .animation(.spring(response: 0.1, dampingFraction: 0.95), value: pressed)
            }
            .contentShape(shape)
        if live && !inFall {
            card.modifier(TiFall()).environment(\.tiInFall, true)
        } else {
            card
        }
    }
}

/// 玻璃上的光：朝光的那一半薄薄一层亮、一圈切面亮线、上沿一道反光；按下去时上沿压一道暗影
private struct TiGlassLight: View {
    let r: CGFloat
    let live: Bool
    let pressed: Bool
    @State private var m = Tilt.shared

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        // 光从哪边来：平时在左上；手机左右歪，光绕着转（最多 ±60°）；前后歪，光往上下挪
        let roll = live ? m.roll : 0, pitch = live ? m.pitch : 0
        let a = (-124.0 + roll * 60) * Double.pi / 180
        let rx = cos(a), ry = sin(a) + pitch * 0.45
        let len = max(0.001, (rx * rx + ry * ry).squareRoot())
        let dx = rx / len, dy = ry / len
        let lit = UnitPoint(x: 0.5 + 0.5 * dx, y: 0.5 + 0.5 * dy)
        let dark = UnitPoint(x: 0.5 - 0.5 * dx, y: 0.5 - 0.5 * dy)
        let k = pressed ? 0.5 : 1.0
        ZStack {
            // 朝光的那一半亮一点
            shape.fill(LinearGradient(colors: [.white.opacity(0.085 * k), .white.opacity(0)], startPoint: lit, endPoint: .center))
            // 切面亮线：朝光的边最亮，背光的边几乎看不见，对面的边再亮一点点（玻璃里折回来的光）
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.38 * k), .white.opacity(0.08 * k), .white.opacity(0.03), .white.opacity(0.14 * k)],
                                              startPoint: lit, endPoint: dark), lineWidth: 1)
            // 上沿的一道反光，跟着光左右滑（小胶囊、矮卡片上不放）
            if live && r >= 14 {
                GeometryReader { g in
                    let w = g.size.width
                    if g.size.height > 70 {
                        Capsule()
                            .fill(RadialGradient(colors: [.white.opacity(0.17 * k), .white.opacity(0)], center: .center, startRadius: 0, endRadius: w * 0.3))
                            .frame(width: w * 0.62, height: 18)
                            .position(x: w * CGFloat(0.5 + 0.42 * dx), y: 0.5)
                            .blendMode(.plusLighter)
                    }
                }
                .clipShape(shape)
            }
            // 按下去：上沿压一道暗影（陷进去以后，上面的边挡住了光）
            shape.fill(LinearGradient(colors: [.black.opacity(pressed ? 0.3 : 0), .black.opacity(0)], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.32)))
        }
        .allowsHitTesting(false)
        .onAppear { if live { m.start() } }
    }
}

/// 滑到屏幕边的卡片往后倒、变小、变暗
private struct TiFall: ViewModifier {
    func body(content: Content) -> some View {
        content.visualEffect { c, p in
            let f = tiFallAmount(p)
            let down = f.bot > f.top
            let t = max(f.top, f.bot)
            return c
                // 从上边滑出去：上沿往后倒（以下沿为轴）；从下边滑出去：下沿往后倒（以上沿为轴）
                .rotation3DEffect(.degrees(down ? -15 * t : 22 * t), axis: (x: 1, y: 0, z: 0), anchor: down ? .top : .bottom, perspective: 0.5)
                .scaleEffect(1 - 0.06 * t, anchor: down ? .top : .bottom)
                .opacity(1 - 0.5 * t)
        }
    }
}

/// 卡片已经滑出可见区多少（0 还在里面，1 滑出去了）：top 从上边滑出去，bot 从下边。
/// 按「滑出去的那一截」算：长卡片要滑出去一大截才倒，刚打开时没被挡住的卡片不会歪
private func tiFallAmount(_ p: GeometryProxy) -> (top: Double, bot: Double) {
    // 最近的上下滚动的列表的可见区，换算到这张卡片自己的坐标里（左上角是 0,0）
    guard let vis = p.bounds(of: .scrollView(axis: .vertical)) else { return (0, 0) }
    let h = max(1, p.size.height)
    let d = min(max(h, 120), 300)
    let top = max(0, min(1, vis.minY / d))
    let bot = max(0, min(1, (h - vis.maxY) / d))
    return (Double(top), Double(bot))
}

extension View {
    /// 6.6 原来写死的实心深灰卡片：钛与光里也换成玻璃卡片（光跟着手机走、按下陷进去、滑到边往后倒）；别的配色不变
    @ViewBuilder
    func solidCard(_ r: CGFloat) -> some View {
        if Look.ti { self.glassCard(cornerRadius: r) }
        else { self.background(PS.card, in: RoundedRectangle(cornerRadius: r, style: .continuous)) }
    }
}

/// 6.6 「这周」「我的」的底：钛与光里是黑底 + 几团会跟着手机挪的冷白光雾（纯黑上的玻璃没东西可透，会发灰）
struct PageBG: View {
    var body: some View {
        if Look.ti { Backdrop(accent: Accent.of("")) } else { PS.bg.ignoresSafeArea() }
    }
}

extension View {
    /// 6.8 钛与光：内容滑到状态栏下面时变黑（首页、这周、我的没有导航栏，往下滑时字会和时间叠在一起）
    @ViewBuilder
    func topFade() -> some View {
        if Look.ti {
            self.overlay(alignment: .top) {
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.92), location: 0.62), .init(color: .black.opacity(0), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 10)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
            }
        } else { self }
    }
}
