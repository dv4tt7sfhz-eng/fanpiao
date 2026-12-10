import SwiftUI

struct MineView: View {
    @EnvironmentObject var model: AppModel

    private var days: Int {
        (Calendar.current.dateComponents([.day], from: SharedStore.firstLaunch, to: model.now).day ?? 0) + 1
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("我的目标").font(.title2.bold())
                    VStack(alignment: .leading, spacing: 10) {
                        Text("已坚持 \(days) 天").font(.title.bold())
                        let on = ModeKind.allCases.filter { model.config($0).enabled }
                        Text(on.isEmpty ? "还没有开启任何模式" : "正在使用：" + on.map(\.title).joined(separator: "、"))
                            .font(.subheadline).opacity(0.85)
                        Divider().overlay(Color.white.opacity(0.3))
                        ForEach(on) { k in
                            HStack {
                                Image(systemName: k.symbol)
                                Text(k.title)
                                Spacer()
                                Text(model.config(k).status(model.now).text).font(.caption)
                            }
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [Color(hex: 0x1A1F4B), Color(hex: 0x0B0D24)],
                                               startPoint: .top, endPoint: .bottom),
                                in: RoundedRectangle(cornerRadius: 28, style: .continuous))

                    Text("我的小队").font(.title2.bold())
                    VStack(alignment: .leading, spacing: 8) {
                        Label("组队功能", systemImage: "person.3.fill").font(.headline)
                        Text("和搭子一起定目标、互相监督。这个功能需要服务器，第二阶段再做。")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("我的")
        }
    }
}
