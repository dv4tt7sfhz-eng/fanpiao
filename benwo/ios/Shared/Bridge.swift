import CryptoKit
import Foundation
import Network

// 主 App 和共享屏幕扩展怎么互相递东西。
// 办法一：苹果的「App 组」共享文件夹（正常签名都有）。
// 办法二：有的自签工具会把 App 组弄丢，那就在手机内部走一个只有本机能连的端口（127.0.0.1），
//         两边用打包时生成的随机口令互相验证。都不经过网络。

enum Bridge {
  static let note = "com.benwo.benwo.changed" // 达尔文通知：只当「有新东西」的铃铛，不带内容

  /// App 组的名字：自签工具常常给它改名，所以从签名文件里读真正有的那个
  static let group: String? = {
    var names = [String]()
    if let u = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), let d = try? Data(contentsOf: u),
       let a = d.range(of: Data("<?xml".utf8)), let b = d.range(of: Data("</plist>".utf8)),
       let p = try? PropertyListSerialization.propertyList(from: d[a.lowerBound..<b.upperBound], format: nil) as? [String: Any],
       let e = p["Entitlements"] as? [String: Any], let g = e["com.apple.security.application-groups"] as? [String] {
      names += g.sorted { ($0.contains("benwo") ? 0 : 1, $0) < ($1.contains("benwo") ? 0 : 1, $1) }
    }
    names.append("group.com.benwo.benwo")
    return names.first { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
  }()

  static let shared: URL? = {
    guard let g = group, let u = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g) else { return nil }
    // 真的写得进去才算
    let t = u.appendingPathComponent("ok.txt")
    return (try? Data("1".utf8).write(to: t)) == nil ? nil : u
  }()

  /// 没有共享文件夹时，各存各的
  static let dir: URL = {
    if let s = shared { return s }
    let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("benwo")
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    return u
  }()

  static func read<T: Decodable>(_ name: String, _ t: T.Type) -> T? {
    guard let d = try? Data(contentsOf: dir.appendingPathComponent(name)) else { return nil }
    return try? JSONDecoder().decode(t, from: d)
  }

  static func write<T: Encodable>(_ name: String, _ v: T) {
    guard let d = try? JSONEncoder().encode(v) else { return }
    // 首次解锁以后就能读写，锁屏时扩展也不会写失败；重启没解锁前读不到
    try? d.write(to: dir.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  static func ring() {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(note as CFString), nil, nil, true)
  }

  private static var onRing: (() -> Void)?
  static func listen(_ f: @escaping () -> Void) {
    onRing = f
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in Bridge.onRing?() }, note as CFString, nil, .deliverImmediately)
  }
}

/// 本机端口。扩展当服务端，App 打开时来连：App 送来 AppSide，扩展还回 ShareSide
enum Loop {
  static let port = NWEndpoint.Port(rawValue: 47_316)!
  private static let key = SymmetricKey(data: SHA256.hash(data: Data(BuildKey.value.utf8)))

  static func seal(_ d: Data) -> Data? { try? AES.GCM.seal(d, using: key).combined }
  static func open(_ d: Data) -> Data? {
    guard let b = try? AES.GCM.SealedBox(combined: d) else { return nil }
    return try? AES.GCM.open(b, using: key)
  }

  /// 一条消息 = 4 个字节的长度 + 加密的内容
  static func send(_ c: NWConnection, _ d: Data, done: @escaping (Bool) -> Void) {
    guard let s = seal(d) else { done(false); return }
    var n = UInt32(s.count).bigEndian
    c.send(content: Data(bytes: &n, count: 4) + s, completion: .contentProcessed { done($0 == nil) })
  }

  static func receive(_ c: NWConnection, done: @escaping (Data?) -> Void) {
    c.receive(minimumIncompleteLength: 4, maximumLength: 4) { h, _, _, _ in
      guard let h, h.count == 4 else { done(nil); return }
      let n = h.reduce(0) { $0 << 8 | Int($1) }
      guard n > 0, n < 4_000_000 else { done(nil); return }
      c.receive(minimumIncompleteLength: n, maximumLength: n) { d, _, _, _ in done(d.flatMap { open($0) }) }
    }
  }

  // ---------------- 扩展这边 ----------------
  static func serve(on q: DispatchQueue, answer: @escaping (Data) -> Data?) -> NWListener? {
    let p = NWParameters.tcp
    p.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: port) // 只听本机
    p.allowLocalEndpointReuse = true
    guard let l = try? NWListener(using: p) else { return nil }
    l.newConnectionHandler = { c in
      c.start(queue: q)
      receive(c) { d in
        guard let d, let r = answer(d) else { c.cancel(); return }
        send(c, r) { _ in q.asyncAfter(deadline: .now() + 1) { c.cancel() } }
      }
    }
    l.start(queue: q)
    return l
  }

  // ---------------- App 这边 ----------------
  static func exchange(_ d: Data, done: @escaping (Data?) -> Void) {
    let c = NWConnection(host: .ipv4(.loopback), port: port, using: .tcp)
    let q = DispatchQueue(label: "benwo.loop")
    var over = false
    func finish(_ r: Data?) {
      if over { return }
      over = true
      c.cancel()
      DispatchQueue.main.async { done(r) }
    }
    c.stateUpdateHandler = { s in
      switch s {
      case .ready: send(c, d) { ok in if ok { receive(c) { finish($0) } } else { finish(nil) } }
      case .failed, .waiting: finish(nil)
      default: break
      }
    }
    c.start(queue: q)
    q.asyncAfter(deadline: .now() + 2) { finish(nil) }
  }
}
