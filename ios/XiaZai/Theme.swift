import SwiftUI

enum Theme {
    /// 唯一的强调色：低饱和的冰蓝
    static let accent = Color(red: 0.62, green: 0.80, blue: 1.0)
    static let secondaryText = Color.white.opacity(0.58)
}

extension View {
    /// 一块玻璃卡片
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 26, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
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

    /// 胶囊玻璃
    @ViewBuilder
    func glassCapsule(tint: Color? = nil, interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            let g: Glass = tint.map { Glass.regular.tint($0) } ?? .regular
            self.glassEffect(interactive ? g.interactive() : g, in: Capsule())
        } else {
            self.background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.5)))
        }
    }

    @ViewBuilder
    func glassButton() -> some View {
        if #available(iOS 26.0, *) { self.buttonStyle(.glass) } else { self.buttonStyle(.bordered) }
    }

    @ViewBuilder
    func glassProminentButton() -> some View {
        if #available(iOS 26.0, *) { self.buttonStyle(.glassProminent) } else { self.buttonStyle(.borderedProminent) }
    }
}

/// 一组玻璃靠近时会融在一起（iOS 26）
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

/// 背景：近黑底 + 两团缓慢呼吸的柔光，让玻璃有东西可以折射
struct AmbientBackground: View {
    @State private var breathe = false
    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.04, blue: 0.055)
            Circle()
                .fill(Theme.accent.opacity(0.30))
                .frame(width: 420, height: 420)
                .blur(radius: 120)
                .offset(x: breathe ? -120 : -90, y: breathe ? -300 : -260)
            Circle()
                .fill(Color(red: 0.75, green: 0.62, blue: 1.0).opacity(0.18))
                .frame(width: 380, height: 380)
                .blur(radius: 130)
                .offset(x: breathe ? 150 : 120, y: breathe ? 260 : 300)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) { breathe = true }
        }
    }
}

/// 视频封面：没有图时显示一块带图标的渐变
struct CoverImage: View {
    let url: String
    var symbol = "play.rectangle.fill"
    var body: some View {
        AsyncImage(url: URL(string: url)) { phase in
            if let img = phase.image {
                img.resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [Theme.accent.opacity(0.35), Color(red: 0.4, green: 0.32, blue: 0.6).opacity(0.35)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: symbol).font(.title2).foregroundStyle(.white.opacity(0.7))
                }
            }
        }
    }
}
