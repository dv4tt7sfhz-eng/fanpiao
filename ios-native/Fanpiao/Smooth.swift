import SwiftUI

// MARK: - 5.3 顺滑
//
// 参考的是一个很顺的健身 App 的录屏，顺滑感来自四件事：
// 1. 按什么都有回应：按下去缩一下，松手弹回来；要紧的操作手机轻轻震一下
// 2. 数字不是「啪」地换掉，而是一位一位滚过去；进度条是长过去的
// 3. 页面从你点的那个框里放大出来，关的时候缩回去
// 4. 往上滑时，大标题慢慢淡出、缩成顶上一条玻璃小胶囊，内容从玻璃下面穿过去

/// 按下去缩一点、暗一点，松手带一点弹性地回来（所有卡片、按钮都用这个）
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduce

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        let ti = Look.tiNow
        configuration.label
            // 6.6 钛与光：告诉里面的玻璃卡片「正被按着」——亮线先暗下来、上沿压一道暗影、影子收短（光先动，卡片后动）
            .environment(\.tiPressed, down)
            .scaleEffect(down && !reduce ? scale : 1)
            // 6.0 立体：按下去像往屏幕里压了一下（上边往里倒一点）
            .rotation3DEffect(.degrees(down && !reduce && Depth.on ? (ti ? 7 : 9) : 0), axis: (1, 0, 0), anchor: .bottom, perspective: 0.6)
            // 钛与光里不靠变淡（玻璃变淡会透出后面），靠光和影子
            .opacity(down ? (ti ? 0.95 : 0.86) : 1)
            .animation(down ? .spring(response: 0.16, dampingFraction: 0.9) : .spring(response: 0.38, dampingFraction: 0.6), value: down)
    }
}

extension EnvironmentValues {
    /// 6.6 外面的按钮正被按着：里面的玻璃卡片陷进去
    @Entry var tiPressed: Bool = false
    /// 6.6 外面一层卡片已经在「滑到屏幕边往后倒」，里面的卡片不再倒一次
    @Entry var tiInFall: Bool = false
}

extension ButtonStyle where Self == PressStyle {
    static var press: PressStyle { PressStyle() }
    static func press(_ scale: CGFloat) -> PressStyle { PressStyle(scale: scale) }
}

/// 一打开时，内容一块一块从下面浮上来（i 是第几块，每块晚 0.07 秒）
struct Rise: ViewModifier {
    let on: Bool
    var i: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduce ? 0 : 26)
            // 6.0 立体：每一块是从下面「翻」起来的
            .rotation3DEffect(.degrees(on || reduce || !Depth.on ? 0 : -38), axis: (1, 0, 0), anchor: .top, perspective: 0.55)
            .animation(.spring(response: 0.62, dampingFraction: 0.84).delay(i * 0.07), value: on)
    }
}

extension View {
    func rise(_ on: Bool, _ i: Double = 0) -> some View { modifier(Rise(on: on, i: i)) }

    /// 列表里的一行：快滑出屏幕边时稍微小一点、淡一点，滑进来时长回原样
    func edgeFade() -> some View {
        scrollTransition(.interactive, axis: .vertical) { c, phase in
            // 6.0 立体：滑到边上的行像贴在圆筒上一样往后倒
            c.opacity(1 - abs(phase.value) * 0.45)
                .scaleEffect(1 - abs(phase.value) * 0.05)
                .rotation3DEffect(.degrees(Depth.on ? phase.value * -32 : 0), axis: (1, 0, 0), perspective: 0.5)
        }
    }

    /// 首页大标题：往上滑出去时淡掉、缩一点，像是收进了顶上的小胶囊
    func headerFold() -> some View {
        scrollTransition(.interactive, axis: .vertical) { c, phase in
            c.opacity(1 - foldT(phase.value))
                .scaleEffect(1 - foldT(phase.value) * 0.08, anchor: .topLeading)
                .offset(y: foldT(phase.value) * 30)
        }
    }

    /// 6.1.2 黑金：底栏（记一笔 + 标签栏）下面垫一层往下变黑的渐变，后面的数字不会从玻璃里透出来、看着乱
    @ViewBuilder
    func barFade() -> some View {
        if Look.gold {
            self.overlay(alignment: .bottom) {
                // 6.2 底栏后面是全黑（玻璃底栏后面不再透出数字），上面一小段渐变接住
                LinearGradient(stops: [.init(color: .black.opacity(0), location: 0), .init(color: .black.opacity(0.88), location: 0.3), .init(color: .black, location: 0.62), .init(color: .black, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 36)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
            }
        } else { self }
    }

    /// iOS 26：内容滑到顶栏、底栏下面时是柔和地变模糊，而不是一刀切掉
    @ViewBuilder
    func softEdges() -> some View {
        if #available(iOS 26.0, *) {
            // 6.2.2 黑金：底栏（记一笔 + 标签栏）后面用系统的「硬」边：内容滑到下面就被挡住，不再从玻璃里透出数字
            if Look.gold { self.scrollEdgeEffectStyle(.soft, for: .top).scrollEdgeEffectStyle(.hard, for: .bottom) }
            else { self.scrollEdgeEffectStyle(.soft, for: .all) }
        } else { self }
    }

    /// 点这个框打开页面时，页面从这个框放大出来（圆角跟着框走）
    func zoomSource(id: String, radius: CGFloat = 18) -> some View {
        modifier(ZoomSourceID(id: id, radius: radius))
    }

    /// 页面从 zoomSource(id:) 那个框里放大出来
    func zoomFrom(_ id: String) -> some View { modifier(ZoomFrom(id: id)) }
}

/// 大标题滑出去了多少（0 还在原处，1 已经滑出去）
private func foldT(_ v: Double) -> Double { v < 0 ? min(1, -v * 1.25) : 0 }

private struct ZoomSourceID: ViewModifier {
    let id: String
    let radius: CGFloat
    @Environment(\.zoomNS) private var ns
    @ViewBuilder func body(content: Content) -> some View {
        if let ns {
            content.matchedTransitionSource(id: id, in: ns) { $0.clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous)) }
        } else { content }
    }
}

private struct ZoomFrom: ViewModifier {
    let id: String
    @Environment(\.zoomNS) private var ns
    @ViewBuilder func body(content: Content) -> some View {
        if let ns { content.navigationTransition(.zoom(sourceID: id, in: ns)) } else { content }
    }
}

/// 卡片换成下一张：旧的缩一点往上淡出去，新的从下面浮上来
extension AnyTransition {
    /// 6.0 立体：从上面翻下来（小条、提示）
    static var depthDrop: AnyTransition {
        Depth.on ? .modifier(active: Tilt3D(x: 75, dy: -20, s: 0.96, o: 0, anchor: .top), identity: Tilt3D(anchor: .top))
                 : .opacity.combined(with: .move(edge: .top))
    }
    /// 6.0 立体：从远处转着飞过来（徽章、小卡片）
    static var depthPop: AnyTransition {
        Depth.on ? .modifier(active: Tilt3D(x: 0, y: -80, z: 0, dy: 0, s: 0.5, o: 0), identity: Tilt3D())
                 : .scale(scale: 0.6).combined(with: .opacity)
    }

    static var cardSwap: AnyTransition {
        // 6.0 立体：旧卡片往后倒下去飞走，新卡片从下面翻上来（像翻一摞卡片）
        if Depth.on {
            return .asymmetric(
                // 6.3.4 旧卡片先走完（0.2 秒），新卡片再翻上来：两张不会叠在一起、字透过来
                insertion: AnyTransition.modifier(active: Tilt3D(x: -62, y: 0, z: 0, dy: 120, s: 0.9, o: 0), identity: Tilt3D())
                    .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.2)),
                removal: AnyTransition.modifier(active: Tilt3D(x: 70, y: 0, z: -4, dy: -60, s: 0.8, o: 0), identity: Tilt3D())
                    .animation(.easeIn(duration: 0.2))
            )
        }
        return .asymmetric(
            // 新卡片晚一点点出来，等旧卡片先让开，两张不会叠在一起糊成一团
            insertion: AnyTransition.offset(y: 90).combined(with: .opacity).combined(with: .scale(scale: 0.94, anchor: .top))
                .animation(.spring(response: 0.52, dampingFraction: 0.82).delay(0.12)),
            removal: AnyTransition.offset(y: -30).combined(with: .opacity).combined(with: .scale(scale: 0.88, anchor: .top))
                .animation(.easeIn(duration: 0.2))
        )
    }
    /// 小卡片（选档、吃了吗）做完了：缩一下淡出
    static var cardDone: AnyTransition {
        if Depth.on {
            return .asymmetric(
                insertion: .modifier(active: Tilt3D(x: -40, dy: 30, s: 0.95, o: 0), identity: Tilt3D()),
                removal: .modifier(active: Tilt3D(x: 0, y: 70, z: 0, dy: 0, s: 0.85, o: 0), identity: Tilt3D())
            )
        }
        return .asymmetric(
            insertion: .offset(y: 16).combined(with: .opacity),
            removal: .scale(scale: 0.92, anchor: .top).combined(with: .opacity)
        )
    }
}

/// 一圈细细的进度环（顶上小胶囊里用）
struct ProRing: View {
    let frac: Double
    var color: Color = PS.pro
    var line: CGFloat = 3.5
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.14), lineWidth: line)
            Circle().trim(from: 0, to: max(0.02, frac))
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.spring(response: 0.7, dampingFraction: 0.82), value: frac)
    }
}

/// 首页往下滑以后，顶上的玻璃小胶囊：还差多少蛋白 + 下一顿是哪顿。点一下回到最上面
struct HomePill: View {
    let d: DayPlan
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 9) {
                ProRing(frac: d.proteinFrac).frame(width: 20, height: 20)
                if d.proteinLeft > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("还差 ")
                        Text(Fmt.n(d.proteinLeft)).foregroundStyle(PS.pro)
                            .contentTransition(.numericText(value: d.proteinLeft))
                        Text("g 蛋白")
                    }
                    .font(.system(size: 15, weight: .heavy))
                } else {
                    Text("蛋白够了").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.pro)
                }
                if let f = d.focus {
                    Text("· \(f.name) \(PF.time(f.time))")
                        .font(.system(size: 13.5, weight: .semibold)).foregroundStyle(PS.ink2)
                        .contentTransition(.interpolate)
                }
            }
            .foregroundStyle(PS.ink)
            .lineLimit(1)
            .padding(.leading, 11).padding(.trailing, 16).frame(height: 42)
            .glassCapsule(tint: Color.black.opacity(0.25), interactive: false)
            .contentShape(Capsule())
        }
        .buttonStyle(.press(0.94))
        .accessibilityLabel(d.proteinLeft > 0 ? "今天还差 \(Fmt.n(d.proteinLeft)) 克蛋白，点一下回到最上面" : "今天蛋白够了，点一下回到最上面")
    }
}


/// 6.0 立体转场用的修饰：绕 x / y / z 转、上下挪、缩放、透明
struct Tilt3D: ViewModifier {
    var x: Double = 0
    var y: Double = 0
    var z: Double = 0
    var dy: CGFloat = 0
    var s: CGFloat = 1
    var o: Double = 1
    var anchor: UnitPoint = .center
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(x), axis: (1, 0, 0), anchor: anchor, perspective: 0.55)
            .rotation3DEffect(.degrees(y), axis: (0, 1, 0), anchor: anchor, perspective: 0.55)
            .rotationEffect(.degrees(z))
            .scaleEffect(s, anchor: anchor)
            .offset(y: dy)
            .opacity(o)
    }
}

/// 6.0 立体：一页（弹出的页面）打开时从下面翻起来、带一点景深
// MARK: 6.3.4 翻面：转到 90° 那一刻才换面（以前两面一起淡入淡出，翻到一半两面叠在一起、字透过来）

private struct FlipAngleKey: EnvironmentKey { static let defaultValue: Double = 0 }
extension EnvironmentValues {
    var flipAngle: Double {
        get { self[FlipAngleKey.self] }
        set { self[FlipAngleKey.self] = newValue }
    }
}

/// 翻的那一下（角度会被动画一帧一帧算出来，告诉两面现在转到多少度了）
struct FlipRotate: ViewModifier, Animatable {
    var angle: Double
    var axis: (x: CGFloat, y: CGFloat, z: CGFloat) = (0, 1, 0)
    var perspective: CGFloat = 0.5
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        content
            .environment(\.flipAngle, angle)
            .rotation3DEffect(.degrees(angle), axis: axis, perspective: perspective)
    }
}

/// 一面：back = true 的那面转过 90° 才出现，另一面同时消失
struct FlipFace: ViewModifier {
    let back: Bool
    @Environment(\.flipAngle) private var a
    func body(content: Content) -> some View {
        let m = a.truncatingRemainder(dividingBy: 360)
        let showBack = m >= 90 && m < 270
        content.opacity(showBack == back ? 1 : 0)
    }
}

/// 6.3 黑金里弹页的底是纯黑
struct BlackSheet: ViewModifier {
    func body(content: Content) -> some View {
        if Look.gold { content.presentationBackground(.black) } else { content }
    }
}

struct DepthAppear: ViewModifier {
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(on || !Depth.on ? 0 : 10), axis: (1, 0, 0), anchor: .bottom, perspective: 0.5)
            .scaleEffect(on || !Depth.on ? 1 : 0.98, anchor: .bottom)
            .opacity(on ? 1 : 0.5)
            .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { on = true } }
    }
}
