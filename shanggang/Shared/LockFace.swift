#if os(iOS)
import SwiftUI
import AppIntents

// 歇着的时候锁屏那张卡，五套样子。高度不能超过 160，超了系统会切掉
struct LockFace: View {
    static let names = ["圆环", "杠铃片", "大数字", "动作照片", "组数进度"]
    var s: LiftAttributes.ContentState
    var over = false            // 到点了
    var ink: Color, paper: Color
    var still = false           // 设置里的样子：不走字，按钮按不动
    var body: some View {
        VStack(spacing: 10) {
            switch s.style ?? 0 {
            case 1: plate
            case 2: big
            case 3: photo
            case 4: steps
            default: circle
            }
            HStack(spacing: 12) {
                key("开始下一组", 0, paper, ink)
                if !over { key("+30 秒", 30, ink, ink.opacity(0.12)) }
            }
        }.foregroundStyle(ink)
    }
    private var circle: some View {
        HStack(spacing: 18) {
            ring(7).frame(width: 68, height: 68)
            VStack(alignment: .leading, spacing: 0) { time(50); line(over ? next : "组间休息 · " + next) }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private var plate: some View {
        HStack(spacing: 16) {
            ZStack { ring(4).frame(width: 74, height: 74); Image("platemark").resizable().scaledToFill().frame(width: 60, height: 60).scaleEffect(1.17).frame(width: 60, height: 60).clipShape(Circle()) }
            VStack(alignment: .leading, spacing: 0) { time(50); line(next) }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private var big: some View {
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 8) {
                time(66).frame(maxWidth: .infinity, alignment: .leading).frame(height: 58)
                VStack(alignment: .trailing, spacing: 1) { title; line(next) }.fixedSize(horizontal: false, vertical: true).layoutPriority(1)
            }
            bar.frame(height: 8)
        }
    }
    private var photo: some View {
        HStack(spacing: 16) {
            Image(s.look ?? "platemark").resizable().scaledToFill().frame(width: 78, height: 78).clipShape(RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 0) { line((s.name ?? "") + " · " + next); time(46).frame(height: 50); bar.frame(height: 5) }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private var steps: some View {
        let n = max(1, s.sets ?? 1), d = s.done ?? 0
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) { title; line(next) }.layoutPriority(1)
                time(46, right: true).frame(maxWidth: .infinity, alignment: .trailing)
            }.frame(height: 46)
            HStack(spacing: 6) {
                ForEach(0..<n, id: \.self) { i in
                    HStack(spacing: 3) { if i < d { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)) }; if n <= 4 { Text("第 \(i + 1) 组") } else if i >= d { Text("\(i + 1)") } }
                        .font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(i < d ? paper : ink).frame(maxWidth: .infinity).frame(height: 24).background(i < d ? ink : ink.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
    private var next: String { s.next ?? "" }
    private var title: some View { Text(s.name ?? "").font(Look.hei(21)).lineLimit(1).minimumScaleFactor(0.6) }
    private func line(_ t: String) -> some View { Text(t).font(.system(size: 14)).foregroundStyle(ink.opacity(0.62)).lineLimit(1).minimumScaleFactor(0.7) }
    @ViewBuilder private func time(_ z: CGFloat, right: Bool = false) -> some View {
        if over { Text("歇够了").font(Look.hei(z * 0.62)).lineLimit(1).minimumScaleFactor(0.6) }
        else if still { Text("1:29").font(Look.num(z)) }
        else if let a = s.from, let b = s.until, b > a { Text(timerInterval: a...b, countsDown: true).font(Look.num(z)).monospacedDigit().lineLimit(1).multilineTextAlignment(right ? .trailing : .leading) }
    }
    @ViewBuilder private func ring(_ w: CGFloat) -> some View {
        if over { ZStack { Circle().strokeBorder(ink.opacity(0.25), lineWidth: w); if (s.style ?? 0) == 0 { Image(systemName: "checkmark").font(.system(size: 26, weight: .bold)) } } }
        else if still { ZStack { Circle().inset(by: w / 2).stroke(ink.opacity(0.16), lineWidth: w); Circle().inset(by: w / 2).trim(from: 0, to: 0.68).stroke(ink, style: .init(lineWidth: w, lineCap: .round)).rotationEffect(.degrees(-90)) } }
        else if let a = s.from, let b = s.until, b > a { ProgressView(timerInterval: a...b, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }.progressViewStyle(.circular).tint(ink) }
    }
    @ViewBuilder private var bar: some View {
        if still || over { GeometryReader { g in Capsule().fill(ink.opacity(0.16)).overlay(alignment: .leading) { if !over { Capsule().fill(ink).frame(width: g.size.width * 0.68) } } } }
        else if let a = s.from, let b = s.until, b > a { ProgressView(timerInterval: a...b, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }.progressViewStyle(.linear).tint(ink) }
    }
    @ViewBuilder private func key(_ t: String, _ d: Int, _ fg: Color, _ bg: Color) -> some View {
        let l = Text(t).font(.system(size: 16, weight: .bold)).foregroundStyle(fg).frame(maxWidth: .infinity).frame(height: 40).background(bg, in: Capsule())
        if still { l } else { Button(intent: RestIntent(d)) { l }.buttonStyle(.plain) }
    }
}
#endif
