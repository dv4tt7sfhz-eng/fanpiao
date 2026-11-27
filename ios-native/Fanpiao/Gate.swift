import SwiftUI

// 4.5.1：「此刻」不再是底栏的一个标签，变成打开 App 先看到的场景页（门）。
// 选完、做完（或者点「先跳过」），整页缩成一块液态玻璃，收进底栏的玻璃浮窗里，后面的主页面从磨砂变清楚；
// 点底栏玻璃浮窗（或者离开 30 分钟以上再回来），场景页再从浮窗里长出来、铺满屏幕——和音乐的迷你播放条一个道理。

enum Gate {
    /// 场景页里「选完 / 做完」的按钮按下以后调用：先让人看清刚才那一下，再收起来
    @MainActor static func done(after ms: Int = 550) {
        UIState.current?.gateFinish(after: ms)
    }
}

/// 画在主页面上面的那一层
struct GateLayer: View {
    let k: Double
    @Environment(UIState.self) private var ui

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                if ui.gateOn {
                    GateShell(p: ui.gateP, to: ui.gateRect, size: g.size, k: k)
                        .transition(.opacity)
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        // 场景页收进浮窗、落稳的那一下，轻轻震一下
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: ui.gateOn) { old, new in old && !new }
    }
}

/// 场景页本身。p 由弹簧推着走：0 = 铺满屏幕，1 = 缩成底栏玻璃浮窗；每一帧重新算大小、圆角、模糊
struct GateShell: View, Animatable {
    var p: Double
    let to: CGRect?
    let size: CGSize
    let k: Double

    var animatableData: Double {
        get { p }
        set { p = newValue }
    }

    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui

    var body: some View {
        let pc = cl(p, 0, 1)
        let full = CGRect(origin: .zero, size: size)
        let dest = to ?? CGRect(x: 16, y: size.height - 150, width: size.width - 32, height: 48)
        // 先往下沉、再收窄：路线带一点弧度，不是直直地缩
        let ey = sstep(0, 1, cl(pc * 1.15, 0, 1))
        let ex = sstep(0, 1, cl((pc - 0.08) / 0.92, 0, 1))
        let r = CGRect(x: full.minX + (dest.minX - full.minX) * ex,
                       y: full.minY + (dest.minY - full.minY) * ey,
                       width: full.width + (dest.width - full.width) * ex,
                       height: full.height + (dest.height - full.height) * ey)
        let corner = 54 + (dest.height / 2 - 54) * pc
        let s = max(0.01, r.width / max(1, size.width))
        let lift = sin(.pi * pc)
        let info = PillText.accessory(model, tab: ui.tab)
        let intro = ui.gateIntro
        return ZStack(alignment: .topLeading) {
            // 后面的主页面：先是一层磨砂 + 压暗，场景页越收越清楚
            if pc > 0.001 {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    Color.black.opacity(0.35)
                }
                .opacity(1 - sstep(0.05, 0.85, pc))
                .frame(width: size.width, height: size.height)
                .allowsHitTesting(false)
            }
            ZStack {
                // 缩小的过程中，底下慢慢露出液态玻璃
                Color.clear
                    .glassCard(cornerRadius: max(1, corner))
                    .opacity(sstep(0.12, 0.55, pc))
                NowPage()
                    .environment(\.designK, k)
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(1.07 - 0.07 * intro)
                    .blur(radius: 16 * (1 - intro) + 12 * pc)
                    .opacity(intro * (1 - sstep(0, 0.5, pc)))
                    .scaleEffect(s)
                    .frame(width: max(1, r.width), height: max(1, r.height))
                // 最后变成和底栏浮窗一模一样的样子，再交给系统浮窗
                PillFace(a: info, look: .full, showCheck: info.slot != nil, onEat: {}, onSnap: {}, onTap: {})
                    .frame(width: max(1, r.width), height: max(1, r.height))
                    .opacity(sstep(0.62, 0.95, pc))
            }
            .frame(width: max(1, r.width), height: max(1, r.height))
            .clipShape(RoundedRectangle(cornerRadius: max(1, corner), style: .continuous))
            .shadow(color: .black.opacity(0.4 * lift), radius: 30 * lift, y: 14 * lift)
            .offset(x: r.minX, y: r.minY)
            .allowsHitTesting(pc < 0.02)
        }
    }
}

/// 场景页右上角不显眼的「先跳过」
struct GateSkip: View {
    @Environment(UIState.self) private var ui

    var body: some View {
        if ui.gateOn {
            Button {
                ui.gateFinish()
            } label: {
                Text(L.gateSkip)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(hx(0x9a8e90))
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .glassCard(cornerRadius: 15, interactive: true)
            }
            .buttonStyle(PressScale())
        }
    }
}

/// 换底栏标签：新的一页从下面轻轻浮上来
struct TabEnter: ViewModifier {
    let tag: Int
    @Environment(UIState.self) private var ui
    @State private var t: Double = 1

    func body(content: Content) -> some View {
        content
            .scaleEffect(0.965 + 0.035 * t, anchor: .top)
            .offset(y: 14 * (1 - t))
            .opacity(0.3 + 0.7 * t)
            .onChange(of: ui.tab) { _, new in
                guard new == tag else { return }
                var tr = Transaction()
                tr.disablesAnimations = true
                withTransaction(tr) { t = 0 }
                DispatchQueue.main.async {
                    withAnimation(.spring(response: 0.46, dampingFraction: 0.84)) { t = 1 }
                }
            }
    }
}

/// 场景页之间换页：旧的放大、模糊着淡出；新的从下面带着模糊浮上来
struct SceneSwap: ViewModifier {
    let blur: Double
    let y: Double
    let s: Double
    let op: Double

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .scaleEffect(s, anchor: .top)
            .offset(y: y)
            .opacity(op)
    }
}

extension AnyTransition {
    static var sceneSwap: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: SceneSwap(blur: 14, y: 46, s: 0.96, op: 0), identity: SceneSwap(blur: 0, y: 0, s: 1, op: 1)),
            removal: .modifier(active: SceneSwap(blur: 14, y: -20, s: 1.04, op: 0), identity: SceneSwap(blur: 0, y: 0, s: 1, op: 1)))
    }
}
