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
    var id: String { key }
}

struct TiersVM: Codable, Hashable, Sendable {
    var tiers: [TierVM]
    var same: TierVM?
    var protein: Double
    var kcal: Double
    var can: Double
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
