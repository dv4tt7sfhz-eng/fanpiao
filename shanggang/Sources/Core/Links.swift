import Foundation

// 连 AI（MCP）：连着哪几家、它们读了什么改了什么。服务器接上以前这两样都是空的
enum AIApp: String, CaseIterable, Codable, Hashable, Identifiable {
    case claude, chatgpt, doubao
    var id: String { rawValue }
    var name: String { switch self { case .claude: "Claude"; case .chatgpt: "ChatGPT"; case .doubao: "豆包" } }
    var how: String { switch self {
        case .claude: "在 Claude 里加一个连接器，\n贴上上杠给你的地址。"
        case .chatgpt: "个人账号现在多半只能读，\n不能帮你改。"
        case .doubao: "发一个文件给豆包。\n手机版行不行还没试过。" } }
    var button: String { "连接 \(name)" }
}
struct Linked: Codable, Hashable, Identifiable { var app: AIApp; var at: Date; var id: String { app.rawValue } }
struct AIEvent: Codable, Hashable, Identifiable {
    var id = UUID()
    var app: AIApp
    var at: Date
    var what: String            // 读了你的训练记录、帮你改了模板：背和二头
    var wrote = false
}

enum AITalk {
    // 不连密钥也能问：把训练记录写成一段话，拿去别的 AI
    static func brief(_ d: AppData, all: [String: Exercise], ask: String, now: Date) -> String {
        let new = d.sessions.filter { Engine.days($0.end, now) <= 28 }.sorted { $0.end > $1.end }, f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "M月d日"
        var o = ["下面是我最近四周的训练记录，请先看完，再回答我最后的问题。用简单的话说，不要用专业词。", ""]
        if new.isEmpty { o.append("最近四周没有训练记录。") }
        for s in new.prefix(12) {
            if let r = s.run { o.append("\(f.string(from: s.end))：\(s.name)，\(s.minutes) 分钟" + (r.km > 0 ? "，\(Engine.num((r.km * 10).rounded() / 10)) 公里" : "")); continue }
            let feel = s.effort.map { ["轻松", "适中", "困难", "竭尽全力"][min(3, max(0, $0 - 1))] }
            o.append("\(f.string(from: s.end))：\(s.name)，\(s.minutes) 分钟" + (feel.map { "，感觉\($0)" } ?? ""))
            for l in s.items where !l.done.isEmpty { guard let e = all[l.ex] else { continue }; o.append("  \(e.name)：" + l.done.map { ($0.kg > 0 ? "\(Engine.num($0.kg)) 公斤 " : "") + "\($0.reps) \(e.seconds ? "秒" : "次")" }.joined(separator: "，")) }
        }
        if let j = d.avoid { o += ["", "我\(j.rawValue)不太舒服。"] }
        let q = ask.trimmingCharacters(in: .whitespacesAndNewlines); o += ["", "我的问题：" + (q.isEmpty ? "看看我练得怎么样，下周该怎么改？" : String(q.prefix(300)))]
        return o.joined(separator: "\n")
    }
}
