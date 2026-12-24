import Foundation

// 连好的一家 AI。密钥不在这里，在手机的钥匙串里
struct AILink: Codable, Hashable, Identifiable {
    var id: String              // 哪一家：deepseek、doubao…；自己填的是 own-xxxx
    var name: String
    var base: String
    var model: String
    var claude: Bool?           // Claude 有自己的一套说话格式，别家都和 ChatGPT 一样
}
// 三件事可以分给不同的 AI
enum AIJob: String, CaseIterable, Hashable {
    case plan, hear, look
    var name: String { switch self { case .plan: "排训练"; case .hear: "听你说话改今天的训练"; case .look: "看照片认计划" } }
}
struct AIWho: Identifiable, Hashable {
    var id: String, name: String, base: String, home: String, how: String
    var tips: [String]          // 问不到有哪些模型的时候，先给这几个
    var good: [String]          // 有很多模型的时候，优先选名字里有这个的
    var far = false             // 在国内要能上外网才连得上
    var claude = false
    // 地址都是各家官方文档里的（2026 年 12 月查过）
    static let all: [AIWho] = [
        .init(id: "deepseek", name: "DeepSeek", base: "https://api.deepseek.com", home: "https://platform.deepseek.com/api_keys", how: "登录后点「创建 API key」。要先充一点钱，一块钱能用很久。", tips: ["deepseek-flash", "deepseek-v4-pro"], good: ["deepseek-flash", "flash", "deepseek"]),
        .init(id: "doubao", name: "豆包", base: "https://ark.cn-beijing.volces.com/api/v3", home: "https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey", how: "豆包的密钥在「火山方舟」拿。登录后先在「开通管理」打开一个豆包模型，再到「API Key 管理」创建。", tips: ["doubao-seed-1-8-251228", "doubao-seed-1-6-251015"], good: ["doubao-seed-2", "doubao-seed", "doubao"]),
        .init(id: "qwen", name: "通义千问", base: "https://dashscope.aliyuncs.com/compatible-mode/v1", home: "https://bailian.console.aliyun.com/", how: "千问的密钥在「阿里云百炼」拿。登录后右上角头像旁边找「API Key」，地区选北京。", tips: ["qwen-plus", "qwen-vl-plus"], good: ["qwen-plus", "qwen3", "qwen"]),
        .init(id: "kimi", name: "Kimi", base: "https://api.moonshot.cn/v1", home: "https://platform.kimi.com/console/api-keys", how: "登录后到「API Key 管理」新建。要先充一点钱。", tips: ["kimi-k2.6", "kimi-k3"], good: ["kimi-k", "kimi", "moonshot-v1-32k"]),
        .init(id: "glm", name: "智谱清言", base: "https://open.bigmodel.cn/api/paas/v4", home: "https://bigmodel.cn/usercenter/proj-mgmt/apikeys", how: "登录后到「API Keys」新建。", tips: ["glm-4.7", "glm-4-flash"], good: ["glm-4.7", "glm-5", "glm-4", "glm"]),
        .init(id: "ernie", name: "文心一言", base: "https://qianfan.baidubce.com/v2", home: "https://console.bce.baidu.com/qianfan/ais/console/apiKey", how: "文心的密钥在「百度千帆」拿。登录后点「创建 API Key」，是 bce-v3 开头的一长串。", tips: ["ernie-5.0-thinking-preview", "deepseek-v3.2"], good: ["ernie-5", "ernie-4.5", "ernie"]),
        .init(id: "hunyuan", name: "腾讯混元", base: "https://tokenhub.tencentmaas.com/v1", home: "https://cloud.tencent.com/product/tokenhub", how: "元宝用的就是混元。密钥在腾讯云的「TokenHub」拿，开通以后进控制台，找「API Key 管理」。", tips: ["hy3", "hy3-preview"], good: ["hy4", "hy3", "hunyuan"]),
        .init(id: "minimax", name: "MiniMax", base: "https://api.minimaxi.com/v1", home: "https://platform.minimaxi.com/", how: "登录后到「账户管理」里的「接口密钥」创建。", tips: ["MiniMax-M2.7", "MiniMax-M3"], good: ["MiniMax-M3", "MiniMax-M"]),
        .init(id: "silicon", name: "硅基流动", base: "https://api.siliconflow.cn/v1", home: "https://cloud.siliconflow.cn/account/ak", how: "一把密钥能用好多家的模型。登录后点「新建 API 密钥」。", tips: ["deepseek-ai/DeepSeek-V3.2", "Qwen/Qwen3-32B"], good: ["deepseek-ai/DeepSeek-V", "Qwen3", "Qwen"]),
        .init(id: "openai", name: "ChatGPT", base: "https://api.openai.com/v1", home: "https://platform.openai.com/api-keys", how: "密钥和 ChatGPT 会员是分开算钱的。登录后点「Create new secret key」。", tips: ["gpt-5-mini", "gpt-4o-mini"], good: ["gpt-5-mini", "gpt-5", "gpt-4o-mini", "gpt"], far: true),
        .init(id: "claude", name: "Claude", base: "https://api.anthropic.com/v1", home: "https://platform.claude.com/settings/keys", how: "密钥和 Claude 会员是分开算钱的。登录后点「Create Key」。", tips: ["claude-haiku-5-5", "claude-sonnet-5-6"], good: ["claude-sonnet", "claude-haiku", "claude"], far: true, claude: true),
        .init(id: "gemini", name: "Gemini", base: "https://generativelanguage.googleapis.com/v1beta/openai", home: "https://aistudio.google.com/apikey", how: "登录谷歌账号后点「Create API key」。有免费的额度。", tips: ["gemini-3.8-flash", "gemini-3.7-flash"], good: ["flash", "gemini"], far: true),
        .init(id: "grok", name: "Grok", base: "https://api.x.ai/v1", home: "https://console.x.ai/", how: "登录后到「API Keys」创建。", tips: ["grok-4.3", "grok-4"], good: ["grok-4", "grok"], far: true),
        .init(id: "openrouter", name: "OpenRouter", base: "https://openrouter.ai/api/v1", home: "https://openrouter.ai/settings/keys", how: "一把密钥能用好多家的模型。登录后点「Create Key」。", tips: ["openrouter/auto"], good: ["openrouter/auto"], far: true),
    ]
    static func of(_ id: String) -> AIWho? { all.first { $0.id == id } }
    // 从一大串模型里挑一个合适的：不要画图、念字、算向量的
    func best(_ ms: [String]) -> String? {
        let no = ["embed", "tts", "whisper", "image", "audio", "realtime", "moderation", "rerank", "speech", "video", "dall-e", "transcribe", "ocr", "asr", "wanx", "cogview", "search", "guard", "coder", "code", "math", "live", "robotics", "translate"]
        let ok = Self.chat(ms, no)
        for g in good { let c = ok.filter { $0.localizedCaseInsensitiveContains(g) }; if let m = c.first(where: { $0.lowercased() == g.lowercased() }) ?? c.max(by: { ($0.count > 40 ? "" : $0) < ($1.count > 40 ? "" : $1) }) { return m } }
        return ok.first
    }
    static func chat(_ ms: [String], _ no: [String] = ["embed", "tts", "whisper", "image", "audio", "realtime", "moderation", "rerank", "speech", "video", "dall-e", "transcribe", "asr", "wanx", "cogview", "live"]) -> [String] { ms.filter { m in !no.contains { m.localizedCaseInsensitiveContains($0) } } }
}
extension Settings {
    // 以前只能连一家：第一次打开新版的时候搬过来
    // DeepSeek 2026-07-24 停了两个老名字，以前连的自动换成新的
    var links: [AILink] { had.map { l in var l = l; if l.id == "deepseek", ["deepseek-chat", "deepseek-reasoner"].contains(l.model) { l.model = "deepseek-flash" }; return l } }
    private var had: [AILink] { ais ?? (aiBase.isEmpty || aiModel.isEmpty ? [] : [AILink(id: AIWho.all.first { $0.base == aiBase }?.id ?? "own-old", name: aiName.isEmpty ? "AI" : aiName, base: aiBase, model: aiModel)]) }
    func link(_ j: AIJob) -> AILink? { let l = links; return l.first { $0.id == aiJobs?[j.rawValue] } ?? l.first }
}

enum AITalk {
    // 有的模型会把自己想的过程也写出来，去掉
    static func clean(_ s: String) -> String {
        var t = s
        while let a = t.range(of: "<think>") { if let b = t.range(of: "</think>", range: a.upperBound..<t.endIndex) { t.removeSubrange(a.lowerBound..<b.upperBound) } else { t.removeSubrange(a.lowerBound..<t.endIndex) } }
        if let b = t.range(of: "</think>") { t = String(t[b.upperBound...]) }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func read(_ d: Data, claude: Bool) -> String? {
        guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
        var t = ""
        if claude { t = ((j["content"] as? [[String: Any]]) ?? []).filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined() }
        else if let m = (j["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any] { t = m["content"] as? String ?? ((m["content"] as? [[String: Any]]) ?? []).compactMap { $0["text"] as? String }.joined() }
        t = clean(t); return t.isEmpty ? nil : t
    }
    static func models(_ d: Data) -> [String] {
        guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [] }
        let a = (j["data"] as? [[String: Any]]) ?? (j["models"] as? [[String: Any]]) ?? []
        return Array(Set(a.compactMap { ($0["id"] as? String) ?? ($0["name"] as? String) }.map { $0.hasPrefix("models/") ? String($0.dropFirst(7)) : $0 })).sorted()
    }
    static func body(_ l: AILink, _ text: String, jpeg: String? = nil) -> [String: Any] {
        if l.claude == true {
            var c: [[String: Any]] = []; if let jpeg { c.append(["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg]]) }; c.append(["type": "text", "text": text])
            return ["model": l.model, "max_tokens": 8000, "messages": [["role": "user", "content": c]]]
        }
        let c: Any = jpeg.map { [["type": "text", "text": text], ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + $0]]] as [[String: Any]] } ?? text
        return ["model": l.model, "messages": [["role": "user", "content": c]], "stream": false]
    }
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
