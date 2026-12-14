import SwiftUI

// MARK: - 5.8 动画
// 吃了：米粒和小星星从按钮那里炸开；全部吃完：烟花 + 管饭猫跳舞；连击徽章弹出来；
// 场景卡一道光扫过；ENTP 每天第一次打开翻牌揭晓今天的首页。
// 都只按时间算（TimelineView / keyframe），开了「减弱动态效果」就只做淡入淡出。

/// 6.1.2 打开动画放完了没有：放完之前首页先不建 3D 视图（3D 管饭猫、吃了、烟花），主线程留给打开动画
@MainActor @Observable
final class Boot {
    static let shared = Boot()
    var introDone = false
}

@MainActor @Observable
final class FXBus {
    static let shared = FXBus()
    var burst = 0
    var fireworks = 0
    /// 5.9 管饭猫小跳一下
    var hop = 0
    /// 6.1.1 用户刚刚按了「记一笔 / 吃了」这类按钮的时间：只有这之后几秒内「吃了几顿」变多才放庆祝动画
    /// （打开软件时数据加载进来、或者引擎刷新，都不会再误放）
    var armedAt = Date.distantPast
    /// 6.3 按「吃了」那一下就放庆祝（在吃的那张卡上），之后数据变了就不再放第二次
    var burstAt = Date.distantPast
    /// 截图时程序自己打勾那几秒：不算用户按的
    var mute = false
    func arm() { armedAt = Date() }
    var armed: Bool { !mute && Date().timeIntervalSince(armedAt) < 8 }
    init() {
        if let v = LaunchArgs.value("-fpBurst") {
            Task { @MainActor in try? await Task.sleep(for: .seconds(Double(v) ?? 3)); self.burst += 1 }
        }
        if LaunchArgs.has("-fpCatHop") {
            Task { @MainActor in
                for _ in 0..<12 { try? await Task.sleep(for: .seconds(2.2)); self.hop += 1 }
            }
        }
        // 截图 / 录屏：-fpFireworks 秒数 → 到点放一次
        if let v = LaunchArgs.value("-fpFireworks") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Double(v) ?? 2.2))
                self.fireworks += 1
            }
        }
    }
}

struct Particle {
    var x, y, vx, vy, spin, size: Double
    var color: Color
    var kind: Int  // 0 米粒 1 星星 2 圆点
}

/// 一次性的粒子爆开（trigger 每变一次炸一次）
struct Burst: View {
    var trigger: Int
    var origin: UnitPoint = .init(x: 0.5, y: 0.55)
    var count = 46
    var power = 1.0
    var colors: [Color] = [.white, hx(0xffd27a), hx(0xa9d38f), hx(0xff8a90), hx(0xfff3d6)]
    @State private var start: Date?
    @State private var parts: [Particle] = []
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { tl in
            Canvas { ctx, size in
                guard let s = start else { return }
                let t = tl.date.timeIntervalSince(s)
                if t > 1.8 { return }
                let ox = size.width * origin.x, oy = size.height * origin.y
                for p in parts {
                    let x = ox + p.vx * t * 300 * power
                    let y = oy + p.vy * t * 300 * power + 520 * t * t
                    let a = max(0, 1 - t / 1.6)
                    var c = ctx
                    c.opacity = a
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(p.spin * t * 8))
                    let r = p.size
                    switch p.kind {
                    case 0: c.fill(Path(roundedRect: CGRect(x: -r * 0.45, y: -r, width: r * 0.9, height: r * 2), cornerRadius: r * 0.45), with: .color(p.color))
                    case 1: c.fill(star(r * 1.3), with: .color(p.color))
                    default: c.fill(Path(ellipseIn: CGRect(x: -r * 0.6, y: -r * 0.6, width: r * 1.2, height: r * 1.2)), with: .color(p.color))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in fire() }
    }

    private func fire() {
        guard !reduce else { return }
        parts = (0..<count).map { i in
            let ang = Double.random(in: -Double.pi * 0.95 ... -Double.pi * 0.05)
            let sp = Double.random(in: 0.6...1.6)
            return Particle(x: 0, y: 0, vx: cos(ang) * sp, vy: sin(ang) * sp * 1.25, spin: .random(in: -1...1), size: .random(in: 3...6),
                            color: colors[i % colors.count], kind: i % 3)
        }
        start = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) { start = nil }
    }

    private func star(_ r: Double) -> Path {
        var p = Path()
        for i in 0..<10 {
            let rr = i % 2 == 0 ? r : r * 0.45
            let a = Double(i) * .pi / 5 - .pi / 2
            let pt = CGPoint(x: cos(a) * rr, y: sin(a) * rr)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// 烟花：几团从下面升上去、在空中炸开
struct Fireworks: View {
    var trigger: Int
    @State private var start: Date?
    @Environment(\.accessibilityReduceMotion) private var reduce
    private let shells: [(x: Double, y: Double, d: Double, c: Color)] = [
        (0.25, 0.28, 0.0, hx(0xffd27a)), (0.72, 0.22, 0.25, hx(0xff8a90)), (0.5, 0.36, 0.5, hx(0xa9d38f)),
        (0.18, 0.45, 0.8, hx(0x9ad4ff)), (0.82, 0.4, 1.0, hx(0xffd27a)),
    ]
    var body: some View {
        TimelineView(.animation(paused: start == nil)) { tl in
            Canvas { ctx, size in
                guard let s = start else { return }
                let T = tl.date.timeIntervalSince(s)
                for sh in shells {
                    let t = T - sh.d
                    guard t > 0, t < 2.2 else { continue }
                    let cx = size.width * sh.x
                    let cy = size.height * sh.y
                    if t < 0.45 {
                        // 升空的那一道
                        let k = t / 0.45
                        let y = size.height * 0.95 + (cy - size.height * 0.95) * (1 - pow(1 - k, 3))
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - 2, y: y - 6, width: 4, height: 12)), with: .color(sh.c.opacity(0.9)))
                    } else {
                        let k = (t - 0.45) / 1.75
                        let r = 90 * (1 - pow(1 - k, 2.4))
                        let a = max(0, 1 - k)
                        for i in 0..<28 {
                            let ang = Double(i) / 28 * 2 * .pi
                            let x = cx + cos(ang) * r
                            let y = cy + sin(ang) * r + 40 * k * k
                            ctx.fill(Path(ellipseIn: CGRect(x: x - 2.2, y: y - 2.2, width: 4.4, height: 4.4)), with: .color(sh.c.opacity(a)))
                            // 尾巴
                            ctx.fill(Path(ellipseIn: CGRect(x: cx + cos(ang) * r * 0.82 - 1.2, y: cy + sin(ang) * r * 0.82 + 40 * k * k - 1.2, width: 2.4, height: 2.4)), with: .color(sh.c.opacity(a * 0.5)))
                        }
                        if k < 0.15 { ctx.fill(Path(ellipseIn: CGRect(x: cx - 26, y: cy - 26, width: 52, height: 52)), with: .color(.white.opacity(0.25 * (1 - k / 0.15)))) }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in
            guard !reduce else { return }
            start = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) { start = nil }
        }
    }
}

/// 管饭猫跳舞（全部吃完 / 蛋白吃够）
struct CatDance: View {
    var trigger: Int
    var body: some View {
        Image("catS_cheer").resizable().scaledToFit().frame(width: 150)
            .keyframeAnimator(initialValue: DanceFrame(), trigger: trigger) { v, f in
                v.scaleEffect(f.scale).rotationEffect(.degrees(f.rot)).offset(y: f.y).opacity(f.op)
            } keyframes: { _ in
                KeyframeTrack(\.op) { LinearKeyframe(1, duration: 0.15); LinearKeyframe(1, duration: 2.3); LinearKeyframe(0, duration: 0.35) }
                KeyframeTrack(\.y) {
                    SpringKeyframe(-40, duration: 0.3); SpringKeyframe(0, duration: 0.25)
                    SpringKeyframe(-30, duration: 0.3); SpringKeyframe(0, duration: 0.25)
                    SpringKeyframe(-48, duration: 0.35); SpringKeyframe(0, duration: 0.4)
                }
                KeyframeTrack(\.rot) {
                    CubicKeyframe(-14, duration: 0.3); CubicKeyframe(14, duration: 0.3); CubicKeyframe(-10, duration: 0.3)
                    CubicKeyframe(10, duration: 0.3); CubicKeyframe(360, duration: 0.6); CubicKeyframe(360, duration: 0.5)
                }
                KeyframeTrack(\.scale) { SpringKeyframe(1.15, duration: 0.3); SpringKeyframe(1, duration: 1.6); SpringKeyframe(1.2, duration: 0.3); SpringKeyframe(0.8, duration: 0.5) }
            }
            .allowsHitTesting(false)
    }
}

struct DanceFrame { var scale = 0.6, rot = 0.0, y = 0.0, op = 0.0 }

/// 一道光从左扫到右（每隔几秒一次）
struct Shimmer: ViewModifier {
    var on = true
    func body(content: Content) -> some View {
        content.overlay {
            if on {
                TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4.2) / 1.2
                    GeometryReader { g in
                        LinearGradient(colors: [.clear, .white.opacity(0.16), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: g.size.width * 0.45)
                            .rotationEffect(.degrees(18))
                            .offset(x: -g.size.width * 0.5 + g.size.width * 1.6 * min(1, t))
                            .opacity(t < 1 ? 1 : 0)
                    }
                    .allowsHitTesting(false)
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }
    }
}
extension View { func shimmer(_ on: Bool = true) -> some View { modifier(Shimmer(on: on)) } }

/// ENTP：每天第一次打开，翻牌揭晓今天的首页
struct BlindBox: View {
    let style: HomeStyle
    let done: () -> Void
    @State private var flipped = false
    @State private var shake = 0
    var body: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.55)).ignoresSafeArea().onTapGesture { flip() }
            VStack(spacing: 22) {
                Text(flipped ? "今天的首页是" : "今天的首页盲盒").font(.system(size: 17, weight: .heavy)).foregroundStyle(.white.opacity(0.8))
                    .contentTransition(.opacity)
                ZStack {
                    face(back: true).modifier(FlipFace(back: false))
                    face(back: false).rotation3DEffect(.degrees(180), axis: (0, 1, 0)).modifier(FlipFace(back: true))
                }
                .frame(width: 220, height: 300)
                .modifier(FlipRotate(angle: flipped ? 180 : 0, axis: (0, 1, 0), perspective: 0.6))
                .keyframeAnimator(initialValue: 0.0, trigger: shake) { v, a in v.rotationEffect(.degrees(a)) } keyframes: { _ in
                    KeyframeTrack { CubicKeyframe(-6, duration: 0.08); CubicKeyframe(6, duration: 0.1); CubicKeyframe(-4, duration: 0.1); CubicKeyframe(0, duration: 0.12) }
                }
                .onTapGesture { flip() }
                Text(flipped ? "点任意地方开始" : "点一下翻开").font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.6))
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(500)); shake += 1
            try? await Task.sleep(for: .milliseconds(900)); shake += 1
            if LaunchArgs.has("-fpBlindBox") { try? await Task.sleep(for: .milliseconds(900)); withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) { flipped = true } }
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: flipped)
    }

    private func flip() {
        if flipped { done(); return }
        withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) { flipped = true }
    }

    @ViewBuilder private func face(back: Bool) -> some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(back ? AnyShapeStyle(LinearGradient(colors: Look.gold ? [hx(0xfec500), hx(0x9a7400)] : [hx(0xe8434c), hx(0x5a0d16)], startPoint: .topLeading, endPoint: .bottomTrailing))
                       : AnyShapeStyle(LinearGradient(colors: [hx(0x2a2433), hx(0x121016)], startPoint: .top, endPoint: .bottom)))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1.2))
            .overlay {
                if back {
                    VStack(spacing: 10) {
                        Text("?").font(.system(size: 110, weight: .black, design: .rounded)).foregroundStyle(PS.onRed.opacity(0.9))
                        Text("饭票").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white.opacity(0.7))
                    }
                } else {
                    VStack(spacing: 14) {
                        HomeStyleThumbBig(style: style)
                        Text(style.name).font(.system(size: 26, weight: .heavy)).foregroundStyle(.white)
                        Text(style.sub).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).multilineTextAlignment(.center).padding(.horizontal, 16)
                    }
                }
            }
            .shadow(color: PS.red.opacity(0.5), radius: 30)
    }
}

/// 揭晓牌上的大图标
struct HomeStyleThumbBig: View {
    let style: HomeStyle
    var body: some View {
        let icon: String = {
            switch style {
            case .bento: return "square.grid.2x2.fill"
            case .ticket: return "ticket.fill"
            case .receipt: return "doc.text.fill"
            case .rings: return "circle.circle.fill"
            case .scene: return "clock.fill"
            }
        }()
        Image(systemName: icon).font(.system(size: 64, weight: .bold))
            .foregroundStyle(LinearGradient(colors: [hx(0xffd27a), hx(0xff8a90)], startPoint: .top, endPoint: .bottom))
            .symbolEffect(.bounce, options: .repeat(2))
    }
}

/// 连击徽章：连着吃够的顿数
struct ComboBadge: View {
    let n: Int
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill").symbolEffect(.bounce, value: n)
            Text("连击 ×\(n)").contentTransition(.numericText())
        }
        .font(.system(size: 13, weight: .black, design: .rounded))
        .foregroundStyle(.white)
        .padding(.horizontal, 12).frame(height: 30)
        .background(LinearGradient(colors: [hx(0xff9a3c), hx(0xe8434c)], startPoint: .leading, endPoint: .trailing), in: Capsule())
        .shadow(color: hx(0xff6a3c).opacity(0.5), radius: 10)
        .transition(.scale(scale: 0.4).combined(with: .opacity))
    }
}
