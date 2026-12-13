import SwiftUI
import UniformTypeIdentifiers

// 4.8 备份和恢复：数据只存在这台手机上，换手机、重装前先备份成一个文件；恢复时先检查是不是饭票的备份。

extension L {
    static let backupRow = "备份 / 恢复数据"
    static let backupTitle = "备份和恢复"
    static let backupSub = "饭票的数据只存在这台手机上。换手机、重新安装之前，先把数据存成一个文件（可以发给自己、存到文件 App）；装好以后从这个文件恢复。"
    static let backupSave = "存成备份文件"
    static let backupLoad = "从备份文件恢复"
    static let backupLoadWarn = "恢复会用备份里的数据替换现在这台手机上的全部数据。"
    static let backupDone = "恢复好了"
    static let backupBad = "这个文件不是饭票的备份"
    static func backupInfo(_ days: Int, _ kb: Int) -> String { "现在有 \(days) 天的记录，大约 \(kb) KB" }
}

struct BackupSheet: View {
    @Environment(AppModel.self) private var model
    @State private var url: URL?
    @State private var picking = false
    @State private var confirm = false
    @State private var pending: String?

    var body: some View {
        SheetFrame(title: L.backupTitle) {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "备", height: 150)
            Text(L.backupSub).font(.footnote).foregroundStyle(Palette.ink2)
            Text(L.backupInfo(Int(model.stats?.days ?? 0), max(1, model.state.utf8.count / 1024)))
                .font(.subheadline.weight(.semibold))
            if let url {
                ShareLink(item: url) {
                    Label(L.backupSave, systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .glassCard(cornerRadius: 25, tint: hx(0xe5404a).opacity(0.5), interactive: true)
            }
            Button {
                picking = true
            } label: {
                Label(L.backupLoad, systemImage: "arrow.down.doc")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .glassCard(cornerRadius: 25, interactive: true)
            Text(L.backupLoadWarn).font(.caption).foregroundStyle(Palette.ink3)
        }
        .task { url = writeFile() }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json, .plainText, .data]) { r in
            guard case .success(let u) = r else { return }
            let ok = u.startAccessingSecurityScopedResource()
            defer { if ok { u.stopAccessingSecurityScopedResource() } }
            guard let d = try? Data(contentsOf: u), let s = String(data: d, encoding: .utf8), model.looksLikeBackup(s) else {
                model.say(L.backupBad)
                return
            }
            pending = s
            confirm = true
        }
        .confirmationDialog(L.backupLoadWarn, isPresented: $confirm, titleVisibility: .visible) {
            Button(L.backupLoad, role: .destructive) {
                if let s = pending {
                    Task { await model.restore(s) }
                }
            }
        }
    }

    private func writeFile() -> URL? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("饭票备份-\(f.string(from: Date())).json")
        do {
            try model.state.write(to: u, atomically: true, encoding: .utf8)
            return u
        } catch {
            return nil
        }
    }
}
