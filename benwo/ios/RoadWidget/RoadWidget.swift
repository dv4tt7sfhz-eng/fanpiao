import SwiftUI
import WidgetKit

/// 桌面和锁屏的小组件：三条路，点一下就开始。自己点的记成「自己走的」。
struct Now: TimelineEntry {
  let date: Date
  let road: String           // 现在最该走哪条
  let say: [String: String]  // 每条路这一次做多少
}

struct Source: TimelineProvider {
  private func entry(_ d: Date) -> Now {
    let a = Bridge.shared == nil ? AppSide() : (Bridge.read("app.json", AppSide.self) ?? AppSide())
    let ms = Int64(d.timeIntervalSince1970 * 1000), c = Calendar.current.dateComponents([.hour, .minute], from: d)
    let g = Roads.recognise(a.state, Roads.Sig(minute: c.hour! * 60 + c.minute!, sleep: a.sleep, wake: a.wake, pending: a.pending(d)), ms)
    var s = [String: String]()
    for r in a.state.roads { s[r.id] = r.h.say(r.h.ladder[Roads.amountIdx(a.state, r, ms)]) }
    return Now(date: d, road: g.road, say: s)
  }
  func placeholder(in context: Context) -> Now { entry(Date()) }
  func getSnapshot(in context: Context, completion: @escaping (Now) -> Void) { completion(entry(Date())) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Now>) -> Void) {
    // 每半小时一格：到了睡觉时间、有事过点了，会自己换
    let n = Date()
    completion(Timeline(entries: (0..<16).map { entry(n.addingTimeInterval(Double($0) * 1800)) }, policy: .atEnd))
  }
}

private let icons = ["tired": "cloud.rain.fill", "bored": "book.fill", "avoid": "pencil.line"]
private let ink = Color(red: 0.945, green: 0.953, blue: 0.961)
private func link(_ r: String) -> URL { URL(string: "benwo://road/\(r)")! }

/// 那条路的地方，拍成一张小照片（tool/scene 的画面存下来的）
private struct Place: View {
  let road: String
  var body: some View {
    ZStack {
      Color(red: 0.043, green: 0.047, blue: 0.055)
      if let i = UIImage(named: "w_\(road).jpg") { Image(uiImage: i).resizable().scaledToFill() }
      LinearGradient(stops: [.init(color: .clear, location: 0.25), .init(color: Color(red: 0.03, green: 0.035, blue: 0.045).opacity(0.86), location: 1)], startPoint: .top, endPoint: .bottom)
    }
  }
}

private extension View {
  @ViewBuilder func back<B: View>(@ViewBuilder _ b: () -> B) -> some View {
    if #available(iOS 17.0, *) { containerBackground(for: .widget) { b() } } else { padding(16).background(b()) }
  }
  func soft() -> some View { shadow(color: .black.opacity(0.7), radius: 6) }
}

struct Face: View {
  @Environment(\.widgetFamily) private var family
  let e: Now
  var body: some View {
    switch family {
    case .accessoryCircular:
      ZStack { AccessoryWidgetBackground(); Image(systemName: icons[e.road]!).font(.system(size: 22)) }.widgetURL(link(e.road)).back { Color.clear }
    case .accessoryRectangular:
      HStack { Image(systemName: icons[e.road]!); VStack(alignment: .leading) { Text("走新路").font(.headline); Text(e.say[e.road] ?? "").font(.caption) }; Spacer() }.widgetURL(link(e.road)).back { Color.clear }
    case .systemMedium:
      GeometryReader { g in
        HStack(spacing: 8) {
          ForEach(Roads.all, id: \.self) { r in
            Link(destination: link(r)) {
              ZStack(alignment: .bottomLeading) {
                Place(road: r).frame(width: (g.size.width - 16) / 3, height: g.size.height)
                VStack(alignment: .leading, spacing: 2) {
                  Text(Roads.names[r]!).font(.system(size: 17, weight: .bold)).foregroundStyle(ink).soft()
                  Text(e.say[r] ?? "").font(.system(size: 12)).foregroundStyle(ink.opacity(0.85)).lineLimit(2).minimumScaleFactor(0.8).soft()
                }.padding(11)
              }
              .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
              .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(.white.opacity(r == e.road ? 0.55 : 0.14), lineWidth: r == e.road ? 1.2 : 0.8))
            }
          }
        }
      }.back { Color(red: 0.043, green: 0.047, blue: 0.055) }
    default:
      VStack(alignment: .leading, spacing: 2) {
        Spacer(minLength: 0)
        Text(e.say[e.road] ?? "").font(.system(size: 20, weight: .bold)).foregroundStyle(ink).minimumScaleFactor(0.8).soft()
        Text("点一下就开始").font(.system(size: 12)).foregroundStyle(ink.opacity(0.75)).soft()
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).widgetURL(link(e.road)).back { Place(road: e.road) }
    }
  }
}

@main
struct RoadWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "road", provider: Source()) { Face(e: $0) }
      .configurationDisplayName("走新路").description("累了听雨，无聊读 1 页，躲事只写 2 分钟。")
      .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
  }
}
