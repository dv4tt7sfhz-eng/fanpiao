import Foundation

// App、桌面小组件、手表都看的一份「今天」
struct Snap: Codable, Equatable {
    struct Day: Codable, Equatable { var key: String, name: String, line: String, look: String; var rest = false }
    var at = Date()
    var days: [Day] = []           // 今天和以后六天
    var done: String?              // 今天练完了什么
    var streak = 0                 // 这周动了几天
    var week = [Bool](repeating: false, count: 7)
    var move = 0.0                 // 今天动了几分钟
    var sleep: Double?             // 昨晚睡了几小时
    var p = 0.0, pGoal = 0.0       // 饭票给的蛋白

    static var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }
    static func key(_ d: Date) -> String { let c = cal.dateComponents([.year, .month, .day], from: d); return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0) }
    // 过了零点还没打开过 App：数字从零开始，练什么看后面那天的安排
    func on(_ d: Date) -> Snap {
        guard Self.key(at) != Self.key(d) else { return self }
        var s = self; s.at = d; s.done = nil; s.p = 0; s.move = 0; s.sleep = nil
        let n = Self.cal.dateComponents([.day], from: Self.cal.startOfDay(for: at), to: Self.cal.startOfDay(for: d)).day ?? 0
        let wd = (Self.cal.component(.weekday, from: d) + 5) % 7; if n >= 7 || wd < n { s.streak = 0; s.week = [Bool](repeating: false, count: 7) }
        return s
    }
    func day(_ d: Date) -> Day? { days.first { $0.key == Self.key(d) } }

    // 存在 App 和小组件共用的文件夹里。自己签名装的，证书没有这个权限就拿不到
    static func read() -> Snap? { Link.read(Snap.self, "shanggang-snap.json") }
    func write() { Link.write(self, "shanggang-snap.json") }
}
