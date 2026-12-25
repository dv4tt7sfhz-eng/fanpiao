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

private let night = Color(red: 0.008, green: 0.012, blue: 0.012)
private let lake = UIImage(named: "w_lake.jpg")
private let plate = UIImage(named: "w_plate.png")?.cgImage

/// 夜里的湖，光球浮在上面（和本我里是同一张照片），下面压暗一点放字
private struct Lake: View {
  var body: some View {
    ZStack {
      night
      if let i = lake { Image(uiImage: i).resizable().scaledToFill() }
      LinearGradient(stops: [.init(color: night.opacity(0), location: 0.42), .init(color: night.opacity(0.9), location: 0.92)], startPoint: .top, endPoint: .bottom)
    }
  }
}

/// 喷砂的钛板：四个角按照片原样，中间拉开（和主程序的 Slab 一样）。on：现在最该走的那条，亮一点
private struct Plate: View {
  @Environment(\.widgetRenderingMode) private var mode
  let on: Bool
  var body: some View {
    // 桌面调成单色时，系统会把照片整块涂成一个颜色，字就看不见了：换成一圈细边
    if mode == .fullColor, let g = plate {
      Image(uiImage: UIImage(cgImage: g, scale: 78 / 18, orientation: .up)).resizable(capInsets: EdgeInsets(top: 19, leading: 19, bottom: 19, trailing: 19), resizingMode: .stretch).colorMultiply(Color(white: on ? 1 : 0.62))
    } else {
      RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(on ? 0.7 : 0.25), lineWidth: 1)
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
              VStack(alignment: .leading, spacing: 2) {
                Image(systemName: icons[r]!).font(.system(size: 14, weight: .medium)).foregroundStyle(ink.opacity(r == e.road ? 0.95 : 0.6)).accessibilityHidden(true)
                Spacer(minLength: 0)
                Text(Roads.names[r]!).font(.system(size: 17, weight: .bold)).foregroundStyle(ink)
                Text(e.say[r] ?? "").font(.system(size: 12)).foregroundStyle(ink.opacity(r == e.road ? 0.85 : 0.7)).lineLimit(2).minimumScaleFactor(0.8)
              }
              .padding(12).frame(width: (g.size.width - 16) / 3, height: g.size.height, alignment: .leading).background(Plate(on: r == e.road))
            }
          }
        }
      }.back { night }
    default:
      VStack(alignment: .leading, spacing: 2) {
        Spacer(minLength: 0)
        Text(e.say[e.road] ?? "").font(.system(size: 20, weight: .bold)).foregroundStyle(ink).lineLimit(2).minimumScaleFactor(0.8).soft()
        Text("点一下就开始").font(.system(size: 12)).foregroundStyle(ink.opacity(0.75)).soft()
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).widgetURL(link(e.road)).back { Lake() }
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
