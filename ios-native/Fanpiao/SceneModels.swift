import Foundation

// 4.5 场景页要的数据（引擎 core/scene.js 算好给过来）

struct MoneyVM: Codable, Hashable, Sendable {
    var month: Double
    var payday: Double
    var start: String
    var end: String
    var total: Double
    var left: Double
    var elapsed: Double
    var spent: Double
    var can: Double
    var avg: Double
    var leftMoney: Double
    var todayCash: Double
    /// daily（没设每月饭钱）/ ok / fast（花得快）/ tight（月底钱紧）/ spare（月底有剩）
    var state: String
    var isPayday: Bool
    // 6.9
    var todayLeft: Double?
    var pace: Double?
    var perDay: Double?
    /// 按这几天的速度，钱花到哪天用完（"" = 撑得到发生活费）
    var runout: String?
    var auto: String?
    var rec: String?
    var days: [DayCash]?
    var bought: Double?
}

struct DayCash: Codable, Hashable, Sendable {
    var d: String
    var cash: Double
}

/// 6.9 钱的那一页
struct MoneyPageVM: Codable, Hashable, Sendable {
    struct Learned: Codable, Hashable, Sendable, Identifiable {
        var id: String, n: String, u: String, was: Double, now: Double, times: Double, last: Double, d: String
    }
    struct Tomorrow: Codable, Hashable, Sendable {
        var d: String, cash: Double, p: Double, kcal: Double, n: Double, brunch: Bool
    }
    struct Today: Codable, Hashable, Sendable { var cash: Double, plan: Double }
    var money: MoneyVM
    var learned: [Learned]
    var low: [LowStock]
    var tomorrow: Tomorrow?
    var autoSave: Bool
    var brunch: Bool
    var today: Today
}

/// 6.9 晚上：明天已经排好的
struct TomorrowPeekVM: Codable, Hashable, Sendable {
    struct M: Codable, Hashable, Sendable, Identifiable { var slot: String, name: String, cash: Double, p: Double, items: [String]; var title: String?; var id: String { slot } }
    var d: String, cash: Double, p: Double, kcal: Double, meals: [M], brunch: Bool
    /// 6.33 AI 排的
    var ai: Bool?
    var tip: String?
}

struct DayFlags: Codable, Hashable, Sendable {
    var train: String?
    var early: Bool?
    var sick: Bool?
}

struct FeastVM: Codable, Hashable, Sendable {
    var slot: String
    var done: Bool
}

struct LowStock: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var n: String
    var left: Double
    var days: Double
    var u: String
    /// 6.9 还有几天过期（没记保质期是 nil）
    var exp: Double?
}

/// 现在是哪个场景
struct NowVM: Codable, Hashable, Sendable {
    var key: String
    var slot: String
    var upcoming: Bool
    var startH: Double
    var missing: [String]
    var money: MoneyVM
    var flags: DayFlags
    var feast: FeastVM?
    var ok: Bool
    var busy: Bool
    var away: Bool
    var gap: Double
    var sunday: Bool
    var weekCash: Double
    var weekDays: Double
    var stockLow: [LowStock]
    var sameOk: Bool
    var picked: [String: String]
    var hour: Double
    var sick: Bool
}

struct PlanLine: Codable, Hashable, Sendable {
    var n: String
    var qtyText: String
    var u: String
    var kcal: Double
    var p: Double
    var cash: Double
    var stk: Bool
    var done: Bool
}

struct PlanMeal: Codable, Hashable, Sendable, Identifiable {
    var slot: String
    var name: String
    var items: [PlanLine]
    var kcal: Double
    var p: Double
    var cash: Double
    var id: String { slot }
}

/// 早上的一个价位（省钱版 / 刚好 / 吃好点 / 和昨天一样）
struct TierVM: Codable, Hashable, Sendable, Identifiable {
    var key: String
    var n: String
    var budget: Double
    var meals: [PlanMeal]
    var kcal: Double
    var p: Double
    var cash: Double
    var stockN: Double
    var ok: Bool
    /// 6.9 占「今天能花」的百分之几（75 / 100 / 130）
    var pct: Double?
    var id: String { key }
}

struct TiersVM: Codable, Hashable, Sendable {
    var tiers: [TierVM]
    var same: TierVM?
    var protein: Double
    var kcal: Double
    var can: Double
    // 6.9 推荐哪一档（花得快、月底钱紧时是省钱版）
    var rec: String?
    var state: String?
    var month: Double?
    var left: Double?
}

/// 饭点：这一顿的一个选择
struct OptVM: Codable, Hashable, Sendable, Identifiable {
    var key: String
    var n: String
    var sub: String
    var meal: PlanMeal
    var id: String { key }
}

struct OptsVM: Codable, Hashable, Sendable {
    var slot: String
    var mode: String
    var opts: [OptVM]
}

struct BuyItem: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var n: String
    var u: String
    var qty: Double
    var price: Double
    var cost: Double
    var gpy: Double
    var why: String
}

struct MonthPlanVM: Codable, Hashable, Sendable {
    var money: MoneyVM
    var buy: [BuyItem]
    var total: Double
    var ship: Double
    var protein: Double
}

struct StateWith<V: Decodable & Sendable>: Decodable, Sendable {
    var S: String
    var v: V
}
