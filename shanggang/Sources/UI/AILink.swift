import SwiftUI
import CryptoKit

// 和上杠自己的服务器说话。没连任何一家的时候，一个字都不会传出去。
@MainActor @Observable final class AILink {
    static let shared = AILink()
    struct Key: Codable { var key: String; var url: String }
    private struct Box: Codable { var host = ""; var me: String?; var keys: [String: Key] = [:]; var seen = 0; var owed: [AIResult] = [] }
    struct Bad: LocalizedError { var why: String; var code = 0; var errorDescription: String? { why } }

    @ObservationIgnored var dirty = true
    @ObservationIgnored private var box = Box()
    @ObservationIgnored private var sent = ""
    @ObservationIgnored private var busy = false
    private(set) var synced: Date?
    private(set) var trouble: String?          // 上一次没连上的原因
    private let demo = ProcessInfo.processInfo.arguments.contains("-sgDemo")
    // 地址在打包的时候放进来，不写在公开的代码里
    let host: String = {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-sgServer"), i + 1 < a.count { return a[i + 1] }
        #endif
        return (Bundle.main.url(forResource: "server", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }()
    private var file: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("link.json") }
    var ready: Bool { !host.isEmpty }
    var live: Bool { ready && box.me != nil && !box.keys.isEmpty }
    func url(_ a: AIApp) -> String? { box.keys[a.rawValue]?.url }

    private init() {
        guard !demo, let d = try? Data(contentsOf: file), let b = try? JSONDecoder().decode(Box.self, from: d), b.host == host else { return }
        box = b; try? FileManager.default.removeItem(at: AIConnect.out)      // 上次发出去的文件里有钥匙，打开的时候清掉
    }
    // 钥匙单独存：锁着的手机读不出来，也不进备份
    private func save() {
        guard !demo, let d = try? JSONEncoder().encode(box) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? d.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var u = file, v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v)
    }
    private func call(_ path: String, _ body: [String: Any] = [:], me: String? = nil) async throws -> Data {
        guard let u = URL(string: host + "/v1/" + path), ready else { throw Bad(why: "这个安装包里没有服务器地址") }
        var r = URLRequest(url: u, timeoutInterval: 25); r.httpMethod = "POST"; r.httpBody = try JSONSerialization.data(withJSONObject: body)
        r.setValue("application/json", forHTTPHeaderField: "Content-Type"); if let me = me ?? box.me { r.setValue("Bearer " + me, forHTTPHeaderField: "Authorization") }
        let d: Data, p: URLResponse
        do { (d, p) = try await URLSession.shared.data(for: r) } catch { throw Bad(why: (error as? URLError)?.code == .notConnectedToInternet ? "手机没有网" : "连不上服务器，过一会儿再试") }
        let c = (p as? HTTPURLResponse)?.statusCode ?? 0
        guard c == 200 else { let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]; throw Bad(why: o?["why"] as? String ?? "服务器出错了（\(c)）", code: c) }
        return d
    }

    // MARK: 连上、断开
    func connect(_ a: AIApp, _ store: Store) async throws {
        do {
            if box.me == nil { try await open() }
            if box.keys[a.rawValue] == nil { try await link(a) }
        } catch let e as Bad where e.code == 401 {
            // 服务器上的那一份没了（太久没用、换过服务器）：重新来一份
            box = Box(); try await open(); try await link(a)
        }
        store.change { d in if !d.linked.contains(where: { $0.app == a }) { d.linked.append(Linked(app: a, at: Date())) } }
        dirty = true; sent = ""
        await sync(store, must: true); if let t = trouble { throw Bad(why: t) }
    }
    private func open() async throws { struct R: Codable { var key: String }; let r = try JSONDecoder().decode(R.self, from: await call("new")); box = Box(host: host, me: r.key); save() }
    private func link(_ a: AIApp) async throws { box.keys[a.rawValue] = try JSONDecoder().decode(Key.self, from: await call("link", ["app": a.rawValue])); save() }
    func pack(_ a: AIApp, short: Bool) async throws -> String {
        struct R: Codable { var text: String }
        guard let k = box.keys[a.rawValue] else { throw Bad(why: "还没连上") }
        return try JSONDecoder().decode(R.self, from: await call("pack", ["key": k.key, "short": short])).text
    }
    // 先在服务器上作废，成了才从手机上去掉；最后一家断开就把服务器上的也删光
    func drop(_ a: AIApp, _ store: Store) async throws {
        if box.keys[a.rawValue] != nil {
            do { if box.keys.count == 1 { _ = try await call("bye"); box = Box() } else { _ = try await call("unlink", ["app": a.rawValue]); box.keys[a.rawValue] = nil } }
            catch let e as Bad where e.code == 401 { box = Box() }
            save()
        }
        store.change { $0.linked.removeAll { $0.app == a } }; if box.keys.isEmpty { trouble = nil; synced = nil }
    }
    func erase(_ store: Store) async throws {
        if box.me != nil { do { _ = try await call("bye") } catch let e as Bad where e.code == 401 {} }
        box = Box(); save(); synced = nil; trouble = nil; store.change { $0.linked = [] }
    }
    // 全部清空的时候：手机上马上断，服务器上的在后面删
    func bye(_ store: Store) { let me = box.me; box = Box(); save(); synced = nil; trouble = nil; if let me { Task { _ = try? await call("bye", me: me) } } }

    // MARK: 对一下
    func undo(_ act: String, _ store: Store) -> Bool { guard store.aiUndo(act) else { return false }; if live { box.owed.append(AIResult(id: act, undone: true)); save() }; dirty = true; Task { await sync(store) }; return true }
    private struct Heard: Codable {
        struct Ev: Codable { var seq: Int; var app: String; var at: Double; var what: String; var wrote: Int; var act: String? }
        struct Ln: Codable { var app: String; var used: Double? }
        var todo: [AITodo], events: [Ev], links: [Ln]
    }
    func sync(_ store: Store, must: Bool = false) async {
        guard live, !busy else { if must, busy { try? await Task.sleep(for: .seconds(1)); if !busy { await sync(store, must: true) } }; return }
        guard must || store.active == nil else { return }        // 正在练的时候不打扰
        // 换过备份：没有钥匙的那几家不算连着
        if store.data.linked.contains(where: { box.keys[$0.app.rawValue] == nil }) { store.change { d in d.linked.removeAll { self.box.keys[$0.app.rawValue] == nil } } }
        busy = true; defer { busy = false }
        do {
            for _ in 0..<4 {
                var body: [String: Any] = ["seen": box.seen]
                var mark = sent
                if dirty || sent.isEmpty {
                    dirty = false; let s = store.aiSnap(), h = SHA256.hash(data: try JSONSerialization.data(withJSONObject: s, options: .sortedKeys)).description
                    if h != sent { body["snap"] = s; mark = h }
                }
                let owed = box.owed
                if !owed.isEmpty { body["results"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(owed)) }
                let r: Heard
                do { r = try JSONDecoder().decode(Heard.self, from: await call("sync", body)) } catch { dirty = true; throw error }
                sent = mark; box.owed.removeFirst(min(owed.count, box.owed.count))
                store.aiHeard(r.events.compactMap { e in AIApp(rawValue: e.app).map { AIEvent(app: $0, at: Date(timeIntervalSince1970: e.at), what: e.what, wrote: e.wrote != 0, act: e.act) } })
                if let l = r.events.last { box.seen = l.seq }
                for l in r.links { if let u = l.used, let k = store.data.linked.firstIndex(where: { $0.app.rawValue == l.app }), store.data.linked[k].used != Date(timeIntervalSince1970: u) { store.change { $0.linked[k].used = Date(timeIntervalSince1970: u) } } }
                for t in r.todo { box.owed += store.aiDo(t) }
                save(); synced = Date(); trouble = nil
                if r.todo.isEmpty && r.events.count < 200 { break }      // 做了事就再说一遍结果
                dirty = true
            }
        } catch let e as Bad {
            if e.code == 401 { box = Box(); save(); sent = ""; store.change { $0.linked = [] }; trouble = "服务器上的那一份没了，要重新连一次" } else { trouble = e.why }
        } catch { trouble = "数据没对上，过一会儿再试" }
    }
}

struct ShareFile: UIViewControllerRepresentable {
    var url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ v: UIActivityViewController, context: Context) {}
}
