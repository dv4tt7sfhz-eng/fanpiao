import Foundation

// 引擎回来的数据。数字一律用 Double，JS 里没有整数和小数之分。

struct Totals: Codable, Hashable, Sendable {
    var kcal: Double = 0, p: Double = 0, f: Double = 0, cb: Double = 0
    var cost: Double = 0, na: Double = 0, fb: Double = 0, veg: Double = 0
    /// 铁（毫克），4.4 起才有
    var fe: Double? = 0
}

struct Targets: Codable, Hashable, Sendable {
    var kcal: Double, protein: Double, fat: Double, carb: Double
    var naMax: Double, fbMin: Double
    var goal: String
    var kind: String?
    /// 女生模式：经前一周多给的弹性（这范围内不算超标），和黄体期加了多少
    var flex: Double?
    var plus: Double?
}

/// 女生模式（经期数据只在这台手机上）
struct HerVM: Codable, Hashable, Sendable {
    struct Cycle: Codable, Hashable, Sendable, Identifiable { var s: String; var e: String; var days: Double; var id: String { s } }
    struct Sym: Codable, Hashable, Sendable { var pain: Double?; var mood: Double?; var swell: Double? }
    var on: Bool
    var nonum: Bool
    var pill: Bool
    var logged: Bool
    var len: Double
    var pLen: Double
    var day: Double
    var phase: String
    var next: String
    var until: Double
    var irregular: Bool
    var doctor: String
    var inPeriod: Bool
    var open: Bool
    var late: Double
    var start: String
    var cycles: [Cycle]
    var sym: Sym?
    var ironT: Double
    // 6.10 钙（毫克）、和上个周期同一天比的体重、嘴馋暂停用了几次
    struct WCmp: Codable, Hashable, Sendable { var now: Double; var then: Double; var diff: Double; var thenD: String; var day: Double }
    var ca: Double?
    var caPlan: Double?
    var caT: Double?
    var wcmp: WCmp?
    var crave: Double?
    var craveAll: Double?
}

struct MealItem: Codable, Hashable, Identifiable, Sendable {
    /// 柜子里还剩几份（没放进柜子就是 nil）
    var left: Double?
    var i: Int
    var id: String
    var n: String
    var u: String
    var qty: Double
    var qtyText: String
    var kcal: Double
    var p: Double
    var cost: Double
    var done: Bool
    /// 4.6 皮肤：2 = 容易长痘，-1 = 抗炎、对皮肤友好
    var sk: Int?
    /// 6.9 这一样记过实际花了多少（钱按实际的算）
    var actual: Bool?
    /// 6.33 AI 排的：食堂没有就换哪样；饭票为了凑够蛋白补的；食堂里的真菜（能点「食堂没有」）
    var alt: String?
    var add: Bool?
    var dish: Bool?
    var rowID: String { "\(id)#\(i)" }
}

struct Meal: Codable, Hashable, Identifiable, Sendable {
    var slot: String
    var name: String
    var mode: String
    var skip: Bool
    var items: [MealItem]
    var sum: Totals
    /// 6.33 AI 写的菜名、为什么这样配
    var title: String?
    var why: String?
    var id: String { slot }
}

struct Level: Codable, Hashable, Sendable {
    var xp: Double, lv: Double, cur: Double, need: Double
    var name: String, next: String
    var tier: Double
}

struct ProfileVM: Codable, Hashable, Sendable {
    var sex: String?
    var age: Double?
    var height: Double?
    var weight: Double?
    var goal: String?
}

struct HomeVM: Codable, Hashable, Sendable {
    var date: String
    var T: Targets
    var planned: Totals
    var eaten: Totals
    var meals: [Meal]
    var issues: [String]
    var label: String
    var kindName: String
    var planName: String
    var planTag: String
    var goalName: String
    /// 本周（周一开始）吃了几天
    var week: Double?
    var streak: Double
    var level: Level
    var profile: ProfileVM?
    var budget: Double
    var accent: String
    var salt: Double
    var her: HerVM?
    // 4.5 场景
    var flags: DayFlags?
    var ok: Bool?
    var feast: FeastVM?
    var skipped: [String]?
    // 4.5.2 钱和饭点
    var prefs: PrefsVM?
    // 4.6 痘痘分 / 炎症分
    var skin: SkinVM?
    // 4.8 习惯记忆
    var learn: LearnVM?
    // 5.4 喝水、咖啡因、补剂、心情、习惯、手表活动
    var x: DailyVM?
    // 6.9 钱的场景：今天能花多少；auto = save（花得快自动省钱版）/ cheap（月底只排最便宜的）；周末早午饭合一顿
    var money: MoneyVM?
    var auto: String?
    var brunch: Bool?
    // 6.33 AI 排饭：这一天怎么吃、用户说了什么、怎么回的；src 是谁排的（ai / local / tier…）
    var ai: AIDayVM?
    var src: String?
}

struct AIDayVM: Codable, Hashable, Sendable {
    var tip: String
    var ask: String
    var heard: String
    var at: Double
}

struct LearnVM: Codable, Hashable, Sendable {
    var cost: [String: Double]?
    var size: [String: Int]?
    var weigh: WeighMem?
}

struct WeighMem: Codable, Hashable, Sendable {
    var yuan: Double
    var kind: String
    var rice: Int
}

struct SkinVM: Codable, Hashable, Sendable {
    var plan: SkinDay
    var eaten: SkinDay
    var swap: SkinSwap?
    var factors: [SkinFactor]
}

struct SkinDay: Codable, Hashable, Sendable {
    var acne: Double
    var infl: Double
    var top: [SkinPart]
    var good: [SkinPart]
    var level: Int
    var ilevel: Int
}

struct SkinPart: Codable, Hashable, Sendable {
    var id: String
    var n: String
    var a: Double
    var i: Double
    var why: String
}

struct SkinSwap: Codable, Hashable, Sendable {
    var from: String
    var to: String
    var save: Double
    var slot: String
}

struct SkinFactor: Codable, Hashable, Sendable {
    var n: String
    var ev: String
    var wa: Double
    var wi: Double
}

/// 我的 → 设置 → 钱和饭点
struct PrefsVM: Codable, Hashable, Sendable {
    var month: Double
    var payday: Int
    var per50: Double
    var rice: Double
    var times: MealTimes
    var remind: Bool
    /// 4.8 少长痘模式
    var skin: Bool?
}

struct MealTimes: Codable, Hashable, Sendable {
    var b: Double
    var l: Double
    var d: Double
}

extension HomeVM {
    /// 女生模式开着
    var herOn: Bool { her?.on ?? false }
    /// 无数字模式：只说「够了 / 差一点 / 多了」
    var nonum: Bool { her?.nonum ?? false }
    /// 热量吃到多少才算超标（经前一周有 100 kcal 弹性）
    var kcalCap: Double { T.kcal + (T.flex ?? 0) }
}

struct StateAndHome: Decodable, Sendable { var S: String; var v: HomeVM }
struct StateOnly: Decodable, Sendable { var S: String }

struct Food: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var n: String
    var u: String
    var c: String
    var k: Double
    var p: Double
    var f: Double
    var cb: Double
    var price: Double
    var na: Double
    var fb: Double
    var on: Bool
    var out: Bool
    var ck: Double
    var custom: Bool
    /// 4.6 皮肤：2 = 容易长痘，-1 = 抗炎
    var sk: Int?
}
struct FoodsVM: Decodable, Sendable { var cats: [String]; var foods: [Food] }

struct LibHit: Codable, Hashable, Identifiable, Sendable {
    var lid: Int
    var n: String
    var k: Double, p: Double, cb: Double, f: Double, fb: Double, na: Double
    var id: Int { lid }
}

struct ImportPreview: Decodable, Sendable {
    var rows: [[String]]
    var warns: [String]
    var note: String
    var next: String
}

struct DayRecord: Codable, Hashable, Identifiable, Sendable {
    var d: String
    var T: Targets
    var e: Totals
    /// 5.4 这一天喝了多少水、咖啡因、心情、打卡
    var x: DayMini?
    var id: String { d }
}
struct WeightRec: Codable, Hashable, Identifiable, Sendable { var d: String; var kg: Double; var id: String { d } }
struct RecordsVM: Decodable, Sendable { var days: [DayRecord]; var weights: [WeightRec]; var level: Level; var streak: Double }

struct PlanInfo: Codable, Hashable, Identifiable, Sendable { var id: String; var g: String; var n: String; var tag: String; var d: String; var simple: Bool }
struct RhythmDay: Codable, Hashable, Identifiable, Sendable { var d: String; var kind: String?; var kcal: Double; var id: String { d } }
struct PlansVM: Decodable, Sendable { var cur: String; var plans: [PlanInfo]; var rhythm: [RhythmDay] }

struct GoalOpt: Codable, Hashable, Sendable { var id: String; var n: String; var d: String }
struct ActivityOpt: Codable, Hashable, Sendable { var v: Double; var n: String; var d: String }
struct GoalsVM: Decodable, Sendable { var goals: [GoalOpt]; var activity: [ActivityOpt] }

enum Fmt {
    static func n(_ v: Double) -> String { v.isFinite ? String(Int(v.rounded())) : "—" }
    static func one(_ v: Double) -> String {
        guard v.isFinite else { return "—" }
        let r = (v * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
    }
    static func yuan(_ v: Double) -> String { String(format: "%.1f", (v * 10).rounded() / 10) }
}

/// 我的页、成就要的累计数字
struct StatsVM: Codable, Hashable, Sendable {
    var days: Double
    var full: Double
    var items: Double
    var first: String
    var last: String?
    var month: Double
    var weights: Double
    var custom: Double
    var plan: String
    var streak: Double
    var level: Level
    var w: [WeightRec]
    var week: Double?
    var monthCost: Double?
    var monthProtein: Double?
    var monthAvg: Double?
}

/// 我的柜子里的一样
struct StockItem: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var n: String
    var u: String
    var left: Double
    var price: Double
    var p: Double
    var k: Double
    var days: Double
    var low: Bool
    /// 6.9 还有几天过期、过期日期（没记是 nil / ""）
    var exp: Double?
    var expD: String?
    var soon: Bool { (exp ?? 99) <= 3 }
}

struct StockVM: Codable, Hashable, Sendable {
    var items: [StockItem]
    var proteinDays: Double
}

/// 每元蛋白排行的一样
struct ValueItem: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var n: String
    var u: String
    var price: Double
    var p: Double
    var k: Double
    var gpy: Double
    var kpy: Double
    var stocked: Bool
}

struct CopyResult: Decodable, Sendable {
    var S: String
    var v: HomeVM
    var ok: Bool
}

extension Fmt {
    /// 千位加逗号：2390 → 2,390
    static func k(_ v: Double) -> String {
        guard v.isFinite else { return "—" }
        let n = Int(v.rounded())
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US")
        return f.string(from: NSNumber(value: n)) ?? String(n)
    }
}

// ---------- 4.3 拍照识别 ----------

/// AI 认出来的一样（字段和网页版 sanitizeSnap 一样，价格换成了 price）
struct SnapItem: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var n: String
    var u: String
    var qty: Double
    var k: Double
    var p: Double
    var f: Double
    var cb: Double
    var na: Double
    var fb: Double
    var c: String
    var r: String
    var ck: Double
    var s: String
    var out: Bool
    var label: Bool?
    var pkg: Bool?
    var pack: Bool?
    var sure: Double
    var match: String?
    var price: Double

    enum CodingKeys: String, CodingKey { case n, u, qty, k, p, f, cb, na, fb, c, r, ck, s, out, label, pkg, pack, sure, match, price }
}

struct SnapResult: Codable, Sendable {
    var items: [SnapItem]
    var note: String
    var ok: Bool?
    var warn: [String]?
}

struct AIProvider: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var n: String
    var base: String
    var model: String
    var vmodel: String
    var site: String
}

struct AIEndpoint: Codable, Hashable, Sendable {
    var base: String
    var key: String
    var model: String
}

struct AIInfo: Codable, Sendable {
    var providers: [AIProvider]
    var provider: String
    var base: String
    var model: String
    var key: String
    var vmodel: String
    var vision: AIEndpoint
    var text: AIEndpoint
}

// ---------- 5.4 每天的小事 ----------

struct DailyVM: Codable, Hashable, Sendable {
    var water: WaterVM
    var caf: CafVM
    var supp: SuppVM
    var mood: MoodVM?
    var habits: [HabitVM]
    var act: ActVM
}
struct WaterVM: Codable, Hashable, Sendable {
    var ml: Double
    var goal: Double
    /// 目标是不是按膳食指南自动定的（没自己改过）
    var auto: Bool
    var cup: Double
    var log: [WaterLog]
}
struct WaterLog: Codable, Hashable, Sendable { var t: String; var ml: Double }
struct CafVM: Codable, Hashable, Sendable {
    var mg: Double
    var max: Double
    /// 几点睡（"23:30"）
    var sleep: String
    /// 最好几点前喝完（睡前 8 小时）
    var cut: String
    /// 睡觉时体内大约还剩多少毫克
    var atBed: Double
    /// 有没有在 cut 之后喝的
    var late: Bool
    var log: [CafLog]
}
struct CafLog: Codable, Hashable, Sendable { var t: String; var mg: Double; var n: String }
struct SuppVM: Codable, Hashable, Sendable {
    /// 今天喝了几勺蛋白粉
    var whey: Double
    /// 一勺多少蛋白
    var wheyP: Double
    var wheyU: String
    var items: [SuppItem]
}
struct SuppItem: Codable, Hashable, Identifiable, Sendable { var id: String; var n: String; var protein: Bool; var done: Bool }
struct MoodVM: Codable, Hashable, Sendable { var v: Int; var n: String; var tags: [String] }
struct HabitVM: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var n: String
    /// water / protein：自动打勾；空的是自己点
    var auto: String
    var done: Bool
    var streak: Double
}
struct ActVM: Codable, Hashable, Sendable {
    /// 今天手表上的活动千卡（Apple 健康），nil = 没用
    var kcal: Double?
    var src: String
    /// 6.37 上杠告诉的：今天练什么；目标因此多（少）了多少千卡
    var train: GymVM?
    var delta: Double?
}
struct GymVM: Codable, Hashable, Sendable { var n: String; var done: Bool; var kcal: Double; var min: Double; var usual: Double? }
struct DayMini: Codable, Hashable, Sendable {
    var w: Double
    var wg: Double
    var c: Double
    var m: Int
    var h: Int
    var hn: Int
}
