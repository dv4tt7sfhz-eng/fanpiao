import Foundation

/// 一个清晰度选项（来自 Python 的 options）
struct DLOption: Identifiable, Hashable {
    let index: Int
    let label: String
    let tag: String
    let kind: String      // video / audio / gallery …
    let size: Int64
    let res: Int
    var id: Int { index }

    var isAudio: Bool { kind == "audio" }
    var isGallery: Bool { kind == "gallery" }

    /// 标签拆成「主标题 + 细节」：1080p · H.264 · 2.1 Mbps · 120 MB · MP4
    var headline: String { label.components(separatedBy: " · ").first ?? label }
    var detail: String { label.components(separatedBy: " · ").dropFirst().joined(separator: " · ") }
}

/// 一个视频的解析结果
struct VideoResult: Identifiable, Hashable {
    let key: String
    let url: String
    let title: String
    let platform: String
    let uploader: String
    let duration: Double
    let thumbnail: String
    let gallery: String
    let options: [DLOption]
    var id: String { key }

    init?(_ d: [String: Any]) {
        guard let key = d["key"] as? String else { return nil }
        self.key = key
        url = d["url"] as? String ?? ""
        title = d["title"] as? String ?? "未命名"
        platform = d["platform"] as? String ?? ""
        uploader = d["uploader"] as? String ?? ""
        duration = (d["duration"] as? NSNumber)?.doubleValue ?? 0
        thumbnail = d["thumbnail"] as? String ?? ""
        gallery = d["gallery"] as? String ?? ""
        let opts = d["options"] as? [[String: Any]] ?? []
        options = opts.enumerated().map { i, o in
            DLOption(index: i, label: o["label"] as? String ?? "", tag: o["tag"] as? String ?? "",
                     kind: o["kind"] as? String ?? "video", size: (o["size"] as? NSNumber)?.int64Value ?? 0,
                     res: (o["res"] as? NSNumber)?.intValue ?? 0)
        }
    }

    init(demoTitle: String, platform: String, options: [DLOption]) {
        key = UUID().uuidString; url = ""; title = demoTitle; self.platform = platform; uploader = "示例 UP 主"
        duration = 754; thumbnail = ""; gallery = ""; self.options = options
    }

    var meta: String {
        var parts: [String] = []
        if !platform.isEmpty { parts.append(platform) }
        if !uploader.isEmpty { parts.append(uploader) }
        if duration > 0 { parts.append(Fmt.duration(duration)) }
        if !gallery.isEmpty { parts.append(gallery) }
        return parts.joined(separator: " · ")
    }
}

/// 列表里只有地址的那些（播放列表、合集）
struct ListEntry: Identifiable, Hashable {
    let url: String
    let title: String
    var id: String { url }
}

/// 一次解析的结果：可能是一个视频、几个视频，或者一个列表
struct ParseOutcome {
    var videos: [VideoResult] = []
    var listTitle = ""
    var entries: [ListEntry] = []
}

/// 下载中的任务
@Observable final class DLTask: Identifiable {
    enum State: Equatable { case running, merging, saving, done, failed(String), cancelled }
    let id = UUID()
    let title: String
    let thumbnail: String
    let tag: String
    var job = 0
    var done: Int64 = 0
    var total: Int64 = 0
    var speed: Int64 = 0
    var stage = ""
    var state: State = .running

    init(title: String, thumbnail: String, tag: String) {
        self.title = title; self.thumbnail = thumbnail; self.tag = tag
    }

    var fraction: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }

    var statusText: String {
        switch state {
        case .running:
            var p: [String] = []
            if !stage.isEmpty { p.append(stage) }
            if total > 0 { p.append("\(Fmt.size(done)) / \(Fmt.size(total))") } else if done > 0 { p.append(Fmt.size(done)) }
            if speed > 0 { p.append("\(Fmt.size(speed))/s") }
            return p.isEmpty ? "准备下载…" : p.joined(separator: " · ")
        case .merging: return "合并音视频…"
        case .saving: return "存到相册…"
        case .done: return "完成"
        case .failed(let m): return m
        case .cancelled: return "已取消"
        }
    }
}

/// 下载好的文件（存在 App 的「文稿」里，文件 App 里能看到）
struct SavedItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var fileName: String
    var tag: String
    var platform: String
    var thumbnail: String
    var size: Int64
    var date: Date
    var inPhotos: Bool
    var isVideo: Bool

    var url: URL { Store.docs.appendingPathComponent(fileName) }
}

enum Fmt {
    static func size(_ b: Int64) -> String {
        let d = Double(b)
        let kb = 1024.0, mb = kb * 1024, gb = mb * 1024
        if d >= gb { return String(format: "%.2f GB", d / gb) }
        if d >= mb { return String(format: "%.1f MB", d / mb) }
        if d >= kb { return String(format: "%.0f KB", d / kb) }
        return "\(b) B"
    }

    static func duration(_ s: Double) -> String {
        let t = Int(s.rounded())
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
                         : String(format: "%02d:%02d", t / 60, t % 60)
    }

    /// 文件名里不能有的字符
    static func safeName(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")
        var r = s.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        if r.count > 60 { r = String(r.prefix(60)) }
        return r.isEmpty ? "视频" : r
    }
}
