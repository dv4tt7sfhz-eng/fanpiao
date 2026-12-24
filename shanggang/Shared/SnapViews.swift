import SwiftUI

// 小组件的样子。App 里的预览和桌面上用的是同一份
enum Look {
    static func c(_ h: UInt32) -> Color { Color(.sRGB, red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, opacity: 1) }
    static let ink = c(0x050607), chalk = c(0xF1F2EE), slate = c(0x1E2327), soft = c(0xD5D9DB), mute = c(0xA3ACB3)
    static func hei(_ s: CGFloat) -> Font { .custom("ShanggangHei-Black", fixedSize: s) }
    static func num(_ s: CGFloat) -> Font { .custom("BarlowCondensed-SemiBold", fixedSize: s) }
    static func n(_ v: Double) -> String { String(Int(v.rounded())) }
    static let small: Set<String> = ["legs", "push", "pull", "rest", "run", "barbell", "pushup", "arm", "shoulder", "bike", "rope", "stairs", "stretch", "longroad", "interval", "morning", "night"]
    static func photo(_ s: String) -> String { small.contains(s) ? s : "barbell" }
}
struct TodayBack: View {
    var snap: Snap
    var now: Date
    var body: some View {
        let d = snap.day(now)
        GeometryReader { g in
            Image("w-" + Look.photo(d?.look ?? "rest")).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height, alignment: .top).clipped()
                .overlay(LinearGradient(stops: [.init(color: Look.ink.opacity(0.25), location: 0), .init(color: Look.ink.opacity(0.1), location: 0.3), .init(color: Look.ink.opacity(0.92), location: 1)], startPoint: .top, endPoint: .bottom))
        }
    }
}
struct TodayFace: View {
    var snap: Snap?
    var now: Date
    var wide = false
    var body: some View {
        let s = snap?.on(now), d = s?.day(now)
        VStack(alignment: .leading, spacing: 2) {
            Spacer(minLength: 0)
            if let s, let d {
                Text(s.done != nil ? "练完了" : d.name).font(Look.hei(wide ? 38 : 30)).lineLimit(1).minimumScaleFactor(0.5)
                Text(s.done ?? d.line).font(.system(size: wide ? 14 : 12.5, weight: .medium)).foregroundStyle(Look.soft).lineLimit(2)
            } else { Text("上杠").font(Look.hei(30)); Text("打开一次，这里就有今天练什么").font(.system(size: 12.5)).foregroundStyle(Look.soft) }
        }.foregroundStyle(Look.chalk).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }
}
// 今天三件事：动了多久、蛋白吃了多少、睡了多久
struct Bars: View {
    var rows: [(String, String, Double)]
    var big: CGFloat = 19
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows.indices, id: \.self) { i in
                if i > 0 { Spacer(minLength: 4) }
                VStack(spacing: 5) {
                    HStack(alignment: .firstTextBaseline) { Text(rows[i].0).font(.system(size: 13)).foregroundStyle(Look.mute); Spacer(minLength: 2); Text(rows[i].1).font(Look.num(big)).lineLimit(1).minimumScaleFactor(0.7) }
                    GeometryReader { g in Capsule().fill(Look.chalk.opacity(0.17)).overlay(alignment: .leading) { Capsule().fill(Look.chalk).frame(width: max(0, g.size.width * min(1, rows[i].2))) } }.frame(height: 5)
                }
            }
        }.foregroundStyle(Look.chalk).frame(maxWidth: .infinity, maxHeight: .infinity).accessibilityElement(children: .combine)
    }
}
struct RingsFace: View {
    var snap: Snap?
    var now: Date
    var body: some View {
        let s = (snap ?? Snap()).on(now), z = s.sleep ?? 0
        Bars(rows: [("动", "\(Look.n(s.move)) 分钟", s.move / 30), ("蛋白", s.p > 0 ? "\(Look.n(s.p)) 克" : "没记", s.pGoal > 0 ? s.p / s.pGoal : 0), ("睡觉", z > 0 ? String(format: "%.1f 小时", z) : "没记", z / 8)])
    }
}
struct DayFace: View {
    var snap: Snap?
    var now: Date
    var body: some View {
        let s = (snap ?? Snap()).on(now), c = Snap.cal, wd = (c.component(.weekday, from: now) + 5) % 7
        VStack(spacing: 0) {
            Text("\(c.component(.month, from: now)) 月，\(["周一", "周二", "周三", "周四", "周五", "周六", "周日"][wd])").font(.system(size: 13, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 32).background(Look.c(0x15181A))
            Text("\(c.component(.day, from: now))").font(Look.num(62)).foregroundStyle(Look.c(0x15181A)).frame(maxHeight: .infinity)
            HStack(spacing: 5) { ForEach(0..<7, id: \.self) { i in Circle().fill(s.week[i] ? Look.c(0x15181A) : .clear).overlay(Circle().strokeBorder(Look.c(0x8B9297), lineWidth: 1)).frame(width: 8, height: 8) } }
            Text(s.streak == 0 ? "今天动一动吧" : "连着动了 \(s.streak) 天").font(.system(size: 12, weight: .medium)).foregroundStyle(Look.c(0x4A5054)).padding(.top, 6).padding(.bottom, 10)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
struct DayBack: View { var body: some View { GeometryReader { g in Image("w-paper").resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped() } } }
