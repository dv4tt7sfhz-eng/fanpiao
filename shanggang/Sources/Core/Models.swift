import Foundation

// 上杠：数据长什么样。这个文件夹里不碰界面，可以单独测。

enum Part: String, Codable, CaseIterable, Hashable { case leg = "腿", chest = "胸", back = "背", shoulder = "肩", arm = "手臂", core = "腹" }
enum Muscle: String, Codable, CaseIterable, Hashable { case shoulder = "肩", back = "背", arm = "手臂", glute = "臀", leg = "腿", chest = "胸", core = "腹" }
enum Gear: String, Codable, Hashable, CaseIterable {
    case barbell, dumbbell, machine, body
    var name: String { switch self { case .barbell: "杠铃"; case .dumbbell: "哑铃"; case .machine: "器械"; case .body: "自重" } }
}
enum Joint: String, Codable, CaseIterable, Hashable { case knee = "膝盖", waist = "腰", shoulder = "肩" }

struct Exercise: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var part: Part
    var what: String
    var main: [Muscle]
    var also: [Muscle] = []
    var gear: Gear
    var seconds = false        // 按秒算（平板支撑）
    var perSide = false        // 左右分开做
    var photo: String
    var start: Double          // 第一次练的重量
    var step: Double           // 一次加多少
    var stress: [Joint] = []   // 会用力压到哪里
    var how: [String] = []
    var custom = false
}

struct PlanItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var ex: String
    var sets: Int
    var reps: Int
    var rest: Int
}

struct Template: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var look: String           // legs / push / pull：用哪张照片
    var items: [PlanItem]
}

struct SetLog: Codable, Identifiable, Hashable {
    var id = UUID()
    var kg: Double
    var reps: Int
    var at: Date
}

struct ExLog: Codable, Identifiable, Hashable {
    var id = UUID()
    var ex: String
    var sets: Int              // 打算做几组
    var reps: Int              // 打算做几次
    var rest: Int
    var kg: Double             // 现在选的重量
    var doing: Int             // 现在选的次数
    var done: [SetLog] = []
    var top: Double { done.map(\.kg).max() ?? 0 }
    var topReps: Int { done.map(\.reps).max() ?? 0 }
    var full: Bool { done.count >= sets }
}

struct RunLog: Codable, Hashable { var km: Double; var minutes: Double }

struct Session: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var look: String
    var template: String?
    var start: Date
    var end: Date
    var items: [ExLog] = []
    var run: RunLog?
    var records: [String] = [] // 破了纪录的动作
    var minutes: Int { max(1, Int((end.timeIntervalSince(start) / 60).rounded())) }
    var setCount: Int { items.reduce(0) { $0 + $1.done.count } }
}

struct Active: Codable, Hashable {
    var session: Session
    var index = 0
    var restUntil: Date?
    var restTotal: Double = 90
    var restAfter = 0          // 刚做完第几组
}

struct Settings: Codable, Hashable {
    var bar: Double = 20
    var sound = true
    var buzz = true
    var opening = true
    var aiName = ""
    var aiBase = ""
    var aiModel = ""
}

struct AppData: Codable {
    var version = 1
    var entered = false
    var templates: [Template] = Catalog.templates
    var week: [String?] = Catalog.week
    var avoid: Joint?
    var next: [String: Double] = [:]
    var fails: [String: Int] = [:]
    var note: [String: String] = [:]
    var sessions: [Session] = []
    var active: Active?
    var custom: [Exercise] = []
    var settings = Settings()
}
