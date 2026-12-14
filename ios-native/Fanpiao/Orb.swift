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
    /// 6.7 钛环多转的角度（点一下转一圈）
    var ringTurn: Double = 0
    /// 6.7 今天目标都完成：里面的光是蛋白红、热量绿、钱蓝一起转（转到的角度）
    var swirl: Double? = nil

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
            if let swirl {
                // 6.7 三种颜色的光在珠子里一起转，中间一点白
                Circle()
                    .fill(AngularGradient(colors: [PS.pro, PS.kcal, PS.money, PS.pro], center: .center))
                    .frame(width: size * 0.74, height: size * 0.74)
                    .rotationEffect(.degrees(swirl))
                    .mask(Circle().fill(RadialGradient(colors: [.white, .white.opacity(0.55), .clear], center: .center, startRadius: 0, endRadius: size * 0.37)))
                    .blur(radius: size * 0.045)
                Circle()
                    .fill(RadialGradient(colors: [Color.white.opacity(0.95), Color.white.opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.16))
                    .frame(width: size * 0.4, height: size * 0.4)
            } else {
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
            }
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
            .rotationEffect(.degrees(-16 + ringTurn))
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

// MARK: - 6.7 钛与光第 3 步：会动的光球（首页右上角）
//
// 6 种状态（同一时间只有它一个主角在动，动的都是光）：
// 1. 平时：4 秒一次慢慢呼吸
// 2. 吃了一顿：里面的光先变成这顿最多的那种颜色（蛋白红 / 热量绿 / 钱蓝），珠子再弹一下（光先动），然后三环里的光跟着走
// 3. 今天目标都完成：三种颜色在珠子里一起转，放出一圈光波
// 4. 要提醒（今天花的超过预算）：光变成提醒橙，闪两下
// 5. 晚上 9 点以后：光变暖、变暗一点
// 6. 点它：钛环转一圈，下面冒出一句「饭票说」

@MainActor @Observable
final class OrbBus {
    static let shared = OrbBus()
    /// 吃了一顿：+1
    var pulse = 0
    var pulseColor = Color(hex: 0xdfe8ff)
    /// 截图 / 录屏：-fpOrbDemo 时自己点一下
    var demoTap = 0
    private init() {
        if LaunchArgs.has("-fpOrbDemo") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Double(LaunchArgs.value("-fpOrbDemo") ?? "") ?? 6))
                self.pulseColor = PS.pro; self.pulse += 1
                try? await Task.sleep(for: .seconds(2.6))
                self.demoTap += 1
            }
        }
    }
    /// 吃了一顿：这顿在蛋白、热量、饭钱里，占今天目标最多的是哪一种，光就变成那种颜色
    func ate(_ s: Totals, _ T: Targets, budget: Double) {
        let ps = s.p / max(1, T.protein), ks = s.kcal / max(1, T.kcal), cs = budget > 0 ? s.cost / budget : 0
        pulseColor = ps >= ks && ps >= cs ? PS.pro : (ks >= cs ? PS.kcal : PS.money)
        pulse += 1
    }
}

private struct WaveV { var s: CGFloat = 0.9; var o: Double = 0 }

struct LiveOrb: View {
    let h: HomeVM
    var size: CGFloat = 30
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var bus = OrbBus.shared
    @State private var breath = false
    @State private var flash: Color?
    @State private var turn = 0.0
    @State private var swirl = 0.0
    @State private var waves = 0
    @State private var blinks = 0
    @State private var line: String?
    @State private var lineID = 0

    private var night: Bool { model.hour >= 21 || model.hour < 5 }
    private var done: Bool {
        h.T.protein > 0 && h.eaten.p >= h.T.protein && h.eaten.kcal >= h.T.kcal * 0.9 && (h.budget <= 0 || h.eaten.cost <= h.budget + 0.05)
    }
    private var alert: Bool { h.budget > 0 && h.eaten.cost > h.budget + 0.05 }

    var body: some View {
        let base: Color = alert ? PS.warn : (night ? Color(hex: 0xfff0e2) : Color(hex: 0xdfe8ff))
        ZStack {
            // 全部完成：一圈三种颜色的光波往外散
            Circle()
                .stroke(AngularGradient(colors: [PS.pro, PS.kcal, PS.money, PS.pro], center: .center), lineWidth: 2)
                .frame(width: size * 1.15, height: size * 1.15)
                .keyframeAnimator(initialValue: WaveV(), trigger: waves) { v, k in
                    v.scaleEffect(k.s).opacity(k.o)
                } keyframes: { _ in
                    KeyframeTrack(\.s) { LinearKeyframe(0.9, duration: 0.01); CubicKeyframe(2.7, duration: 1.5) }
                    KeyframeTrack(\.o) { LinearKeyframe(0.95, duration: 0.01); CubicKeyframe(0, duration: 1.5) }
                }
            OrbView(size: size, light: flash ?? base, ringTurn: turn, swirl: done && !reduce ? swirl : nil)
                .opacity(night && flash == nil ? 0.86 : 1)
                // 平时 4 秒一次呼吸
                .scaleEffect(breath ? 1.035 : 0.975)
                .animation(reduce ? nil : .easeInOut(duration: 2).repeatForever(autoreverses: true), value: breath)
                // 吃了：光先变色，珠子晚一拍再弹
                .keyframeAnimator(initialValue: 1.0, trigger: bus.pulse) { v, s in
                    v.scaleEffect(s)
                } keyframes: { _ in
                    KeyframeTrack { LinearKeyframe(1.0, duration: 0.12); SpringKeyframe(1.22, duration: 0.22, spring: .snappy); SpringKeyframe(1.0, duration: 0.6, spring: .bouncy) }
                }
                // 提醒：闪两下
                .keyframeAnimator(initialValue: 1.0, trigger: blinks) { v, o in
                    v.opacity(o)
                } keyframes: { _ in
                    KeyframeTrack { CubicKeyframe(0.25, duration: 0.28); CubicKeyframe(1, duration: 0.32); CubicKeyframe(0.25, duration: 0.28); CubicKeyframe(1, duration: 0.4) }
                }
        }
        .frame(width: 44, height: 44)
        .contentShape(Circle())
        .onTapGesture { tap() }
        .sensoryFeedback(.impact(weight: .light), trigger: turn)
        .overlay(alignment: .topTrailing) {
            if let line {
                VStack(alignment: .leading, spacing: 3) {
                    Text("饭票说").font(.system(size: 11, weight: .heavy)).foregroundStyle(PS.ink3)
                    Text(line).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(width: 236, alignment: .leading)
                .glassCard(cornerRadius: 18)
                .offset(y: 50)
                .transition(.scale(scale: 0.5, anchor: .topTrailing).combined(with: .opacity))
                .id(lineID)
                .onTapGesture { withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { self.line = nil } }
            }
        }
        .onAppear {
            if !reduce { breath = true }
            if done { startSwirl(); waveOncePerDay() }
            if alert { DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { blinks += 1 } }
        }
        .onChange(of: done) { _, d in
            if d { startSwirl(); waves += 1 } else { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { swirl = 0 } }
        }
        .onChange(of: alert) { _, a in if a { blinks += 1 } }
        .onChange(of: bus.pulse) { _, _ in
            withAnimation(.easeOut(duration: 0.22)) { flash = bus.pulseColor }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) { withAnimation(.easeInOut(duration: 0.9)) { flash = nil } }
        }
        .onChange(of: bus.demoTap) { _, _ in tap() }
        .accessibilityLabel("饭票")
        .accessibilityHint("点一下听饭票说一句")
        .accessibilityAddTraits(.isButton)
    }

    private func startSwirl() {
        guard !reduce else { return }
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { swirl = 0 }
        withAnimation(.linear(duration: 7).repeatForever(autoreverses: false)) { swirl = 360 }
    }

    private func waveOncePerDay() {
        let k = "fp.orbWave", d = h.date
        guard UserDefaults.standard.string(forKey: k) != d else { return }
        UserDefaults.standard.set(d, forKey: k)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { waves += 1 }
    }

    /// 点一下：钛环转一圈，冒出一句
    private func tap() {
        withAnimation(.spring(response: 0.9, dampingFraction: 0.72)) { turn += 360 }
        let ls = CatTalk.lines(DayPlan(h, hour: model.hour), hour: model.hour)
        guard !ls.isEmpty else { return }
        let pick = ls[(lineID + 1) % ls.count].text
        lineID += 1
        withAnimation(.spring(response: 0.42, dampingFraction: 0.8).delay(0.15)) { line = pick }
        let id = lineID
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
            guard id == lineID else { return }
            withAnimation(.easeOut(duration: 0.35)) { line = nil }
        }
    }
}
