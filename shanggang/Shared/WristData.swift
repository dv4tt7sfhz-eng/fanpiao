import Foundation

// 手机给手表的
struct WristData: Codable, Equatable {
    struct Lift: Codable, Equatable, Identifiable {
        var id: String, name: String; var sets: Int, reps: Int; var kg: Double; var done: Int; var seconds = false; var warm: String?
        var way: String?               // 怎么数：whole、sides、steps、arm、no
        var rest: Int?                 // 歇几秒
        var heat: [[Double]]?          // 还没做的热身：公斤、次数
        var mul: Double?, add: Int?    // 你改过以后记住的
        var full: Bool { done >= sets }
        func fixed(_ n: Int) -> Int { max(1, Int((Double(n) * (mul ?? 1)).rounded()) + (add ?? 0)) }
    }
    var snap = Snap()
    var lifts: [Lift] = []
    var train = false              // 正在练
    var index = 0
    var until: Date?
    var total = 90.0
    var hand: Bool?                // 自动数次数，nil 当成开
    var limit: Double?             // 你慢到什么程度就快做不动了，学会了才有
    var eyes: Bool?                // 手机正开着训练页：一边数一边告诉它
    var know: Bool?                // 自己认动作，nil 当成开
    var loose: Bool?               // 随便练
    var shelf: [Lift]?             // 随便练的时候能认的动作，带着你上次的重量
}
// 手表给手机的
struct WristNews: Codable, Equatable {
    var kind: String; var at = Date(); var id: String?; var text: String?; var a = 0.0; var b = 0.0; var hr: Double?
    var raw: Int?; var each: [Double]?; var line: [Float]?; var tops: [Int]?
    var saw: String?
    var sides: [Int]?              // 左右各几次
}
// 正在数：只在手机开着的时候说，丢了也没关系
struct WristLive: Codable, Equatable { var id: String; var n: Int; var line: [Float]; var side = 0 }
