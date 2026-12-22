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
    @Environment(\.warmUI) private var warm
    /// 6.29 首页前几行的层次：暖色首页里设了别的层就不画暖玻璃
    @Environment(\.warmTier) private var tier
    /// 6.34 这周、我的柜子：卡片铺真材料（深色钢板、木头）
    @Environment(\.warmTex) private var tex
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage(Depth.key) private var depthPref = true
    /// 6.9.6 滑出屏幕的卡片不跟着陀螺仪重画（专属功能列表有 100 多行，以前每一行每秒都重画 30 次）
    @State private var onScreen = true

    func body(content: Content) -> some View {
        if warm, let tier, tier != .glass {
            content
                .background { WarmTierBG(tier: tier, r: r) }
                .contentShape(RoundedRectangle(cornerRadius: r, style: .continuous))
        } else {
            normal(content)
        }
    }

    @ViewBuilder
    private func normal(_ content: Content) -> some View {
        let live = depthPref && !reduce && !Depth.flatArg
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        let card = content
            .background {
                ZStack {
                    // 玻璃本身 + 影子。不会动的部分单独算影子：光在动的时候不用一帧帧重算影子
                    ZStack {
                        // 6.5.3 不用系统的磨砂材质（卡片在玻璃底栏下面时，系统会把底栏变成浅色），用半透明的深灰 + 一层很淡的白
                        // 6.26 暖色首页：暖近黑的卡片
                        shape.fill(warm ? Warm.card.opacity(0.94) : Color(hex: 0x1c1c1e).opacity(0.82))
                        shape.fill((warm ? Color(hex: 0xffe3c2) : Color.white).opacity(0.025))
                        if warm, let tex { WarmTexFill(name: tex).clipShape(shape) }
                        if let tint { shape.fill(tint.opacity(0.22)) }
                    }
                    .compositingGroup()
                    // 按下去：影子收短、贴近桌面
                    .shadow(color: .black.opacity(pressed ? 0.4 : 0.55), radius: pressed ? 6 : 18, x: 0, y: pressed ? 3 : 12)
                    TiGlassLight(r: r, live: live && onScreen, pressed: pressed, warm: warm)
                }
                // 光和影子比卡片的缩放快一拍（按钮的弹簧是 0.16 秒）：光先动
                .animation(.spring(response: 0.1, dampingFraction: 0.95), value: pressed)
            }
            .contentShape(shape)
            .onScrollVisibilityChange(threshold: 0.01) { v in if onScreen != v { onScreen = v } }
        if live && !inFall {
            card.modifier(TiFall()).environment(\.tiInFall, true)
        } else {
            card
        }
    }
}

/// 玻璃上的光：朝光的那一半薄薄一层亮、一圈切面亮线（沿着边亮度渐变）、上沿一团柔光；按下去时上沿压一道暗影
/// 6.9.2 评审说光太弱、反光是硬边色带：亮线改成沿一圈的角度渐变（最亮白 70%，往两边 90° 内淡到 8%），
/// 上沿反光改成四周慢慢淡到 0 的椭圆光斑，手机歪 ±30° 时光绕着转 ±75°、反光左右滑卡片宽度的 ±45%
private struct TiGlassLight: View {
    let r: CGFloat
    let live: Bool
    let pressed: Bool
    var warm = false
    @State private var m = Tilt.shared

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        let roll = live ? m.roll : 0, pitch = live ? m.pitch : 0
        // 光从哪边来（从卡片中心指向光，0° 是右边、顺时针）：平时在左上；左右歪绕着转，前后歪往上下偏一点
        let az = -124.0 + roll * 75 + pitch * 22
        let a = az * Double.pi / 180
        let dx = cos(a), dy = sin(a)
        let k = (pressed ? 0.5 : 1.0) * (warm ? 0.6 : 1.0)
        // 6.26 暖色首页：光是暖白，弱一点（不要钛银那种冷白切面）
        let lc: Color = warm ? Color(hex: 0xffe1bd) : .white
        ZStack {
            // 朝光的那一半亮一点
            shape.fill(LinearGradient(colors: [lc.opacity(0.07 * k), lc.opacity(0)],
                                      startPoint: UnitPoint(x: 0.5 + 0.5 * dx, y: 0.5 + 0.5 * dy), endPoint: .center))
            // 切面亮线：朝光的地方最亮，往两边淡下去，对面再亮一点点（玻璃里折回来的光）
            shape.strokeBorder(AngularGradient(gradient: Gradient(stops: [
                .init(color: lc.opacity(0.7 * k), location: 0),
                .init(color: lc.opacity(0.08 * k), location: 0.25),
                .init(color: lc.opacity(0.035), location: 0.4),
                .init(color: lc.opacity(0.17 * k), location: 0.5),
                .init(color: lc.opacity(0.035), location: 0.6),
                .init(color: lc.opacity(0.08 * k), location: 0.75),
                .init(color: lc.opacity(0.7 * k), location: 1),
            ]), center: .center, angle: .degrees(az)), lineWidth: 1)
            // 上沿一团柔光，跟着光左右滑（小胶囊、矮卡片上不放）
            if live && r >= 14 {
                GeometryReader { g in
                    let w = g.size.width
                    if g.size.height > 70 {
                        EllipticalGradient(colors: [lc.opacity(0.16 * k), lc.opacity(0)], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                            .frame(width: w * 0.72, height: 36)
                            .position(x: w * CGFloat(0.5 + 0.45 * dx), y: 1)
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
/// 6.9.2 评审：顶上没倒、底下太暗。改成：上沿滑过状态栏才开始倒（刚打开时最上面的卡片不会歪），倒得更明显；
/// 底下很轻（反正有底栏挡着，露在外面的部分不能暗过 70%）；比屏幕 40% 还高的大卡片不倒，只靠顶上、底下的渐变淡出
private struct TiFall: ViewModifier {
    func body(content: Content) -> some View {
        let dbg = Depth.fallDebug
        return content.visualEffect { c, p in
            let f = tiFallAmount(p)
            let down = f.bot > f.top
            let t = max(f.top, f.bot)
            return c
                // 从上边出去：上沿往后倒（以下沿为轴）；从下边出去：下沿往后倒（以上沿为轴）
                .rotation3DEffect(.degrees(down ? -10 * t : 20 * t), axis: (x: 1, y: 0, z: 0), anchor: down ? .top : .bottom, perspective: 0.5)
                .scaleEffect(1 - (down ? 0.03 : 0.08) * t, anchor: down ? .top : .bottom)
                .opacity(1 - (down ? 0.3 : 0.65) * t)
                // 截图检查用：-fpFallDebug 时倒了的卡片往右挪，一眼看得出来
                .offset(x: dbg ? 140 * t : 0)
        }
    }
}

/// 卡片已经滑出去多少（0 还在里面，1 滑出去了）：top 从上边，bot 从下边
private func tiFallAmount(_ p: GeometryProxy) -> (top: Double, bot: Double) {
    // 最近的上下滚动的列表的可见区，换算到这张卡片自己的坐标里（卡片左上角是 0,0）
    guard let vis = p.bounds(of: .scrollView(axis: .vertical)) else { return (0, 0) }
    let h = max(1, p.size.height)
    let H = max(1, vis.height)
    if h > H * 0.4 { return (0, 0) }
    let y0 = -vis.minY          // 卡片上沿离可见区顶多远
    let y1 = y0 + h             // 卡片下沿离可见区顶多远
    // 上沿过了离顶 50pt（状态栏那里）开始倒，下沿到了离顶 30pt 时倒完
    let top = max(0, min(1, (50 - y0) / (h + 20)))
    // 下沿过了屏幕底才开始，滑出去九成时倒完
    let bot = max(0, min(1, (y1 - H) / (h * 0.9)))
    return (Double(top), Double(bot))
}

/// 6.9.2 背景光雾：最远的一层，手机一歪往反方向挪 40–50pt，慢慢跟过去（0.8 秒，不回弹）
struct MistParallax: ViewModifier {
    @State private var m = Tilt.shared
    func body(content: Content) -> some View {
        if Depth.on {
            content
                .offset(x: -m.roll * 46, y: -m.pitch * 34)
                .animation(.smooth(duration: 0.8), value: m.roll)
                .animation(.smooth(duration: 0.8), value: m.pitch)
                .onAppear { m.start() }
        } else { content }
    }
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
    func topFade(_ c: Color = .black) -> some View {
        if Look.ti {
            self.overlay(alignment: .top) {
                LinearGradient(stops: [.init(color: c, location: 0), .init(color: c.opacity(0.92), location: 0.62), .init(color: c.opacity(0), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 10)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
            }
        } else { self }
    }
}

// MARK: - 6.9.4 钛与光的打开动画
//
// 黑屏里先亮起一点光（0.3 秒）→ 长成钛金属光球，钛环转着落到位（光先动）→「fanpiao」细字从模糊里淡进来，
// 一道光从左扫到右 → 停 1.2 秒 → 轻轻放大淡出，露出首页。点一下直接进。系统开了「减弱动态效果」时只淡入淡出。
struct TiLaunchIntro: View {
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var dot = false
    @State private var orb = false
    @State private var turn = -220.0
    @State private var word = false
    @State private var sweep: CGFloat = -0.4
    @State private var out = false
    @State private var finished = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            // 光球出来时，背后亮起一团很淡的冷光
            RadialGradient(colors: [Color(hex: 0xdfe8ff).opacity(orb ? 0.12 : 0), .clear], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 320)
                .ignoresSafeArea()
            VStack(spacing: 26) {
                ZStack {
                    // 一点光
                    Circle().fill(Color.white).frame(width: 6, height: 6)
                        .shadow(color: .white, radius: 10)
                        .scaleEffect(dot ? 1 : 0.2)
                        .opacity(dot && !orb ? 1 : 0)
                    OrbView(size: 92, ringTurn: turn)
                        .scaleEffect(orb ? 1 : 0.06)
                        .opacity(orb ? 1 : 0)
                        .blur(radius: orb ? 0 : 6)
                }
                .frame(height: 150)
                Text("fanpiao")
                    .font(.system(size: 34, weight: .light, design: .rounded))
                    .tracking(8)
                    .foregroundStyle(.white)
                    .overlay {
                        // 一道光从左扫到右
                        GeometryReader { g in
                            LinearGradient(colors: [.clear, .white.opacity(0.95), .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: g.size.width * 0.38)
                                .offset(x: g.size.width * sweep)
                                .blendMode(.plusLighter)
                        }
                        .mask(Text("fanpiao").font(.system(size: 34, weight: .light, design: .rounded)).tracking(8))
                    }
                    .opacity(word ? 1 : 0)
                    .blur(radius: word ? 0 : 8)
                    .offset(y: word ? 0 : 10)
                Text("下一顿，吃这个")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .opacity(word ? 1 : 0)
            }
            .offset(y: -24)
        }
        .opacity(out ? 0 : 1)
        .scaleEffect(out ? 1.06 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .task { await run() }
        .accessibilityLabel("饭票")
    }

    private func run() async {
        if reduce {
            withAnimation(.easeOut(duration: 0.4)) { orb = true; word = true; turn = 0 }
            try? await Task.sleep(for: .seconds(1.3))
            finish()
            return
        }
        withAnimation(.easeOut(duration: 0.3)) { dot = true }
        try? await Task.sleep(for: .milliseconds(330))
        withAnimation(.spring(response: 0.7, dampingFraction: 0.72)) { orb = true }
        withAnimation(.spring(response: 1.15, dampingFraction: 0.8)) { turn = 0 }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6)
        try? await Task.sleep(for: .milliseconds(520))
        withAnimation(.easeOut(duration: 0.6)) { word = true }
        try? await Task.sleep(for: .milliseconds(320))
        withAnimation(.easeInOut(duration: 0.95)) { sweep = 1.15 }
        let hold = LaunchArgs.has("-fpIntroHold") ? 30.0 : 1.25
        try? await Task.sleep(for: .seconds(hold))
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        withAnimation(.easeIn(duration: 0.35)) { out = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) { done() }
    }
}
