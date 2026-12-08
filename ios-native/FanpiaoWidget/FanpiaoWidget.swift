import WidgetKit
import SwiftUI

// 5.4 桌面小组件：下一顿吃什么、还差多少蛋白；中号上有「吃了」，点一下打开饭票直接记上。
// 数据是 App 写进 App Group 共享文件夹的 widget.json（App 每次算好首页就更新一次）。

struct FPEntry: TimelineEntry {
    let date: Date
    let snap: WidgetSnap?
}

struct FPProvider: TimelineProvider {
    func placeholder(in context: Context) -> FPEntry { FPEntry(date: Date(), snap: .demo) }

    func getSnapshot(in context: Context, completion: @escaping (FPEntry) -> Void) {
        completion(FPEntry(date: Date(), snap: WidgetSnap.load() ?? (context.isPreview ? .demo : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FPEntry>) -> Void) {
        let now = Date()
        let snap = WidgetSnap.load()
        // 每半小时换一条：「下一顿 · x 小时后」会慢慢变成「现在吃这个」
        let entries = (0..<5).map { FPEntry(date: now.addingTimeInterval(Double($0) * 1800), snap: snap) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(2.5 * 3600))))
    }
}

struct FPWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FPEntry
    var body: some View {
        switch family {
        case .systemMedium: FPWidgetMedium(s: entry.snap, now: entry.date)
        case .accessoryRectangular: FPWidgetRect(s: entry.snap)
        case .accessoryCircular: FPWidgetCircle(s: entry.snap)
        default: FPWidgetSmall(s: entry.snap, now: entry.date)
        }
    }
}

struct FanpiaoNextWidget: Widget {
    let kind = "FanpiaoNext"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FPProvider()) { e in
            FPWidgetView(entry: e)
                .containerBackground(for: .widget) { FPWidgetBG() }
                .widgetURL(URL(string: "fanpiao://home"))
        }
        .configurationDisplayName("下一顿吃什么")
        .description("下一顿吃什么、还差多少蛋白；中号的点「吃了」直接记上。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

@main
struct FanpiaoWidgets: WidgetBundle {
    var body: some Widget {
        FanpiaoNextWidget()
    }
}
