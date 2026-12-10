import Foundation
import SwiftUI
import UIKit

@MainActor @Observable final class Store {
    nonisolated static let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private static let itemsFile = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("items.json")

    // 内核
    var coreReady = false
    var coreError: String?
    var coreVersion = ""

    // 输入和解析
    var input = ""
    var parsing = false
    var parseError: String?
    var outcome: ParseOutcome?
    var clipboardHasLink = false

    // 下载
    var tasks: [DLTask] = []
    var items: [SavedItem] = []
    var toast: String?

    var autoPhotos: Bool {
        didSet { UserDefaults.standard.set(autoPhotos, forKey: "autoPhotos") }
    }

    init() {
        autoPhotos = UserDefaults.standard.object(forKey: "autoPhotos") as? Bool ?? true
        loadItems()
    }

    // MARK: 启动
    func boot() async {
        let t0 = Date()
        if let err = await Py.start() {
            coreError = err
            return
        }
        let info = await Py.call("core_info")
        coreVersion = info["version"] as? String ?? ""
        coreReady = true
        print("解析核心启动用时 \(Date().timeIntervalSince(t0)) 秒")
    }

    func showToast(_ s: String) {
        withAnimation { toast = s }
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            withAnimation { if toast == s { toast = nil } }
        }
    }

    // MARK: 剪贴板
    func checkClipboard() {
        guard input.isEmpty else { clipboardHasLink = false; return }
        UIPasteboard.general.detectPatterns(for: [\UIPasteboard.DetectedValues.probableWebURL]) { result in
            let has: Bool
            if case .success(let set) = result { has = set.contains(\UIPasteboard.DetectedValues.probableWebURL) } else { has = false }
            Task { @MainActor in self.clipboardHasLink = has }
        }
    }

    // MARK: 解析
    func parse(_ text: String? = nil) async {
        let raw = (text ?? input).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        if let text { input = text }
        clipboardHasLink = false
        parseError = nil
        outcome = nil
        // 等内核启动
        while !coreReady && coreError == nil { try? await Task.sleep(for: .milliseconds(200)) }
        if let e = coreError { parseError = "解析核心没启动：\(e)"; return }
        // 从分享文案里挑出链接（「【标题】 https://b23.tv/xxx 复制打开」）
        let urls = (await Py.callAny("extract_urls", ["text": raw]) as? [String]) ?? []
        guard let url = urls.first else {
            parseError = "没找到链接：复制视频的分享链接再粘贴进来"
            return
        }
        withAnimation(.smooth) { parsing = true }
        let r = await Py.call("parse", ["url": url])
        withAnimation(.smooth) {
            parsing = false
            if let e = r["error"] as? String {
                parseError = e
                return
            }
            var o = ParseOutcome()
            if let v = VideoResult(r) { o.videos = [v] }
            if let vs = r["videos"] as? [[String: Any]] { o.videos += vs.compactMap(VideoResult.init) }
            if let pl = r["playlist"] as? [String: Any] {
                o.listTitle = pl["title"] as? String ?? ""
                o.entries = (pl["entries"] as? [[String: Any]] ?? []).compactMap { e in
                    guard let u = e["url"] as? String else { return nil }
                    return ListEntry(url: u, title: e["title"] as? String ?? u)
                }
            }
            if o.videos.isEmpty && o.entries.isEmpty {
                parseError = "这个链接里没有找到能下载的视频"
            } else {
                outcome = o
            }
        }
    }

    func clearInput() {
        withAnimation(.smooth) { input = ""; outcome = nil; parseError = nil }
        checkClipboard()
    }

    // MARK: 下载
    func download(_ v: VideoResult, _ o: DLOption) {
        let task = DLTask(title: v.title, thumbnail: v.thumbnail, tag: o.tag)
        withAnimation(.smooth) { tasks.insert(task, at: 0) }
        showToast("开始下载 \(o.headline)")
        Task { await run(task, v, o) }
    }

    private func run(_ task: DLTask, _ v: VideoResult, _ o: DLOption) async {
        let fm = FileManager.default
        let work = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("dl/\(task.id.uuidString)")
        try? fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }

        let s = await Py.call("start", ["key": v.key, "index": o.index, "out_dir": work.path])
        guard let job = (s["job"] as? NSNumber)?.intValue else {
            task.state = .failed(s["error"] as? String ?? "没能开始下载"); return
        }
        task.job = job
        var result: [String: Any] = [:]
        while true {
            try? await Task.sleep(for: .milliseconds(400))
            let p = await Py.call("poll", ["job": job])
            task.done = (p["done"] as? NSNumber)?.int64Value ?? task.done
            task.total = (p["total"] as? NSNumber)?.int64Value ?? task.total
            task.speed = (p["speed"] as? NSNumber)?.int64Value ?? 0
            task.stage = p["stage"] as? String ?? ""
            if (p["finished"] as? Bool) == true { result = p["result"] as? [String: Any] ?? [:]; break }
            if p["error"] != nil { result = p; break }
        }
        _ = await Py.call("forget", ["job": job])
        if (result["cancelled"] as? Bool) == true { task.state = .cancelled; return }
        if let e = result["error"] as? String { task.state = .failed(e); return }
        let files = (result["files"] as? [String] ?? []).map { URL(fileURLWithPath: $0) }
        guard !files.isEmpty else { task.state = .failed("下载结束但没有文件"); return }
        let ext = (result["ext"] as? String ?? "mp4").lowercased()
        let tag = result["tag"] as? String ?? o.tag
        let base = Fmt.safeName(v.title)

        do {
            var outs: [URL] = []
            if (result["gallery"] as? Bool) == true {
                for (i, f) in files.enumerated() {
                    let name = uniqueName(files.count > 1 ? "\(base)_\(i + 1)" : base, f.pathExtension.isEmpty ? "jpg" : f.pathExtension)
                    let dst = Store.docs.appendingPathComponent(name)
                    try fm.moveItem(at: f, to: dst)
                    outs.append(dst)
                }
            } else if files.count >= 2 {
                task.state = .merging
                let dst = Store.docs.appendingPathComponent(uniqueName("\(base) [\(tag)]", "mp4"))
                try await Muxer.merge(video: files[0], audio: files[1], to: dst)
                outs = [dst]
            } else {
                let e = files[0].pathExtension.isEmpty ? ext : files[0].pathExtension
                let dst = Store.docs.appendingPathComponent(uniqueName("\(base) [\(tag)]", e))
                try fm.moveItem(at: files[0], to: dst)
                outs = [dst]
            }
            var inPhotos = false
            if autoPhotos {
                task.state = .saving
                for u in outs {
                    let isVideo = ["mp4", "mov", "m4v"].contains(u.pathExtension.lowercased())
                    let isImage = ["jpg", "jpeg", "png", "heic", "webp", "gif"].contains(u.pathExtension.lowercased())
                    if (isVideo && PhotoSaver.canSaveVideo(u)) || isImage {
                        do { try await PhotoSaver.save(u, isVideo: isVideo); inPhotos = true }
                        catch { showToast(error.localizedDescription) }
                    }
                }
            }
            for u in outs {
                let attrs = (try? fm.attributesOfItem(atPath: u.path)) ?? [:]
                let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
                let isVideo = ["mp4", "mov", "m4v", "webm", "mkv", "flv"].contains(u.pathExtension.lowercased())
                items.insert(SavedItem(title: v.title, fileName: u.lastPathComponent, tag: tag, platform: v.platform,
                                       thumbnail: v.thumbnail, size: size, date: Date(), inPhotos: inPhotos, isVideo: isVideo), at: 0)
            }
            saveItems()
            task.state = .done
            showToast(inPhotos ? "已存到相册" : "下载好了，在「文件」App 里")
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.smooth) { tasks.removeAll { $0.id == task.id } }
        } catch {
            task.state = .failed(error.localizedDescription)
        }
    }

    func cancel(_ t: DLTask) {
        if t.state == .running && t.job > 0 {
            Task { _ = await Py.call("cancel", ["job": t.job]) }
        } else {
            withAnimation(.smooth) { tasks.removeAll { $0.id == t.id } }
        }
    }

    private func uniqueName(_ base: String, _ ext: String) -> String {
        var name = "\(base).\(ext)"
        var i = 2
        while FileManager.default.fileExists(atPath: Store.docs.appendingPathComponent(name).path) {
            name = "\(base) (\(i)).\(ext)"; i += 1
        }
        return name
    }

    // MARK: 记录
    func delete(_ it: SavedItem) {
        try? FileManager.default.removeItem(at: it.url)
        withAnimation(.smooth) { items.removeAll { $0.id == it.id } }
        saveItems()
    }

    func saveToPhotos(_ it: SavedItem) async {
        do {
            try await PhotoSaver.save(it.url, isVideo: it.isVideo)
            if let i = items.firstIndex(of: it) { items[i].inPhotos = true; saveItems() }
            showToast("已存到相册")
        } catch {
            showToast(error.localizedDescription)
        }
    }

    private func loadItems() {
        guard let d = try? Data(contentsOf: Store.itemsFile),
              let list = try? JSONDecoder().decode([SavedItem].self, from: d) else { return }
        items = list.filter { FileManager.default.fileExists(atPath: $0.url.path) }
    }

    private func saveItems() {
        try? FileManager.default.createDirectory(at: Store.itemsFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let d = try? JSONEncoder().encode(items) { try? d.write(to: Store.itemsFile, options: .atomic) }
    }

    // MARK: 截图用的示例数据（-xzDemo）
    func loadDemo() {
        input = "https://www.bilibili.com/video/BV1xx411c7mD"
        let opts = [
            DLOption(index: 0, label: "1080p · H.264 · 2.9 Mbps · 268 MB · MP4", tag: "1080p", kind: "video", size: 281_000_000, res: 1080),
            DLOption(index: 1, label: "720p · H.264 · 1.6 Mbps · 146 MB · MP4", tag: "720p", kind: "video", size: 153_000_000, res: 720),
            DLOption(index: 2, label: "480p · H.264 · 0.8 Mbps · 74 MB · MP4", tag: "480p", kind: "video", size: 77_000_000, res: 480),
            DLOption(index: 3, label: "仅音频 · AAC · 192 kbps · 17 MB · M4A", tag: "音频", kind: "audio", size: 17_800_000, res: 0),
        ]
        outcome = ParseOutcome(videos: [VideoResult(demoTitle: "【4K】在冰岛的黑沙滩上看了一整夜极光", platform: "B站", options: opts)])
        let t = DLTask(title: "城市夜景延时摄影 合集 第 3 集", thumbnail: "", tag: "1080p")
        t.done = 96_000_000; t.total = 214_000_000; t.speed = 6_300_000; t.stage = "视频 1/2"
        tasks = [t]
        items = [
            SavedItem(title: "无人机航拍：厦门环岛路日落", fileName: "a.mp4", tag: "1080p", platform: "抖音", thumbnail: "",
                      size: 48_000_000, date: Date().addingTimeInterval(-3600), inPhotos: true, isVideo: true),
            SavedItem(title: "Lo-fi 学习音乐 2 小时", fileName: "b.m4a", tag: "音频", platform: "YouTube", thumbnail: "",
                      size: 112_000_000, date: Date().addingTimeInterval(-86400), inPhotos: false, isVideo: false),
        ]
    }
}
