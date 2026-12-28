import WidgetKit
import SwiftUI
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
    static var sample: Snap { var s = Snap(); s.days = [.init(key: Snap.key(Date()), name: "臀腿", line: "5 个动作，大约 55 分钟", look: "legs")]; s.streak = 3; s.week = [true, true, true, false, false, false, false]; s.p = 62; s.pGoal = 109; s.move = 22; s.sleep = 7.5; return s }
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
struct RingsWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "rings", provider: Source()) { e in RingsFace(snap: e.snap, now: e.date).containerBackground(Look.c(0x101417), for: .widget).widgetURL(URL(string: "shanggang://body")) }.configurationDisplayName("今天三件事").description("今天动了多少、蛋白够不够、睡得够不够。").supportedFamilies([.systemSmall]) }
}
struct DayWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "day", provider: Source()) { e in DayFace(snap: e.snap, now: e.date).containerBackground(for: .widget) { DayBack() }.widgetURL(URL(string: "shanggang://plan")) }.configurationDisplayName("日历").description("连着动了几天。").supportedFamilies([.systemSmall]).contentMarginsDisabled() }
}
// 锁屏那张卡。颜色跟着系统：浅色时白卡黑字，深色时黑卡白字
private struct LockCard: View {
    let c: ActivityViewContext<LiftAttributes>
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let dark = scheme == .dark, ink: Color = dark ? .white : .black, paper: Color = dark ? .black : .white
        Group {
            if c.state.until != nil { rest(ink, paper) }
            else {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) { Text(c.state.title).font(Look.hei(22)).lineLimit(1).minimumScaleFactor(0.6); Text(c.state.sub).font(.system(size: 14)).opacity(0.6).lineLimit(2) }
                    Spacer(minLength: 4); clock.font(Look.num(50)).frame(maxWidth: 128, alignment: .trailing).multilineTextAlignment(.trailing)
                }
            }
        }.foregroundStyle(ink).padding(18).activityBackgroundTint(paper.opacity(0.94)).activitySystemActionForegroundColor(ink)
    }
    @ViewBuilder private var clock: some View {
        let s = c.state
        if let a = s.from, let b = s.until, b > a { Text(timerInterval: a...b, countsDown: true).monospacedDigit() } else if let a = s.since { Text(a, style: .timer).monospacedDigit() } else { Text(s.big ?? "") }
    }
    // 左边大圆环，大号倒计时，下面两个大按钮
    private func rest(_ ink: Color, _ paper: Color) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                ZStack {
                    if let a = c.state.from, let b = c.state.until, b > a, !c.isStale {
                        ProgressView(timerInterval: a...b, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }.progressViewStyle(.circular).tint(ink)
                    } else { Circle().strokeBorder(ink.opacity(0.2), lineWidth: 7); Image(systemName: "checkmark").font(.system(size: 26, weight: .bold)) }
                }.frame(width: 70, height: 70)
                VStack(alignment: .leading, spacing: 0) {
                    if c.isStale { Text("歇够了").font(Look.hei(34)) } else { clock.font(Look.num(52)) }
                    Text(c.isStale ? (c.state.next ?? "") : "组间休息 · " + (c.state.next ?? "")).font(.system(size: 14)).opacity(0.6).lineLimit(1).minimumScaleFactor(0.7)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 12) {
                Button(intent: RestIntent(0)) { Text("开始下一组").font(.system(size: 17, weight: .bold)).foregroundStyle(paper).frame(maxWidth: .infinity).frame(height: 46).background(ink, in: Capsule()) }.buttonStyle(.plain)
                if !c.isStale { Button(intent: RestIntent(30)) { Text("+30 秒").font(.system(size: 17, weight: .bold)).frame(maxWidth: .infinity).frame(height: 46).background(ink.opacity(0.1), in: Capsule()) }.buttonStyle(.plain) }
            }
        }
    }
}
struct LiftLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LiftAttributes.self) { c in
            LockCard(c: c)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { VStack(alignment: .leading, spacing: 2) { Text(title(c)).font(Look.hei(19)).lineLimit(1).minimumScaleFactor(0.6); Text(c.state.sub).font(.system(size: 13)).foregroundStyle(Look.soft).lineLimit(2) }.padding(.leading, 6) }
                DynamicIslandExpandedRegion(.trailing) { if !over(c) { clock(c.state).font(Look.num(40)).frame(maxWidth: 104, alignment: .trailing).multilineTextAlignment(.trailing).padding(.trailing, 6) } }
                DynamicIslandExpandedRegion(.bottom) { if c.state.until != nil { rest(c).padding(.horizontal, 6).foregroundStyle(Look.chalk) } }
            } compactLeading: { ring(c).padding(.leading, 2) } compactTrailing: { if over(c) { Text("开练").font(.system(size: 13, weight: .bold)) } else { clock(c.state).font(Look.num(17)).frame(maxWidth: 46).multilineTextAlignment(.trailing) } } minimal: { ring(c) }
                .keylineTint(Look.chalk)
        }
    }
    // 到点了（App 在后台没法自己改内容，靠系统的「过期」来换字）
    private func over(_ c: ActivityViewContext<LiftAttributes>) -> Bool { c.state.until != nil && c.isStale }
    private func title(_ c: ActivityViewContext<LiftAttributes>) -> String { over(c) ? "歇够了" : c.state.title }
    // 歇着：一圈走着的环
    @ViewBuilder private func ring(_ c: ActivityViewContext<LiftAttributes>) -> some View {
        if let a = c.state.from, let b = c.state.until, b > a, !c.isStale {
            ProgressView(timerInterval: a...b, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }.progressViewStyle(.circular).tint(Look.chalk).frame(width: 20, height: 20)
        } else { Image(systemName: c.state.since != nil ? "figure.run" : "dumbbell.fill").font(.system(size: 13)) }
    }
    // 进度条和三个按钮
    private func rest(_ c: ActivityViewContext<LiftAttributes>) -> some View {
        VStack(spacing: 9) {
            if let a = c.state.from, let b = c.state.until, b > a, !c.isStale {
                ProgressView(timerInterval: a...b, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }.progressViewStyle(.linear).tint(Look.chalk)
            }
            HStack(spacing: 8) {
                if !c.isStale { key("−15", -15); key("+15", 15) }
                Button(intent: RestIntent(0)) { Text(c.isStale ? "开始下一组" : "不歇了").font(.system(size: 15, weight: .bold)).foregroundStyle(Look.ink).frame(maxWidth: .infinity).frame(height: 36).background(Look.chalk, in: Capsule()) }.buttonStyle(.plain)
            }
        }
    }
    private func key(_ t: String, _ d: Int) -> some View {
        Button(intent: RestIntent(d)) { Text(t).font(Look.num(19)).frame(width: 68, height: 36).background(Color.white.opacity(0.18), in: Capsule()) }.buttonStyle(.plain)
    }
    @ViewBuilder private func clock(_ s: LiftAttributes.ContentState) -> some View {
        if let a = s.from, let b = s.until, b > a { Text(timerInterval: a...b, countsDown: true).monospacedDigit() } else if let a = s.since { Text(a, style: .timer).monospacedDigit() } else { Text(s.big ?? "") }
    }
}
@main struct ShanggangWidgets: WidgetBundle { var body: some Widget { TodayWidget(); RingsWidget(); DayWidget(); LiftLive() } }
