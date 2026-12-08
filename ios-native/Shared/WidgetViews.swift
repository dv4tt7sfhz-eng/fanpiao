import SwiftUI
import WidgetKit

// 5.4 桌面小组件长什么样（App 和小组件两个 target 都编这个文件：App 里「我的 → 桌面小组件」直接拿来当预览）

enum WK {
    static let pro = Color(red: 0xa9 / 255, green: 0xd3 / 255, blue: 0x8f / 255)
    static let blue = Color(red: 0x6c / 255, green: 0xb4 / 255, blue: 0xff / 255)
    static let dark = Color(red: 0x1a / 255, green: 0x06 / 255, blue: 0x08 / 255)

    /// 「现在吃这个」还是「下一顿 · x 小时后」（和首页卡片一样的说法）
    static func label(_ s: WidgetSnap, now: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        var h = Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
        if h < 4 { h += 24 }
        let left = s.hour - h
        if abs(left) < 1.5 || left < 0 { return "现在吃这个" }
        let r = (left * 10).rounded() / 10
        return "下一顿 · \(r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)) 小时后"
    }

    static func protein(_ s: WidgetSnap) -> String {
        if s.pLeft <= 0 { return "今天蛋白够了" }
        return s.nonum ? "蛋白还差一些" : "还差 \(Int(s.pLeft.rounded()))g 蛋白"
    }

    static func frac(_ s: WidgetSnap) -> Double { s.pGoal > 0 ? min(1, max(0, s.pEaten / s.pGoal)) : 0 }
}

/// 小组件的底：饭票红的渐变（和首页「下一顿」卡片一样）
struct FPWidgetBG: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: Color(red: 0xf0 / 255, green: 0x50 / 255, blue: 0x5a / 255), location: 0),
            .init(color: Color(red: 0xc9 / 255, green: 0x2f / 255, blue: 0x3b / 255), location: 0.45),
            .init(color: Color(red: 0x7c / 255, green: 0x15 / 255, blue: 0x20 / 255), location: 1)
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// 一根细进度条（小组件里用）
struct WBar: View {
    let frac: Double
    var color: Color = WK.pro
    var h: CGFloat = 6
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.22))
                Capsule().fill(color).frame(width: max(h, g.size.width * frac))
            }
        }
        .frame(height: h)
    }
}

/// 还没有今天的数据：打开饭票
struct FPWidgetEmpty: View {
    var small = true
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "fork.knife").font(.system(size: small ? 20 : 24, weight: .bold))
            Spacer(minLength: 0)
            Text("饭票").font(.system(size: small ? 18 : 22, weight: .black))
            Text("打开饭票，看看今天吃什么").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white.opacity(0.78))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// 今天都吃完了
struct FPWidgetDone: View {
    let s: WidgetSnap
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(WK.pro)
            Spacer(minLength: 0)
            Text("今天都吃完了").font(.system(size: 18, weight: .black))
            Text(WK.protein(s)).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
            WBar(frac: WK.frac(s))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// 小号：下一顿吃什么 + 还差多少蛋白
struct FPWidgetSmall: View {
    let s: WidgetSnap?
    var now: Date = Date()
    var body: some View {
        if let s, s.fresh, s.allDone {
            FPWidgetDone(s: s)
        } else if let s, s.fresh, !s.slot.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(WK.label(s, now: now)).font(.system(size: 11.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(s.name).font(.system(size: 22, weight: .black))
                    Text(s.time).font(.system(size: 13, weight: .bold)).foregroundStyle(.white.opacity(0.75))
                }
                .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(s.items.prefix(3).enumerated()), id: \.offset) { _, t in
                        Text(t).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                    }
                }
                .padding(.top, 6)
                Spacer(minLength: 4)
                Text(WK.protein(s)).font(.system(size: 12, weight: .heavy))
                WBar(frac: WK.frac(s)).padding(.top, 4)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            FPWidgetEmpty()
        }
    }
}

/// 中号：左边下一顿吃什么，右边还差多少蛋白、喝了多少水，一个「吃了」
struct FPWidgetMedium: View {
    let s: WidgetSnap?
    var now: Date = Date()
    var body: some View {
        if let s, s.fresh, !s.slot.isEmpty || s.allDone {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    if s.allDone {
                        Text("今天").font(.system(size: 11.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                        Text("都吃完了").font(.system(size: 24, weight: .black)).padding(.top, 1)
                        Text("辛苦啦，明天见").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.8)).padding(.top, 6)
                        Spacer(minLength: 0)
                    } else {
                        Text(WK.label(s, now: now)).font(.system(size: 11.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(s.name).font(.system(size: 24, weight: .black))
                            Text(s.time).font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.75))
                        }
                        .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(s.items.prefix(3).enumerated()), id: \.offset) { _, t in
                                Text(t).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                            }
                            if s.items.count > 3 {
                                Text("还有 \(s.items.count - 3) 样").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
                            }
                        }
                        .padding(.top, 6)
                        Spacer(minLength: 4)
                        Text(s.nonum ? "¥\(Int(s.cost.rounded()))" : "¥\(Int(s.cost.rounded())) · \(Int(s.kcal.rounded())) 千卡 · 蛋白 \(Int(s.p.rounded()))g")
                            .font(.system(size: 11.5, weight: .bold)).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle().stroke(Color.white.opacity(0.22), lineWidth: 5)
                            Circle().trim(from: 0, to: max(0.02, WK.frac(s)))
                                .stroke(WK.pro, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        .frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            if s.pLeft > 0 && !s.nonum {
                                Text("\(Int(s.pLeft.rounded()))g").font(.system(size: 16, weight: .black))
                                Text("还差蛋白").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.white.opacity(0.78))
                            } else {
                                Text(s.pLeft > 0 ? "差一些" : "够了").font(.system(size: 15, weight: .black))
                                Text("今天的蛋白").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.white.opacity(0.78))
                            }
                        }
                    }
                    if s.waterGoal > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "drop.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(WK.blue)
                            Text("\(Int(s.water.rounded()))/\(Int(s.waterGoal.rounded()))").font(.system(size: 11, weight: .bold))
                        }
                        WBar(frac: min(1, s.water / max(1, s.waterGoal)), color: WK.blue, h: 4)
                    }
                    Spacer(minLength: 0)
                    if !s.allDone, let u = URL(string: "fanpiao://eat?slot=\(s.slot)&d=\(s.date)") {
                        Link(destination: u) {
                            Label("吃了", systemImage: "checkmark")
                                .font(.system(size: 14, weight: .heavy)).foregroundStyle(WK.dark)
                                .frame(maxWidth: .infinity).frame(height: 32)
                                .background(Color.white, in: Capsule())
                        }
                    }
                    if let u = URL(string: "fanpiao://water") {
                        Link(destination: u) {
                            Label("喝了一杯水", systemImage: "drop.fill")
                                .font(.system(size: 11.5, weight: .bold)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 26)
                                .background(Color.black.opacity(0.24), in: Capsule())
                        }
                    }
                }
                .frame(width: 112)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            FPWidgetEmpty(small: false)
        }
    }
}

/// 锁屏（长方形）：下一顿 + 还差多少蛋白
struct FPWidgetRect: View {
    let s: WidgetSnap?
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let s, s.fresh, s.allDone {
                Text("今天都吃完了").font(.system(size: 15, weight: .bold)).widgetAccentable()
                Text(WK.protein(s)).font(.system(size: 13))
            } else if let s, s.fresh, !s.slot.isEmpty {
                Text("\(s.name) \(s.time)").font(.system(size: 15, weight: .bold)).widgetAccentable()
                Text(s.items.prefix(2).joined(separator: "、")).font(.system(size: 13)).lineLimit(1)
                Text(WK.protein(s)).font(.system(size: 13, weight: .semibold))
            } else {
                Text("饭票").font(.system(size: 15, weight: .bold)).widgetAccentable()
                Text("打开看看今天吃什么").font(.system(size: 13))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 锁屏（圆形）：今天的蛋白吃到多少
struct FPWidgetCircle: View {
    let s: WidgetSnap?
    var body: some View {
        let v = s.map { $0.fresh ? WK.frac($0) : 0 } ?? 0
        let txt: String = {
            guard let s, s.fresh else { return "—" }
            if s.pLeft <= 0 { return "够了" }
            return s.nonum ? "蛋白" : "\(Int(s.pLeft.rounded()))"
        }()
        Gauge(value: v) {
            Text("蛋白")
        } currentValueLabel: {
            Text(txt)
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }
}
