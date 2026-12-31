import Foundation
import SwiftUI
import CryptoKit

// MARK: - 6.38 AI 连接（和「上杠」一样的做法）
//
// 手机把允许看的那部分放到服务器上，AI 从那里读；AI 写的先排队，饭票打开时拿下来，在手机上用自己的引擎照做。
// 每一样都记下来、都能撤回。没连任何一家的时候，一个字都不会传出去。
// 不传、不让改的：Apple 健康读来的数、「这几天」、AI 密钥、清空数据、恢复备份。

enum AIApp: String, CaseIterable, Codable, Hashable, Identifiable {
    case claude, doubao, yuanbao, qianwen, chatgpt, deepseek, kimi, gemini
    var id: String { rawValue }
    var name: String {
        switch self {
        case .claude: return "Claude"
        case .doubao: return "豆包"
        case .yuanbao: return "元宝"
        case .qianwen: return "千问"
        case .chatgpt: return "ChatGPT"
        case .deepseek: return "DeepSeek"
        case .kimi: return "Kimi"
        case .gemini: return "Gemini"
        }
    }
    /// 只写一个字，不用别人的标志
    var mark: String {
        switch self {
        case .claude: return "C"
        case .doubao: return "豆"
        case .yuanbao: return "元"
        case .qianwen: return "千"
        case .chatgpt: return "G"
        case .deepseek: return "D"
        case .kimi: return "K"
        case .gemini: return "Ge"
        }
    }
    var how: String {
        switch self {
        case .claude: return "要选能联网运行代码的模式才能帮你记。\n也可以用连接器。"
        case .doubao, .yuanbao, .qianwen: return "要选能联网运行代码的模式才能帮你记。\n别的模式只能看文件。"
        case .chatgpt, .gemini: return "要能联网运行代码才能帮你记。\n快速模式只能看文件。"
        case .deepseek, .kimi: return "把文件发给它，能看、能问。\n不能上网运行代码，就记不了。"
        }
    }
    var site: String {
        switch self {
        case .claude: return "https://claude.ai/"
        case .doubao: return "https://www.doubao.com/chat/"
        case .yuanbao: return "https://yuanbao.tencent.com/"
        case .qianwen: return "https://www.qianwen.com/"
        case .chatgpt: return "https://chatgpt.com/"
        case .deepseek: return "https://chat.deepseek.com/"
        case .kimi: return "https://www.kimi.com/"
        case .gemini: return "https://gemini.google.com/"
        }
    }
}

struct AILinked: Codable, Hashable, Identifiable { var app: AIApp; var at: Date; var used: Date?; var id: String { app.rawValue } }

/// AI 看了什么、改了什么
struct AIEvent: Codable, Hashable, Identifiable {
    var id = UUID()
    var app: AIApp
    var at: Date
    var what: String
    var wrote = false
    var act: String?          // 服务器给的编号
    var why: String?          // 没写成的原因
    var undone: Bool?
    var done: Bool?           // 手机上照做了
    var patch: String?        // 改以前、改以后：撤回用（引擎给的）
    var ui: [String: AIUIChange]?   // 界面设置改以前、改以后
    var canUndo: Bool { wrote && undone != true && (patch != nil || ui != nil) }
    var note: String? {
        if !wrote { return nil }
        if undone == true { return "撤回了" }
        if let why { return "没写成：\(why)" }
        if what.hasPrefix("撤回了") { return nil }
        return done == true ? "已经记到饭票" : "正在写进来"
    }
}
struct AIUIChange: Codable, Hashable { var a: String; var b: String }

/// 四五个开关：让 AI 看什么、做什么
enum AICan: String, CaseIterable, Identifiable {
    case food, body, note, plan, set
    var id: String { rawValue }
    var key: String { "fp.aican." + rawValue }
    var on: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? (self != .body) }
    var name: String {
        switch self {
        case .food: return "看吃喝"
        case .body: return "看身体"
        case .note: return "帮我记"
        case .plan: return "排饭和食物"
        case .set: return "改设置"
        }
    }
    var sub: String {
        switch self {
        case .food: return "每顿吃什么、喝水、饭钱、柜子、口味"
        case .body: return "身高、年龄、体重、心情"
        case .note: return "吃的喝的、补剂、打卡、体重、心情"
        case .plan: return "换菜、重排、口味、食物库、柜子"
        case .set: return "目标、饭钱、饭点、提醒、首页样子"
        }
    }
}

/// 界面那边的设置（存在手机设置里的）：给 AI 看的名字、能选什么、怎么改
@MainActor
struct AIUISet {
    let k: String, n: String
    /// nil 是开关
    var o: [String: String]? = nil
    let get: (AppModel) -> String
    let set: (AppModel, String) async -> Void

    static let d = UserDefaults.standard
    static func flag(_ k: String, _ n: String, _ key: String, _ dflt: Bool) -> AIUISet {
        AIUISet(k: k, n: n, get: { _ in (d.object(forKey: key) as? Bool ?? dflt) ? "on" : "off" }, set: { _, v in d.set(v == "on", forKey: key) })
    }
    static let all: [AIUISet] = {
        var styles: [String: String] = [:]
        for s in HomeStyle.allCases { styles[String(s.rawValue)] = "\(s.name)：\(s.sub)" }
        var tones: [String: String] = ["auto": "跟着饭票人格"]
        for t in Tone.allCases { tones[t.rawValue] = t.name }
        var types: [String: String] = ["none": "没选"]
        for t in Persona.types { types[t.code] = "\(t.name)：\(t.one)" }
        var accents: [String: String] = [:]
        for a in Accent.all { accents[a.id.isEmpty ? "default" : a.id] = a.name }
        return [
            AIUISet(k: "home_style", n: "首页样式", o: styles,
                    get: { _ in UIMode.legacy ? "5" : String(d.object(forKey: HomeStyle.key) as? Int ?? 1) },
                    set: { _, v in
                        if v == "5" { d.set(true, forKey: UIMode.key); d.set(false, forKey: Persona.rotateKey) }
                        else { d.set(false, forKey: UIMode.key); d.set(Int(v) ?? 1, forKey: HomeStyle.key) }
                    }),
            AIUISet(k: "home_rotate", n: "首页每天换一个样式", get: { _ in d.bool(forKey: Persona.rotateKey) ? "on" : "off" },
                    set: { _, v in d.set(v == "on", forKey: Persona.rotateKey); if v == "on" { d.set(false, forKey: UIMode.key) } }),
            AIUISet(k: "look", n: "配色", o: ["ti": "真材料", "gold": "黑金", "red": "饭票红"], get: { _ in Look.mode }, set: { _, v in d.set(v, forKey: Look.key) }),
            AIUISet(k: "accent", n: "主题色", o: accents, get: { m in m.accent.isEmpty ? "default" : m.accent }, set: { m, v in await m.setAccent(v == "default" ? "" : v) }),
            flag("depth3d", "立体效果", Depth.key, true),
            AIUISet(k: "mbti", n: "饭票人格（会跟着换首页、语气和提醒）", o: types, get: { _ in Persona.code.isEmpty ? "none" : Persona.code },
                    set: { m, v in if v == "none" { d.removeObject(forKey: Persona.key) } else { await Persona.apply(v, model: m, ask: false) } }),
            AIUISet(k: "tone", n: "饭票说话的语气", o: tones, get: { _ in let t = d.string(forKey: Persona.toneKey) ?? ""; return t.isEmpty ? "auto" : t },
                    set: { _, v in d.set(v == "auto" ? "" : v, forKey: Persona.toneKey) }),
            AIUISet(k: "note_talk", n: "首页便签话多话少", o: ["-1": "跟着饭票人格", "0": "安静", "1": "适中", "2": "常在"], get: { _ in String(d.object(forKey: Persona.catKey) as? Int ?? -1) },
                    set: { _, v in d.set(Int(v) ?? -1, forKey: Persona.catKey) }),
            flag("persona_push", "按人格发的提醒", Persona.pushKey, true),
            flag("gym_adjust", "上杠练得多就多排一点吃的", "fp.link.adjust", true),
            flag("backup_remind", "每月提醒备份", "fp.backupRemind", false),
            flag("music_auto", "音乐跟着时间自动放", "fp.musicAuto", true),
            flag("intro", "打开时放动画", "fp.intro", true),
        ]
    }()
    /// 放进清单里的样子
    static func list(_ m: AppModel) -> [[String: Any]] {
        all.map { x in
            var r: [String: Any] = ["k": "ui." + x.k, "n": x.n, "t": x.o == nil ? "bool" : "enum"]
            let v = x.get(m)
            if let o = x.o { r["o"] = o; r["v"] = v } else { r["v"] = v == "on" }
            return r
        }
    }
    static func now(_ m: AppModel) -> [String: String] {
        var r: [String: String] = [:]
        for x in all { r[x.k] = x.get(m) }
        r["nonum"] = (m.home?.nonum ?? false) ? "on" : "off"
        return r
    }
}

@MainActor
@Observable
final class AICloud {
    static let shared = AICloud()
    struct Key: Codable { var key: String; var url: String }
    struct Result: Codable { var id: String; var ok = false; var undone = false; var why = "" }
    private struct Box: Codable {
        var host = ""; var me: String?; var keys: [String: Key] = [:]; var seen = 0; var owed: [Result] = []
        var linked: [AILinked] = []; var log: [AIEvent] = []
    }
    struct Bad: LocalizedError { var why: String; var code = 0; var errorDescription: String? { why } }

    @ObservationIgnored private var box = Box()
    @ObservationIgnored private var sent = ""         // 上次放上去的那一份的指纹
    @ObservationIgnored private var saw = ""          // 上次整理的时候数据是什么样
    @ObservationIgnored private var busy = false
    private(set) var linked: [AILinked] = []
    private(set) var log: [AIEvent] = []
    private(set) var synced: Date?
    private(set) var trouble: String?

    /// 地址在打包的时候放进来，不写在公开的代码里
    let host: String = {
        #if DEBUG
        if let a = LaunchArgs.value("-fpServer") { return a }
        #endif
        let u = Bundle.main.url(forResource: "server", withExtension: "txt")
        let t = u.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }()
    private var file: URL { AppModel.stateFile.deletingLastPathComponent().appendingPathComponent("ailink.json") }
    static let out = FileManager.default.temporaryDirectory.appendingPathComponent("aifile")
    var ready: Bool { !host.isEmpty }
    var live: Bool { ready && box.me != nil && !box.keys.isEmpty }
    func url(_ a: AIApp) -> String? { box.keys[a.rawValue]?.url }

    private init() {
        guard let d = try? Data(contentsOf: file), let b = try? JSONDecoder().decode(Box.self, from: d), b.host == host else { return }
        box = b; linked = b.linked; log = b.log
        try? FileManager.default.removeItem(at: Self.out)      // 上次发出去的文件里有钥匙，打开的时候清掉
    }
    /// 钥匙单独存：锁着的手机读不出来，也不进备份
    private func save() {
        box.linked = linked; box.log = log
        guard let d = try? JSONEncoder().encode(box) else { return }
        try? d.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var u = file, v = URLResourceValues(); v.isExcludedFromBackup = true
        try? u.setResourceValues(v)
    }
    private func call(_ path: String, _ body: [String: Any] = [:]) async throws -> Data {
        guard ready, let u = URL(string: host + "/v1/" + path) else { throw Bad(why: "这个安装包里没有服务器地址") }
        var r = URLRequest(url: u, timeoutInterval: 25)
        r.httpMethod = "POST"; r.httpBody = try JSONSerialization.data(withJSONObject: body)
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let me = box.me { r.setValue("Bearer " + me, forHTTPHeaderField: "Authorization") }
        let d: Data, p: URLResponse
        do { (d, p) = try await URLSession.shared.data(for: r) }
        catch { throw Bad(why: (error as? URLError)?.code == .notConnectedToInternet ? "手机没有网" : "连不上服务器，过一会儿再试") }
        let c = (p as? HTTPURLResponse)?.statusCode ?? 0
        guard c == 200 else {
            let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
            throw Bad(why: o?["why"] as? String ?? "服务器出错了（\(c)）", code: c)
        }
        return d
    }

    // MARK: 连上、断开
    func connect(_ a: AIApp, _ model: AppModel) async throws {
        do {
            if box.me == nil { try await open() }
            if box.keys[a.rawValue] == nil { try await link(a) }
        } catch let e as Bad where e.code == 401 {
            // 服务器上的那一份没了（太久没用、换过服务器）：重新来一份
            box = Box(); linked = []; try await open(); try await link(a)
        }
        if !linked.contains(where: { $0.app == a }) { linked.append(AILinked(app: a, at: Date())) }
        save(); sent = ""; saw = ""
        await sync(model, must: true)
        if let t = trouble { throw Bad(why: t) }
    }
    private func open() async throws {
        struct R: Codable { var key: String }
        let r = try JSONDecoder().decode(R.self, from: await call("new", ["kind": "fp"]))
        box = Box(host: host, me: r.key); save()
    }
    private func link(_ a: AIApp) async throws {
        box.keys[a.rawValue] = try JSONDecoder().decode(Key.self, from: await call("link", ["app": a.rawValue])); save()
    }
    func pack(_ a: AIApp, short: Bool) async throws -> String {
        struct R: Codable { var text: String }
        guard let k = box.keys[a.rawValue] else { throw Bad(why: "还没连上") }
        return try JSONDecoder().decode(R.self, from: await call("pack", ["key": k.key, "short": short])).text
    }
    /// 先在服务器上作废，成了才从手机上去掉；最后一家断开就把服务器上的也删光
    func drop(_ a: AIApp) async throws {
        if box.keys[a.rawValue] != nil {
            do {
                if box.keys.count == 1 { _ = try await call("bye"); box = Box() }
                else { _ = try await call("unlink", ["app": a.rawValue]); box.keys[a.rawValue] = nil }
            } catch let e as Bad where e.code == 401 { box = Box() }
        }
        linked.removeAll { $0.app == a }
        if box.keys.isEmpty { trouble = nil; synced = nil }
        save()
    }
    func erase() async throws {
        if box.me != nil { do { _ = try await call("bye") } catch let e as Bad where e.code == 401 {} }
        box = Box(); linked = []; synced = nil; trouble = nil; save()
    }

    // MARK: 对一下
    private struct Heard: Codable {
        struct Ev: Codable { var seq: Int; var app: String; var at: Double; var what: String; var wrote: Int; var act: String? }
        struct Ln: Codable { var app: String; var used: Double? }
        var events: [Ev], links: [Ln]
    }
    private struct Todo { var id: String, app: String, kind: String, body: String, target: String?, key: String?, value: Any? }

    func canJSON() -> String {
        let o = Dictionary(uniqueKeysWithValues: AICan.allCases.map { ($0.rawValue, $0.on) })
        return String(data: (try? JSONSerialization.data(withJSONObject: o, options: .sortedKeys)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
    }
    private struct Text: Decodable, Sendable { let text: String }
    private func snap(_ model: AppModel) async -> [String: Any]? {
        let ui = (try? JSONSerialization.data(withJSONObject: AIUISet.list(model), options: .sortedKeys)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        let can = canJSON(), mark = SHA256.hash(data: Data((model.state + ui + can + AppModel.today).utf8)).description
        guard mark != saw else { return nil }
        let args: [Engine.Arg] = [.raw(model.state), .str(AppModel.today), .raw(can), .raw(ui), .num(Double(TimeZone.current.secondsFromGMT() / 60))]
        guard let t = try? await model.engine.call("aiSnap", args, as: Text.self) else { return nil }
        saw = mark
        return (try? JSONSerialization.jsonObject(with: Data(t.text.utf8))) as? [String: Any]
    }

    func sync(_ model: AppModel, must: Bool = false) async {
        if must { for _ in 0..<20 where busy { try? await Task.sleep(for: .milliseconds(500)) } }
        guard live, !busy, model.hasProfile else { return }
        busy = true; defer { busy = false }
        do {
            for _ in 0..<4 {
                var body: [String: Any] = ["seen": box.seen], mark = sent
                if sent.isEmpty { saw = "" }
                if let s = await snap(model) {
                    let h = SHA256.hash(data: try JSONSerialization.data(withJSONObject: s, options: .sortedKeys)).description
                    if h != sent { body["snap"] = s; mark = h }
                }
                let owed = box.owed
                if !owed.isEmpty { body["results"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(owed)) }
                let raw: Data, r: Heard
                do { raw = try await call("sync", body); r = try JSONDecoder().decode(Heard.self, from: raw) } catch { saw = ""; throw error }
                sent = mark; box.owed.removeFirst(min(owed.count, box.owed.count))
                hear(r)
                let todo = todos(raw)
                for t in todo { box.owed.append(await run(t, model)); save() }
                save(); synced = Date(); trouble = nil
                if !todo.isEmpty { await model.refresh() }
                if todo.isEmpty && r.events.count < 200 { break }      // 做了事就再说一遍结果
            }
        } catch let e as Bad {
            if e.code == 401 { box = Box(); linked = []; save(); sent = ""; trouble = "服务器上的那一份没了，要重新连一次" } else { trouble = e.why }
        } catch { trouble = "数据没对上，过一会儿再试" }
    }
    private func hear(_ r: Heard) {
        for e in r.events {
            box.seen = max(box.seen, e.seq)
            guard let a = AIApp(rawValue: e.app) else { continue }
            if let act = e.act, log.contains(where: { $0.act == act }) { continue }
            log.insert(AIEvent(app: a, at: Date(timeIntervalSince1970: e.at), what: e.what, wrote: e.wrote != 0, act: e.act), at: 0)
        }
        if log.count > 200 { log.removeLast(log.count - 200) }
        for l in r.links {
            if let u = l.used, let k = linked.firstIndex(where: { $0.app.rawValue == l.app }) { linked[k].used = Date(timeIntervalSince1970: u) }
        }
    }
    private func todos(_ raw: Data) -> [Todo] {
        guard let o = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any], let xs = o["todo"] as? [[String: Any]] else { return [] }
        return xs.compactMap { x in
            guard let id = x["id"] as? String, let app = x["app"] as? String, let kind = x["kind"] as? String, let b = x["body"] as? [String: Any],
                  let d = try? JSONSerialization.data(withJSONObject: b), let s = String(data: d, encoding: .utf8) else { return nil }
            return Todo(id: id, app: app, kind: kind, body: s, target: b["target"] as? String, key: b["key"] as? String, value: b["value"])
        }
    }

    // MARK: 照做
    private struct Did: Decodable, Sendable { let S: String; let ok: Bool; let why: String; let patch: String }
    private func note(_ t: Todo, _ f: (inout AIEvent) -> Void) {
        if let k = log.firstIndex(where: { $0.act == t.id }) { f(&log[k]); return }
        guard let a = AIApp(rawValue: t.app) else { return }
        var e = AIEvent(app: a, at: Date(), what: "改了一样东西", wrote: true, act: t.id); f(&e); log.insert(e, at: 0)
    }
    private func run(_ t: Todo, _ model: AppModel) async -> Result {
        // 上次做完了、还没来得及说：不做第二遍
        if let e = log.first(where: { $0.act == t.id }) {
            if e.undone == true { return Result(id: t.id, undone: true) }
            if e.done == true { return Result(id: t.id, ok: true) }
        }
        if t.kind == "undo" {
            guard let g = t.target, let k = log.firstIndex(where: { $0.act == g }) else { return fail(t, "手机上找不到这一条") }
            if log[k].undone == true { return Result(id: t.id, ok: true) }
            return await revert(k, model) ? Result(id: t.id, ok: true) : fail(t, "后来又改过了，撤回会盖掉新的")
        }
        if t.kind == "setting", let key = t.key, key.hasPrefix("ui.") { return await runUI(t, String(key.dropFirst(3)), model) }
        if t.kind == "setting", t.key == "remind", (t.value as? Bool) == true, !LaunchArgs.has("-fpDemo") {
            guard await Reminders.ask() else { return fail(t, "手机没有允许饭票发通知，要在系统设置里打开") }
        }
        do {
            let r = try await model.callFresh("aiDo", [.raw(model.state), .str(AppModel.today), .str(t.kind), .raw(t.body), .str(t.id), .raw(canJSON())], as: Did.self)
            guard r.ok else { return fail(t, r.why) }
            model.adopt(r.S)
            note(t) { $0.patch = r.patch; $0.done = true }
            if let e = log.first(where: { $0.act == t.id }) { model.say("\(e.app.name)：\(e.what)") }
            return Result(id: t.id, ok: true)
        } catch { return fail(t, "饭票没做成") }
    }
    private func fail(_ t: Todo, _ why: String) -> Result { note(t) { $0.why = why }; return Result(id: t.id, why: why) }
    private func runUI(_ t: Todo, _ key: String, _ model: AppModel) async -> Result {
        guard AICan.set.on else { return fail(t, "用户关掉了「改设置」") }
        guard let x = AIUISet.all.first(where: { $0.k == key }) else { return fail(t, "没有这一项设置，更新饭票再试") }
        let v: String
        if x.o == nil { guard let b = t.value as? Bool else { return fail(t, "要写 on 或 off") }; v = b ? "on" : "off" }
        else { v = (t.value as? String) ?? ""; guard x.o?[v] != nil else { return fail(t, "没有这个选项") } }
        let a = AIUISet.now(model)
        await x.set(model, v)
        let b = AIUISet.now(model)
        var c: [String: AIUIChange] = [:]
        for (k, old) in a where b[k] != old { c[k] = AIUIChange(a: old, b: b[k] ?? "") }
        note(t) { $0.ui = c; $0.done = true }
        if let e = log.first(where: { $0.act == t.id }) { model.say("\(e.app.name)：\(e.what)") }
        return Result(id: t.id, ok: true)
    }

    // MARK: 撤回
    private struct Back: Decodable, Sendable { let S: String?; let ok: Bool }
    private func revert(_ k: Int, _ model: AppModel) async -> Bool {
        guard log.indices.contains(k) else { return false }
        let e = log[k]
        if let ui = e.ui {
            let now = AIUISet.now(model)
            guard ui.allSatisfy({ now[$0.key] == $0.value.b }) else { return false }
            // 人格放最后面换会把别的又套一遍：先换人格，再把别的一样样放回去
            for x in AIUISet.all.sorted(by: { a, _ in a.k == "mbti" }) { if let c = ui[x.k] { await x.set(model, c.a) } }
            for x in AIUISet.all where x.k != "mbti" { if let c = ui[x.k] { await x.set(model, c.a) } else if ui["mbti"] != nil, let v = now[x.k], x.get(model) != v { await x.set(model, v) } }
            if let c = ui["nonum"] { await model.herSet(["nonum": c.a == "on"]) }
        } else if let p = e.patch {
            guard let r = try? await model.callFresh("aiUndo", [.raw(model.state), .str(AppModel.today), .str(p)], as: Back.self), r.ok, let s = r.S else { return false }
            model.adopt(s); await model.refresh()
        } else { return false }
        if let i = log.firstIndex(where: { $0.id == e.id }) { log[i].undone = true; log[i].patch = nil; log[i].ui = nil }
        save(); return true
    }
    /// 自己点的撤回
    func undo(_ e: AIEvent, _ model: AppModel) async -> Bool {
        guard let k = log.firstIndex(where: { $0.id == e.id }), log[k].canUndo else { return false }
        guard await revert(k, model) else { return false }
        if live, let a = e.act { box.owed.append(Result(id: a, undone: true)); save() }
        await sync(model); return true
    }

    /// 打开的时候每 15 秒对一次；没连的时候什么都不做
    func loop(_ model: AppModel) async {
        #if DEBUG
        if let a = LaunchArgs.value("-fpLinkAuto"), let x = AIApp(rawValue: a) { for _ in 0..<40 where model.home == nil { try? await Task.sleep(for: .milliseconds(300)) }; do { try await connect(x, model) } catch { print("AI 连接没成", error.localizedDescription) } }
        if LaunchArgs.has("-fpLinkUndo") { try? await Task.sleep(for: .seconds(3)); if let e = log.first(where: \.canUndo) { print("撤回", e.what, await undo(e, model)) } }
        #endif
        try? await Task.sleep(for: .seconds(1))
        while !Task.isCancelled {
            if UIApplication.shared.applicationState == .active { await sync(model) }
            try? await Task.sleep(for: .seconds(15))
        }
    }
}
