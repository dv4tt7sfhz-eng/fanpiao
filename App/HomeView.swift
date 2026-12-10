import SwiftUI

struct HomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var selected: ModeKind?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if !model.authorized {
                        Button {
                            Task { await model.requestAuth() }
                        } label: {
                            Label("还没授权屏幕使用时间，点这里授权", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                    ForEach(ModeKind.allCases) { k in
                        ModeCard(config: model.config(k), now: model.now)
                            .onTapGesture { selected = k }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("定心")
            .sheet(item: $selected) { k in
                ModeDetailView(kind: k)
                    .environmentObject(model)
            }
        }
    }
}

struct ModeCard: View {
    let config: ModeConfig
    let now: Date

    var body: some View {
        let k = config.kind
        let status = config.status(now)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(k.title).font(.title2.bold())
                        if config.enabled { Image(systemName: "lock.fill").font(.subheadline) }
                    }
                    Text(k.subtitle).font(.caption).opacity(0.85)
                }
                Spacer()
                Image(systemName: k.symbol).font(.system(size: 38, weight: .bold)).opacity(0.9)
            }

            if k.usesSchedule {
                Text(config.scheduleText).font(.subheadline.bold())
            } else if k == .selfControl {
                Text("每使用\(config.useMinutes)分钟，就限制\(config.restMinutes)分钟，循环")
                    .font(.subheadline.bold())
            }

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    if status.isOn {
                        Text(status.text)
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.white.opacity(0.25), in: Capsule())
                    }
                    StrictIcons(strict: config.strict)
                }
                Spacer()
                Text(config.enabled ? "查看" : (config.appCount > 0 || !k.needsApps ? "开启" : "设定"))
                    .font(.subheadline.bold())
                    .foregroundStyle(k.colors[1])
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Color.white, in: Capsule())
            }
        }
        .foregroundStyle(k.textColor)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(k.gradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: k.colors[1].opacity(0.3), radius: 10, y: 6)
    }
}

struct StrictIcons: View {
    let strict: StrictOptions

    var body: some View {
        let items: [(Bool, String)] = [
            (strict.noPause, "cup.and.saucer.fill"),
            (strict.noEdit, "pencil.slash"),
            (strict.noStop, "stop.circle.fill"),
            (strict.noClear, "trash.fill"),
            (strict.denyInstall || strict.denyRemove || strict.lockTime || strict.lockAccounts, "checkmark.shield.fill"),
        ]
        HStack(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                if item.0 { Image(systemName: item.1).font(.caption) }
            }
        }
    }
}
