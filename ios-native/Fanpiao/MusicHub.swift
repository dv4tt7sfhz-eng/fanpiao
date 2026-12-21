import SwiftUI
import AVFoundation
import MediaPlayer
import StoreKit

// MARK: - 5.9.1 音乐：像音乐 App 一样接音乐源
//
// 三个音乐源：
// 1. Apple Music —— 搜歌、热门榜单用苹果公开的 iTunes 搜索和排行榜接口（不用开发者账号）；
//    播放用系统的 Apple Music 播放器（MPMusicPlayerController），开了 Apple Music 会员能听完整，没开只能试听 30 秒。
//    「资料库」直接读「音乐」App 里你自己的歌单。
// 2. 本地音乐 —— 从「文件」导入 mp3 / m4a / flac / wav（微信、网盘里存到文件的歌都行）。
// 3. 饭票小曲 —— 原来那 5 首。
// 5. 我的服务器（6.32）—— 接自己的 Subsonic 音乐服务器（ServerMusic.swift）。
// 4. 链接添加（6.31）—— 粘贴音频文件的链接，下载到手机里（LinkMusic.swift）。
// 导入歌单：粘贴 QQ 音乐、网易云、Spotify、Apple Music 等的链接或分享文字，或者直接一行一首写歌名，
// 饭票去 Apple Music 里找同一首，存成自己的歌单。

enum SongSrc: String, Codable { case apple, local, library, link, server }

struct HubSong: Codable, Identifiable, Hashable {
    var id: String          // apple: 商店编号；local: 文件名；library: "lib:持久编号"
    var title: String
    var artist: String
    var art: String?        // 封面网址（带 {s} 的会换成尺寸）
    var preview: String?    // 30 秒试听
    var src: SongSrc = .apple

    func artURL(_ size: Int) -> URL? {
        guard var a = art else { return nil }
        if a.hasPrefix("ss:") { return Subsonic.coverURL(String(a.dropFirst(3)), size) }
        a = a.replacingOccurrences(of: "{s}", with: "\(size)x\(size)")
        a = a.replacingOccurrences(of: "100x100", with: "\(size)x\(size)")
        return URL(string: a)
    }
}

struct HubList: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var from: String        // 从哪个平台导进来的
    var songs: [HubSong]
    var made = Date()
}

// MARK: - Apple Music 目录（公开接口）

enum AppleCat {
    static var country: String {
        get { UserDefaults.standard.string(forKey: "fp.amCountry") ?? "cn" }
        set { UserDefaults.standard.set(newValue, forKey: "fp.amCountry") }
    }

    static func get(_ s: String, headers: [String: String] = [:]) async throws -> Data {
        guard let u = URL(string: s) else { throw URLError(.badURL) }
        var r = URLRequest(url: u, timeoutInterval: 10)
        r.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
        let d: Data, resp: URLResponse
        do { (d, resp) = try await URLSession.shared.data(for: r) }
        catch { NSLog("[music] net error %@ %@", s, error.localizedDescription); throw error }
        if let h = resp as? HTTPURLResponse, h.statusCode == 403 || h.statusCode == 429 { throw URLError(.resourceUnavailable) }
        return d
    }

    static func json(_ d: Data) -> [String: Any] { (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:] }

    static func song(_ r: [String: Any]) -> HubSong? {
        guard let id = (r["trackId"] as? Int).map(String.init) ?? (r["id"] as? String),
              let t = (r["trackName"] as? String) ?? (r["name"] as? String) else { return nil }
        return HubSong(id: id, title: t, artist: r["artistName"] as? String ?? "",
                       art: (r["artworkUrl100"] as? String), preview: r["previewUrl"] as? String)
    }

    static func q(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?"))) ?? s }

    /// 搜歌
    static func search(_ term: String, limit: Int = 30) async throws -> [HubSong] {
        let d = try await get("https://itunes.apple.com/search?term=\(q(term))&country=\(country)&media=music&entity=song&limit=\(limit)")
        return (json(d)["results"] as? [[String: Any]] ?? []).compactMap(song)
    }

    /// 按编号查（单曲或者专辑里的歌）
    static func lookup(_ ids: [String], album: Bool = false) async throws -> [HubSong] {
        guard !ids.isEmpty else { return [] }
        let d = try await get("https://itunes.apple.com/lookup?id=\(ids.joined(separator: ","))&country=\(country)\(album ? "&entity=song" : "")")
        return (json(d)["results"] as? [[String: Any]] ?? []).filter { ($0["wrapperType"] as? String) == "track" }.compactMap(song)
    }

    struct Chart: Identifiable, Hashable {
        let id: String
        let name: String
        let sub: String
        let art: String?
        let kind: Kind
        enum Kind: Hashable { case songs, album, term(String) }
    }

    /// 热门：排行榜（最多人听的歌、专辑）
    static func topSongs(_ n: Int = 50) async throws -> [HubSong] {
        let d = try await get("https://rss.marketingtools.apple.com/api/v2/\(country)/music/most-played/\(n)/songs.json")
        let res = (json(d)["feed"] as? [String: Any])?["results"] as? [[String: Any]] ?? []
        return res.compactMap(song)
    }

    static func topAlbums(_ n: Int = 12) async throws -> [Chart] {
        let d = try await get("https://rss.marketingtools.apple.com/api/v2/\(country)/music/most-played/\(n)/albums.json")
        let res = (json(d)["feed"] as? [String: Any])?["results"] as? [[String: Any]] ?? []
        return res.compactMap { r in
            guard let id = r["id"] as? String, let n = r["name"] as? String else { return nil }
            return Chart(id: id, name: n, sub: r["artistName"] as? String ?? "", art: r["artworkUrl100"] as? String, kind: .album)
        }
    }

    /// 饭点歌单：按关键词在 Apple Music 里找
    static let mealLists: [(String, String, String, UInt32)] = [
        ("早餐 · 清醒一下", "City Pop", "sunrise.fill", 0xffb27a),
        ("午饭 · 食堂排队", "华语流行", "fork.knife", 0xff6a6a),
        ("下午茶 · 爵士", "Jazz Cafe", "cup.and.saucer.fill", 0xd8a2ff),
        ("晚饭 · 回宿舍", "Lofi", "house.fill", 0xffd27a),
        ("深夜 · 泡面", "钢琴 治愈", "moon.stars.fill", 0x7a8cff),
    ]
}

// MARK: - 热门歌单缓存：加载不跟着页面走（首页重建时页面会重来，请求不该被取消）

@MainActor @Observable
final class HubCatalog {
    static let shared = HubCatalog()
    var top: [HubSong] = []
    var albums: [AppleCat.Chart] = []
    var failed = false
    @ObservationIgnored private var loading = false
    @ObservationIgnored private var loadedAt: Date?

    func load(force: Bool = false) {
        if loading { return }
        if !force, let t = loadedAt, Date().timeIntervalSince(t) < 1800, !top.isEmpty { return }
        loading = true; failed = false
        Task { @MainActor in
            await HubPlayer.shared.refreshCaps()
            for attempt in 0..<3 {
                do {
                    async let a = AppleCat.topSongs(50)
                    async let b = AppleCat.topAlbums(12)
                    let (x, y) = try await (a, b)
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { top = x; albums = y }
                    loadedAt = Date(); break
                } catch {
                    NSLog("[music] chart error attempt %d: %@", attempt, error.localizedDescription)
                    if attempt == 2 { failed = true } else { try? await Task.sleep(for: .seconds(2)) }
                }
            }
            loading = false
        }
    }
}

// MARK: - 播放器（Apple Music / 本地 / 试听 合在一起）

@MainActor @Observable
final class HubPlayer {
    static let shared = HubPlayer()

    var queue: [HubSong] = []
    var index = 0
    var playing = false
    var progress: Double = 0     // 0–1
    var duration: Double = 0
    var previewOnly = false       // 没会员：只能试听
    var amAuth: SKCloudServiceAuthorizationStatus = SKCloudServiceController.authorizationStatus()
    var canCatalog = false
    var libAuth: MPMediaLibraryAuthorizationStatus = MPMediaLibrary.authorizationStatus()
    var lists: [HubList] = HubPlayer.loadLists()
    var shuffle = false
    var repeatOne = false

    var current: HubSong? { queue.indices.contains(index) ? queue[index] : nil }
    var active: Bool { current != nil }

    @ObservationIgnored private let am = MPMusicPlayerController.applicationQueuePlayer
    @ObservationIgnored private var av: AVPlayer?
    @ObservationIgnored private var avEnd: NSObjectProtocol?
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var observing = false
    @ObservationIgnored private var usingAM = false
    @ObservationIgnored private var libItems: [MPMediaItem] = []

    // ---------- 授权 ----------

    func connectAppleMusic() async {
        let s: SKCloudServiceAuthorizationStatus = await withCheckedContinuation { c in
            SKCloudServiceController.requestAuthorization { c.resume(returning: $0) }
        }
        amAuth = s
        if MPMediaLibrary.authorizationStatus() == .notDetermined {
            let l: MPMediaLibraryAuthorizationStatus = await withCheckedContinuation { c in
                MPMediaLibrary.requestAuthorization { c.resume(returning: $0) }
            }
            libAuth = l
        } else { libAuth = MPMediaLibrary.authorizationStatus() }
        await refreshCaps()
    }

    func refreshCaps() async {
        guard SKCloudServiceController.authorizationStatus() == .authorized else { canCatalog = false; return }
        let ctl = SKCloudServiceController()
        let caps: SKCloudServiceCapability = await withCheckedContinuation { c in
            ctl.requestCapabilities { caps, _ in c.resume(returning: caps) }
        }
        canCatalog = caps.contains(.musicCatalogPlayback)
        let cc: String? = await withCheckedContinuation { c in
            ctl.requestStorefrontCountryCode { code, _ in c.resume(returning: code) }
        }
        if let cc, !cc.isEmpty { AppleCat.country = cc.lowercased() }
    }

    // ---------- 播放 ----------

    func play(_ songs: [HubSong], at i: Int = 0) {
        guard !songs.isEmpty else { return }
        MusicBox.shared.pause(fade: 0.3)    // 饭票小曲先停
        var list = songs
        var start = i
        if shuffle {
            let first = list.remove(at: i)
            list.shuffle(); list.insert(first, at: 0); start = 0
        }
        queue = list
        index = start
        startCurrent(fromQueue: true)
    }

    /// 放「音乐」App 资料库里的一个歌单
    func playLibrary(_ pl: MPMediaPlaylist, at i: Int = 0) {
        let items = pl.items
        guard !items.isEmpty else { return }
        MusicBox.shared.pause(fade: 0.3)
        stopAV()
        libItems = items
        queue = items.map(Self.libSong)
        index = min(i, items.count - 1)
        usingAM = true
        previewOnly = false
        observeAM()
        am.setQueue(with: MPMediaItemCollection(items: items))
        am.nowPlayingItem = items[index]
        am.shuffleMode = shuffle ? .songs : .off
        am.prepareToPlay { [weak self] _ in Task { @MainActor in self?.am.play(); self?.playing = true } }
        startTicker()
    }

    nonisolated static func libSong(_ it: MPMediaItem) -> HubSong {
        HubSong(id: "lib:\(it.persistentID)", title: it.title ?? "未知歌曲", artist: it.artist ?? "", art: nil, preview: nil, src: .library)
    }

    private func startCurrent(fromQueue: Bool) {
        guard let s = current else { return }
        switch s.src {
        case .apple:
            if canCatalog {
                stopAV()
                usingAM = true
                previewOnly = false
                observeAM()
                // 把后面的歌一起交给系统播放器，锁屏、耳机切歌都能用
                let ids = queue[index...].filter { $0.src == .apple }.map(\.id)
                am.setQueue(with: MPMusicPlayerStoreQueueDescriptor(storeIDs: ids))
                am.repeatMode = repeatOne ? .one : .none
                am.prepareToPlay { [weak self] err in
                    Task { @MainActor in
                        guard let self else { return }
                        if err != nil, let p = s.preview, let u = URL(string: p) {
                            // 系统播放器放不了（没会员、地区不对）→ 退回试听
                            self.usingAM = false
                            self.previewOnly = true
                            self.playAV(u, title: s.title, artist: s.artist)
                        } else {
                            self.am.play(); self.playing = true
                        }
                    }
                }
                startTicker()
            } else if let p = s.preview, let u = URL(string: p) {
                previewOnly = true
                playAV(u, title: s.title, artist: s.artist)
            } else { next() }
        case .local:
            previewOnly = false
            if let u = LocalMusic.url(s.id) { playAV(u, title: s.title, artist: s.artist) } else { next() }
        case .link:
            previewOnly = false
            if let u = LinkMusic.url(s.id) { playAV(u, title: s.title, artist: s.artist) } else { next() }
        case .server:
            previewOnly = false
            if let u = Subsonic.streamURL(s.id) { playAV(u, title: s.title, artist: s.artist) } else { next() }
        case .library:
            break
        }
    }

    private func playAV(_ u: URL, title: String, artist: String) {
        if usingAM { am.stop(); usingAM = false }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        let item = AVPlayerItem(url: u)
        if av == nil { av = AVPlayer() }
        av?.replaceCurrentItem(with: item)
        if let o = avEnd { NotificationCenter.default.removeObserver(o) }
        avEnd = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.ended() }
        }
        av?.play()
        playing = true
        setupRemote()
        nowPlaying(title: title, artist: artist)
        startTicker()
    }

    private func ended() {
        if repeatOne { av?.seek(to: .zero); av?.play(); return }
        if index + 1 < queue.count { index += 1; startCurrent(fromQueue: true) }
        else { playing = false; progress = 0 }
    }

    private func stopAV() {
        av?.pause()
        av?.replaceCurrentItem(with: nil)
    }

    func toggle() {
        if usingAM {
            if am.playbackState == .playing { am.pause(); playing = false } else { am.play(); playing = true }
        } else if let av {
            if playing { av.pause(); playing = false } else { av.play(); playing = true }
        }
        updateNowPlayingRate()
    }

    func pause() {
        if usingAM { am.pause() } else { av?.pause() }
        playing = false
        updateNowPlayingRate()
    }

    func next() {
        if usingAM { am.skipToNextItem(); return }
        guard index + 1 < queue.count else { return }
        index += 1; startCurrent(fromQueue: true)
    }

    func prev() {
        if usingAM {
            if am.currentPlaybackTime > 3 { am.skipToBeginning() } else { am.skipToPreviousItem() }
            return
        }
        if let av, av.currentTime().seconds > 3 { av.seek(to: .zero); return }
        guard index > 0 else { return }
        index -= 1; startCurrent(fromQueue: true)
    }

    func jump(_ i: Int) {
        guard queue.indices.contains(i) else { return }
        index = i
        if queue[i].src == .library {
            guard libItems.indices.contains(i) else { return }
            am.nowPlayingItem = libItems[i]
            am.play(); playing = true
            return
        }
        startCurrent(fromQueue: true)
    }

    func seek(_ f: Double) {
        guard duration > 0 else { return }
        let t = duration * f
        if usingAM { am.currentPlaybackTime = t } else { av?.seek(to: CMTime(seconds: t, preferredTimescale: 600)) }
        progress = f
    }

    func setRepeat(_ on: Bool) { repeatOne = on; am.repeatMode = on ? .one : .none }

    // ---------- 进度 / 系统播放器同步 ----------

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        if usingAM {
            let d = am.nowPlayingItem?.playbackDuration ?? 0
            duration = d
            progress = d > 0 ? min(1, am.currentPlaybackTime / d) : 0
            playing = am.playbackState == .playing
        } else if let av, let it = av.currentItem {
            let d = it.duration.seconds
            duration = d.isFinite ? d : 0
            let c = av.currentTime().seconds
            progress = duration > 0 && c.isFinite ? min(1, c / duration) : 0
        }
    }

    private func observeAM() {
        guard !observing else { return }
        observing = true
        am.beginGeneratingPlaybackNotifications()
        NotificationCenter.default.addObserver(forName: .MPMusicPlayerControllerNowPlayingItemDidChange, object: am, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.syncAMIndex() }
        }
        NotificationCenter.default.addObserver(forName: .MPMusicPlayerControllerPlaybackStateDidChange, object: am, queue: .main) { [weak self] _ in
            Task { @MainActor in guard let self, self.usingAM else { return }; self.playing = self.am.playbackState == .playing }
        }
    }

    private func syncAMIndex() {
        guard usingAM, let it = am.nowPlayingItem else { return }
        let sid = it.playbackStoreID
        if let i = queue.firstIndex(where: { $0.id == sid || $0.id == "lib:\(it.persistentID)" }) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { index = i }
        }
    }

    // ---------- 锁屏和耳机（本地和试听；系统播放器自己会处理） ----------

    @ObservationIgnored private var remoteReady = false
    private func setupRemote() {
        guard !remoteReady else { return }
        remoteReady = true
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.toggle() }; return .success }
        c.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.pause() }; return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.toggle() }; return .success }
        c.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.next() }; return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.prev() }; return .success }
    }

    private func nowPlaying(title: String, artist: String) {
        var info: [String: Any] = [MPMediaItemPropertyTitle: title, MPMediaItemPropertyArtist: artist.isEmpty ? "饭票" : artist,
                                   MPNowPlayingInfoPropertyPlaybackRate: 1.0]
        if previewOnly { info[MPMediaItemPropertyAlbumTitle] = "试听 30 秒" }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        if let u = current?.artURL(600) {
            Task {
                guard let (d, _) = try? await URLSession.shared.data(from: u), let img = UIImage(data: d) else { return }
                var i = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                i[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
                MPNowPlayingInfoCenter.default().nowPlayingInfo = i
            }
        }
    }

    private func updateNowPlayingRate() {
        guard !usingAM, var i = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        i[MPNowPlayingInfoPropertyPlaybackRate] = playing ? 1.0 : 0.0
        i[MPNowPlayingInfoPropertyElapsedPlaybackTime] = av?.currentTime().seconds ?? 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = i
    }

    // ---------- 我的歌单 ----------

    static func loadLists() -> [HubList] {
        guard let d = UserDefaults.standard.data(forKey: "fp.hubLists"),
              let l = try? JSONDecoder().decode([HubList].self, from: d) else { return [] }
        return l
    }

    func saveLists() {
        if let d = try? JSONEncoder().encode(lists) { UserDefaults.standard.set(d, forKey: "fp.hubLists") }
    }

    func addList(_ l: HubList) { lists.insert(l, at: 0); saveLists() }
    func deleteList(_ id: String) { lists.removeAll { $0.id == id }; saveLists() }
    func rename(_ id: String, _ name: String) {
        if let i = lists.firstIndex(where: { $0.id == id }) { lists[i].name = name; saveLists() }
    }
    func add(_ s: HubSong, to id: String) {
        if let i = lists.firstIndex(where: { $0.id == id }), !lists[i].songs.contains(s) { lists[i].songs.append(s); saveLists() }
    }

    /// 打开 Apple Music 的会员页 / App
    static func openAppleMusic() {
        if let u = URL(string: "music://") { UIApplication.shared.open(u) }
    }
}

// MARK: - 本地音乐（从「文件」导入）

enum LocalMusic {
    static var dir: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Music", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func url(_ name: String) -> URL? {
        let u = dir.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    static func all() -> [HubSong] {
        let fs = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey])) ?? []
        let audio = ["mp3", "m4a", "aac", "wav", "flac", "aiff", "caf", "mp4"]
        return fs.filter { audio.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { u in
                let base = u.deletingPathExtension().lastPathComponent
                // 「歌手 - 歌名」这种文件名拆开
                let parts = base.components(separatedBy: " - ")
                let (t, a) = parts.count >= 2 ? (parts.dropFirst().joined(separator: " - "), parts[0]) : (base, "本地音乐")
                return HubSong(id: u.lastPathComponent, title: t, artist: a, art: nil, preview: nil, src: .local)
            }
    }

    @discardableResult
    static func importFiles(_ urls: [URL]) -> Int {
        var n = 0
        for u in urls {
            let ok = u.startAccessingSecurityScopedResource()
            defer { if ok { u.stopAccessingSecurityScopedResource() } }
            let dest = dir.appendingPathComponent(u.lastPathComponent)
            try? FileManager.default.removeItem(at: dest)
            if (try? FileManager.default.copyItem(at: u, to: dest)) != nil { n += 1 }
        }
        return n
    }

    static func delete(_ name: String) { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
}

// MARK: - 导入歌单：从别的平台的链接 / 分享文字 / 歌名里认出歌，再去 Apple Music 匹配

struct WantSong: Hashable { var title: String; var artist: String }

enum PlaylistParse {
    /// 认平台（显示用）
    static func platform(_ s: String) -> String {
        let l = s.lowercased()
        if l.contains("music.apple.com") { return "Apple Music" }
        if l.contains("163") || l.contains("网易云") { return "网易云音乐" }
        if l.contains("qq.com") || l.contains("qq音乐") { return "QQ 音乐" }
        if l.contains("spotify") { return "Spotify" }
        if l.contains("kugou") || l.contains("酷狗") { return "酷狗音乐" }
        if l.contains("kuwo") || l.contains("酷我") { return "酷我音乐" }
        if l.contains("bodian") || l.contains("波点") { return "波点音乐" }
        if l.contains("qishui") || l.contains("汽水") || l.contains("douyin") { return "汽水音乐" }
        return "歌名"
    }

    static func urls(_ s: String) -> [URL] {
        guard let det = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        return det.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap(\.url)
    }

    static func m(_ s: String, _ p: String) -> String? {
        guard let r = try? NSRegularExpression(pattern: p), let x = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              x.numberOfRanges > 1, let rr = Range(x.range(at: 1), in: s) else { return nil }
        return String(s[rr])
    }

    static func all(_ s: String, _ p: String) -> [[String]] {
        guard let r = try? NSRegularExpression(pattern: p) else { return [] }
        return r.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { x in
            (1..<x.numberOfRanges).map { i in Range(x.range(at: i), in: s).map { String(s[$0]) } ?? "" }
        }
    }

    /// 短链接先跟一下，拿到最后的网址
    static func resolve(_ u: URL) async -> URL {
        var r = URLRequest(url: u, timeoutInterval: 12)
        r.httpMethod = "GET"
        r.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        if let (_, resp) = try? await URLSession.shared.data(for: r), let f = resp.url { return f }
        return u
    }

    enum Got { case apple([HubSong]), want([WantSong]) }

    /// 一个链接 → 歌
    static func fromURL(_ u0: URL) async -> Got? {
        let u = await resolve(u0)
        let s = u.absoluteString
        let l = s.lowercased()
        // Apple Music：单曲 ?i=编号；专辑 /album/名字/编号；歌单网页里读结构化数据
        if l.contains("music.apple.com") {
            if let i = m(s, "[?&]i=(\\d+)") { return .apple((try? await AppleCat.lookup([i])) ?? []) }
            if l.contains("/album/"), let a = m(s, "/album/[^/]+/(\\d+)") ?? m(s, "/album/(\\d+)") {
                return .apple((try? await AppleCat.lookup([a], album: true)) ?? [])
            }
            if l.contains("/song/"), let i = m(s, "/song/[^/]+/(\\d+)") ?? m(s, "/song/(\\d+)") { return .apple((try? await AppleCat.lookup([i])) ?? []) }
            return .want(await fromPage(s))
        }
        // 网易云
        if l.contains("163") {
            let id = m(s, "[?&]id=(\\d+)") ?? m(s, "/(?:playlist|song)/(\\d+)")
            guard let id else { return .want(await fromPage(s)) }
            if l.contains("song") && !l.contains("playlist") { return .want(await neteaseSongs([id])) }
            return .want(await netease(id))
        }
        // QQ 音乐
        if l.contains("qq.com") {
            if let id = m(s, "[?&](?:id|disstid)=(\\d+)") ?? m(s, "/playlist/(\\d+)") { return .want(await qq(id)) }
            if let mid = m(s, "/songDetail/(\\w+)") ?? m(s, "[?&]songmid=(\\w+)") { return .want(await qqSong(mid)) }
            return .want(await fromPage(s))
        }
        // Spotify：嵌入页里有歌名和歌手
        if l.contains("spotify.com") {
            if let id = m(s, "/(playlist|album|track)/([A-Za-z0-9]+)") , let id2 = m(s, "/(?:playlist|album|track)/([A-Za-z0-9]+)") {
                return .want(await spotify(kind: id, id: id2))
            }
        }
        return .want(await fromPage(s))
    }

    static func netease(_ id: String) async -> [WantSong] {
        let h = ["Referer": "https://music.163.com/"]
        guard let d = try? await AppleCat.get("https://music.163.com/api/v6/playlist/detail?id=\(id)&n=1000", headers: h) else { return [] }
        let pl = AppleCat.json(d)["playlist"] as? [String: Any] ?? [:]
        let ids = (pl["trackIds"] as? [[String: Any]] ?? []).compactMap { ($0["id"] as? Int).map(String.init) }
        if !ids.isEmpty { return await neteaseSongs(Array(ids.prefix(300))) }
        return neteaseTracks(pl["tracks"] as? [[String: Any]] ?? [])
    }

    static func neteaseSongs(_ ids: [String]) async -> [WantSong] {
        var out: [WantSong] = []
        var i = 0
        while i < ids.count {
            let chunk = ids[i..<min(ids.count, i + 100)]
            let q = "[" + chunk.joined(separator: ",") + "]"
            if let d = try? await AppleCat.get("https://music.163.com/api/song/detail/?ids=\(AppleCat.q(q))", headers: ["Referer": "https://music.163.com/"]) {
                out += neteaseTracks(AppleCat.json(d)["songs"] as? [[String: Any]] ?? [])
            }
            i += 100
        }
        return out
    }

    static func neteaseTracks(_ t: [[String: Any]]) -> [WantSong] {
        t.compactMap { x in
            guard let n = x["name"] as? String else { return nil }
            let ar = (x["ar"] as? [[String: Any]]) ?? (x["artists"] as? [[String: Any]]) ?? []
            return WantSong(title: n, artist: ar.compactMap { $0["name"] as? String }.joined(separator: " "))
        }
    }

    static func qq(_ id: String) async -> [WantSong] {
        let h = ["Referer": "https://y.qq.com/"]
        guard let d = try? await AppleCat.get("https://c.y.qq.com/qzone/fcg-bin/fcg_ucc_getcdinfo_byids_cp.fcg?type=1&json=1&utf8=1&onlysong=0&new_format=1&disstid=\(id)&format=json&g_tk=5381&loginUin=0&hostUin=0&inCharset=utf8&outCharset=utf-8&notice=0&platform=yqq.json&needNewCode=0", headers: h) else { return [] }
        let cd = (AppleCat.json(d)["cdlist"] as? [[String: Any]])?.first ?? [:]
        return (cd["songlist"] as? [[String: Any]] ?? []).compactMap { x in
            guard let n = (x["name"] as? String) ?? (x["songname"] as? String) else { return nil }
            let si = (x["singer"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }.joined(separator: " ")
            return WantSong(title: n, artist: si)
        }
    }

    static func qqSong(_ mid: String) async -> [WantSong] {
        guard let d = try? await AppleCat.get("https://c.y.qq.com/v8/fcg-bin/fcg_play_single_song.fcg?songmid=\(mid)&format=json", headers: ["Referer": "https://y.qq.com/"]) else { return [] }
        return (AppleCat.json(d)["data"] as? [[String: Any]] ?? []).compactMap { x in
            guard let n = x["name"] as? String else { return nil }
            return WantSong(title: n, artist: (x["singer"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }.joined(separator: " "))
        }
    }

    static func spotify(kind: String, id: String) async -> [WantSong] {
        guard let d = try? await AppleCat.get("https://open.spotify.com/embed/\(kind)/\(id)"), let h = String(data: d, encoding: .utf8) else { return [] }
        let pairs = all(h, "\"title\":\"((?:[^\"\\\\]|\\\\.)*)\",\"subtitle\":\"((?:[^\"\\\\]|\\\\.)*)\"")
        var out = pairs.map { WantSong(title: unescape($0[0]), artist: unescape($0[1])) }
        if kind != "track", !out.isEmpty { out.removeFirst() }   // 第一条是歌单自己
        return out
    }

    /// 通用：网页里的结构化数据（schema.org 的 track）或者标题
    static func fromPage(_ s: String) async -> [WantSong] {
        guard let d = try? await AppleCat.get(s), let h = String(data: d, encoding: .utf8) else { return [] }
        var out: [WantSong] = []
        for blk in all(h, "<script[^>]*application/ld\\+json[^>]*>([\\s\\S]*?)</script>") {
            guard let data = blk[0].data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: data) else { continue }
            collectTracks(j, &out)
        }
        if out.isEmpty, let t = m(h, "<meta[^>]+property=\"og:title\"[^>]+content=\"([^\"]+)\"") {
            out.append(WantSong(title: decodeHTML(t), artist: ""))
        }
        return out
    }

    static func collectTracks(_ j: Any, _ out: inout [WantSong]) {
        if let a = j as? [Any] { for x in a { collectTracks(x, &out) }; return }
        guard let o = j as? [String: Any] else { return }
        if let tr = o["track"] {
            let arr: [Any] = (tr as? [Any]) ?? ((tr as? [String: Any])?["itemListElement"] as? [Any]) ?? [tr]
            for x in arr {
                let it = ((x as? [String: Any])?["item"] as? [String: Any]) ?? (x as? [String: Any]) ?? [:]
                if let n = it["name"] as? String {
                    var a = ""
                    if let b = it["byArtist"] as? [String: Any] { a = b["name"] as? String ?? "" }
                    else if let b = it["byArtist"] as? [[String: Any]] { a = b.compactMap { $0["name"] as? String }.joined(separator: " ") }
                    out.append(WantSong(title: n, artist: a))
                }
            }
            return
        }
        for (_, v) in o where v is [String: Any] || v is [Any] { collectTracks(v, &out) }
    }

    static func unescape(_ s: String) -> String {
        guard let d = "\"\(s)\"".data(using: .utf8), let r = try? JSONSerialization.jsonObject(with: d, options: .fragmentsAllowed) as? String else { return s }
        return r
    }

    static func decodeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&#39;", with: "'")
    }

    /// 没有链接的那几行：分享文字「分享周杰伦的单曲《晴天》」或者一行一首「晴天 周杰伦」「晴天 - 周杰伦」
    static func fromText(_ text: String) -> [WantSong] {
        var out: [WantSong] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = raw
            for u in urls(line) { line = line.replacingOccurrences(of: u.absoluteString, with: "") }
            line = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if let t = m(line, "《(.+?)》") {
                let a = m(line, "分享(.+?)的(?:单曲|歌曲)") ?? m(line, "》\\s*[-—–(（]?\\s*([^()（）:：]+)") ?? ""
                out.append(WantSong(title: t, artist: a.trimmingCharacters(in: .whitespaces)))
                continue
            }
            // 去掉序号「1.」「01 」
            line = line.replacingOccurrences(of: "^\\s*\\d{1,3}[.、)\\s]+", with: "", options: .regularExpression)
            for sep in [" - ", " — ", " – ", "-", "—", "/", "|"] where line.contains(sep) {
                let p = line.components(separatedBy: sep)
                out.append(WantSong(title: p[0].trimmingCharacters(in: .whitespaces), artist: p.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespaces)))
                line = ""; break
            }
            if !line.isEmpty { out.append(WantSong(title: line, artist: "")) }
        }
        return out
    }

    static func norm(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "\\s|[()（）\\[\\]【】·'’\"-]", with: "", options: .regularExpression)
    }

    /// 在 Apple Music 里找同一首
    static func match(_ w: WantSong) async -> HubSong? {
        let term = (w.title + " " + w.artist).trimmingCharacters(in: .whitespaces)
        var res: [HubSong] = []
        for attempt in 0..<2 {
            do { res = try await AppleCat.search(term, limit: 8); break }
            catch { if attempt == 0 { try? await Task.sleep(for: .seconds(1.5)) } }
        }
        if res.isEmpty, !w.artist.isEmpty { res = (try? await AppleCat.search(w.title, limit: 8)) ?? [] }
        let nt = norm(w.title), na = norm(w.artist)
        return res.first(where: { norm($0.title).contains(nt) && (na.isEmpty || norm($0.artist).contains(na) || na.contains(norm($0.artist))) })
            ?? res.first(where: { norm($0.title).hasPrefix(nt) || nt.hasPrefix(norm($0.title)) })
            ?? (w.artist.isEmpty ? res.first : nil)
    }
}
