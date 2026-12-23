import Foundation

// App、桌面小组件、手表都看的一份「今天」
struct Snap: Codable, Equatable {
    struct Day: Codable, Equatable { var key: String, name: String, line: String, look: String; var rest = false }
    var at = Date()
    var days: [Day] = []           // 今天和以后六天
    var done: String?              // 今天练完了什么
    var streak = 0
    var week = [Bool](repeating: false, count: 7)
    var k: Double?                 // 一天该吃多少，没算过就是 nil
    var eat = 0.0, p = 0.0, pGoal = 0.0, ml = 0.0, mlGoal = 1800.0, cup = 250.0, move = 0.0

    static var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }
    static func key(_ d: Date) -> String { let c = cal.dateComponents([.year, .month, .day], from: d); return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0) }
    // 过了零点还没打开过 App：吃的喝的从零开始，练什么看后面那天的安排
    func on(_ d: Date) -> Snap {
        guard Self.key(at) != Self.key(d) else { return self }
        var s = self; s.at = d; s.done = nil; s.eat = 0; s.p = 0; s.ml = 0; s.move = 0
        let n = Self.cal.dateComponents([.day], from: Self.cal.startOfDay(for: at), to: Self.cal.startOfDay(for: d)).day ?? 0
        if n > 1 { s.streak = 0 }
        let wd = (Self.cal.component(.weekday, from: d) + 5) % 7; if n >= 7 || wd < n { s.week = [Bool](repeating: false, count: 7) }
        return s
    }
    func day(_ d: Date) -> Day? { days.first { $0.key == Self.key(d) } }

    // 存在 App 和小组件共用的文件夹里。自己签名装的，证书没有这个权限就拿不到
    static let group = "group.com.shanggang.app"
    #if canImport(Darwin)
    static var dir: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) }
    #else
    static var dir: URL? { nil }       // 在电脑上测的时候
    #endif
    static func read() -> Snap? { dir.flatMap { try? Data(contentsOf: $0.appendingPathComponent("snap.json")) }.flatMap { try? JSONDecoder().decode(Snap.self, from: $0) } }
    func write() { if let u = Self.dir?.appendingPathComponent("snap.json"), let d = try? JSONEncoder().encode(self) { try? d.write(to: u, options: .atomic) } }
    // 在小组件上点了喝水：先记在这里，下次打开 App 再记进去
    struct Sip: Codable, Equatable { var at: Date; var ml: Double }
    static func sips() -> [Sip] { dir.flatMap { try? Data(contentsOf: $0.appendingPathComponent("sips.json")) }.flatMap { try? JSONDecoder().decode([Sip].self, from: $0) } ?? [] }
    static func set(_ s: [Sip]) { if let u = dir?.appendingPathComponent("sips.json"), let d = try? JSONEncoder().encode(s) { try? d.write(to: u, options: .atomic) } }
}
