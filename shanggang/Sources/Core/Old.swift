import Foundation

// 1.2、1.3 记过的吃喝。吃喝现在都在「饭票」里记，这里只留着让老数据、老备份读得出来，不再显示。
struct Food: Codable, Hashable, Identifiable {
    var id: String, name: String, cat: String, unit: String
    var grams: Double
    var k: Double, p: Double, c: Double, f: Double
    var na: Double = 0, ml: Double = 0, caf: Double = 0
}
enum Meal: String, Codable, CaseIterable, Hashable { case morning = "早饭", noon = "午饭", night = "晚饭", snack = "加餐" }
struct Intake: Codable, Hashable, Identifiable {
    var id = UUID()
    var at: Date
    var meal: Meal
    var name: String
    var amount: String
    var k = 0.0, p = 0.0, c = 0.0, f = 0.0
    var ml = 0.0, caf = 0.0
    var food: String?
    var n: Double?
    var supp: String?
    var photo: String?
}
struct Supp: Codable, Hashable, Identifiable { var id: String, name: String, dose: String; var k = 0.0, p = 0.0, c = 0.0, f = 0.0, caf = 0.0 }
struct Combo: Codable, Hashable, Identifiable { var id: String, name: String, items: [Intake] }
struct BodyInfo: Codable, Hashable { var male = true; var cm = 172.0; var kg = 65.0; var age = 20; var move = 1; var aim = 0 }
struct Goals: Codable, Hashable { var k: Double?; var p = 0.0, c = 0.0, f = 0.0; var ml = 1800.0; var caf = 400.0; var sleep = 23 * 60 + 30; var cup = 250.0 }
