import SwiftUI
import AVFoundation

// MARK: - 6.31 链接添加：粘贴音频文件的链接，饭票下载到手机里，以后像本地音乐一样放
//
// 能加的：直接指向音频文件的链接（mp3 / m4a / aac / flac / wav …），比如自己网盘的直链、自己服务器上的歌。
// 加不了的：QQ 音乐、网易云、酷狗这些平台的歌曲页 —— 那是网页，不是音频文件，饭票拿不到里面的歌，
// 会提示用「导入歌单」去 Apple Music 里找同一首。

struct LinkSong: Codable, Identifiable, Hashable {
    var id: String          // 存在手机里的文件名
    var title: String
    var artist: String
    var url: String         // 原来的链接
    var added = Date()
}

enum LinkMusic {
    static let audioExt = ["mp3", "m4a", "aac", "wav", "flac", "aiff", "aif", "caf", "mp4", "m4b", "ogg", "opus"]
    static let maxBytes: Int64 = 300 * 1024 * 1024

    static var dir: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("LinkMusic", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func url(_ name: String) -> URL? {
        let u = dir.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    // 记录（歌名、歌手、原链接）
    static func load() -> [LinkSong] {
        guard let d = UserDefaults.standard.data(forKey: "fp.linkSongs"),
              let l = try? JSONDecoder().decode([LinkSong].self, from: d) else { return [] }
        return l.filter { url($0.id) != nil }
    }

    static func save(_ l: [LinkSong]) {
        if let d = try? JSONEncoder().encode(l) { UserDefaults.standard.set(d, forKey: "fp.linkSongs") }
    }

    static func songs() -> [HubSong] {
        load().map { HubSong(id: $0.id, title: $0.title, artist: $0.artist, art: nil, preview: nil, src: .link) }
    }

    static func delete(_ id: String) {
        try? FileManager.default.removeItem(at: dir.appendingPathComponent(id))
        save(load().filter { $0.id != id })
    }

    static func rename(_ id: String, title: String, artist: String) {
        var l = load()
        if let i = l.firstIndex(where: { $0.id == id }) { l[i].title = title; l[i].artist = artist; save(l) }
    }

    // ---------- 从粘贴的文字里拆出一条条 ----------

    struct Want: Identifiable, Hashable {
        let id = UUID()
        var name: String        // 链接前面写的名字（可以没有）
        var url: URL
    }

    /// 一行一条；链接前面可以写「歌名 - 歌手」
    static func parse(_ text: String) -> [Want] {
        var out: [Want] = []
        for line in text.components(separatedBy: .newlines) {
            let urls = PlaylistParse.urls(line)
            guard let u = urls.first else { continue }
            var name = line
            if let r = line.range(of: u.absoluteString) { name = String(line[..<r.lowerBound]) }
            name = name.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "：:|，,")))
            out.append(Want(name: name, url: u))
        }
        return out
    }

    /// 平台歌曲页（不是音频文件）
    static func platformPage(_ u: URL) -> String? {
        let h = (u.host ?? "").lowercased()
        let ext = u.pathExtension.lowercased()
        if audioExt.contains(ext) { return nil }
        let map: [(String, String)] = [("music.163.com", "网易云音乐"), ("163cn.tv", "网易云音乐"), ("y.qq.com", "QQ 音乐"), ("c.y.qq.com", "QQ 音乐"),
                                       ("kugou.com", "酷狗音乐"), ("kuwo.cn", "酷我音乐"), ("music.apple.com", "Apple Music"), ("spotify.com", "Spotify"),
                                       ("qishui", "汽水音乐"), ("douyin.com", "抖音"), ("bilibili.com", "哔哩哔哩"), ("b23.tv", "哔哩哔哩"),
                                       ("youtube.com", "YouTube"), ("youtu.be", "YouTube"), ("bodian", "波点音乐")]
        return map.first { h.contains($0.0) }?.1
    }

    enum Fail: LocalizedError {
        case page(String), notAudio, tooBig, http(Int), cantPlay
        var errorDescription: String? {
            switch self {
            case .page(let p): "这是\(p)的歌曲页面，不是音频文件，饭票拿不到里面的歌。可以用 Apple Music 里的「导入歌单」找同一首。"
            case .notAudio: "这个链接打开是网页，不是音频文件。要用能直接下载 mp3、m4a 的链接（网盘的「直链」）。"
            case .tooBig: "文件超过 300 MB，太大了。"
            case .http(let c): "链接打不开（\(c)），可能过期了或者要登录。"
            case .cantPlay: "下载下来了，但不是能放的音频。"
            }
        }
    }

    /// 下载一条，返回存好的歌
    static func fetch(_ w: Want) async throws -> LinkSong {
        var u = w.url
        if let p = platformPage(u) { throw Fail.page(p) }
        // http 的链接先换成 https（苹果默认不让 App 用不加密的连接）
        if u.scheme?.lowercased() == "http", var c = URLComponents(url: u, resolvingAgainstBaseURL: false) { c.scheme = "https"; u = c.url ?? u }
        var r = URLRequest(url: u, timeoutInterval: 30)
        r.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        let (tmp, resp) = try await URLSession.shared.download(for: r)
        defer { try? FileManager.default.removeItem(at: tmp) }
        if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) { throw Fail.http(h.statusCode) }
        if let f = resp.url, let p = platformPage(f) { throw Fail.page(p) }
        let mime = (resp.mimeType ?? "").lowercased()
        let size = (try? FileManager.default.attributesOfItem(atPath: tmp.path)[.size] as? Int64) ?? 0
        if size > maxBytes { throw Fail.tooBig }
        let sugg = resp.suggestedFilename ?? u.lastPathComponent
        var ext = (sugg as NSString).pathExtension.lowercased()
        if !audioExt.contains(ext) { ext = u.pathExtension.lowercased() }
        if !audioExt.contains(ext) {
            ext = mime.contains("mpeg") || mime.contains("mp3") ? "mp3" : mime.contains("mp4") || mime.contains("m4a") || mime.contains("aac") ? "m4a"
                : mime.contains("wav") ? "wav" : mime.contains("flac") ? "flac" : mime.contains("ogg") ? "ogg" : ""
        }
        if mime.hasPrefix("text/") || mime.contains("html") || mime.contains("json") || ext.isEmpty { throw Fail.notAudio }
        let name = String(UUID().uuidString.prefix(8)) + "." + ext
        let dest = dir.appendingPathComponent(String(name))
        try FileManager.default.moveItem(at: tmp, to: dest)
        // 能不能放
        let asset = AVURLAsset(url: dest)
        let playable = (try? await asset.load(.isPlayable)) ?? false
        let dur = (try? await asset.load(.duration)).map(CMTimeGetSeconds) ?? 0
        guard playable, dur > 1 else { try? FileManager.default.removeItem(at: dest); throw Fail.cantPlay }
        // 名字：先用写在链接前面的，再看文件里自带的，最后用文件名
        var title = "", artist = ""
        if !w.name.isEmpty {
            let p = w.name.components(separatedBy: " - ")
            if p.count >= 2 { title = p[0].trimmingCharacters(in: .whitespaces); artist = p.dropFirst().joined(separator: " - ").trimmingCharacters(in: .whitespaces) }
            else { title = w.name }
        }
        if title.isEmpty || artist.isEmpty, let meta = try? await asset.load(.commonMetadata) {
            if title.isEmpty, let t = AVMetadataItem.metadataItems(from: meta, filteredByIdentifier: .commonIdentifierTitle).first,
               let s = try? await t.load(.stringValue), !s.isEmpty { title = s }
            if artist.isEmpty, let a = AVMetadataItem.metadataItems(from: meta, filteredByIdentifier: .commonIdentifierArtist).first,
               let s = try? await a.load(.stringValue), !s.isEmpty { artist = s }
        }
        if title.isEmpty {
            let base = ((sugg as NSString).deletingPathExtension as NSString).lastPathComponent.removingPercentEncoding ?? "链接里的歌"
            let p = base.components(separatedBy: " - ")
            if p.count >= 2 { artist = artist.isEmpty ? p[0] : artist; title = p.dropFirst().joined(separator: " - ") } else { title = base }
        }
        let s = LinkSong(id: String(name), title: title, artist: artist.isEmpty ? (u.host ?? "链接") : artist, url: w.url.absoluteString)
        save([s] + load())
        return s
    }
}

// MARK: - 页面

struct LinkBody: View {
    @State private var songs = LinkMusic.songs()
    @State private var hub = HubPlayer.shared
    @State private var adding = LaunchArgs.has("-fpMusicLinkAdd")
    @State private var editing: HubSong?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("粘贴音频文件的链接（mp3、m4a、flac、wav 等），饭票会下载到这台手机上，以后不联网也能放，锁屏也能切歌。")
                .font(.system(size: 13.5)).foregroundStyle(PS.ink2)
            HStack(spacing: 10) {
                Button { adding = true } label: {
                    Label("添加链接", systemImage: "link.badge.plus").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.onRed)
                        .frame(maxWidth: .infinity).frame(height: 46).background(PS.red, in: Capsule())
                }
                Button { hub.shuffle = false; hub.play(songs) } label: {
                    Label("播放全部", systemImage: "play.fill").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 46).glassCard(cornerRadius: 23, interactive: true)
                }
                .disabled(songs.isEmpty)
            }
            .buttonStyle(.press(0.96))
            if songs.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "link").font(.system(size: 40)).foregroundStyle(PS.ink3)
                    Text("还没有用链接加的歌").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 40)
            }
            ForEach(Array(songs.enumerated()), id: \.element.id) { i, s in
                SongRow(song: s, n: i + 1, addable: false) { hub.play(songs, at: i) }
                    .contextMenu {
                        Button { editing = s } label: { Label("改名字", systemImage: "pencil") }
                        Button(role: .destructive) { LinkMusic.delete(s.id); withAnimation { songs = LinkMusic.songs() } } label: { Label("删掉这首", systemImage: "trash") }
                    }
            }
        }
        .sheet(isPresented: $adding, onDismiss: { withAnimation { songs = LinkMusic.songs() } }) {
            LinkAddSheet { withAnimation { songs = LinkMusic.songs() } }.presentationDetents([.large])
        }
        .sheet(item: $editing) { s in
            LinkRename(song: s) { withAnimation { songs = LinkMusic.songs() } }.presentationDetents([.medium])
        }
    }
}

struct LinkAddSheet: View {
    var onAdd: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = LaunchArgs.has("-fpMusicLinkAdd")
        ? "晴天 - 周杰伦 https://example.com/music/qingtian.mp3\nhttps://pan.example.cn/d/稻香.m4a\n网易云 https://music.163.com/song?id=186016"
        : ""
    @State private var rows: [Row] = []
    @State private var busy = false
    @FocusState private var focus: Bool

    struct Row: Identifiable {
        let id = UUID()
        var want: LinkMusic.Want
        var state: St = .wait
        enum St { case wait, loading, done(String), fail(String) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("一行一个链接。链接前面可以写「歌名 - 歌手」，不写的话用文件里自带的名字。")
                        .font(.system(size: 13.5)).foregroundStyle(PS.ink2)
                    TextEditor(text: $text)
                        .focused($focus)
                        .font(.system(size: 14.5, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 150)
                        .padding(10)
                        .glassCard(cornerRadius: 16)
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("晴天 - 周杰伦 https://…/qingtian.mp3").font(.system(size: 14.5, design: .monospaced)).foregroundStyle(PS.ink3).padding(18).allowsHitTesting(false)
                            }
                        }
                    HStack(spacing: 10) {
                        Button {
                            if let s = UIPasteboard.general.string { text = text.isEmpty ? s : text + "\n" + s }
                        } label: {
                            Label("粘贴", systemImage: "doc.on.clipboard").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 46).glassCard(cornerRadius: 23, interactive: true)
                        }
                        Button { start() } label: {
                            HStack(spacing: 6) {
                                if busy { ProgressView().tint(PS.onRed) }
                                Text(busy ? "下载中" : "添加").font(.system(size: 15, weight: .heavy))
                            }
                            .foregroundStyle(PS.onRed).frame(maxWidth: .infinity).frame(height: 46).background(PS.red, in: Capsule())
                        }
                        .disabled(busy || LinkMusic.parse(text).isEmpty)
                    }
                    .buttonStyle(.press(0.96))
                    ForEach(rows) { r in row(r) }
                    if rows.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("什么链接能用").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                            Text("· 网址结尾是 .mp3、.m4a、.flac 这种，点开会直接下载或播放的\n· 网盘里的「直链」、自己电脑或服务器上的歌\n· QQ 音乐、网易云、酷狗的分享链接不行：那是网页，饭票拿不到里面的歌（这些平台的歌有版权保护）")
                                .font(.system(size: 13)).foregroundStyle(PS.ink2).lineSpacing(3)
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 16)
                    }
                }
                .padding(18)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(hx(0x0e0e10).ignoresSafeArea())
            .navigationTitle("添加链接").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
        .task {
            if LaunchArgs.has("-fpMusicLinkAdd") {
                // 截图用：摆出三种结果
                let w = LinkMusic.parse(text)
                if w.count == 3 {
                    rows = [Row(want: w[0], state: .done("晴天 · 周杰伦")), Row(want: w[1], state: .loading),
                            Row(want: w[2], state: .fail(LinkMusic.Fail.page("网易云音乐").errorDescription ?? ""))]
                }
            }
        }
    }

    private func row(_ r: Row) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                switch r.state {
                case .wait: Image(systemName: "circle.dotted").foregroundStyle(PS.ink3)
                case .loading: ProgressView().tint(.white)
                case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(PS.red)
                case .fail: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(hx(0xff9f0a))
                }
            }
            .font(.system(size: 20)).frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 3) {
                switch r.state {
                case .done(let n): Text(n).font(.system(size: 15, weight: .bold)).foregroundStyle(.white).lineLimit(1)
                default: Text(r.want.name.isEmpty ? (r.want.url.lastPathComponent.removingPercentEncoding ?? r.want.url.absoluteString) : r.want.name)
                        .font(.system(size: 15, weight: .bold)).foregroundStyle(.white).lineLimit(1)
                }
                Text(r.want.url.host ?? r.want.url.absoluteString).font(.system(size: 12)).foregroundStyle(PS.ink3).lineLimit(1)
                if case .fail(let m) = r.state { Text(m).font(.system(size: 12.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true) }
                if case .loading = r.state { Text("下载中…").font(.system(size: 12.5)).foregroundStyle(PS.ink2) }
            }
            Spacer(minLength: 0)
        }
        .padding(14).glassCard(cornerRadius: 16)
    }

    private func start() {
        focus = false
        rows = LinkMusic.parse(text).map { Row(want: $0) }
        busy = true
        Task { @MainActor in
            for i in rows.indices {
                rows[i].state = .loading
                do {
                    let s = try await LinkMusic.fetch(rows[i].want)
                    withAnimation { rows[i].state = .done(s.title + " · " + s.artist) }
                    onAdd()
                } catch {
                    withAnimation { rows[i].state = .fail((error as? LocalizedError)?.errorDescription ?? "下载失败：\(error.localizedDescription)") }
                }
            }
            busy = false
            if rows.contains(where: { if case .done = $0.state { return true }; return false }) {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }
}

struct LinkRename: View {
    let song: HubSong
    var onSave: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var artist = ""
    var body: some View {
        NavigationStack {
            Form {
                TextField("歌名", text: $title)
                TextField("歌手", text: $artist)
            }
            .navigationTitle("改名字").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { LinkMusic.rename(song.id, title: title, artist: artist); onSave(); dismiss() }.disabled(title.isEmpty)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { title = song.title; artist = song.artist }
    }
}
