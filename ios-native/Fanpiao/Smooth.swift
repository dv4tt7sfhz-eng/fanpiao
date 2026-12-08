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
        configuration.label
            .scaleEffect(down && !reduce ? scale : 1)
            .opacity(down ? 0.86 : 1)
            .animation(down ? .spring(response: 0.16, dampingFraction: 0.9) : .spring(response: 0.38, dampingFraction: 0.6), value: down)
    }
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
            .animation(.spring(response: 0.62, dampingFraction: 0.84).delay(i * 0.07), value: on)
    }
}

extension View {
    func rise(_ on: Bool, _ i: Double = 0) -> some View { modifier(Rise(on: on, i: i)) }

    /// 列表里的一行：快滑出屏幕边时稍微小一点、淡一点，滑进来时长回原样
    func edgeFade() -> some View {
        scrollTransition(.interactive, axis: .vertical) { c, phase in
            c.opacity(1 - abs(phase.value) * 0.45)
                .scaleEffect(1 - abs(phase.value) * 0.05)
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

    /// iOS 26：内容滑到顶栏、底栏下面时是柔和地变模糊，而不是一刀切掉
    @ViewBuilder
    func softEdges() -> some View {
        if #available(iOS 26.0, *) { self.scrollEdgeEffectStyle(.soft, for: .all) } else { self }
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
    static var cardSwap: AnyTransition {
        .asymmetric(
            // 新卡片晚一点点出来，等旧卡片先让开，两张不会叠在一起糊成一团
            insertion: AnyTransition.offset(y: 90).combined(with: .opacity).combined(with: .scale(scale: 0.94, anchor: .top))
                .animation(.spring(response: 0.52, dampingFraction: 0.82).delay(0.12)),
            removal: AnyTransition.offset(y: -30).combined(with: .opacity).combined(with: .scale(scale: 0.88, anchor: .top))
                .animation(.easeIn(duration: 0.2))
        )
    }
    /// 小卡片（选档、吃了吗）做完了：缩一下淡出
    static var cardDone: AnyTransition {
        .asymmetric(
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
