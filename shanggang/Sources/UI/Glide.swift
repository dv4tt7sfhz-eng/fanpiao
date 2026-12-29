import SwiftUI
import UIKit

// 一镜到底。两样东西一起用：
// 1. 门：点哪里，下一页就从哪里长出来，返回缩回去（系统自带的放大转场，中途能拖回来）
// 2. 飞：大标题和主按钮不消失，直接滑到下一页的位置

// MARK: 门
private struct DoorKey: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }
extension EnvironmentValues { var doors: Namespace.ID? { get { self[DoorKey.self] } set { self[DoorKey.self] = newValue } } }
// 同一页可能有两个门通到同一个地方（比如头像和「个人情况」），所以每个门有自己的号，点了哪个算哪个
@MainActor enum Doors {
    static var open: [Route: [UUID]] = [:]               // 现在屏幕上有哪些门
    static var last: (r: Route, id: UUID, at: Date)?
    static func pick(_ r: Route) -> UUID? { if let l = last, l.r == r, Date().timeIntervalSince(l.at) < 1 { return l.id }; return open[r]?.last }
}
private struct Door: ViewModifier {
    var r: Route, radius: CGFloat
    @Environment(\.doors) private var ns
    @State private var id = UUID()
    func body(content: Content) -> some View {
        if let ns {
            content.matchedTransitionSource(id: id, in: ns) { $0.clipShape(RoundedRectangle(cornerRadius: radius)) }
                .simultaneousGesture(TapGesture().onEnded { Doors.last = (r, id, Date()) })
                .onAppear { Doors.open[r, default: []].append(id) }.onDisappear { Doors.open[r]?.removeAll { $0 == id } }
        } else { content }
    }
}
private struct Through: ViewModifier {
    var ns: Namespace.ID
    @State private var id: UUID?                         // 进来那一刻定下来，之后不变
    init(r: Route, ns: Namespace.ID) { self.ns = ns; _id = State(initialValue: Doors.pick(r)) }
    func body(content: Content) -> some View { if let id { content.navigationTransition(.zoom(sourceID: id, in: ns)) } else { content } }
}
extension View {
    func door(_ r: Route, _ radius: CGFloat = 18) -> some View { modifier(Door(r: r, radius: radius)) }
    func through(_ r: Route, _ ns: Namespace.ID) -> some View { modifier(Through(r: r, ns: ns)) }
}

// MARK: 飞
enum GlidePart: Hashable { case title, button }
@MainActor @Observable final class Glide {
    static let shared = Glide()
    struct Spot: Equatable { var f: CGRect; var text: String; var icon: String? }
    struct Key: Hashable { var who: String; var part: GlidePart }
    private(set) var spots: [Key: Spot] = [:]
    private(set) var from = ""                           // 正在从谁飞到谁；空的就是没在飞
    private(set) var to = ""
    private(set) var p = 0.0
    @ObservationIgnored private var turn = 0
    @ObservationIgnored var next: String?                // 下一页从谁那里飞
    @ObservationIgnored var tapped = Date.distantPast    // 刚点过返回键（用手指拖回去的不飞）
    static let spring = Animation.spring(duration: 0.5, bounce: 0)

    func put(_ k: Key, _ s: Spot) { if spots[k] != s { spots[k] = s } }
    func drop(_ k: Key) { spots[k] = nil }
    func flying(_ who: String) -> Bool { !from.isEmpty && (from == who || to == who) }
    func pair(_ part: GlidePart) -> (Spot, Spot)? {
        guard let a = spots[.init(who: from, part: part)], a.f.width > 1 else { return nil }
        guard let b = spots[.init(who: to, part: part)], b.f.width > 1 else { return p == 0 ? (a, a) : nil }
        return (a, b)
    }
    func go(_ a: String, _ b: String) {
        guard !UIAccessibility.isReduceMotionEnabled, !(b == "train" && Day.shared.light), spots.keys.contains(where: { $0.who == a }) else { return }
        for k in spots.keys where k.who == b { spots[k] = nil }
        turn += 1; let n = turn; from = a; to = b; p = 0
        Task {
            // 等新的一页排好，知道落在哪里再起飞
            for _ in 0..<20 { try? await Task.sleep(for: .milliseconds(16)); if turn != n { return }; if spots.keys.contains(where: { $0.who == b }) { break } }
            guard turn == n, spots.keys.contains(where: { $0.who == b }) else { if turn == n { end(n) }; return }
            withAnimation(Self.spring, completionCriteria: .logicallyComplete) { p = 1 } completion: { self.end(n) }
        }
    }
    func back(_ a: String, _ b: String) {
        guard !UIAccessibility.isReduceMotionEnabled, !(a == "train" && Day.shared.light), spots.keys.contains(where: { $0.who == a }), spots.keys.contains(where: { $0.who == b }) else { stop(); return }
        turn += 1; let n = turn
        if from != a || to != b { from = a; to = b; p = 1 }
        Task { try? await Task.sleep(for: .milliseconds(16)); guard turn == n else { return }; withAnimation(Self.spring, completionCriteria: .logicallyComplete) { p = 0 } completion: { self.end(n) } }
    }
    func stop() { turn += 1; from = ""; to = "" }
    private func end(_ n: Int) { if turn == n { from = ""; to = "" } }
}
// 能飞的字和按钮，记住自己在哪
private struct GlideSpot: ViewModifier {
    var who: String, part: GlidePart, text: String, icon: String?, page: Bool, keep: Bool
    @State private var g = Glide.shared
    func body(content: Content) -> some View {
        let k = Glide.Key(who: who, part: part)
        content.onGeometryChange(for: Glide.Spot.self) { p in
            // 正在放大的那一页，它自己的坐标才是最后停的位置
            var f = p.frame(in: page ? .named("page") : .global)
            if page { f.origin.y += MainActor.assumeIsolated { Glide.top } }
            return .init(f: f, text: text, icon: icon)
        } action: { g.put(k, $0) }
            .opacity(g.flying(who) ? 0 : 1)
            .onDisappear { if !keep { g.drop(k) } }
    }
}
extension Glide { static var top: CGFloat { UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow?.safeAreaInsets.top ?? 59 } }
extension View {
    @ViewBuilder func glide(_ who: String?, _ part: GlidePart, _ text: String, icon: String? = nil, page: Bool = false, keep: Bool = true) -> some View {
        if let who { modifier(GlideSpot(who: who, part: part, text: text, icon: icon, page: page, keep: keep)) } else { self }
    }
}
// 盖在所有页面上面，只画正在飞的那两样
struct GlideLayer: View {
    @State private var g = Glide.shared
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if !g.from.isEmpty {
                if let (a, b) = g.pair(.title) { GlideTitle(a: a, b: b, p: g.p) }
                if let (a, b) = g.pair(.button) { GlidePill(a: a, b: b, p: g.p) }
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
private func mix(_ a: CGFloat, _ b: CGFloat, _ p: Double) -> CGFloat { a + (b - a) * p }
private func ease(_ p: Double, _ a: Double, _ b: Double) -> Double { let x = min(1, max(0, (p - a) / (b - a))); return x * x * (3 - 2 * x) }
private struct GlideTitle: View, Animatable {
    var a: Glide.Spot, b: Glide.Spot, p: Double
    var animatableData: Double { get { p } set { p = newValue } }
    private static let line = (UIFont(name: "ShanggangHei-Black", size: 100)?.lineHeight ?? 145) / 100
    var body: some View {
        let ha = a.f.height / Self.line, hb = b.f.height / Self.line, h = mix(ha, hb, p), same = a.text == b.text, big = max(ha, hb)
        let y = mix(a.f.midY, b.f.midY, p), x = mix(a.f.minX, b.f.minX, p)
        ZStack(alignment: .leading) {
            word(a.text, big).opacity(same ? 1 : 1 - ease(p, 0.3, 0.6))
            if !same { word(b.text, big).opacity(ease(p, 0.4, 0.7)) }
        }.shadow(color: .black.opacity(0.6), radius: 10).scaleEffect(h / big, anchor: .leading).frame(width: 0, height: 0, alignment: .leading).offset(x: x, y: y)
    }
    private func word(_ t: String, _ s: CGFloat) -> some View { Text(t).font(.hei(s)).kerning(-s / 42).foregroundStyle(Color.chalk).fixedSize() }
}
private struct GlidePill: View, Animatable {
    var a: Glide.Spot, b: Glide.Spot, p: Double
    var animatableData: Double { get { p } set { p = newValue } }
    var body: some View {
        let w = mix(a.f.width, b.f.width, p), h = mix(a.f.height, b.f.height, p)
        ZStack {
            Capsule().fill(Color.key).overlay { Capsule().strokeBorder(.white.opacity(0.7), lineWidth: 0.7) }.shadow(color: .black.opacity(0.55), radius: 14, y: 8)
            label(a).opacity(a.text == b.text ? 1 : 1 - ease(p, 0.15, 0.45))
            if a.text != b.text { label(b).opacity(ease(p, 0.45, 0.8)) }
        }.frame(width: max(1, w), height: max(1, h)).offset(x: mix(a.f.minX, b.f.minX, p), y: mix(a.f.minY, b.f.minY, p))
    }
    @ViewBuilder private func label(_ s: Glide.Spot) -> some View {
        if let i = s.icon { Image(systemName: i).font(.system(size: 23, weight: .bold)).foregroundStyle(Color.ink) }
        else { Text(s.text).font(.system(size: 18, weight: .bold)).foregroundStyle(Color.ink).fixedSize() }
    }
}

// MARK: 新内容慢半拍才出来
private struct Arrive: ViewModifier {
    var i: Int
    @State private var on = false
    func body(content: Content) -> some View {
        content.opacity(on ? 1 : 0).offset(y: on ? 0 : 22 + CGFloat(min(i, 7)) * 5)
            .onAppear { guard !on else { return }; if UIAccessibility.isReduceMotionEnabled { on = true } else { withAnimation(.spring(duration: 0.5, bounce: 0.08).delay(0.12 + Double(min(i, 7)) * 0.035)) { on = true } } }
    }
}
extension View { func arrive(_ i: Int = 0) -> some View { modifier(Arrive(i: i)) } }

// MARK: 层次。光从上面来：底最暗，分组浮一层，最要紧的那张最亮、影子最深，凹槽往下陷
extension Color { static let key = LinearGradient(colors: [.two(0x17191B, 0xFFFFFF), .two(0x0B0C0D, 0xE4E5E0)], startPoint: .top, endPoint: .bottom) }
struct Floor: View {
    var body: some View {
        ZStack { Color(hex: 0x07090A); RadialGradient(colors: [Color(hex: 0x23282D), Color(hex: 0x0D1013), Color(hex: 0x07090A)], center: .init(x: 0.5, y: -0.06), startRadius: 0, endRadius: 620) }.ignoresSafeArea()
    }
}
extension View {
    func raised<S: InsettableShape>(_ s: S) -> some View {
        background { s.fill(LinearGradient(colors: [.two(0xF4F6F6, 0x2D3338), .two(0xF1F3F3, 0x1D2125)], startPoint: .top, endPoint: .bottom)).overlay { rim(s, 0.24, 0.05) }.shadow(color: .shade(0.6), radius: 14, y: 10).shadow(color: .shade(0.4), radius: 3, y: 2) }
    }
    func grouped<S: InsettableShape>(_ s: S) -> some View {
        background { s.fill(LinearGradient(colors: [.two(0xF4F6F6, 0x1C2024), .two(0xEEF0F1, 0x15181B)], startPoint: .top, endPoint: .bottom)).overlay { rim(s, 0.13, 0.03) }.shadow(color: .shade(0.5), radius: 8, y: 6) }
    }
    func sunk<S: InsettableShape>(_ s: S) -> some View {
        background { s.fill(.shadow(.inner(color: .shade(0.65), radius: 4, y: 2))).foregroundStyle(Color.two(0xD8DBDD, 0x090B0D)).overlay { s.strokeBorder(LinearGradient(colors: [.clear, .veil(0.11)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8) } }
    }
    // 次要的小按钮：比卡片再高一点点
    func knob<S: InsettableShape>(_ s: S) -> some View {
        background { s.fill(LinearGradient(colors: [.two(0xD8DCDE, 0x363C42), .two(0xD2D6D8, 0x272C31)], startPoint: .top, endPoint: .bottom)).overlay { rim(s, 0.26, 0.04) }.shadow(color: .shade(0.4), radius: 4, y: 3) }
    }
    private func rim<S: InsettableShape>(_ s: S, _ a: Double, _ b: Double) -> some View { s.strokeBorder(LinearGradient(stops: [.init(color: .two(0, 0xFFFFFF, 0.05, a), location: 0), .init(color: .two(0, 0xFFFFFF, 0.08, b), location: 0.35), .init(color: .two(0, 0xFFFFFF, 0.08, b), location: 1)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8).allowsHitTesting(false) }
}
// 一组：标题在外面，几行装在一块浮起来的板子里
struct Sheaf<V: View>: View {
    var title: String?
    @ViewBuilder var content: V
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title { Text(title).font(.system(size: 19, weight: .heavy)).padding(.leading, 4).padding(.top, 24).padding(.bottom, 10).accessibilityAddTraits(.isHeader) }
            VStack(spacing: 0) { Group(subviews: content) { xs in ForEach(Array(xs.enumerated()), id: \.element.id) { i, x in if i > 0 { Hair() }; x } } }.padding(.horizontal, 15).grouped(RoundedRectangle(cornerRadius: 20))
        }
    }
}
