import Foundation

// 6.37 和「上杠」（自己的健身 App）互通。上杠写一份给饭票，饭票写一份给上杠；改格式的时候两边都要改（上杠在 shanggang 分支的 shanggang/Shared/Link.swift）
struct LinkValue: Codable, Equatable { var v: Double; var at: Double }       // 数和什么时候记的（1970 年以来的秒）
struct FromShanggang: Codable, Equatable {
    var v = 1
    var at = 0.0
    var day = ""                   // 哪一天的，2026-12-23
    var name: String?              // 今天练什么，休息就是空的
    var done = false
    var minutes = 0.0
    var kcal = 0.0                 // 今天练的大约用掉多少千卡（没练的按计划估）
    var usual = 0.0                // 按这周的安排，平均每天练掉多少
    var kg: [String: LinkValue] = [:]
    var mood: [String: LinkValue] = [:]      // 1 很差 … 5 很好
}
struct FromFanpiao: Codable, Equatable {
    var v = 1
    var at = 0.0
    var day = ""
    var kcal = 0.0, kcalGoal = 0.0, p = 0.0, pGoal = 0.0, ml = 0.0, mlGoal = 0.0
    var next: String?              // 下一顿：「晚餐：鸡胸肉、米饭」
    var nextYuan: Double?          // 下一顿大约多少钱（6.37.1 起；上杠 1.10 练完那一页会写）
    var nonum = false              // 饭票里开了「不看数字」
    var kg: [String: LinkValue] = [:]
    var mood: [String: LinkValue] = [:]
}
enum GymLink {
    static let group = "group.com.fanpiao.app"       // 用饭票原来的共用文件夹
    static var dir: URL? {
        #if canImport(Darwin)
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        #else
        nil
        #endif
    }
    static func read<T: Codable>(_ t: T.Type, _ name: String) -> T? { dir.flatMap { try? Data(contentsOf: $0.appendingPathComponent(name)) }.flatMap { try? JSONDecoder().decode(t, from: $0) } }
    @discardableResult static func write<T: Codable>(_ x: T, _ name: String) -> Bool { guard let u = dir?.appendingPathComponent(name), let d = try? JSONEncoder().encode(x) else { return false }; return (try? d.write(to: u, options: .atomic)) != nil }
    // 没有共用文件夹的时候：放进链接里，跳过去再跳回来
    static func pack<T: Codable>(_ x: T) -> String { ((try? JSONEncoder().encode(x)) ?? Data()).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
    static func unpack<T: Codable>(_ t: T.Type, _ s: String) -> T? {
        var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/"); while b.count % 4 != 0 { b += "=" }
        return Data(base64Encoded: b).flatMap { try? JSONDecoder().decode(t, from: $0) }
    }
}
