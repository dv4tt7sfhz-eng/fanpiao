import SwiftUI
import CryptoKit
import Security

// MARK: - 6.32 我的服务器：接自己的音乐服务器（Subsonic 标准接口）
//
// Navidrome、Airsonic、Gonic、Jellyfin（装 Subsonic 插件）、群晖 Audio Station（套件）等都用这个接口。
// 填地址（可以带端口）、用户名、密码；密码只存在手机钥匙串里，每次请求用「密码 + 随机盐」的 MD5 当令牌，不明文发送。

enum SubsonicCfg {
    static var server: String {
        get { UserDefaults.standard.string(forKey: "fp.ssServer") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "fp.ssServer") }
    }
    static var user: String {
        get { UserDefaults.standard.string(forKey: "fp.ssUser") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "fp.ssUser") }
    }
    static var name: String {
        get { UserDefaults.standard.string(forKey: "fp.ssName") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "fp.ssName") }
    }
    static var ready: Bool { !server.isEmpty && !user.isEmpty && password != nil }

    // 钥匙串
    private static let kc: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "fanpiao.subsonic", kSecAttrAccount as String: "password"]
    static var password: String? {
        var q = kc; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func setPassword(_ p: String?) {
        SecItemDelete(kc as CFDictionary)
        guard let p, let d = p.data(using: .utf8) else { return }
        var q = kc; q[kSecValueData as String] = d; q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(q as CFDictionary, nil)
    }
    static func signOut() { server = ""; user = ""; name = ""; setPassword(nil) }

    /// 「192.168.1.5:4533」这种没写 http 的补上
    static func normalize(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.lowercased().hasPrefix("http://") && !t.lowercased().hasPrefix("https://") { t = "http://" + t }
        while t.hasSuffix("/") { t.removeLast() }
        return t
    }
}

enum Subsonic {
    enum Err: LocalizedError {
        case badURL, server(String), net(String)
        var errorDescription: String? {
            switch self {
            case .badURL: "地址不对，例子：http://192.168.1.5:4533"
            case .server(let m): m
            case .net(let m): "连不上服务器：\(m)"
            }
        }
    }

    /// 带登录参数的网址
    static func url(_ method: String, _ q: [String: String] = [:], server: String? = nil, user: String? = nil, pass: String? = nil) -> URL? {
        let base = server ?? SubsonicCfg.server
        guard let p = pass ?? SubsonicCfg.password, var c = URLComponents(string: base + "/rest/" + method) else { return nil }
        let salt = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10)).lowercased()
        let token = Insecure.MD5.hash(data: Data((p + salt).utf8)).map { String(format: "%02x", $0) }.joined()
        var items = [URLQueryItem(name: "u", value: user ?? SubsonicCfg.user), URLQueryItem(name: "t", value: token), URLQueryItem(name: "s", value: salt),
                     URLQueryItem(name: "v", value: "1.16.1"), URLQueryItem(name: "c", value: "fanpiao"), URLQueryItem(name: "f", value: "json")]
        for (k, v) in q.sorted(by: { $0.key < $1.key }) { items.append(URLQueryItem(name: k, value: v)) }
        c.queryItems = items
        return c.url
    }

    static func call(_ method: String, _ q: [String: String] = [:], server: String? = nil, user: String? = nil, pass: String? = nil) async throws -> [String: Any] {
        guard let u = url(method, q, server: server, user: user, pass: pass) else { throw Err.badURL }
        let d: Data
        do { (d, _) = try await URLSession.shared.data(for: URLRequest(url: u, timeoutInterval: 12)) }
        catch { throw Err.net(error.localizedDescription) }
        guard let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let r = j["subsonic-response"] as? [String: Any] else {
            throw Err.server("服务器回的不是 Subsonic 接口的内容。确认地址和端口对不对（Navidrome 默认 4533）。")
        }
        if (r["status"] as? String) != "ok" {
            let e = r["error"] as? [String: Any]
            let code = e?["code"] as? Int ?? 0
            throw Err.server(code == 40 ? "用户名或密码不对。" : (e?["message"] as? String ?? "服务器报错（\(code)）"))
        }
        return r
    }

    /// 试着连一下；成功返回服务器名字
    static func ping(server: String, user: String, pass: String) async throws -> String {
        let r = try await call("ping", server: server, user: user, pass: pass)
        let t = (r["type"] as? String) ?? "Subsonic"
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    static func song(_ d: [String: Any]) -> HubSong? {
        guard let id = (d["id"] as? String) ?? (d["id"] as? Int).map(String.init), (d["isDir"] as? Bool) != true else { return nil }
        let cover = (d["coverArt"] as? String) ?? (d["coverArt"] as? Int).map(String.init)
        return HubSong(id: id, title: d["title"] as? String ?? "未知歌曲", artist: d["artist"] as? String ?? "",
                       art: cover.map { "ss:" + $0 }, preview: nil, src: .server)
    }

    struct Album: Identifiable, Hashable { let id: String; let name: String; let artist: String; let cover: String? }
    struct Playlist: Identifiable, Hashable { let id: String; let name: String; let count: Int; let cover: String? }

    static func album(_ d: [String: Any]) -> Album? {
        guard let id = (d["id"] as? String) ?? (d["id"] as? Int).map(String.init) else { return nil }
        return Album(id: id, name: (d["name"] as? String) ?? (d["title"] as? String) ?? "专辑", artist: d["artist"] as? String ?? "",
                     cover: (d["coverArt"] as? String) ?? (d["coverArt"] as? Int).map(String.init))
    }

    static func search(_ q: String) async throws -> [HubSong] {
        let r = try await call("search3", ["query": q, "songCount": "50", "albumCount": "0", "artistCount": "0"])
        return ((r["searchResult3"] as? [String: Any])?["song"] as? [[String: Any]] ?? []).compactMap(song)
    }

    /// type：newest 最新、random 随机、frequent 常听、recent 最近放过
    static func albums(_ type: String, size: Int = 20) async throws -> [Album] {
        let r = try await call("getAlbumList2", ["type": type, "size": "\(size)"])
        return ((r["albumList2"] as? [String: Any])?["album"] as? [[String: Any]] ?? []).compactMap(album)
    }

    static func albumSongs(_ id: String) async throws -> [HubSong] {
        let r = try await call("getAlbum", ["id": id])
        return ((r["album"] as? [String: Any])?["song"] as? [[String: Any]] ?? []).compactMap(song)
    }

    static func randomSongs(_ n: Int = 50) async throws -> [HubSong] {
        let r = try await call("getRandomSongs", ["size": "\(n)"])
        return ((r["randomSongs"] as? [String: Any])?["song"] as? [[String: Any]] ?? []).compactMap(song)
    }

    static func playlists() async throws -> [Playlist] {
        let r = try await call("getPlaylists")
        return ((r["playlists"] as? [String: Any])?["playlist"] as? [[String: Any]] ?? []).compactMap { d in
            guard let id = (d["id"] as? String) ?? (d["id"] as? Int).map(String.init) else { return nil }
            return Playlist(id: id, name: d["name"] as? String ?? "歌单", count: d["songCount"] as? Int ?? 0, cover: d["coverArt"] as? String)
        }
    }

    static func playlistSongs(_ id: String) async throws -> [HubSong] {
        let r = try await call("getPlaylist", ["id": id])
        return ((r["playlist"] as? [String: Any])?["entry"] as? [[String: Any]] ?? []).compactMap(song)
    }

    static func streamURL(_ id: String) -> URL? { url("stream", ["id": id]) }
    static func coverURL(_ id: String, _ size: Int) -> URL? { url("getCoverArt", ["id": id, "size": "\(size)"]) }
}

// MARK: - 页面

struct ServerBody: View {
    @Binding var path: [HubRoute]
    @State private var ready = SubsonicCfg.ready
    @State private var newest: [Subsonic.Album] = []
    @State private var random: [Subsonic.Album] = []
    @State private var lists: [Subsonic.Playlist] = []
    @State private var err: String?
    @State private var query = ""
    @State private var hub = HubPlayer.shared

    var body: some View {
        if ready { library } else { ServerLogin { ready = true } }
    }

    private var library: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "server.rack").font(.system(size: 18, weight: .bold)).foregroundStyle(PS.red)
                VStack(alignment: .leading, spacing: 1) {
                    Text(SubsonicCfg.name.isEmpty ? "我的服务器" : SubsonicCfg.name).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                    Text(SubsonicCfg.server.replacingOccurrences(of: "http://", with: "").replacingOccurrences(of: "https://", with: "") + " · " + SubsonicCfg.user)
                        .font(.system(size: 12)).foregroundStyle(PS.ink3).lineLimit(1)
                }
                Spacer(minLength: 0)
                Menu {
                    Button(role: .destructive) { SubsonicCfg.signOut(); withAnimation { ready = false } } label: { Label("退出这个服务器", systemImage: "rectangle.portrait.and.arrow.right") }
                } label: { Image(systemName: "ellipsis").font(.system(size: 16, weight: .bold)).foregroundStyle(.white).frame(width: 40, height: 40).glassCard(cornerRadius: 20, interactive: true) }
            }
            .padding(14).glassCard(cornerRadius: 18)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(PS.ink3)
                TextField("搜服务器上的歌", text: $query).submitLabel(.search)
                    .onSubmit { let q = query.trimmingCharacters(in: .whitespaces); if !q.isEmpty { path.append(.ssSearch(q)) } }
            }
            .font(.system(size: 15)).padding(.horizontal, 14).frame(height: 46).glassCard(cornerRadius: 23)

            Button { path.append(.ssRandom) } label: {
                Label("随便放 50 首", systemImage: "shuffle").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 46).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))

            if let err {
                Text(err).font(.system(size: 13)).foregroundStyle(PS.ink2).padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 16)
                    .onTapGesture { Task { await load() } }
            }
            if !newest.isEmpty { albumRow("最新加的专辑", newest) }
            if !random.isEmpty { albumRow("随便听听", random) }
            if !lists.isEmpty {
                title("服务器上的歌单")
                ForEach(lists) { l in
                    Button { path.append(.ssList(l.id, l.name)) } label: {
                        HStack(spacing: 12) {
                            ArtThumb(url: l.cover.flatMap { Subsonic.coverURL($0, 160) }, size: 52, radius: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l.name).font(.system(size: 15.5, weight: .bold)).foregroundStyle(.white).lineLimit(1)
                                Text("\(l.count) 首").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink3)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(0.98))
                }
            }
            if newest.isEmpty && random.isEmpty && lists.isEmpty && err == nil {
                HStack { Spacer(); ProgressView(); Spacer() }.padding(.top, 20)
            }
        }
        .task { if newest.isEmpty { await load() } }
    }

    private func title(_ s: String) -> some View { Text(s).font(.system(size: 19, weight: .heavy)).foregroundStyle(.white) }

    private func albumRow(_ t: String, _ a: [Subsonic.Album]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            title(t)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(a) { x in
                        Button { path.append(.ssAlbum(x.id, x.name, x.artist)) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                ArtThumb(url: x.cover.flatMap { Subsonic.coverURL($0, 300) }, size: 132, radius: 14)
                                Text(x.name).font(.system(size: 13.5, weight: .bold)).foregroundStyle(.white).lineLimit(1)
                                Text(x.artist).font(.system(size: 12)).foregroundStyle(PS.ink2).lineLimit(1)
                            }
                            .frame(width: 132)
                        }
                        .buttonStyle(.press(0.96))
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func load() async {
        err = nil
        do {
            async let a = Subsonic.albums("newest")
            async let b = Subsonic.albums("random")
            async let c = Subsonic.playlists()
            let (x, y, z) = try await (a, b, c)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { newest = x; random = y; lists = z }
            if x.isEmpty && z.isEmpty { err = "服务器上还没有歌。" }
        } catch {
            err = ((error as? LocalizedError)?.errorDescription ?? error.localizedDescription) + "（点这里再试）"
        }
    }
}

struct ServerLogin: View {
    var done: () -> Void
    @State private var server = SubsonicCfg.server.isEmpty ? (LaunchArgs.has("-fpMusicServer") ? "http://192.168.1.5:4533" : "") : SubsonicCfg.server
    @State private var user = SubsonicCfg.user.isEmpty ? (LaunchArgs.has("-fpMusicServer") ? "yiyang" : "") : SubsonicCfg.user
    @State private var pass = ""
    @State private var busy = false
    @State private var err: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("连上你自己的音乐服务器，整个曲库都能在线听、搜歌、放服务器上的歌单。支持 Subsonic 接口：Navidrome、Airsonic、Gonic、Jellyfin（装 Subsonic 插件）等。")
                .font(.system(size: 13.5)).foregroundStyle(PS.ink2)
            VStack(spacing: 0) {
                field("地址", "http://192.168.1.5:4533", $server, kb: .URL)
                Divider().overlay(PS.ink3.opacity(0.3))
                field("用户名", "服务器上的用户名", $user)
                Divider().overlay(PS.ink3.opacity(0.3))
                HStack {
                    Text("密码").font(.system(size: 15, weight: .bold)).foregroundStyle(.white).frame(width: 64, alignment: .leading)
                    SecureField("只存在这台手机的钥匙串里", text: $pass).textContentType(.password)
                }
                .padding(.horizontal, 16).frame(height: 52)
            }
            .font(.system(size: 15)).glassCard(cornerRadius: 18)
            if let err {
                Label(err, systemImage: "exclamationmark.circle.fill").font(.system(size: 13)).foregroundStyle(hx(0xff9f0a))
            }
            Button { connect() } label: {
                HStack(spacing: 6) {
                    if busy { ProgressView().tint(PS.onRed) }
                    Text(busy ? "正在连接" : "连接").font(.system(size: 15, weight: .heavy))
                }
                .foregroundStyle(PS.onRed).frame(maxWidth: .infinity).frame(height: 46).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
            .disabled(busy || server.isEmpty || user.isEmpty || pass.isEmpty)
            VStack(alignment: .leading, spacing: 6) {
                Text("地址怎么填").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                Text("· 在家里用：填电脑或 NAS 的局域网地址加端口，比如 http://192.168.1.5:4533（Navidrome 默认端口 4533）\n· 在外面也想听：填你给服务器配的域名，最好是 https\n· 第一次连局域网时手机会问「允许饭票查找本地网络」，要点允许")
                    .font(.system(size: 13)).foregroundStyle(PS.ink2).lineSpacing(3)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 16)
        }
    }

    private func field(_ t: String, _ ph: String, _ b: Binding<String>, kb: UIKeyboardType = .default) -> some View {
        HStack {
            Text(t).font(.system(size: 15, weight: .bold)).foregroundStyle(.white).frame(width: 64, alignment: .leading)
            TextField(ph, text: b).keyboardType(kb).textInputAutocapitalization(.never).autocorrectionDisabled()
        }
        .padding(.horizontal, 16).frame(height: 52)
    }

    private func connect() {
        let s = SubsonicCfg.normalize(server), u = user.trimmingCharacters(in: .whitespaces), p = pass
        guard URL(string: s) != nil else { err = Subsonic.Err.badURL.errorDescription; return }
        busy = true; err = nil
        Task { @MainActor in
            do {
                let n = try await Subsonic.ping(server: s, user: u, pass: p)
                SubsonicCfg.server = s; SubsonicCfg.user = u; SubsonicCfg.name = n; SubsonicCfg.setPassword(p)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                withAnimation { done() }
            } catch {
                err = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
            busy = false
        }
    }
}
