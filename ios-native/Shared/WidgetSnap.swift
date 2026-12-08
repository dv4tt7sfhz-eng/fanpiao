import Foundation

/// 5.4 桌面小组件要的数据。App 每次算好首页，就写一份到 App Group 的共享文件夹，小组件从这里读。
/// （App 和小组件两个 target 都编这个文件）
struct WidgetSnap: Codable, Hashable {
    var date: String
    /// 下一顿：b / l / d / s（空 = 今天排的都吃完了或者还没排）
    var slot: String
    var name: String
    var time: String
    var hour: Double
    /// 下一顿还没吃的几样（「鸡胸肉 1 份」）
    var items: [String]
    var kcal: Double
    var p: Double
    var cost: Double
    var allDone: Bool
    var pLeft: Double
    var pEaten: Double
    var pGoal: Double
    var water: Double
    var waterGoal: Double
    /// 女生模式的「不看数字」
    var nonum: Bool

    static let group = "group.com.fanpiao.app"

    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("widget.json")
    }

    static func load() -> WidgetSnap? {
        guard let u = file, let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(WidgetSnap.self, from: d)
    }

    /// 写进共享文件夹；内容没变就不写（返回 false）。签名不带 App Group 时什么也不做
    @discardableResult
    func save() -> Bool {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        guard let u = Self.file, let d = try? enc.encode(self) else { return false }
        if let old = try? Data(contentsOf: u), old == d { return false }
        return (try? d.write(to: u, options: .atomic)) != nil
    }

    /// 今天（凌晨 4 点以前算前一天，和 App 一样）
    static var today: String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date().addingTimeInterval(-4 * 3600))
    }

    /// 是今天的数据（示例数据的 date 是空的，也算）
    var fresh: Bool { date.isEmpty || date == Self.today }

    /// 截图、预览用的示例（不是任何真人的数据）
    static let demo = WidgetSnap(date: "", slot: "l", name: "午餐", time: "12:00", hour: 12,
                                 items: ["食堂荤菜 1 份", "食堂米饭 1 两", "鸡蛋 2 个"],
                                 kcal: 720, p: 42, cost: 14, allDone: false, pLeft: 68, pEaten: 47, pGoal: 115,
                                 water: 800, waterGoal: 1700, nonum: false)
}
