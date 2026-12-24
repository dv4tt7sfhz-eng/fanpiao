import Foundation

// 手机给手表的
struct WristData: Codable, Equatable {
    struct Lift: Codable, Equatable, Identifiable { var id: String, name: String; var sets: Int, reps: Int; var kg: Double; var done: Int; var seconds = false; var warm: String?; var full: Bool { done >= sets } }
    var snap = Snap()
    var lifts: [Lift] = []
    var train = false              // 正在练
    var index = 0
    var until: Date?
    var total = 90.0
}
// 手表给手机的
struct WristNews: Codable, Equatable { var kind: String; var at = Date(); var id: String?; var text: String?; var a = 0.0; var b = 0.0; var hr: Double? }
