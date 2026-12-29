import Foundation

// 连 AI：连着哪几家、它们读了什么改了什么
enum AIApp: String, CaseIterable, Codable, Hashable, Identifiable {
    case claude, doubao, yuanbao, qianwen, chatgpt, deepseek, kimi, gemini
    var id: String { rawValue }
    var name: String { switch self { case .claude: "Claude"; case .doubao: "豆包"; case .yuanbao: "元宝"; case .qianwen: "千问"; case .chatgpt: "ChatGPT"; case .deepseek: "DeepSeek"; case .kimi: "Kimi"; case .gemini: "Gemini" } }
    var mark: String { switch self { case .claude: "C"; case .doubao: "豆"; case .yuanbao: "元"; case .qianwen: "千"; case .chatgpt: "G"; case .deepseek: "D"; case .kimi: "K"; case .gemini: "Ge" } }
    var how: String { switch self {
        case .claude: "加一个连接器，\n以后在聊天里直接能记能看。"
        case .doubao, .yuanbao, .qianwen: "要选能联网运行代码的模式才能帮你记。\n别的模式只能看文件。"
        case .chatgpt, .gemini: "把文件发给它，能看、能问。\n能不能帮你记，要看它能不能上网。"
        case .deepseek, .kimi: "把文件发给它，能看、能问。\n多半不能帮你记。" } }
    var button: String { self == .claude ? "连接 Claude" : "发文件给\(name)" }
    var site: String { switch self { case .claude: "https://claude.ai/"; case .doubao: "https://www.doubao.com/chat/"; case .yuanbao: "https://yuanbao.tencent.com/"; case .qianwen: "https://www.qianwen.com/"; case .chatgpt: "https://chatgpt.com/"; case .deepseek: "https://chat.deepseek.com/"; case .kimi: "https://www.kimi.com/"; case .gemini: "https://gemini.google.com/" } }
}
struct Linked: Codable, Hashable, Identifiable { var app: AIApp; var at: Date; var used: Date?; var id: String { app.rawValue } }
struct AIEvent: Codable, Hashable, Identifiable {
    var id = UUID()
    var app: AIApp
    var at: Date
    var what: String            // 看了训练记录、改了训练：背和二头
    var wrote = false
    var act: String?            // 服务器给的编号
    var why: String?            // 没写成的原因
    var undone: Bool?
    var was: AIPatch?           // 改以前、改以后：撤回用
    var now: AIPatch?
    var canUndo: Bool { wrote && was != nil && undone != true }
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
