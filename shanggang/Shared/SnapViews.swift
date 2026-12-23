import SwiftUI

// 小组件的样子。App 里的预览和桌面上用的是同一份
enum Look {
    static func c(_ h: UInt32) -> Color { Color(.sRGB, red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, opacity: 1) }
    static let ink = c(0x050607), chalk = c(0xF1F2EE), slate = c(0x1E2327), soft = c(0xD5D9DB), mute = c(0xA3ACB3), red = c(0xD2342D), green = c(0x2C9A57), blue = c(0x2F6FE4), yellow = c(0xE9B51E)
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
struct WaterFace<B: View>: View {
    var snap: Snap?
    var now: Date
    @ViewBuilder var plus: B
    var body: some View {
        let s = (snap ?? Snap()).on(now)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 3) { Text(Look.n(s.ml)).font(Look.num(38)).contentTransition(.numericText()); Text("/ \(Look.n(s.mlGoal))").font(.system(size: 12)).foregroundStyle(Look.soft) }.lineLimit(1).minimumScaleFactor(0.6)
            Text("毫升").font(.system(size: 12)).foregroundStyle(Look.soft)
            Spacer(minLength: 0)
            HStack { VStack(alignment: .leading, spacing: 0) { Text("一杯").font(.system(size: 11)).foregroundStyle(Look.soft); Text(Look.n(s.cup)).font(Look.num(19)) }; Spacer(); plus }
        }.foregroundStyle(Look.chalk)
    }
}
struct PlusDot: View { var body: some View { Image(systemName: "plus").font(.system(size: 18, weight: .bold)).foregroundStyle(Look.ink).frame(width: 42, height: 42).background(Look.chalk, in: Circle()) } }
struct WaterBack: View { var body: some View { GeometryReader { g in Image("w-water").resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped().overlay(LinearGradient(colors: [Look.ink.opacity(0.7), Look.ink.opacity(0.1), Look.ink.opacity(0.75)], startPoint: .top, endPoint: .bottom)) } } }
struct RingsFace: View {
    var snap: Snap?
    var now: Date
    var body: some View {
        let s = (snap ?? Snap()).on(now)
        let v: [(String, Double, Color)] = [("动", s.move / 30, Look.red), ("蛋白", s.pGoal > 0 ? s.p / s.pGoal : 0, Look.green), ("水", s.ml / max(1, s.mlGoal), Look.blue)]
        VStack(spacing: 8) {
            ZStack { ForEach(0..<3, id: \.self) { i in ring(v[i].1, v[i].2).padding(CGFloat(i) * 15) } }.frame(width: 98, height: 98)
            HStack(spacing: 8) { ForEach(0..<3, id: \.self) { i in HStack(spacing: 3) { Circle().fill(v[i].2).frame(width: 7, height: 7); Text(v[i].0).font(.system(size: 12)) } } }
        }.foregroundStyle(Look.chalk).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func ring(_ p: Double, _ c: Color) -> some View { ZStack { Circle().stroke(c.opacity(0.24), lineWidth: 11); Circle().trim(from: 0, to: min(1, p)).stroke(c, style: StrokeStyle(lineWidth: 11, lineCap: .round)).rotationEffect(.degrees(-90)) }.padding(5.5) }
}
struct DayFace: View {
    var snap: Snap?
    var now: Date
    var body: some View {
        let s = (snap ?? Snap()).on(now), c = Snap.cal, wd = (c.component(.weekday, from: now) + 5) % 7
        VStack(spacing: 0) {
            Text("\(c.component(.month, from: now)) 月，\(["周一", "周二", "周三", "周四", "周五", "周六", "周日"][wd])").font(.system(size: 13, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 32).background(Look.red)
            Text("\(c.component(.day, from: now))").font(Look.num(62)).foregroundStyle(Look.c(0x15181A)).frame(maxHeight: .infinity)
            HStack(spacing: 5) { ForEach(0..<7, id: \.self) { i in Circle().fill(s.week[i] ? Look.c(0x15181A) : .clear).overlay(Circle().strokeBorder(Look.c(0x8B9297), lineWidth: 1)).frame(width: 8, height: 8) } }
            Text(s.streak == 0 ? "今天动一动吧" : "连着动了 \(s.streak) 天").font(.system(size: 12, weight: .medium)).foregroundStyle(Look.c(0x4A5054)).padding(.top, 6).padding(.bottom, 10)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
struct DayBack: View { var body: some View { LinearGradient(colors: [Look.c(0xEFF0EC), Look.c(0xDADCD7)], startPoint: .top, endPoint: .bottom) } }
