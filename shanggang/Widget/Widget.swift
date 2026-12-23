import WidgetKit
import SwiftUI
import AppIntents
import ActivityKit

struct Entry: TimelineEntry { var date: Date; var snap: Snap? }
struct Source: TimelineProvider {
    func placeholder(in c: Context) -> Entry { Entry(date: Date(), snap: Self.sample) }
    func getSnapshot(in c: Context, completion f: @escaping (Entry) -> Void) { f(Entry(date: Date(), snap: Snap.read() ?? (c.isPreview ? Self.sample : nil))) }
    func getTimeline(in c: Context, completion f: @escaping (Timeline<Entry>) -> Void) {
        let n = Date(), s = Snap.read(), z = Snap.cal.startOfDay(for: n)
        // 过了零点自己换成新的一天
        let e = [Entry(date: n, snap: s)] + (1...3).compactMap { Snap.cal.date(byAdding: .day, value: $0, to: z).map { Entry(date: $0, snap: s) } }
        f(Timeline(entries: e, policy: .atEnd))
    }
    static var sample: Snap { var s = Snap(); s.days = [.init(key: Snap.key(Date()), name: "臀腿", line: "5 个动作，大约 55 分钟", look: "legs")]; s.streak = 3; s.week = [true, true, true, false, false, false, false]; s.ml = 1000; s.p = 62; s.pGoal = 109; s.move = 22; return s }
}
// 不打开 App 就记一杯水
struct DrinkIntent: AppIntent {
    static let title: LocalizedStringResource = "喝一杯水"
    func perform() async throws -> some IntentResult {
        if let s = Snap.read() { var x = s.on(Date()); x.ml += x.cup; x.write(); Snap.set(Snap.sips() + [.init(at: Date(), ml: x.cup)]) }
        return .result()
    }
}
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Source()) { TodayEntry(e: $0) }.configurationDisplayName("今天练什么").description("打开手机就知道今天练什么。").supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
struct TodayEntry: View {
    var e: Entry
    @Environment(\.widgetFamily) private var f
    var body: some View {
        let s = e.snap?.on(e.date), d = s?.day(e.date)
        switch f {
        case .accessoryInline: Text(s?.done != nil ? "今天练完了" : d?.name ?? "上杠")
        case .accessoryRectangular: VStack(alignment: .leading, spacing: 1) { Text(s?.done != nil ? "练完了" : d?.name ?? "上杠").font(.system(size: 18, weight: .black)); Text(s?.done ?? d?.line ?? "打开一次就有了").font(.system(size: 13)).lineLimit(2) }.frame(maxWidth: .infinity, alignment: .leading).containerBackground(.clear, for: .widget)
        default: TodayFace(snap: e.snap, now: e.date, wide: f == .systemMedium).containerBackground(for: .widget) { ZStack { Look.ink; TodayBack(snap: e.snap?.on(e.date) ?? Snap(), now: e.date) } }.widgetURL(URL(string: "shanggang://today"))
        }
    }
}
struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "water", provider: Source()) { WaterEntry(e: $0) }.configurationDisplayName("喝水").description("点加号就记一杯，不用打开上杠。").supportedFamilies([.systemSmall, .accessoryCircular])
    }
}
struct WaterEntry: View {
    var e: Entry
    @Environment(\.widgetFamily) private var f
    var body: some View {
        if f == .accessoryCircular { let s = (e.snap ?? Snap()).on(e.date); Gauge(value: min(1, s.ml / max(1, s.mlGoal))) { Image(systemName: "drop.fill") } currentValueLabel: { Text(String(format: "%.1f", s.ml / 1000)) }.gaugeStyle(.accessoryCircular).containerBackground(.clear, for: .widget).widgetURL(URL(string: "shanggang://eat")) }
        else { WaterFace(snap: e.snap, now: e.date) { Button(intent: DrinkIntent()) { PlusDot() }.buttonStyle(.plain) }.containerBackground(for: .widget) { ZStack { Look.ink; WaterBack() } }.widgetURL(URL(string: "shanggang://eat")) }
    }
}
struct RingsWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "rings", provider: Source()) { e in RingsFace(snap: e.snap, now: e.date).containerBackground(Look.c(0x101417), for: .widget).widgetURL(URL(string: "shanggang://eat")) }.configurationDisplayName("三个圆环").description("今天动了多少、蛋白、喝水。").supportedFamilies([.systemSmall]) }
}
struct DayWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "day", provider: Source()) { e in DayFace(snap: e.snap, now: e.date).containerBackground(for: .widget) { DayBack() }.widgetURL(URL(string: "shanggang://plan")) }.configurationDisplayName("日历").description("连着动了几天。").supportedFamilies([.systemSmall]).contentMarginsDisabled() }
}
struct LiftLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LiftAttributes.self) { c in
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) { Text(c.state.title).font(Look.hei(22)).lineLimit(1).minimumScaleFactor(0.6); Text(c.state.sub).font(.system(size: 14)).foregroundStyle(Look.soft).lineLimit(2) }
                Spacer(minLength: 4); clock(c.state).font(Look.num(50)).frame(maxWidth: 128, alignment: .trailing).multilineTextAlignment(.trailing)
            }.foregroundStyle(Look.chalk).padding(18).activityBackgroundTint(Look.ink.opacity(0.86)).activitySystemActionForegroundColor(Look.chalk)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { VStack(alignment: .leading, spacing: 2) { Text(c.state.title).font(Look.hei(19)).lineLimit(1).minimumScaleFactor(0.6); Text(c.state.sub).font(.system(size: 13)).foregroundStyle(Look.soft).lineLimit(2) }.padding(.leading, 6) }
                DynamicIslandExpandedRegion(.trailing) { clock(c.state).font(Look.num(40)).frame(maxWidth: 104, alignment: .trailing).multilineTextAlignment(.trailing).padding(.trailing, 6) }
            } compactLeading: { Image(systemName: c.state.since != nil ? "figure.run" : "dumbbell.fill").font(.system(size: 13)) } compactTrailing: { clock(c.state).font(Look.num(17)).frame(maxWidth: 46).multilineTextAlignment(.trailing) } minimal: { Image(systemName: c.state.since != nil ? "figure.run" : "dumbbell.fill").font(.system(size: 12)) }
                .keylineTint(Look.chalk)
        }
    }
    @ViewBuilder private func clock(_ s: LiftAttributes.ContentState) -> some View {
        if let a = s.from, let b = s.until, b > a { Text(timerInterval: a...b, countsDown: true).monospacedDigit() } else if let a = s.since { Text(a, style: .timer).monospacedDigit() } else { Text(s.big ?? "") }
    }
}
@main struct ShanggangWidgets: WidgetBundle { var body: some Widget { TodayWidget(); WaterWidget(); RingsWidget(); DayWidget(); LiftLive() } }
