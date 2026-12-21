import SwiftUI
import MediaPlayer
import UniformTypeIdentifiers

// MARK: - 5.9.1 音乐页（像音乐 App）：热门歌单、搜歌、导入歌单、我的歌单、资料库、本地音乐、饭票小曲

enum HubSource: String, CaseIterable, Identifiable {
    case apple = "Apple Music", local = "本地音乐", link = "链接添加", server = "我的服务器", fanpiao = "饭票小曲"
    var id: String { rawValue }
    var icon: String {
        switch self { case .apple: "music.note"; case .local: "folder.fill"; case .link: "link"; case .server: "server.rack"; case .fanpiao: "fork.knife" }
    }
}

enum HubRoute: Hashable {
    case top
    case album(AppleCat.Chart)
    case term(String, String)           // 标题、关键词
    case mine(String)                   // 我的歌单编号
    case lib(UInt64)                    // 资料库歌单
    case search
    case ssAlbum(String, String, String)  // 我的服务器：专辑编号、名字、歌手
    case ssList(String, String)           // 我的服务器：歌单编号、名字
    case ssSearch(String)
    case ssRandom
}

struct MusicHubView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var hub = HubPlayer.shared
    @State private var path: [HubRoute] = []
    @AppStorage("fp.hubSource") private var srcRaw = HubSource.apple.rawValue
    @State private var cat = HubCatalog.shared
    @State private var importing = LaunchArgs.has("-fpMusicImport")
    @State private var nowOpen = false
    @State private var libLists: [MPMediaPlaylist] = []

    var src: HubSource { HubSource(rawValue: srcRaw) ?? .apple }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header
                        switch src {
                        case .apple: appleBody
                        case .local: LocalBody()
                        case .link: LinkBody()
                        case .server: ServerBody(path: $path)
                        case .fanpiao: FanpiaoTunes()
                        }
                    }
                    .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 120)
                }
                .scrollIndicators(.hidden)
                if hub.active { MiniBar { nowOpen = true }.padding(.horizontal, 14).padding(.bottom, 8).transition(.move(edge: .bottom).combined(with: .opacity)) }
            }
            .background(hx(0x0e0e10).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HubRoute.self) { r in
                HubRoutePage(route: r).environment(model)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: hub.active)
        .sheet(isPresented: $importing) { PlaylistImport { l in path.append(.mine(l.id)) }.presentationDetents([.large]) }
        .sheet(isPresented: $nowOpen) { NowPlayingView().presentationDetents([.large]).presentationDragIndicator(.visible) }
        .task { await load() }
        .task { if LaunchArgs.has("-fpMusicServer") { srcRaw = HubSource.server.rawValue } }
        .task { if LaunchArgs.has("-fpMusicLink") || LaunchArgs.has("-fpMusicLinkAdd") { srcRaw = HubSource.link.rawValue } }
        .task { if LaunchArgs.has("-fpMusicNow") { try? await Task.sleep(for: .milliseconds(2500)); nowOpen = true } }
        .preferredColorScheme(.dark)
    }

    // ---------- 顶部：关闭、标题、搜索、音乐源 ----------

    private var header: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 46, height: 46).glassCard(cornerRadius: 23, interactive: true)
            }
            .buttonStyle(.press(0.92))
            Text("音乐").font(.system(size: 30, weight: .heavy)).foregroundStyle(.white)
            Spacer(minLength: 0)
            if src == .apple {
                Button { path.append(.search) } label: {
                    Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 46, height: 46).glassCard(cornerRadius: 23, interactive: true)
                }
                .buttonStyle(.press(0.92))
            }
            Menu {
                Picker("音乐源", selection: $srcRaw) {
                    ForEach(HubSource.allCases) { s in Label(s.rawValue, systemImage: s.icon).tag(s.rawValue) }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(src.rawValue).font(.system(size: 15, weight: .heavy))
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .heavy))
                }
                .foregroundStyle(.white).padding(.horizontal, 16).frame(height: 46).glassCard(cornerRadius: 23, interactive: true)
            }
        }
    }

    // ---------- Apple Music ----------

    @ViewBuilder private var appleBody: some View {
        AMStatus()
        sectionTitle("热门歌单")
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                if cat.top.isEmpty && cat.albums.isEmpty {
                    ForEach(0..<2, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color.white.opacity(0.06)).frame(width: 250, height: 300)
                            .overlay { if cat.failed { Text("连不上 Apple Music，点这里再试").onTapGesture { cat.load(force: true) }.font(.system(size: 13)).foregroundStyle(PS.ink3).padding() } else { ProgressView() } }
                    }
                } else {
                    BigCard(title: "热门 50 首", sub: "现在 Apple Music 最多人听", art: cat.top.first?.artURL(600), color: 0xe8434c) { path.append(.top) }
                    ForEach(cat.albums) { a in
                        BigCard(title: a.name, sub: a.sub, art: HubSong(id: a.id, title: "", artist: "", art: a.art).artURL(600), color: 0x3a3a40) { path.append(.album(a)) }
                    }
                }
            }
            .padding(.horizontal, 1)
        }
        .scrollClipDisabled()

        Button { importing = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "square.and.arrow.down.on.square").font(.system(size: 24, weight: .semibold)).foregroundStyle(PS.red)
                VStack(alignment: .leading, spacing: 3) {
                    Text("导入歌单").font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                    Text("把 QQ 音乐、网易云、Spotify 等平台的歌单搬到 Apple Music").font(.system(size: 13)).foregroundStyle(PS.ink2).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink3)
            }
            .padding(18).glassCard(cornerRadius: 24, interactive: true)
        }
        .buttonStyle(.press(0.97))

        sectionTitle("饭点歌单")
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(AppleCat.mealLists, id: \.0) { m in
                    Button { path.append(.term(m.0, m.1)) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: m.2).font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
                            Spacer(minLength: 0)
                            Text(m.0).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).lineLimit(2)
                            Text(m.1).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
                        }
                        .padding(14).frame(width: 150, height: 150, alignment: .leading)
                        .background(LinearGradient(colors: [hx(m.3), hx(m.3).opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(.press(0.95))
                }
            }
            .padding(.horizontal, 1)
        }
        .scrollClipDisabled()

        sectionTitle("我的歌单")
        if hub.lists.isEmpty {
            Text("导入或者在搜到的歌上长按「加到歌单」，歌单会出现在这里。").font(.system(size: 13.5)).foregroundStyle(PS.ink3)
        } else {
            VStack(spacing: 8) {
                ForEach(hub.lists) { l in
                    ListRow(title: l.name, sub: "\(l.songs.count) 首 · 来自\(l.from)", art: l.songs.first?.artURL(200)) { path.append(.mine(l.id)) }
                        .contextMenu { Button(role: .destructive) { hub.deleteList(l.id) } label: { Label("删除歌单", systemImage: "trash") } }
                }
            }
        }

        if hub.libAuth == .authorized {
            sectionTitle("资料库（「音乐」App 里的歌单）")
            if libLists.isEmpty {
                Text("「音乐」App 资料库里还没有歌单。在 Apple Music 里把歌单「添加到资料库」就会出现。").font(.system(size: 13.5)).foregroundStyle(PS.ink3)
            } else {
                VStack(spacing: 8) {
                    ForEach(libLists, id: \.persistentID) { p in
                        ListRow(title: p.name ?? "歌单", sub: "\(p.count) 首", art: nil, image: p.representativeItem?.artwork?.image(at: CGSize(width: 120, height: 120))) {
                            path.append(.lib(p.persistentID))
                        }
                    }
                }
            }
        }
    }

    private func sectionTitle(_ s: String) -> some View {
        Text(s).font(.system(size: 24, weight: .heavy)).foregroundStyle(.white).padding(.top, 4)
    }

    private func load() async {
        cat.load()
        hub.libAuth = MPMediaLibrary.authorizationStatus()
        if hub.libAuth == .authorized { libLists = (MPMediaQuery.playlists().collections as? [MPMediaPlaylist]) ?? [] }
    }
}

// MARK: - Apple Music 连接状态

struct AMStatus: View {
    @State private var hub = HubPlayer.shared
    var body: some View {
        if hub.amAuth != .authorized {
            banner(icon: "music.note", title: "连接 Apple Music", sub: "连上以后能放完整的歌、读「音乐」App 里你自己的歌单。没开会员也能试听 30 秒。", button: "连接") {
                Task { await hub.connectAppleMusic() }
            }
        } else if !hub.canCatalog {
            banner(icon: "lock.fill", title: "没开 Apple Music 会员", sub: "现在每首只能试听 30 秒；开了会员回来就能听完整。", button: "去开通") { HubPlayer.openAppleMusic() }
        }
    }

    private func banner(icon: String, title: String, sub: String, button: String, act: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                .frame(width: 40, height: 40).background(LinearGradient(colors: [hx(0xfa5a6e), hx(0xe8434c)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                Text(sub).font(.system(size: 12.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(button, action: act).font(.system(size: 14, weight: .heavy)).foregroundStyle(PS.onRed)
                .padding(.horizontal, 14).frame(height: 36).background(PS.red, in: Capsule()).buttonStyle(.press(0.95))
        }
        .padding(14).glassCard(cornerRadius: 22)
    }
}

// MARK: - 卡片、行

struct ArtThumb: View {
    var url: URL?
    var image: UIImage? = nil
    var size: CGFloat
    var radius: CGFloat = 10
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(LinearGradient(colors: [hx(0x3a3a40), hx(0x232327)], startPoint: .top, endPoint: .bottom))
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else if let url {
                AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.3))) { ph in
                    if let img = ph.image { img.resizable().scaledToFill().transition(.opacity) } else { Image(systemName: "music.note").foregroundStyle(PS.ink3) }
                }
            } else {
                Image(systemName: "music.note").font(.system(size: size * 0.32, weight: .bold)).foregroundStyle(PS.ink3)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

struct BigCard: View {
    let title: String
    let sub: String
    let art: URL?
    let color: UInt32
    let act: () -> Void
    var body: some View {
        Button(action: act) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .bottomLeading) {
                    ArtThumb(url: art, size: 250, radius: 26)
                    LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    Image(systemName: "play.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                        .frame(width: 44, height: 44).glassCard(cornerRadius: 22).padding(14)
                }
                .frame(width: 250, height: 250)
                .shadow(color: hx(color).opacity(0.35), radius: 18, y: 8)
                Text(title).font(.system(size: 17, weight: .heavy)).foregroundStyle(.white).lineLimit(1)
                Text(sub).font(.system(size: 13)).foregroundStyle(PS.ink2).lineLimit(1)
            }
            .frame(width: 250, alignment: .leading)
        }
        .buttonStyle(.press(0.97))
    }
}

struct ListRow: View {
    let title: String
    let sub: String
    let art: URL?
    var image: UIImage? = nil
    let act: () -> Void
    var body: some View {
        Button(action: act) {
            HStack(spacing: 12) {
                ArtThumb(url: art, image: image, size: 54, radius: 12)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white).lineLimit(1)
                    Text(sub).font(.system(size: 12.5)).foregroundStyle(PS.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink3)
            }
            .padding(10).glassCard(cornerRadius: 18, interactive: true)
        }
        .buttonStyle(.press(0.97))
    }
}

struct SongRow: View {
    let song: HubSong
    let n: Int
    var addable = true
    let act: () -> Void
    @State private var hub = HubPlayer.shared
    var body: some View {
        let on = hub.current?.id == song.id
        Button(action: act) {
            HStack(spacing: 12) {
                ZStack {
                    ArtThumb(url: song.artURL(160), size: 48, radius: 9)
                    if on {
                        RoundedRectangle(cornerRadius: 9).fill(.black.opacity(0.45)).frame(width: 48, height: 48)
                        EQBars(on: hub.playing, color: .white, count: 3)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title).font(.system(size: 15.5, weight: .bold)).foregroundStyle(on ? PS.red : .white).lineLimit(1)
                    Text(song.artist.isEmpty ? " " : song.artist).font(.system(size: 12.5)).foregroundStyle(PS.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                Text("\(n)").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(PS.ink3)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(0.98))
        .contextMenu {
            if addable && song.src == .apple {
                Menu {
                    ForEach(hub.lists) { l in Button(l.name) { hub.add(song, to: l.id) } }
                    Button { hub.addList(HubList(name: "我喜欢的", from: "饭票", songs: [song])) } label: { Label("新歌单", systemImage: "plus") }
                } label: { Label("加到歌单", systemImage: "text.badge.plus") }
            }
        }
    }
}

// MARK: - 歌单页（热门、专辑、关键词、我的、资料库）

struct HubRoutePage: View {
    let route: HubRoute
    var body: some View {
        switch route {
        case .search: MusicSearch()
        case .lib(let id): LibraryPage(pid: id)
        case .mine(let id): MineListPage(id: id)
        case .top: SongListPage(title: "热门 50 首", sub: "Apple Music · 现在最多人听") { let c = await HubCatalog.shared.top; if c.isEmpty { return try await AppleCat.topSongs(50) }; return c }
        case .album(let a): SongListPage(title: a.name, sub: a.sub, art: HubSong(id: a.id, title: "", artist: "", art: a.art).artURL(600)) { try await AppleCat.lookup([a.id], album: true) }
        case .term(let t, let k): SongListPage(title: t, sub: "在 Apple Music 里找「\(k)」") { try await AppleCat.search(k, limit: 40) }
        case .ssAlbum(let id, let n, let a): SongListPage(title: n, sub: a.isEmpty ? "我的服务器" : a) { try await Subsonic.albumSongs(id) }
        case .ssList(let id, let n): SongListPage(title: n, sub: "我的服务器 · 歌单") { try await Subsonic.playlistSongs(id) }
        case .ssSearch(let q): SongListPage(title: "「\(q)」", sub: "在我的服务器里找") { try await Subsonic.search(q) }
        case .ssRandom: SongListPage(title: "随便放 50 首", sub: "我的服务器") { try await Subsonic.randomSongs(50) }
        }
    }
}

/// 一列歌 + 播放全部 / 随机 / 存成歌单
struct SongListPage: View {
    let title: String
    let sub: String
    var art: URL? = nil
    let load: () async throws -> [HubSong]
    @State private var songs: [HubSong] = []
    @State private var failed = false
    @State private var saved = false
    @State private var hub = HubPlayer.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ListHeader(title: title, sub: sub, art: art ?? songs.first?.artURL(600), count: songs.count,
                           play: { hub.shuffle = false; hub.play(songs) }, shuffle: { hub.shuffle = true; hub.play(songs, at: Int.random(in: 0..<max(1, songs.count))) })
                if songs.isEmpty { HStack { Spacer(); if failed { Text("没加载出来，稍后再试").foregroundStyle(PS.ink3) } else { ProgressView() }; Spacer() }.padding(.top, 30) }
                ForEach(Array(songs.enumerated()), id: \.element.id) { i, s in
                    SongRow(song: s, n: i + 1) { hub.play(songs, at: i) }
                }
                if !songs.isEmpty {
                    Button { hub.addList(HubList(name: title, from: "Apple Music", songs: songs)); saved = true } label: {
                        Label(saved ? "已存进我的歌单" : "存成我的歌单", systemImage: saved ? "checkmark" : "plus")
                            .font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46).glassCard(cornerRadius: 23, interactive: true)
                    }
                    .buttonStyle(.press(0.97)).disabled(saved).padding(.top, 8)
                }
            }
            .padding(18).padding(.bottom, 120)
        }
        .background(hx(0x0e0e10).ignoresSafeArea())
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .overlay(alignment: .bottom) { if hub.active { MiniBarHost() } }
        .task {
            guard songs.isEmpty else { return }
            do { let s = try await load(); withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { songs = s }; failed = s.isEmpty } catch { failed = true }
        }
    }
}

struct ListHeader: View {
    let title: String
    let sub: String
    let art: URL?
    var image: UIImage? = nil
    let count: Int
    let play: () -> Void
    let shuffle: () -> Void
    var body: some View {
        VStack(spacing: 14) {
            ArtThumb(url: art, image: image, size: 220, radius: 24).shadow(color: .black.opacity(0.5), radius: 20, y: 10)
            VStack(spacing: 4) {
                Text(title).font(.system(size: 22, weight: .heavy)).foregroundStyle(.white).multilineTextAlignment(.center)
                Text(count > 0 ? "\(sub) · \(count) 首" : sub).font(.system(size: 13)).foregroundStyle(PS.ink2).multilineTextAlignment(.center)
            }
            HStack(spacing: 12) {
                Button(action: play) {
                    Label("播放", systemImage: "play.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                        .frame(maxWidth: .infinity).frame(height: 48).background(PS.red, in: Capsule())
                }
                Button(action: shuffle) {
                    Label("随机", systemImage: "shuffle").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 48).glassCard(cornerRadius: 24, interactive: true)
                }
            }
            .buttonStyle(.press(0.96)).disabled(count == 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 6)
    }
}

struct MineListPage: View {
    let id: String
    @State private var hub = HubPlayer.shared
    @State private var renaming = false
    @State private var name = ""
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let l = hub.lists.first { $0.id == id }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let l {
                    ListHeader(title: l.name, sub: "来自\(l.from)", art: l.songs.first?.artURL(600), count: l.songs.count,
                               play: { hub.shuffle = false; hub.play(l.songs) }, shuffle: { hub.shuffle = true; hub.play(l.songs, at: Int.random(in: 0..<max(1, l.songs.count))) })
                    ForEach(Array(l.songs.enumerated()), id: \.element.id) { i, s in
                        SongRow(song: s, n: i + 1, addable: false) { hub.play(l.songs, at: i) }
                            .contextMenu {
                                Button(role: .destructive) {
                                    if let k = hub.lists.firstIndex(where: { $0.id == id }) { hub.lists[k].songs.removeAll { $0.id == s.id }; hub.saveLists() }
                                } label: { Label("从歌单里删掉", systemImage: "minus.circle") }
                            }
                    }
                }
            }
            .padding(18).padding(.bottom, 120)
        }
        .background(hx(0x0e0e10).ignoresSafeArea())
        .navigationTitle(l?.name ?? "歌单").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            Menu {
                Button { name = l?.name ?? ""; renaming = true } label: { Label("改名", systemImage: "pencil") }
                Button(role: .destructive) { hub.deleteList(id); dismiss() } label: { Label("删除歌单", systemImage: "trash") }
            } label: { Image(systemName: "ellipsis.circle") }
        }
        .alert("歌单名字", isPresented: $renaming) {
            TextField("名字", text: $name)
            Button("好") { hub.rename(id, name) }
            Button("取消", role: .cancel) {}
        }
        .overlay(alignment: .bottom) { if hub.active { MiniBarHost() } }
    }
}

struct LibraryPage: View {
    let pid: UInt64
    @State private var hub = HubPlayer.shared
    @State private var pl: MPMediaPlaylist?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let pl {
                    let songs = pl.items.map(HubPlayer.libSong)
                    ListHeader(title: pl.name ?? "歌单", sub: "资料库", art: nil, image: pl.representativeItem?.artwork?.image(at: CGSize(width: 440, height: 440)), count: songs.count,
                               play: { hub.shuffle = false; hub.playLibrary(pl) }, shuffle: { hub.shuffle = true; hub.playLibrary(pl, at: Int.random(in: 0..<max(1, songs.count))) })
                    ForEach(Array(pl.items.enumerated()), id: \.offset) { i, it in
                        Button { hub.playLibrary(pl, at: i) } label: {
                            HStack(spacing: 12) {
                                ArtThumb(url: nil, image: it.artwork?.image(at: CGSize(width: 96, height: 96)), size: 48, radius: 9)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(it.title ?? "未知").font(.system(size: 15.5, weight: .bold)).foregroundStyle(hub.current?.id == "lib:\(it.persistentID)" ? PS.red : .white).lineLimit(1)
                                    Text(it.artist ?? "").font(.system(size: 12.5)).foregroundStyle(PS.ink2).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(0.98))
                    }
                }
            }
            .padding(18).padding(.bottom, 120)
        }
        .background(hx(0x0e0e10).ignoresSafeArea())
        .navigationTitle(pl?.name ?? "资料库").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .overlay(alignment: .bottom) { if hub.active { MiniBarHost() } }
        .task {
            let q = MPMediaQuery.playlists()
            q.addFilterPredicate(MPMediaPropertyPredicate(value: NSNumber(value: pid), forProperty: MPMediaPlaylistPropertyPersistentID))
            pl = (q.collections as? [MPMediaPlaylist])?.first
        }
    }
}

// MARK: - 搜歌

struct MusicSearch: View {
    @State private var q = ""
    @State private var res: [HubSong] = []
    @State private var busy = false
    @State private var hub = HubPlayer.shared
    @FocusState private var focus: Bool
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(PS.ink3)
                    TextField("歌名、歌手", text: $q).focused($focus).submitLabel(.search).onSubmit { Task { await run() } }
                        .foregroundStyle(.white)
                    if !q.isEmpty { Button { q = ""; res = [] } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(PS.ink3) } }
                }
                .padding(.horizontal, 14).frame(height: 48).glassCard(cornerRadius: 24)
                if busy { HStack { Spacer(); ProgressView(); Spacer() }.padding(.top, 20) }
                if !busy && res.isEmpty && !q.isEmpty { Text("按键盘上的「搜索」").font(.system(size: 13)).foregroundStyle(PS.ink3) }
                ForEach(Array(res.enumerated()), id: \.element.id) { i, s in
                    SongRow(song: s, n: i + 1) { hub.play(res, at: i) }
                }
            }
            .padding(18).padding(.bottom, 120)
        }
        .background(hx(0x0e0e10).ignoresSafeArea())
        .navigationTitle("搜 Apple Music").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .overlay(alignment: .bottom) { if hub.active { MiniBarHost() } }
        .onAppear { focus = true }
    }

    private func run() async {
        let t = q.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        busy = true
        res = (try? await AppleCat.search(t, limit: 40)) ?? []
        busy = false
    }
}

// MARK: - 本地音乐

struct LocalBody: View {
    @State private var songs = LocalMusic.all()
    @State private var picking = false
    @State private var hub = HubPlayer.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("从「文件」导入 mp3、m4a、flac、wav。微信、网盘里的歌先「存到文件」再导入。歌只存在这台手机上。")
                .font(.system(size: 13.5)).foregroundStyle(PS.ink2)
            HStack(spacing: 10) {
                Button { picking = true } label: {
                    Label("导入歌曲", systemImage: "plus").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.onRed)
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
                    Image(systemName: "music.note.list").font(.system(size: 40)).foregroundStyle(PS.ink3)
                    Text("还没有歌").font(.system(size: 15, weight: .bold)).foregroundStyle(PS.ink2)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 40)
            }
            ForEach(Array(songs.enumerated()), id: \.element.id) { i, s in
                SongRow(song: s, n: i + 1, addable: false) { hub.play(songs, at: i) }
                    .contextMenu { Button(role: .destructive) { LocalMusic.delete(s.id); songs = LocalMusic.all() } label: { Label("删掉这首", systemImage: "trash") } }
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.audio, .mp3, .mpeg4Audio, .wav, .aiff], allowsMultipleSelection: true) { r in
            if case .success(let urls) = r { LocalMusic.importFiles(urls); withAnimation { songs = LocalMusic.all() } }
        }
    }
}

// MARK: - 饭票小曲（原来的 5 首 + 慢慢吃）

struct FanpiaoTunes: View {
    @Environment(AppModel.self) private var model
    @State private var box = MusicBox.shared
    @State private var vol = MusicBox.shared.volume
    @AppStorage("fp.musicAuto") private var auto = true
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("5 首饭票自己做的小曲，和你在听的歌混着放，不会打断。").font(.system(size: 13.5)).foregroundStyle(PS.ink2)
            ForEach(MusicBox.tracks) { t in
                let on = box.current?.id == t.id
                Button { HubPlayer.shared.pause(); box.play(t) } label: {
                    HStack(spacing: 12) {
                        Disc(track: t, spinning: on && box.playing).frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.name).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                            Text(t.mood).font(.system(size: 12)).foregroundStyle(PS.ink2)
                        }
                        Spacer(minLength: 0)
                        if on && box.playing { EQBars(on: true, color: hx(t.color)) }
                    }
                    .padding(10).glassCard(cornerRadius: 18, tint: on ? hx(t.color).opacity(0.14) : nil, interactive: true)
                }
                .buttonStyle(.press(0.97))
            }
            if box.playing {
                Button { box.pause() } label: {
                    Label("停下", systemImage: "pause.fill").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 44).glassCard(cornerRadius: 22, interactive: true)
                }
                .buttonStyle(.press(0.97))
            }
            Toggle("跟着场景换曲（早中晚自动换）", isOn: $auto).foregroundStyle(.white)
            HStack {
                Image(systemName: "speaker.fill").foregroundStyle(PS.ink3)
                Slider(value: $vol, in: 0...1).onChange(of: vol) { _, v in box.setVolume(v) }
                Image(systemName: "speaker.wave.3.fill").foregroundStyle(PS.ink3)
            }
            SlowEat()
        }
    }
}

// MARK: - 迷你播放条、正在播放

struct MiniBarHost: View {
    @State private var open = false
    var body: some View {
        MiniBar { open = true }.padding(.horizontal, 14).padding(.bottom, 8)
            .sheet(isPresented: $open) { NowPlayingView().presentationDetents([.large]).presentationDragIndicator(.visible) }
    }
}

struct MiniBar: View {
    let open: () -> Void
    @State private var hub = HubPlayer.shared
    var body: some View {
        if let s = hub.current {
            HStack(spacing: 12) {
                ArtThumb(url: s.artURL(160), size: 44, radius: 10)
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.title).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).lineLimit(1)
                    Text(hub.previewOnly ? "试听 30 秒 · \(s.artist)" : s.artist).font(.system(size: 12)).foregroundStyle(PS.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                Button { hub.toggle() } label: {
                    Image(systemName: hub.playing ? "pause.fill" : "play.fill").font(.system(size: 20, weight: .heavy)).foregroundStyle(.white)
                        .frame(width: 40, height: 40).contentTransition(.symbolEffect(.replace))
                }
                Button { hub.next() } label: {
                    Image(systemName: "forward.fill").font(.system(size: 18, weight: .heavy)).foregroundStyle(.white).frame(width: 36, height: 40)
                }
            }
            .padding(.leading, 8).padding(.trailing, 10).frame(height: 62)
            .overlay(alignment: .bottom) {
                GeometryReader { g in Capsule().fill(PS.red).frame(width: g.size.width * hub.progress, height: 2.5) }
                    .frame(height: 2.5).padding(.horizontal, 18).padding(.bottom, 3)
            }
            .glassCard(cornerRadius: 31, interactive: true)
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .sensoryFeedback(.selection, trigger: hub.index)
        }
    }
}

struct NowPlayingView: View {
    @State private var hub = HubPlayer.shared
    @State private var drag: Double?
    var body: some View {
        let s = hub.current
        ScrollView {
            VStack(spacing: 22) {
                ArtThumb(url: s?.artURL(800), size: 300, radius: 28)
                    .scaleEffect(hub.playing ? 1 : 0.86)
                    .shadow(color: .black.opacity(0.55), radius: hub.playing ? 30 : 12, y: 14)
                    .animation(.spring(response: 0.5, dampingFraction: 0.7), value: hub.playing)
                    .padding(.top, 34)
                VStack(spacing: 6) {
                    Text(s?.title ?? "没在放").font(.system(size: 24, weight: .heavy)).foregroundStyle(PS.onRed).multilineTextAlignment(.center).contentTransition(.opacity)
                    Text(s?.artist ?? "").font(.system(size: 16, weight: .semibold)).foregroundStyle(PS.ink2)
                    if hub.previewOnly {
                        Text("试听 30 秒 · 开 Apple Music 会员听完整").font(.system(size: 12, weight: .bold)).foregroundStyle(PS.red)
                            .padding(.horizontal, 10).padding(.vertical, 4).background(PS.red.opacity(0.15), in: Capsule())
                    }
                }
                VStack(spacing: 6) {
                    Slider(value: Binding(get: { drag ?? hub.progress }, set: { drag = $0 }), in: 0...1) { editing in
                        if !editing, let d = drag { hub.seek(d); drag = nil }
                    }
                    .tint(.white)
                    HStack {
                        Text(Self.t((drag ?? hub.progress) * hub.duration)); Spacer(); Text("-" + Self.t((1 - (drag ?? hub.progress)) * hub.duration))
                    }
                    .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(PS.ink3)
                }
                HStack(spacing: 34) {
                    Button { hub.shuffle.toggle() } label: { Image(systemName: "shuffle").font(.system(size: 18, weight: .bold)).foregroundStyle(hub.shuffle ? PS.red : PS.ink2) }
                    Button { hub.prev() } label: { Image(systemName: "backward.fill").font(.system(size: 30)).foregroundStyle(.white) }
                    Button { hub.toggle() } label: {
                        Image(systemName: hub.playing ? "pause.fill" : "play.fill").font(.system(size: 40)).foregroundStyle(.white)
                            .frame(width: 72, height: 72).contentTransition(.symbolEffect(.replace))
                    }
                    Button { hub.next() } label: { Image(systemName: "forward.fill").font(.system(size: 30)).foregroundStyle(.white) }
                    Button { hub.setRepeat(!hub.repeatOne) } label: { Image(systemName: "repeat.1").font(.system(size: 18, weight: .bold)).foregroundStyle(hub.repeatOne ? PS.red : PS.ink2) }
                }
                .buttonStyle(.press(0.9))
                .sensoryFeedback(.impact(weight: .light), trigger: hub.playing)
                if hub.queue.count > 1 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("接下来").font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                        ForEach(Array(hub.queue.enumerated()).filter { $0.offset > hub.index }.prefix(30), id: \.offset) { i, x in
                            SongRow(song: x, n: i - hub.index, addable: x.src == .apple) { hub.jump(i) }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 26).padding(.bottom, 40)
        }
        .background {
            ZStack {
                hx(0x0e0e10)
                ArtThumb(url: s?.artURL(200), size: 600, radius: 0).blur(radius: 70).opacity(0.55)
            }
            .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
    }

    static func t(_ s: Double) -> String {
        guard s.isFinite, s > 0 else { return "0:00" }
        let i = Int(s); return String(format: "%d:%02d", i / 60, i % 60)
    }
}

// MARK: - 导入歌单

struct PlaylistImport: View {
    var onSaved: (HubList) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var text = LaunchArgs.has("-fpMusicImport") ? "晴天 周杰伦\n稻香 - 周杰伦\n分享陈奕迅的单曲《富士山下》: https://y.qq.com/n/ryqq/songDetail/000\n孤勇者 陈奕迅\nShape of You - Ed Sheeran" : ""
    @State private var phase = 0          // 0 输入、1 匹配中、2 结果
    @State private var done = 0
    @State private var total = 0
    @State private var found: [(WantSong, HubSong?)] = []
    @State private var keep: Set<String> = []
    @State private var name = ""
    @State private var from = "歌名"
    @State private var task: Task<Void, Never>?
    @FocusState private var focus: Bool

    static let platforms: [(String, String, UInt32)] = [
        ("Apple Music", "music.note", 0xfa2d48), ("Spotify", "music.note.list", 0x1ed760), ("QQ 音乐", "music.mic", 0xffd21f),
        ("网易云音乐", "record.circle", 0xe60026), ("酷狗音乐", "headphones", 0x2c8cf4), ("酷我音乐", "guitars.fill", 0xff9c2a),
        ("波点音乐", "circle.hexagongrid.fill", 0x38c6f4), ("汽水音乐", "drop.fill", 0x7b7bff),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    switch phase {
                    case 0: input
                    case 1: matching
                    default: results
                    }
                }
                .padding(18).padding(.bottom, 40)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("导入歌单").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { task?.cancel(); dismiss() } label: { Image(systemName: "xmark") }
                }
            }
        }
        .preferredColorScheme(.dark)
        .task { if LaunchArgs.has("-fpMusicImportRun") { try? await Task.sleep(for: .seconds(1.5)); parse() } }
    }

    private var input: some View {
        VStack(spacing: 18) {
            Text("从其他音乐平台导入歌单").font(.system(size: 15)).foregroundStyle(PS.ink2)
            VStack(spacing: 14) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text).focused($focus).scrollContentBackground(.hidden)
                        .font(.system(size: 16)).foregroundStyle(.white).frame(height: 200).padding(10)
                    if text.isEmpty {
                        Text("粘贴歌曲 / 歌单链接，或直接输入歌名（一行一首）…").font(.system(size: 16)).foregroundStyle(PS.ink3)
                            .padding(.horizontal, 15).padding(.vertical, 18).allowsHitTesting(false)
                    }
                }
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                HStack(spacing: 12) {
                    Button { if let s = UIPasteboard.general.string { text = text.isEmpty ? s : text + "\n" + s } } label: {
                        Image(systemName: "doc.on.clipboard").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 50, height: 50).background(Color.white.opacity(0.08), in: Circle())
                    }
                    Button { text = "" } label: {
                        Image(systemName: "trash").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 50, height: 50).background(Color.white.opacity(0.08), in: Circle())
                    }
                    Spacer()
                    Button { parse() } label: {
                        Text("解析").font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.onRed)
                            .frame(width: 96, height: 50).background(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.white.opacity(0.18) : PS.red, in: Capsule())
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .buttonStyle(.press(0.94))
            }
            .padding(14).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 28, style: .continuous))

            Text("支持的平台").font(.system(size: 15)).foregroundStyle(PS.ink2).padding(.top, 6)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Self.platforms, id: \.0) { p in
                    HStack(spacing: 10) {
                        Image(systemName: p.1).font(.system(size: 18, weight: .bold)).foregroundStyle(hx(p.2)).frame(width: 26)
                        Text(p.0).font(.system(size: 16, weight: .bold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 18).frame(height: 56).background(Color.white.opacity(0.05), in: Capsule())
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("怎么用").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                Text("在 QQ 音乐、网易云里打开歌单 → 分享 → 复制链接，粘到上面点「解析」。饭票会去 Apple Music 里找一样的歌，存成你的歌单。链接认不出来的话，把歌名复制进来（一行一首，「歌名 歌手」）也行。")
                    .font(.system(size: 12.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14).background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var matching: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 10)
                Circle().trim(from: 0, to: total > 0 ? CGFloat(done) / CGFloat(total) : 0.08)
                    .stroke(PS.red, style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.4, dampingFraction: 0.85), value: done)
                VStack(spacing: 2) {
                    Text(total > 0 ? "\(done)/\(total)" : "…").font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundStyle(.white).contentTransition(.numericText())
                    Text(total > 0 ? "在 Apple Music 里找" : "读歌单").font(.system(size: 12)).foregroundStyle(PS.ink2)
                }
            }
            .frame(width: 160, height: 160).padding(.top, 40).frame(maxWidth: .infinity)
            Text("来自\(from)").font(.system(size: 14)).foregroundStyle(PS.ink2)
            ForEach(Array(found.suffix(4).enumerated()), id: \.offset) { _, f in
                HStack {
                    Image(systemName: f.1 == nil ? "questionmark.circle" : "checkmark.circle.fill").foregroundStyle(f.1 == nil ? PS.ink3 : hx(0xa9d38f))
                    Text("\(f.0.title)  \(f.0.artist)").font(.system(size: 13)).foregroundStyle(PS.ink2).lineLimit(1)
                    Spacer()
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var results: some View {
        let ok = found.compactMap { $0.1 }
        let miss = found.filter { $0.1 == nil }.map(\.0)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: ok.isEmpty ? "exclamationmark.circle.fill" : "checkmark.seal.fill").font(.system(size: 28)).foregroundStyle(ok.isEmpty ? PS.red : hx(0xa9d38f))
                VStack(alignment: .leading, spacing: 2) {
                    Text(ok.isEmpty ? "一首也没找到" : "找到 \(ok.count) 首").font(.system(size: 20, weight: .heavy)).foregroundStyle(.white)
                    Text(miss.isEmpty ? "全部匹配上了" : "\(miss.count) 首 Apple Music 里没找到").font(.system(size: 13)).foregroundStyle(PS.ink2)
                }
            }
            if ok.isEmpty {
                Text("链接可能是私密歌单，或者这个平台的网页读不出来。试试把歌单里的歌名复制进来（一行一首）。").font(.system(size: 13)).foregroundStyle(PS.ink2)
                Button { phase = 0 } label: {
                    Text("回去改").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed).frame(maxWidth: .infinity).frame(height: 48).background(PS.red, in: Capsule())
                }
            } else {
                TextField("歌单名字", text: $name).font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(height: 48).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                HStack(spacing: 12) {
                    Button { save(play: false) } label: {
                        Text("存成歌单").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 48).background(Color.white.opacity(0.1), in: Capsule())
                    }
                    Button { save(play: true) } label: {
                        Label("存好就放", systemImage: "play.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed).frame(maxWidth: .infinity).frame(height: 48).background(PS.red, in: Capsule())
                    }
                }
                .buttonStyle(.press(0.96)).disabled(keep.isEmpty)
                ForEach(Array(found.enumerated()), id: \.offset) { _, f in
                    if let s = f.1 {
                        Button { if keep.contains(s.id) { keep.remove(s.id) } else { keep.insert(s.id) } } label: {
                            HStack(spacing: 12) {
                                Image(systemName: keep.contains(s.id) ? "checkmark.circle.fill" : "circle").font(.system(size: 20)).foregroundStyle(keep.contains(s.id) ? PS.red : PS.ink3)
                                ArtThumb(url: s.artURL(120), size: 44, radius: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.title).font(.system(size: 15, weight: .bold)).foregroundStyle(.white).lineLimit(1)
                                    Text(s.artist).font(.system(size: 12)).foregroundStyle(PS.ink2).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !miss.isEmpty {
                Text("没找到的").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.ink2).padding(.top, 6)
                ForEach(Array(miss.enumerated()), id: \.offset) { _, w in
                    Text("\(w.title)\(w.artist.isEmpty ? "" : " · \(w.artist)")").font(.system(size: 13)).foregroundStyle(PS.ink3)
                }
            }
        }
    }

    private func parse() {
        focus = false
        let t = text
        from = PlaylistParse.platform(t)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { phase = 1 }
        found = []; done = 0; total = 0
        task = Task {
            var apple: [HubSong] = []
            var want: [WantSong] = []
            for u in PlaylistParse.urls(t) {
                switch await PlaylistParse.fromURL(u) {
                case .apple(let s): apple += s
                case .want(let w): want += w
                case nil: break
                }
            }
            // 链接没读出歌 → 用文字（分享文字里的《歌名》、一行一首）
            let textWant = PlaylistParse.fromText(t)
            if apple.isEmpty && want.isEmpty { want = textWant }
            else if PlaylistParse.urls(t).isEmpty == false && want.isEmpty && apple.isEmpty { want = textWant }
            // 去重
            var seen = Set<String>()
            want = want.filter { seen.insert(PlaylistParse.norm($0.title + $0.artist)).inserted }
            total = apple.count + want.count
            for s in apple { found.append((WantSong(title: s.title, artist: s.artist), s)); done += 1 }
            var i = 0
            while i < want.count {
                if Task.isCancelled { return }
                let batch = Array(want[i..<min(want.count, i + 4)])
                let got: [(Int, HubSong?)] = await withTaskGroup(of: (Int, HubSong?).self) { g in
                    for (k, w) in batch.enumerated() { g.addTask { (k, await PlaylistParse.match(w)) } }
                    var r: [(Int, HubSong?)] = []
                    for await x in g { r.append(x) }
                    return r.sorted { $0.0 < $1.0 }
                }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    for (k, m) in got { found.append((batch[k], m)) }
                    done += got.count
                }
                i += 4
                try? await Task.sleep(for: .milliseconds(300))   // 别太快，苹果的搜索接口有频率限制
            }
            keep = Set(found.compactMap { $0.1?.id })
            let df = DateFormatter(); df.dateFormat = "M月d日"
            name = from == "歌名" ? "导入的歌单 \(df.string(from: Date()))" : "\(from)导入 \(df.string(from: Date()))"
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { phase = 2 }
        }
    }

    private func save(play: Bool) {
        var ids = Set<String>()
        let songs = found.compactMap { $0.1 }.filter { keep.contains($0.id) && ids.insert($0.id).inserted }
        let l = HubList(name: name.isEmpty ? "导入的歌单" : name, from: from, songs: songs)
        HubPlayer.shared.addList(l)
        if play { HubPlayer.shared.play(songs) }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
        onSaved(l)
    }
}
