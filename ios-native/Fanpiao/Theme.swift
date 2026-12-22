import SwiftUI

/// 主题色：默认饭票红（和 Norg 框架一样），另外六个是 2.3.0 的低饱和色。
struct Accent: Identifiable, Hashable {
    let id: String
    let name: String
    let note: String
    let tint: Color
    let hi: Color
    let lo: Color
    let glowA: Color   // 背景主光
    let glowB: Color   // 背景冷光

    /// 6.35 暖色真材料界面里默认的主题色是旧黄铜（图表、「完成」、选中的框都跟着它），不再是红
    private static let brass = Accent(id: "", name: "旧黄铜", note: "默认：暖灯下的旧黄铜", tint: Color(hex: 0xe0a867), hi: Color(hex: 0xf2cf98), lo: Color(hex: 0x7d4c26), glowA: Color(hex: 0x4a3018), glowB: Color(hex: 0x2a1c12))
    static var all: [Accent] { Warm.tex ? [brass] + classic.dropFirst() : classic }
    private static let classic: [Accent] = [
        Accent(id: "", name: "饭票红", note: "默认的那一抹红", tint: Color(hex: 0xf04d58), hi: Color(hex: 0xff8a90), lo: Color(hex: 0x9a2a32), glowA: Color(hex: 0x5a1a20), glowB: Color(hex: 0x2a1a24)),
        Accent(id: "dusk", name: "暮", note: "傍晚天边的灰粉", tint: Color(hex: 0xd0928f), hi: Color(hex: 0xe8b7aa), lo: Color(hex: 0x8b5860), glowA: Color(hex: 0x7a4f4f), glowB: Color(hex: 0x3a4a63)),
        Accent(id: "sea", name: "雾", note: "清晨湖面的雾蓝", tint: Color(hex: 0x8dadd7), hi: Color(hex: 0xbbcaf0), lo: Color(hex: 0x4e7391), glowA: Color(hex: 0x3f5a7c), glowB: Color(hex: 0x56456e)),
        Accent(id: "berry", name: "玫", note: "压干的玫瑰", tint: Color(hex: 0xc58ba1), hi: Color(hex: 0xe3b1c0), lo: Color(hex: 0x87516a), glowA: Color(hex: 0x744d5e), glowB: Color(hex: 0x4a4366)),
        Accent(id: "pine", name: "苔", note: "石头上的青苔", tint: Color(hex: 0x8db69f), hi: Color(hex: 0xaed4c8), lo: Color(hex: 0x5b775f), glowA: Color(hex: 0x46604f), glowB: Color(hex: 0x3a4c60)),
        Accent(id: "iris", name: "藤", note: "褪了色的紫藤", tint: Color(hex: 0xab9bcb), hi: Color(hex: 0xd0bde6), lo: Color(hex: 0x6a5b8a), glowA: Color(hex: 0x5a4c78), glowB: Color(hex: 0x3a4d68)),
        Accent(id: "persimmon", name: "沙", note: "午后的沙色", tint: Color(hex: 0xcaab88), hi: Color(hex: 0xe5ceae), lo: Color(hex: 0x8a6c50), glowA: Color(hex: 0x6e5a44), glowB: Color(hex: 0x3c4a62)),
    ]
    static func of(_ id: String) -> Accent { all.first { $0.id == id } ?? all[0] }
}

/// 三大营养、日型等语义色（低饱和，和 2.3.0 一致）
enum Palette {
    static let protein = Color(hex: 0xa9c79a)
    static let carb = Color(hex: 0x93b6d9)
    static let fat = Color(hex: 0xd4bf8f)
    static let sodium = Color(hex: 0xa9a6d6)
    static let fiber = Color(hex: 0x98c4a4)
    static let good = Color(hex: 0x8fcaa5)
    static let warn = Color(hex: 0xd9c38a)
    static let bad = Color(hex: 0xdb9a95)
    static func kind(_ k: String?) -> Color {
        switch k { case "H": return Color(hex: 0xd99c8a); case "L": return Color(hex: 0x86bfc4); default: return Color(hex: 0xd4bc86) }
    }
    static let ink2 = Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.62)
    static let ink3 = Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.34)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255, opacity: alpha)
    }
}

/// 整个 App 的底：纯黑，背后几团很淡的主题色柔光（和 2.3.0 网页版同一个思路）
struct Backdrop: View {
    let accent: Accent
    /// 专属功能的弹页还是原来的冷光底
    var cold = false
    var body: some View {
        if Warm.tex && !cold {
            // 6.35 其他页的底也是暖近黑
            WarmBG()
        } else if Look.ti && accent.id.isEmpty {
            // 6.5 钛与光：纯黑里飘着几团很淡的冷白光雾（玻璃卡片要有东西可以透、可以折射，不然发灰）
            ZStack {
                Color.black
                // 6.15 底图（ChatGPT 画的）：黑底上几团慢慢散开的冷白、钛银光，带一点拉丝纹和颗粒，
                // 玻璃卡片下面终于有东西可以透。和光雾一起往反方向挪（比光雾多放大一点，挪的时候不露边）
                if let bg = UIImage(named: "bgTi") {
                    // 放进 overlay：撑满的图不会把整页撑大（6.10.2 的坑）
                    Color.clear.overlay {
                        Image(uiImage: bg).resizable().scaledToFill()
                            .scaleEffect(1.12)
                            .opacity(0.9)
                            .modifier(MistParallax())
                    }
                    .clipped()
                    .accessibilityHidden(true)
                }
                // 6.6 光雾在最远的一层：手机一歪往反方向挪一点（比卡片上的光动得少）
                ZStack {
                    RadialGradient(colors: [Color(hex: 0x8e9bb0).opacity(0.22), .clear], center: UnitPoint(x: 0.1, y: -0.02), startRadius: 0, endRadius: 380)
                    RadialGradient(colors: [Color(hex: 0x6f7480).opacity(0.18), .clear], center: UnitPoint(x: 1.05, y: 0.42), startRadius: 0, endRadius: 360)
                    RadialGradient(colors: [Color(hex: 0x4a4f5a).opacity(0.22), .clear], center: UnitPoint(x: 0.0, y: 0.95), startRadius: 0, endRadius: 340)
                }
                .modifier(MistParallax())
            }
            .ignoresSafeArea()
        } else if Look.gold && accent.id.isEmpty {
            ZStack {
                Color.black
                // 6.2 不再铺金色的光（黑底上一层淡金会发橄榄色），只留一点中性灰的光
                RadialGradient(colors: [Color(hex: 0x2c2c2e).opacity(0.5), .clear], center: UnitPoint(x: 0, y: -0.05), startRadius: 0, endRadius: 420)
                RadialGradient(colors: [Color(hex: 0x3a3a3c).opacity(0.35), .clear], center: UnitPoint(x: 1.1, y: 0.3), startRadius: 0, endRadius: 400)
            }
            .ignoresSafeArea()
        } else {
        ZStack {
            Color(hex: 0x0c0a0b)
            RadialGradient(colors: [accent.glowA.opacity(0.55), .clear], center: UnitPoint(x: 0, y: -0.05), startRadius: 0, endRadius: 420)
            RadialGradient(colors: [accent.glowB.opacity(0.6), .clear], center: UnitPoint(x: 1.1, y: 0.3), startRadius: 0, endRadius: 400)
            RadialGradient(colors: [Color(hex: 0x4d4436).opacity(0.35), .clear], center: UnitPoint(x: -0.1, y: 1.05), startRadius: 0, endRadius: 360)
        }
        .ignoresSafeArea()
        }
    }
}

// ---------- 液态玻璃：iOS 26 用苹果原生的 glassEffect，老系统退回到磨砂材质 ----------

extension View {
    /// 一块玻璃卡片。tint 不为空时是带颜色的玻璃。
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 26, tint: Color? = nil, interactive: Bool = false) -> some View {
        if Look.ti {
            // 6.5 钛与光：磨砂玻璃。半透明 + 顶上一层亮 + 一圈切面反光 + 下面的影子（浮在背景上）
            // 6.6 第 2 步：光跟着手机走、按下去陷进去、滑到屏幕边往后倒（见 TiGlass）
            self.modifier(TiGlass(r: cornerRadius, tint: tint))
        } else if Look.gold {
            // 6.1.2 黑金：卡片是实心的深灰（#1C1C1E，和 Msats、苹果「健身」一样），纯黑底上玻璃没东西可折射，看起来发灰发脏
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            self.background {
                ZStack {
                    shape.fill(Color(hex: 0x1c1c1e))
                    if let tint { shape.fill(tint.opacity(0.3)) }
                    shape.strokeBorder(.white.opacity(0.07), lineWidth: 0.5)
                }
            }
            .contentShape(shape)
        } else if #available(iOS 26.0, *) {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            let g: Glass = tint.map { Glass.regular.tint($0) } ?? .regular
            self.glassEffect(interactive ? g.interactive() : g, in: shape)
        } else {
            self.background {
                let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint { shape.fill(tint.opacity(0.25)) }
                    shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
                }
            }
        }
    }

    /// 胶囊形的玻璃（小按钮、标签）
    @ViewBuilder
    func glassCapsule(tint: Color? = nil, interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            let g: Glass = tint.map { Glass.regular.tint($0) } ?? .regular
            self.glassEffect(interactive ? g.interactive() : g, in: Capsule())
        } else {
            self.background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().fill((tint ?? .clear).opacity(0.3))).overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.5)))
        }
    }

    /// 普通玻璃按钮
    @ViewBuilder
    func glassButton() -> some View {
        if #available(iOS 26.0, *) { self.buttonStyle(.glass) } else { self.buttonStyle(.bordered) }
    }

    /// 主按钮：带主题色的玻璃
    @ViewBuilder
    func glassProminentButton() -> some View {
        // 6.33 系统的 glassProminent 一律写白字，钛银配色里按钮是银白的，白底白字看不见（进货、AI 设置、加上……）
        self.buttonStyle(SolidButton())
    }

    /// 往下滑时底栏缩成一个小圆（iOS 26）
    @ViewBuilder
    func minimizeTabBarOnScroll() -> some View {
        if #available(iOS 26.0, *) { self.tabBarMinimizeBehavior(.onScrollDown) } else { self }
    }
}

/// 把几块玻璃放在一组，让它们一起渲染、靠近时融在一起（iOS 26 的 GlassEffectContainer）
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) { GlassEffectContainer(spacing: spacing) { content } } else { content }
    }
}

/// 6.33 主按钮：底是配色的主色，字是在这个底上看得清的颜色
struct SolidButton: ButtonStyle {
    @Environment(\.isEnabled) private var on
    /// 6.34 真材料的页面里主按钮是琥珀色
    @Environment(\.warmTex) private var tex
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(tex != nil ? Warm.onAmber : PS.onRed)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(Capsule().fill(tex != nil ? Warm.amber : PS.red))
            .opacity(on ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
