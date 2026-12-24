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
private let ink = Color(red: 0.945, green: 0.953, blue: 0.961), dim = Color(red: 0.64, green: 0.67, blue: 0.70), ice = Color(red: 0.875, green: 0.945, blue: 0.984)
private func link(_ r: String) -> URL { URL(string: "benwo://road/\(r)")! }

private extension View {
  @ViewBuilder func back() -> some View {
    let g = LinearGradient(colors: [Color(red: 0.13, green: 0.15, blue: 0.18), Color(red: 0.043, green: 0.047, blue: 0.055)], startPoint: .top, endPoint: .bottom)
    if #available(iOS 17.0, *) { containerBackground(for: .widget) { g } } else { padding(16).background(g) }
  }
}

struct Face: View {
  @Environment(\.widgetFamily) private var family
  let e: Now
  var body: some View {
    switch family {
    case .accessoryCircular:
      ZStack { AccessoryWidgetBackground(); Image(systemName: icons[e.road]!).font(.system(size: 22)) }.widgetURL(link(e.road)).back()
    case .accessoryRectangular:
      HStack { Image(systemName: icons[e.road]!); VStack(alignment: .leading) { Text("走新路").font(.headline); Text(e.say[e.road] ?? "").font(.caption) }; Spacer() }.widgetURL(link(e.road)).back()
    case .systemMedium:
      HStack(spacing: 10) {
        ForEach(Roads.all, id: \.self) { r in
          Link(destination: link(r)) {
            VStack(alignment: .leading, spacing: 0) {
              Image(systemName: icons[r]!).font(.system(size: 18)).foregroundStyle(r == e.road ? ice : dim)
              Spacer(minLength: 8)
              Text(Roads.names[r]!).font(.system(size: 17, weight: .semibold)).foregroundStyle(ink)
              Text(e.say[r] ?? "").font(.system(size: 12)).foregroundStyle(dim).lineLimit(2).minimumScaleFactor(0.8)
            }
            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(.white.opacity(r == e.road ? 0.13 : 0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
          }
        }
      }.back()
    default:
      VStack(alignment: .leading, spacing: 0) {
        Image(systemName: icons[e.road]!).font(.system(size: 22)).foregroundStyle(ice)
        Spacer(minLength: 6)
        Text(e.say[e.road] ?? "").font(.system(size: 20, weight: .bold)).foregroundStyle(ink).minimumScaleFactor(0.8)
        Text("点一下就开始").font(.system(size: 12)).foregroundStyle(dim).padding(.top, 3)
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).widgetURL(link(e.road)).back()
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
