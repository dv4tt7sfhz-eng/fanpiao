import SwiftUI

// MARK: - 6.5 钛金属光球（代替管饭猫）
//
// 一颗透明的玻璃珠，里面有一团光；外面斜着绕一道细细的钛金属环。
// 第 1 步先放不会动的样子（占位）；第 3 步再加呼吸、弹跳、变色、光波这些状态。

struct OrbView: View {
    var size: CGFloat = 44
    /// 里面那团光的颜色（以后按状态换：吃了蛋白多是红、完成目标三种颜色……）
    var light: Color = Color(hex: 0xdfe8ff)
    /// 外面那一圈淡淡的光晕
    var halo = true

    var body: some View {
        ZStack {
            if halo {
                Circle()
                    .fill(RadialGradient(colors: [light.opacity(0.28), light.opacity(0)], center: .center, startRadius: size * 0.3, endRadius: size * 0.85))
                    .frame(width: size * 1.7, height: size * 1.7)
            }
            ring(back: true)
            // 玻璃珠：中间透出光，越往边越暗
            Circle()
                .fill(RadialGradient(colors: [Color(hex: 0x1b1e25), Color(hex: 0x07080b)], center: UnitPoint(x: 0.5, y: 0.6), startRadius: 0, endRadius: size * 0.6))
                .frame(width: size, height: size)
            // 里面的光：一团亮的核 + 一团偏下的柔光
            Circle()
                .fill(RadialGradient(colors: [Color.white.opacity(0.95), light.opacity(0.75), light.opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.34))
                .frame(width: size * 0.8, height: size * 0.8)
                .offset(x: -size * 0.04, y: -size * 0.02)
            Circle()
                .fill(RadialGradient(colors: [light.opacity(0.55), light.opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.3))
                .frame(width: size * 0.62, height: size * 0.62)
                .offset(x: size * 0.12, y: size * 0.16)
                .blur(radius: size * 0.05)
            // 玻璃的边：左上亮、右下暗
            Circle()
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.75), .white.opacity(0.08), .white.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(1, size * 0.025))
                .frame(width: size, height: size)
            // 左上角的高光点（6.6 跟着手机走：玻璃珠转着接光）
            OrbGlint(size: size)
            ring(back: false)
        }
        .frame(width: size * 1.4, height: size * 1.4)
        .accessibilityHidden(true)
    }

    /// 钛金属环：后半圈画在珠子后面（被挡住），前半圈画在珠子前面
    private func ring(back: Bool) -> some View {
        Ellipse()
            .trim(from: back ? 0.5 : 0, to: back ? 1 : 0.5)
            .stroke(LinearGradient(colors: [Color(hex: 0xf5f5f7), Color(hex: 0x8e8e93), Color(hex: 0xe5e5ea), Color(hex: 0x5c5d62)], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: max(1.5, size * 0.055), lineCap: .round))
            .frame(width: size * 1.34, height: size * 0.4)
            .rotationEffect(.degrees(-16))
            .opacity(back ? 0.55 : 1)
    }
}

/// 6.6 光球上的高光点：手机一歪，反光在玻璃珠上滑（只有光在动，珠子不动）
private struct OrbGlint: View {
    let size: CGFloat
    @State private var m = Tilt.shared
    var body: some View {
        let live = Depth.on
        let rx = CGFloat(live ? m.roll : 0), py = CGFloat(live ? m.pitch : 0)
        Ellipse()
            .fill(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.2)], startPoint: .top, endPoint: .bottom))
            .frame(width: size * 0.3, height: size * 0.16)
            .rotationEffect(.degrees(Double(-28 + rx * 16)))
            .offset(x: -size * 0.19 + rx * size * 0.11, y: -size * 0.26 + py * size * 0.06)
            .onAppear { if live { m.start() } }
    }
}
