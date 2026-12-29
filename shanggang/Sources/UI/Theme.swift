import SwiftUI
import AVFoundation
import UIKit

extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1) }
    // 两套颜色：前面是白天（手机浅色），后面是深色。名字按深色那套叫
    static func two(_ light: UInt32, _ dark: UInt32, _ a: Double = 1, _ b: Double = 1) -> Color {
        func c(_ h: UInt32, _ o: Double) -> UIColor { UIColor(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: CGFloat(o)) }
        let l = c(light, a), d = c(dark, b); return Color(UIColor { $0.userInterfaceStyle == .light ? l : d })
    }
    static let ink = two(0xE4E6E7, 0x050607)      // 底
    static let chalk = two(0x0B0C0D, 0xF1F2EE)    // 字和主要按钮
    static let slate = two(0xD2D6D8, 0x1E2327)    // 次要按钮
    static let soft = two(0x34393C, 0xD5D9DB)
    static let mute = two(0x5A6064, 0xA3ACB3)
    static let tired = two(0x40464A, 0xB4BBC0)    // 还没歇好、要留意的话
    static let on = two(0x2A2E31, 0x99A1A7)       // 开关打开
    static let sheet = two(0xE4E6E7, 0x0E1113)    // 从底下弹上来的
    static func veil(_ o: Double) -> Color { two(0x000000, 0xFFFFFF, o * 0.8, o) }       // 很淡的一层
    static func shade(_ o: Double) -> Color { two(0x000000, 0x000000, o * 0.16, o) }     // 影子
}
extension Font {
    static func hei(_ s: CGFloat) -> Font { .custom("ShanggangHei-Black", fixedSize: s) }
    static func num(_ s: CGFloat) -> Font { .custom("BarlowCondensed-SemiBold", fixedSize: s) }
}

struct Press: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.scaleEffect(c.isPressed ? 0.965 : 1).opacity(c.isPressed ? 0.86 : 1).animation(.easeOut(duration: 0.14), value: c.isPressed)
    }
}
// 大按钮：白的是主要的，灰的是次要的
struct BigButton: View {
    var title: String
    var main = true
    var height: CGFloat = 60
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 19, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(main ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: height)
                .background { if main { Capsule().fill(Color.key).shadow(color: .shade(0.5), radius: 10, y: 6) } else { Color.clear.knob(Capsule()) } }
        }.buttonStyle(Press())
    }
}
struct Chip: View {
    var title: String
    var on: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .medium)).lineLimit(1).fixedSize()
                .foregroundStyle(on ? Color.ink : Color.chalk).padding(.horizontal, 18).frame(height: 44)
                .background(on ? Color.chalk : Color.slate, in: Capsule())
        }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
    }
}
struct RoundButton: View {
    var icon: String
    var label: String
    var w: CGFloat = 60
    var h: CGFloat = 60
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 21, weight: .semibold)).foregroundStyle(Color.chalk).frame(width: w, height: h).knob(Capsule())
        }.buttonStyle(Press()).buttonRepeatBehavior(.enabled).accessibilityLabel(label)
    }
}
struct BackButton: View {
    @Environment(\.dismiss) private var dismiss
    var label = "返回"
    var action: (() -> Void)?
    var body: some View {
        Button { Glide.shared.tapped = Date(); if let action { action() } else { dismiss() } } label: {
            Image(systemName: "chevron.left").font(.system(size: 21, weight: .semibold)).foregroundStyle(Color.chalk).frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(label)
    }
}

// 顶上的大照片：有视频就放视频，没有就放同一张照片
struct Backdrop: View {
    var name: String
    var video: String?
    var loop = true
    var sound = false
    var lift: CGFloat = 0                      // 往上挪多少
    var ratio: CGFloat = 16.0 / 9.0
    var stops: [Gradient.Stop]
    var flat = false                           // 放在会滚动的页面里时，不自己伸到屏幕顶
    var onEnd: (() -> Void)?
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = w * (wide.contains(name) ? 1.5 : ratio)
            ZStack(alignment: .top) {
                Color.ink
                Pic(name, live: true, video: video, loop: loop, sound: sound, onEnd: onEnd).scaledToFill().frame(width: w, height: h).clipped()
                    .offset(y: -lift)
                LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom).frame(height: g.size.height)
            }.frame(width: w, height: g.size.height, alignment: .top).clipped()
        }.ignoresSafeArea(edges: flat ? [] : .all).accessibilityHidden(true)
    }
}
// 截图时用的开关
func arg(_ s: String) -> Bool { let a = ProcessInfo.processInfo.arguments; return a.contains("-sgDemo") && a.contains(s) }
func stop(_ o: Double, _ at: Double) -> Gradient.Stop { .init(color: Color.ink.opacity(o), location: at) }

// 放视频：背景的循环放、不出声；开场和练完的放一遍、出声
struct Clip: UIViewRepresentable {
    var url: URL
    var loop: Bool
    var sound: Bool
    var onEnd: (() -> Void)?
    final class V: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var pl: AVPlayerLayer { layer as! AVPlayerLayer }
        var looper: AVPlayerLooper?
        var tokens: [NSObjectProtocol] = []
        var watch: NSKeyValueObservation?
    }
    func makeUIView(context: Context) -> V {
        let v = V(); v.isUserInteractionEnabled = false; v.alpha = 0
        let p = AVQueuePlayer(); p.isMuted = !sound; p.preventsDisplaySleepDuringVideoPlayback = false; p.audiovisualBackgroundPlaybackPolicy = .pauses
        let item = AVPlayerItem(url: url)
        if loop { v.looper = AVPlayerLooper(player: p, templateItem: item) } else { p.actionAtItemEnd = .pause; p.insert(item, after: nil) }
        v.pl.player = p; v.pl.videoGravity = .resizeAspectFill
        v.watch = v.pl.observe(\.isReadyForDisplay, options: [.initial, .new]) { l, _ in
            if l.isReadyForDisplay { DispatchQueue.main.async { UIView.animate(withDuration: 0.25) { v.alpha = 1 } } }
        }
        let c = NotificationCenter.default
        if !loop, let onEnd { v.tokens.append(c.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { _ in onEnd() }) }
        v.tokens.append(c.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak p] _ in if loop { p?.play() } })
        // 系统里开了“减弱动态效果”就停在第一帧
        if !(loop && UIAccessibility.isReduceMotionEnabled) { p.play() }
        return v
    }
    func updateUIView(_ v: V, context: Context) {}
    static func dismantleUIView(_ v: V, coordinator: ()) {
        v.tokens.forEach { NotificationCenter.default.removeObserver($0) }; v.watch = nil; v.looper?.disableLooping(); v.pl.player?.pause(); v.pl.player = nil
    }
}

// 声音和震动
enum Feel {
    private static var player: AVAudioPlayer?
    static func prepare() { try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers]) }   // 不打断你自己放的歌，静音键管用
    static func tap(_ s: Settings) { if s.buzz { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() } }
    static func tick(_ s: Settings) { if s.buzz { UISelectionFeedbackGenerator().selectionChanged() } }
    static func restOver(_ s: Settings) {
        if s.buzz { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        guard s.sound, let u = Bundle.main.url(forResource: "clink", withExtension: "wav") else { return }
        player = try? AVAudioPlayer(contentsOf: u); player?.play()
    }
}

// 藏了系统的顶栏以后，从左边往右滑还能返回
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() { super.viewDidLoad(); interactivePopGestureRecognizer?.delegate = self }
    public func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { viewControllers.count > 1 }
}

let looks: Set<String> = ["legs", "push", "pull", "rest", "run", "arm", "shoulder", "stairs", "stretch", "pushup", "bike", "rope", "longroad", "interval", "morning", "night", "barbell"]
func photo(_ look: String) -> String { looks.contains(look) ? look : "legs" }
// 3:4 的照片，放大一点铺满上半屏
let wide: Set<String> = ["run", "arm", "shoulder", "stairs", "stretch", "pushup", "bike", "rope", "longroad", "interval", "morning", "night"]
func video(_ look: String) -> String? { ["legs": "clip02", "push": "clip03", "pull": "clip04", "rest": "clip05"][look] }
func dayText(_ d: Date, now: Date) -> String {
    let n = Engine.days(d, now)
    if n == 0 { return "今天" }; if n == 1 { return "昨天" }
    if n < 7, n > 0 { return Engine.dayNames[Engine.weekday(d)] }
    let c = Engine.cal.dateComponents([.month, .day], from: d); return "\(c.month ?? 1) 月 \(c.day ?? 1) 日"
}

// 往下滑以后，状态栏后面垫一层黑，字不会叠在一起
struct TopFade: ViewModifier {
    var more: CGFloat = 0
    @State private var on = false
    private var bar: CGFloat { (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow?.safeAreaInsets.top) ?? 54 }
    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 90 } action: { _, v in withAnimation(.easeOut(duration: 0.22)) { on = v } }
            .overlay(alignment: .top) { LinearGradient(stops: [stop(1, 0), stop(0.88, 0.66), stop(0, 1)], startPoint: .top, endPoint: .bottom).frame(height: bar + 12 + more).opacity(on ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true) }
    }
}
extension View { func topFade(_ more: CGFloat = 0) -> some View { modifier(TopFade(more: more)) } }
// 上面一张照片，下面往下滑：照片跟着走，返回按钮留在原地
struct PhotoPage<C: View>: View {
    var name: String
    var head: CGFloat
    var ratio: CGFloat = 4.0 / 3
    var back = true
    var bottom = false
    @ViewBuilder var content: C
    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                ZStack(alignment: .top) {
                    GeometryReader { g in
                        Pic(name, live: true).scaledToFill().frame(width: g.size.width, height: g.size.width * ratio)
                            .overlay(LinearGradient(stops: [stop(0.4, 0), stop(0.05, 0.16), stop(0.15, 0.42), stop(1, 0.92)], startPoint: .top, endPoint: .bottom))
                    }.accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) { Color.clear.frame(height: head); content }.padding(.horizontal, 24).padding(.bottom, 34)
                }
            }.scrollIndicators(.hidden).defaultScrollAnchor(bottom ? .bottom : .top).topFade(44).ignoresSafeArea(edges: .top)
            if back { HStack { BackButton(); Spacer() }.padding(.horizontal, 12) }
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(head + 60)
    }
}

func whole(_ v: Double) -> String { Engine.num(v.rounded()) }
struct Slab<V: View>: View {   // 深色卡片
    var pad: CGFloat = 16
    @ViewBuilder var content: V
    var body: some View { content.padding(pad).frame(maxWidth: .infinity, alignment: .leading).background(Color.two(0xF4F5F5, 0x101417), in: RoundedRectangle(cornerRadius: 20)).foregroundStyle(Color.chalk) }
}
struct Line: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: .init(x: r.minX, y: r.midY)); $0.addLine(to: .init(x: r.maxX, y: r.midY)) } } }
struct Torn: Shape {   // 下边撕成锯齿
    func path(in r: CGRect) -> Path { var p = Path(); let n = 13, w = r.width / CGFloat(n); p.move(to: r.origin); p.addLine(to: .init(x: r.maxX, y: r.minY)); p.addLine(to: .init(x: r.maxX, y: r.maxY - 6))
        for i in 0..<n { let x = r.maxX - CGFloat(i) * w; p.addLine(to: .init(x: x - w / 2, y: r.maxY)); p.addLine(to: .init(x: x - w, y: r.maxY - 6)) }; p.closeSubpath(); return p }
}
