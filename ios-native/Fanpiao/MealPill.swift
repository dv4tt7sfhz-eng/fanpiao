import SwiftUI
import UIKit

// 4.5.0（31）：整页打开时，底栏上的玻璃浮窗不再和整页底部的红色大按钮叠在一起。
// 打开那一刻：系统浮窗藏起来，换成一条长得一模一样的玻璃条，从原来的位置飞到整页上面停好
// （红色大按钮同时从卡片里往下长到底部——两个正好上下换了位置）。
// 安排三餐整页往上滑时，它跟大标题一起收进顶栏，缩成一颗小胶囊；滑回来再展开。
// 收起整页：玻璃条飞回底栏，落稳后再把系统浮窗放出来、替身淡掉，看不出换了一个。

// MARK: - 浮窗显示什么

struct PillInfo: Equatable {
    var slot: String?
    var title: String
    var sub: String
    var icon: String
}

@MainActor
enum PillText {
    /// 从现在这个钟点往后，第一顿还有没打勾的
    static func next(_ model: AppModel) -> Meal? {
        guard let h = model.home else { return nil }
        let order = ["b", "l", "d", "s"]
        let start = order.firstIndex(of: Route.guessSlot()) ?? 0
        let rotated = Array(order[start...]) + Array(order[..<start])
        for s in rotated {
            if let meal = h.meals.first(where: { $0.slot == s }), !meal.skip, meal.items.contains(where: { !$0.done }) { return meal }
        }
        return nil
    }

    /// 下一顿：「午餐 · 3 样」+「约 839 kcal · 蛋白 33 g」
    static func meal(_ model: AppModel) -> PillInfo {
        let n = next(model)
        return PillInfo(slot: n?.slot, title: title(model, n), sub: sub(model, n), icon: n.map { slotIcon($0.slot) } ?? "checkmark.seal.fill")
    }

    /// 底栏浮窗：在「此刻」显示下一顿；在别的页显示此刻的场景（点了回「此刻」）
    static func accessory(_ model: AppModel, tab: Int) -> PillInfo {
        var p = meal(model)
        if tab != 4 {
            let key = model.sceneKey
            p.title = L.scNames[key] ?? p.title
            p.icon = L.scIcons[key] ?? "sparkles"
        }
        return p
    }

    private static func title(_ model: AppModel, _ n: Meal?) -> String {
        guard let h = model.home else { return L.noPlanYet }
        if let n { return L.nextTitle(n.name, n.items.filter { !$0.done }.count) }
        return h.meals.flatMap(\.items).isEmpty ? L.noPlanYet : L.allDone
    }

    private static func sub(_ model: AppModel, _ n: Meal?) -> String {
        guard let h = model.home else { return L.noPlanSub }
        if let n {
            let left = n.items.filter { !$0.done }
            return L.nextSub(left.reduce(0) { $0 + $1.kcal }, left.reduce(0) { $0 + $1.p })
        }
        return h.meals.flatMap(\.items).isEmpty ? L.noPlanSub : L.allDoneSub(h.eaten.kcal, h.eaten.p)
    }
}

// MARK: - 浮窗长什么样（几种大小之间连续变形，不是突然换一个）

struct PillLook {
    var thumb: Double
    var radius: Double
    var icon: Double
    var title: Double
    var sub: Double
    var cam: Double
    var check: Double
    var checkW: Double
    var gap: Double
    var lead: Double
    var trail: Double

    /// 底栏上展开的样子（和原来的系统浮窗一模一样）
    static let full = PillLook(thumb: 34, radius: 9, icon: 15, title: 14, sub: 1, cam: 1, check: 18, checkW: 36, gap: 12, lead: 10, trail: 8)
    /// 底栏缩小、挤到标签旁边时
    static let inline = PillLook(thumb: 34, radius: 9, icon: 15, title: 13, sub: 0, cam: 0, check: 15, checkW: 36, gap: 8, lead: 6, trail: 4)
    /// 饮食整页顶栏里：一行字 + 勾 + 相机
    static let bar = PillLook(thumb: 30, radius: 15, icon: 13.5, title: 14, sub: 0, cam: 1, check: 16, checkW: 34, gap: 10, lead: 7, trail: 5)
    /// 安排三餐整页往上滑、收进顶栏的小胶囊：一行字 + 勾
    static let chip = PillLook(thumb: 25, radius: 12.5, icon: 11.5, title: 12.5, sub: 0, cam: 0, check: 14, checkW: 27, gap: 5, lead: 4, trail: 2)

    func to(_ o: PillLook, _ t: Double) -> PillLook {
        func l(_ a: Double, _ b: Double) -> Double { a + (b - a) * t }
        return PillLook(thumb: l(thumb, o.thumb), radius: l(radius, o.radius), icon: l(icon, o.icon), title: l(title, o.title),
                        sub: l(sub, o.sub), cam: l(cam, o.cam), check: l(check, o.check), checkW: l(checkW, o.checkW),
                        gap: l(gap, o.gap), lead: l(lead, o.lead), trail: l(trail, o.trail))
    }
}

func sstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = cl((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
}

func lerpRect(_ a: CGRect, _ b: CGRect, _ t: Double) -> CGRect {
    CGRect(x: a.minX + (b.minX - a.minX) * t, y: a.minY + (b.minY - a.minY) * t,
           width: a.width + (b.width - a.width) * t, height: a.height + (b.height - a.height) * t)
}

/// 浮窗里面：左边红色小图标、中间一两行字、右边勾和相机。底栏浮窗和整页上的玻璃条用的是同一个，所以替身和原来的分不出来。
struct PillFace: View {
    let a: PillInfo
    /// 停到整页上时换成的内容（nil = 不换）
    var b: PillInfo? = nil
    /// 0 = 显示 a，1 = 显示 b（飞到半路换字、换图标）
    var mix: Double = 0
    var look: PillLook = .full
    var showCheck: Bool
    var onEat: () -> Void
    var onSnap: () -> Void
    var onTap: () -> Void

    var body: some View {
        let lk = look
        let t = b == nil ? 0 : sstep(0.35, 0.65, mix)
        let bb = b ?? a
        let sub = cl(lk.sub, 0, 1)
        let cam = cl(lk.cam, 0, 1)
        HStack(spacing: max(0, lk.gap)) {
            ZStack {
                RoundedRectangle(cornerRadius: max(0, lk.radius), style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0xff6b73), Color(hex: 0x9a2a32)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: a.icon)
                    .contentTransition(.symbolEffect(.replace))
                    .opacity(1 - t)
                    .scaleEffect(1 - 0.35 * t)
                if b != nil {
                    Image(systemName: bb.icon)
                        .contentTransition(.symbolEffect(.replace))
                        .opacity(t)
                        .scaleEffect(0.65 + 0.35 * t)
                }
            }
            .font(.system(size: max(1, lk.icon), weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: max(0, lk.thumb), height: max(0, lk.thumb))

            VStack(alignment: .leading, spacing: 1) {
                ZStack(alignment: .leading) {
                    // 换字：旧的往上淡出、新的从下面淡入，中间带一点模糊，不会两行字叠在一起
                    Text(a.title)
                        .opacity(1 - t)
                        .blur(radius: 3 * t)
                        .offset(y: -9 * t)
                    if b != nil {
                        Text(bb.title)
                            .opacity(t)
                            .blur(radius: 3 * (1 - t))
                            .offset(y: 9 * (1 - t))
                    }
                }
                .font(.system(size: max(1, lk.title), weight: .semibold))
                .lineLimit(1)
                .contentTransition(.numericText())
                if sub > 0.01 {
                    Text(t < 0.5 ? a.sub : bb.sub)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                        .frame(height: sub < 0.99 ? CGFloat(15 * sub) : nil, alignment: .top)
                        .clipped()
                        .opacity(sub)
                }
            }
            Spacer(minLength: 2)
            if showCheck {
                Button(action: onEat) {
                    Image(systemName: "checkmark")
                        .font(.system(size: max(1, lk.check), weight: .bold))
                        .frame(width: max(0, lk.checkW), height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("这一顿吃了")
            }
            if cam > 0.01 {
                Button(action: onSnap) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: 36 * cam)
                .clipped()
                .opacity(cam)
                .allowsHitTesting(cam > 0.5)
                .accessibilityLabel("拍照记录")
            }
        }
        .padding(.leading, max(0, lk.lead))
        .padding(.trailing, max(0, lk.trail))
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }
}

// MARK: - 量系统浮窗在屏幕上的位置

/// 系统浮窗里塞一个看不见的小 UIView；打开整页那一刻问它「你在屏幕哪儿」，替身就画在一模一样的地方
@MainActor
enum AccessoryAnchor {
    private struct Ref { weak var v: UIView? }
    private static var refs: [Ref] = []

    static func add(_ v: UIView) {
        refs.removeAll { $0.v == nil || $0.v === v }
        refs.append(Ref(v: v))
    }

    /// 浮窗在窗口里的位置（点）；量不到（iOS 18、浮窗藏着）就是 nil
    static func frame() -> CGRect? {
        for r in refs.reversed() {
            guard let v = r.v, let win = v.window, visible(v) else { continue }
            let f = v.convert(v.bounds, to: win)
            if f.width > 60, f.height > 24, f.midY > win.bounds.height * 0.5 { return f }
        }
        return nil
    }

    private static func visible(_ v: UIView) -> Bool {
        var x: UIView? = v
        while let c = x {
            if c.isHidden || c.alpha < 0.05 { return false }
            x = c.superview
        }
        return true
    }

    /// 截图检查用（-fpProbe）：把浮窗外面一层层的 UIView 打到日志里
    static func dump() {
        guard let v = refs.last?.v, let win = v.window else { NSLog("FPPROBE none"); return }
        var x: UIView? = v
        var i = 0
        while let c = x, i < 16 {
            let f = c.convert(c.bounds, to: win)
            NSLog("FPPROBE %ld %@ x=%.1f y=%.1f w=%.1f h=%.1f r=%.1f a=%.2f", i, String(describing: type(of: c)), f.minX, f.minY, f.width, f.height, c.layer.cornerRadius, c.alpha)
            x = c.superview
            i += 1
        }
    }
}

struct AccessoryProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> ProbeView {
        let v = ProbeView()
        v.isUserInteractionEnabled = false
        v.backgroundColor = .clear
        return v
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {}

    final class ProbeView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { AccessoryAnchor.add(self) }
        }
    }
}

// MARK: - 画在整个 App 最上层的那条玻璃条（比底栏、系统浮窗都高，所以起飞那一刻能正好盖住原来的）

struct MealPillLayer: View {
    let k: Double
    @Environment(TodayMotion.self) private var m
    @Environment(UIState.self) private var ui
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack(alignment: .topLeading) {
            if m.pillOn && ui.tab == 0 {
                MealPill(fly: m.fly, from: m.accRect, kind: m.pillKind,
                         o: m.pillKind == "sheet" ? m.sheetScroll : 0,
                         c: m.pillKind == "sheet" ? m.collapse : 0,
                         left: leftEnd, k: k)
                    .transition(.opacity)
            }
            if LaunchArgs.has("-fpProbe") { ProbeOutline() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.55), trigger: m.pillLand)
    }

    /// 顶栏左边（返回键 + 收起来的大标题、日期）大概占到哪（设计点）：小胶囊别压到字
    private var leftEnd: Double {
        let off = model.dayOffset
        let date = WeekStrip.make(start: min(0, off), selected: off).dateText
        let items = model.home?.meals.flatMap(\.items) ?? []
        let name = items.isEmpty ? L.cardTitle : (model.home?.planName ?? L.cardTitle)
        return 64 + max(estW(name, 33 * 0.48), estW(date, 13.5 * 0.76) + 4)
    }

    private func estW(_ s: String, _ size: Double) -> Double {
        s.unicodeScalars.reduce(0) { w, u in w + (u.value > 0x2E80 ? 1.0 : (u == " " ? 0.3 : 0.6)) } * size
    }
}

/// 玻璃条本身。fly 由弹簧动画推着走（0 = 底栏浮窗的位置，1 = 停在整页上），每一帧都重新算位置、大小和里面的排版
struct MealPill: View, Animatable {
    var fly: Double
    let from: CGRect?
    let kind: String
    /// 安排三餐整页里列表往上滑了多少（设计点），和大标题收起的进度
    let o: Double
    let c: Double
    let left: Double
    let k: Double

    var animatableData: Double {
        get { fly }
        set { fly = newValue }
    }

    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui
    @Environment(TodayMotion.self) private var m

    var body: some View {
        let f = fly
        let fc = cl(f, 0, 1)
        // 往上滑：前半段跟着列表一起走（两行说明淡掉之前不压到它们），后半段再飞进顶栏、缩成小胶囊
        let q = sstep(0.45, 1, c)
        // 停的位置（设计点）
        let dock: CGRect
        let dockLook: PillLook
        if kind == "diet" {
            // 饮食整页：顶栏返回键和统计按钮中间
            dock = CGRect(x: 59, y: 61.5, width: 272, height: 40)
            dockLook = .bar
        } else {
            // 安排三餐整页：两行说明下面整条；往上滑时收成顶栏里「复制昨天」左边的小胶囊
            // 右边先收、左边先往右挪，再往上升：一路上不压到「复制昨天」圆钮、收起中的大标题和日期
            let cw = min(140, max(112, 292 - 8 - left))
            let x = 16 + (292 - cw - 16) * min(1, 1.35 * q)
            let right = 374 + (292 - 374) * min(1, 1.6 * q)
            let y0 = 278 - o
            dock = CGRect(x: x, y: y0 + (65 - y0) * q, width: right - x, height: 44 + (33 - 44) * q)
            // 里面的字和按钮比外框先缩好，外框收窄时字不会被挤出省略号
            dockLook = PillLook.full.to(.chip, min(1, 1.35 * q))
        }
        let to = CGRect(x: dock.minX * k, y: dock.minY * k, width: dock.width * k, height: dock.height * k)
        let start = from ?? to.offsetBy(dx: 0, dy: 90)
        let startLook: PillLook = (from.map { $0.width < 300 } ?? false) ? .inline : .full
        let r = lerpRect(start, to, f)
        let lift = sin(.pi * fc)
        let look = startLook.to(dockLook, fc)
        let appear = from == nil ? cl(f * 1.4, 0, 1) : 1
        let a = PillText.accessory(model, tab: ui.tab)
        let b = PillText.meal(model)
        return PillFace(a: a, b: b, mix: f, look: look, showCheck: b.slot != nil,
                        onEat: {
                            guard let s = b.slot else { return }
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                            Task { await model.eatMeal(s) }
                        },
                        onSnap: { model.route = .snap },
                        onTap: { if let s = b.slot, kind == "sheet" { m.jump(s) } })
            .frame(width: max(1, r.width), height: max(1, r.height))
            .glassCard(cornerRadius: max(1, r.height) / 2, interactive: true)
            // 飞在半路略微缩小、影子变深：像被拿起来，再轻轻放下
            .scaleEffect(1 - 0.05 * lift)
            .shadow(color: .black.opacity(0.1 + 0.28 * lift), radius: 5 + 17 * lift, y: 2 + 12 * lift)
            .offset(x: r.minX, y: r.minY)
            .opacity(appear)
            // 吃完一顿、换成下一顿时：图标和字带动画换过去
            .animation(.spring(response: 0.4, dampingFraction: 0.86), value: b.slot)
    }
}

/// 截图检查用（-fpProbe）：把量到的浮窗位置画成红框，看和系统玻璃条对不对得上
struct ProbeOutline: View {
    @State private var r: CGRect? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let r {
                Rectangle()
                    .strokeBorder(Color.red, lineWidth: 1)
                    .frame(width: r.width, height: r.height)
                    .offset(x: r.minX, y: r.minY)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .task {
            for i in 0..<14 {
                try? await Task.sleep(for: .milliseconds(400))
                r = AccessoryAnchor.frame()
                if i == 5 {
                    NSLog("FPPROBE frame %@", r.map { NSCoder.string(for: $0) } ?? "nil")
                    AccessoryAnchor.dump()
                }
            }
        }
    }
}
