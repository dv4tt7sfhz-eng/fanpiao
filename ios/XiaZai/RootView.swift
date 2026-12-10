import AVKit
import SwiftUI

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var showSettings = ProcessInfo.processInfo.arguments.contains("-xzSettings")
    @State private var playing: SavedItem?

    var body: some View {
        ZStack(alignment: .top) {
            AmbientBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    InputCard()
                    if store.clipboardHasLink && store.input.isEmpty { ClipboardBanner() }
                    if let e = store.coreError { CoreErrorCard(text: e) }
                    if store.parsing { ParsingCard() }
                    if let e = store.parseError { ErrorCard(text: e) }
                    if let o = store.outcome {
                        ForEach(o.videos) { v in VideoCard(video: v) }
                        if !o.entries.isEmpty { ListCard(title: o.listTitle, entries: o.entries) }
                    }
                    if !store.tasks.isEmpty { TasksSection() }
                    ItemsSection(playing: $playing)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)

            if let t = store.toast {
                Text(t)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .glassCapsule(interactive: false)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .sheet(item: $playing) { it in PlayerSheet(item: it) }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("下载器")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.coreReady ? Color.green.opacity(0.8) : (store.coreError == nil ? Color.orange.opacity(0.8) : Color.red))
                        .frame(width: 7, height: 7)
                    Text(store.coreReady ? "粘贴链接，下到相册" : (store.coreError == nil ? "解析核心启动中…" : "解析核心没启动"))
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .buttonBorderShape(.circle)
            .glassButton()
        }
        .padding(.top, 12)
    }
}

// MARK: - 输入

struct InputCard: View {
    @Environment(Store.self) private var store
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 14) {
            TextField("粘贴视频链接或分享文案", text: $store.input, axis: .vertical)
                .lineLimit(1...4)
                .font(.body)
                .focused($focused)
                .submitLabel(.go)
                .onSubmit { Task { await store.parse() } }
                .padding(.horizontal, 4)
            HStack(spacing: 10) {
                PasteButton(payloadType: String.self) { strings in
                    guard let s = strings.first else { return }
                    Task { @MainActor in await store.parse(s) }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .tint(.white.opacity(0.18))

                if !store.input.isEmpty {
                    Button { store.clearInput() } label: {
                        Image(systemName: "xmark").font(.callout.weight(.semibold)).frame(width: 22, height: 22)
                    }
                    .buttonBorderShape(.circle)
                    .glassButton()
                    .transition(.scale.combined(with: .opacity))
                }
                Spacer()
                Button {
                    focused = false
                    Task { await store.parse() }
                } label: {
                    Label("解析", systemImage: "sparkle.magnifyingglass")
                        .font(.callout.weight(.semibold))
                        .padding(.horizontal, 6)
                }
                .buttonBorderShape(.capsule)
                .glassProminentButton()
                .disabled(store.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.parsing)
            }
        }
        .padding(18)
        .glassCard(cornerRadius: 28)
        .animation(.smooth, value: store.input.isEmpty)
    }
}

struct ClipboardBanner: View {
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.on.clipboard").foregroundStyle(Theme.accent)
            Text("剪贴板里有一个链接").font(.subheadline)
            Spacer()
            PasteButton(payloadType: String.self) { strings in
                guard let s = strings.first else { return }
                Task { @MainActor in await store.parse(s) }
            }
            .labelStyle(.titleOnly)
            .buttonBorderShape(.capsule)
            .tint(Theme.accent.opacity(0.35))
        }
        .padding(.leading, 18).padding(.trailing, 10).padding(.vertical, 10)
        .glassCard(cornerRadius: 22, tint: Theme.accent.opacity(0.12))
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct ParsingCard: View {
    @State private var spin = false
    var body: some View {
        HStack(spacing: 14) {
            ProgressView().controlSize(.regular)
            VStack(alignment: .leading, spacing: 3) {
                Text("正在解析…").font(.headline)
                Text("第一次打开会慢几秒").font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            Spacer()
        }
        .padding(18)
        .glassCard()
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
}

struct ErrorCard: View {
    @Environment(Store.self) private var store
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("重试") { Task { await store.parse() } }
                .font(.subheadline.weight(.semibold))
                .buttonBorderShape(.capsule)
                .glassButton()
        }
        .padding(18)
        .glassCard(tint: Color.orange.opacity(0.10))
        .transition(.opacity)
    }
}

struct CoreErrorCard: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("解析核心没能启动", systemImage: "xmark.octagon.fill").font(.headline).foregroundStyle(.red)
            Text(text).font(.caption.monospaced()).foregroundStyle(Theme.secondaryText).textSelection(.enabled)
            Text("把这张卡片截图发给 Claude").font(.footnote)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(tint: Color.red.opacity(0.08))
    }
}

// MARK: - 解析结果

struct VideoCard: View {
    @Environment(Store.self) private var store
    let video: VideoResult

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CoverImage(url: video.thumbnail)
                .frame(maxWidth: .infinity)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    if video.duration > 0 {
                        Text(Fmt.duration(video.duration))
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .glassCapsule(interactive: false)
                            .padding(10)
                    }
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(video.title).font(.headline).lineLimit(3)
                Text(video.meta).font(.footnote).foregroundStyle(Theme.secondaryText).lineLimit(1)
            }
            .padding(.horizontal, 4)

            Text("选清晰度").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondaryText).padding(.horizontal, 4)
            GlassGroup(spacing: 8) {
                VStack(spacing: 8) {
                    ForEach(video.options) { o in
                        Button { store.download(video, o) } label: { OptionRow(option: o) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 30)
        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
    }
}

struct OptionRow: View {
    let option: DLOption
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: option.isAudio ? "music.note" : (option.isGallery ? "photo.on.rectangle" : "film"))
                .font(.body)
                .foregroundStyle(Theme.accent)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(option.headline).font(.body.weight(.semibold))
                if !option.detail.isEmpty {
                    Text(option.detail).font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
                }
            }
            Spacer()
            Image(systemName: "arrow.down.circle.fill")
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
        .glassCard(cornerRadius: 18, interactive: true)
    }
}

struct ListCard: View {
    @Environment(Store.self) private var store
    let title: String
    let entries: [ListEntry]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title.isEmpty ? "列表" : title, systemImage: "list.bullet.rectangle").font(.headline)
            Text("共 \(entries.count) 个，点一个解析").font(.footnote).foregroundStyle(Theme.secondaryText)
            ForEach(entries.prefix(60)) { e in
                Button { Task { await store.parse(e.url) } } label: {
                    HStack {
                        Text(e.title).font(.subheadline).lineLimit(2).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Divider().opacity(0.3)
            }
        }
        .padding(18)
        .glassCard()
    }
}

// MARK: - 下载中 / 已下载

struct TasksSection: View {
    @Environment(Store.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("正在下载").font(.title3.weight(.bold)).padding(.top, 6)
            ForEach(store.tasks) { t in TaskRow(task: t) }
        }
    }
}

struct TaskRow: View {
    @Environment(Store.self) private var store
    let task: DLTask
    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: task.thumbnail)
                .frame(width: 64, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                Text(task.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                ProgressView(value: task.state == .running ? task.fraction : 1)
                    .tint(isFailed ? .orange : Theme.accent)
                    .opacity(task.state == .done ? 0.4 : 1)
                Text("\(task.tag) · \(task.statusText)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(isFailed ? .orange : Theme.secondaryText)
                    .lineLimit(2)
            }
            Button { store.cancel(task) } label: {
                Image(systemName: task.state == .running ? "xmark" : "checkmark")
                    .font(.footnote.weight(.bold)).frame(width: 20, height: 20)
            }
            .buttonBorderShape(.circle)
            .glassButton()
        }
        .padding(12)
        .glassCard(cornerRadius: 20)
        .transition(.move(edge: .leading).combined(with: .opacity))
    }

    private var isFailed: Bool {
        if case .failed = task.state { return true }
        return task.state == .cancelled
    }
}

struct ItemsSection: View {
    @Environment(Store.self) private var store
    @Binding var playing: SavedItem?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("已下载").font(.title3.weight(.bold))
                if !store.items.isEmpty {
                    Text("\(store.items.count)").font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding(.top, 6)
            if store.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "arrow.down.to.line.circle").font(.largeTitle).foregroundStyle(Theme.accent.opacity(0.7))
                    Text("下载好的视频会出现在这里").font(.subheadline).foregroundStyle(Theme.secondaryText)
                    Text("也会自动存进相册").font(.caption).foregroundStyle(Theme.secondaryText.opacity(0.7))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .glassCard()
            } else {
                ForEach(store.items) { it in
                    ItemRow(item: it)
                        .onTapGesture { playing = it }
                        .contextMenu {
                            Button { playing = it } label: { Label("播放", systemImage: "play.fill") }
                            ShareLink(item: it.url) { Label("分享 / 存到别处", systemImage: "square.and.arrow.up") }
                            if !it.inPhotos {
                                Button { Task { await store.saveToPhotos(it) } } label: { Label("存到相册", systemImage: "photo.badge.plus") }
                            }
                            Button(role: .destructive) { store.delete(it) } label: { Label("删除文件", systemImage: "trash") }
                        }
                }
                Text("长按一项可以分享、存相册或删除").font(.caption).foregroundStyle(Theme.secondaryText.opacity(0.8))
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct ItemRow: View {
    let item: SavedItem
    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: item.thumbnail, symbol: item.isVideo ? "play.fill" : "music.note")
                .frame(width: 64, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                HStack(spacing: 6) {
                    Text([item.platform, item.tag, Fmt.size(item.size)].filter { !$0.isEmpty }.joined(separator: " · "))
                    if item.inPhotos {
                        Label("相册", systemImage: "checkmark.circle.fill").labelStyle(.titleAndIcon).foregroundStyle(Theme.accent)
                    }
                }
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Text(item.date, format: .relative(presentation: .named))
                .font(.caption2).foregroundStyle(Theme.secondaryText)
        }
        .padding(12)
        .contentShape(Rectangle())
        .glassCard(cornerRadius: 20, interactive: true)
    }
}

// MARK: - 播放 / 设置

struct PlayerSheet: View {
    let item: SavedItem
    @State private var player: AVPlayer?
    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(.white.opacity(0.3)).frame(width: 40, height: 5).padding(.top, 10)
            Text(item.title).font(.headline).lineLimit(2).padding()
            VideoPlayer(player: player)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal)
            ShareLink(item: item.url) { Label("分享", systemImage: "square.and.arrow.up").padding(.horizontal, 8) }
                .buttonBorderShape(.capsule)
                .glassButton()
                .padding()
            Spacer()
        }
        .presentationDetents([.medium, .large])
        .onAppear { player = AVPlayer(url: item.url); player?.play() }
        .onDisappear { player?.pause() }
    }
}

struct SettingsSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                Section {
                    Toggle("下载完自动存到相册", isOn: $store.autoPhotos)
                } footer: {
                    Text("不管开没开，文件都会留一份在「文件」App → 我的 iPhone → 下载器 里。音频（M4A）只存在文件里。")
                }
                Section("从别的 App 直接发过来") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("用「快捷指令」做一个分享按钮：")
                        Text("1. 新建快捷指令，打开「在共享表单中显示」，接收「URL 和文本」")
                        Text("2. 加「URL 编码」动作，编码「快捷指令输入」")
                        Text("3. 加「打开 URL」动作，地址填：")
                        Text("xiazaiqi://dl?text=").font(.callout.monospaced()).foregroundStyle(Theme.accent).textSelection(.enabled)
                        Text("后面接上第 2 步的「已编码文本」")
                        Text("以后在 B站、抖音点「分享 → 这个快捷指令」就会自动打开下载器并解析。")
                    }
                    .font(.footnote)
                }
                Section("解析内核") {
                    LabeledContent("yt-dlp", value: store.coreVersion.isEmpty ? "—" : store.coreVersion)
                    LabeledContent("状态", value: store.coreReady ? "正常" : (store.coreError ?? "启动中"))
                    Text("最高 1080p：iPhone 上不转码，YouTube 的 2K / 4K 用的格式合并不了。").font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                Section {
                    Text("解析核心来自开源项目 link-downloader（魔师帝，GPL-3.0），这是你自己用的 iPhone 移植版。").font(.footnote)
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
        .presentationBackground(.ultraThinMaterial)
    }
}
