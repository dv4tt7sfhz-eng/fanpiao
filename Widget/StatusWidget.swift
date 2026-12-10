import WidgetKit
import SwiftUI

struct StatusEntry: TimelineEntry {
    let date: Date
}

struct StatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> StatusEntry { StatusEntry(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (StatusEntry) -> Void) {
        completion(StatusEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StatusEntry>) -> Void) {
        let now = Date()
        let entries = (0..<8).map { StatusEntry(date: now.addingTimeInterval(Double($0) * 900)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct StatusWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: StatusEntry

    private var mainConfig: ModeConfig {
        let all = ModeKind.allCases.map { SharedStore.load($0) }.filter { $0.enabled }
        if let active = all.first(where: { $0.inEffect(entry.date) }) { return active }
        return all.first ?? SharedStore.load(.focus)
    }

    var body: some View {
        let c = mainConfig
        let k = c.kind
        Group {
            switch family {
            case .accessoryInline:
                Text("\(k.title)·\(c.status(entry.date).text)")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Label(k.title, systemImage: c.inEffect(entry.date) ? "lock.fill" : k.symbol)
                        .font(.headline)
                    Text(c.status(entry.date).text).font(.caption)
                }
            default:
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: k.symbol).font(.title2)
                        Spacer()
                        if c.inEffect(entry.date) { Image(systemName: "lock.fill") }
                    }
                    Spacer()
                    Text(k.title).font(.headline)
                    Text(c.status(entry.date).text).font(.caption).opacity(0.9)
                }
                .foregroundStyle(k.textColor)
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryInline || family == .accessoryRectangular {
                Color.clear
            } else {
                k.gradient
            }
        }
    }
}

struct StatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DingXinStatus", provider: StatusProvider()) { entry in
            StatusWidgetView(entry: entry)
        }
        .configurationDisplayName("定心状态")
        .description("看看现在哪个模式在生效")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct DingXinWidgets: WidgetBundle {
    var body: some Widget {
        StatusWidget()
    }
}
