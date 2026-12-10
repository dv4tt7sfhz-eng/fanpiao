import Foundation

// 六种模式
enum ModeKind: String, CaseIterable, Codable, Identifiable {
    case focus, sleep, selfControl, study, privacy, noShopping

    var id: String { rawValue }

    var title: String {
        switch self {
        case .focus: return "专注模式"
        case .sleep: return "睡眠模式"
        case .selfControl: return "自控模式"
        case .study: return "学习模式"
        case .privacy: return "隐私模式"
        case .noShopping: return "防剁手模式"
        }
    }

    var subtitle: String {
        switch self {
        case .focus: return "锁住让你分心的应用，进入沉浸专注。"
        case .sleep: return "深夜只留必要应用，好好睡觉。"
        case .selfControl: return "用一会儿就歇一会儿，自动循环。"
        case .study: return "只保留学习相关应用，电话照常可用。"
        case .privacy: return "把私密应用藏起来，别人找不到。"
        case .noShopping: return "禁止应用内购买，防止冲动消费和游戏充值。"
        }
    }

    var symbol: String {
        switch self {
        case .focus: return "scope"
        case .sleep: return "moon.zzz.fill"
        case .selfControl: return "hourglass"
        case .study: return "book.fill"
        case .privacy: return "eye.slash.fill"
        case .noShopping: return "cart.badge.minus"
        }
    }

    /// 有每天日程的模式
    var usesSchedule: Bool { self == .focus || self == .sleep || self == .study }
    /// 白名单模式：只放行选中的应用
    var isAllowList: Bool { self == .sleep || self == .study }
    /// 需要选应用
    var needsApps: Bool { self != .noShopping }
    /// 开启前必须至少选一个应用
    var requiresSelection: Bool { self == .focus || self == .selfControl || self == .privacy }

    var appSectionTitle: String {
        if isAllowList { return "允许应用" }
        if self == .privacy { return "隐藏应用" }
        return "限制应用"
    }

    var colorHex: (UInt32, UInt32) {
        switch self {
        case .focus: return (0x5AC8FA, 0x2F80ED)
        case .sleep: return (0x5C6BC0, 0x1A237E)
        case .selfControl: return (0xC084FC, 0x7C3AED)
        case .study: return (0xFF9A5A, 0xF4511E)
        case .privacy: return (0x6CC070, 0x2E7D32)
        case .noShopping: return (0xFFE07A, 0xFFB300)
        }
    }

    var darkText: Bool { self == .noShopping }
}

// 严格模式 + 防作弊
struct StrictOptions: Codable, Equatable {
    var noPause = false
    var noEdit = false
    var noStop = false
    var noClear = false
    var denyInstall = false
    var denyRemove = false
    var lockTime = false
    var lockAccounts = false
}

struct ModeConfig: Codable, Equatable {
    var kind: ModeKind
    var enabled = false
    var selectionData: Data? = nil
    var appCount = 0
    var startHour = 8
    var startMinute = 0
    var endHour = 22
    var endMinute = 0
    var useMinutes = 15
    var restMinutes = 15
    var strict = StrictOptions()

    static func defaults(for kind: ModeKind) -> ModeConfig {
        var c = ModeConfig(kind: kind)
        switch kind {
        case .sleep: c.startHour = 23; c.endHour = 7
        case .study: c.startHour = 8; c.endHour = 17
        default: break
        }
        return c
    }

    var startMin: Int { startHour * 60 + startMinute }
    var endMin: Int { endHour * 60 + endMinute }

    private func nowMin(_ d: Date) -> Int {
        let cal = Calendar.current
        return cal.component(.hour, from: d) * 60 + cal.component(.minute, from: d)
    }

    func inSchedule(_ d: Date = Date()) -> Bool {
        let m = nowMin(d)
        if startMin <= endMin { return m >= startMin && m < endMin }
        return m >= startMin || m < endMin   // 跨午夜，例如 23:00–07:00
    }

    func minutesToStart(_ d: Date = Date()) -> Int {
        let v = (startMin - nowMin(d) + 1440) % 1440
        return v == 0 ? 1440 : v
    }

    func minutesToEnd(_ d: Date = Date()) -> Int {
        let v = (endMin - nowMin(d) + 1440) % 1440
        return v == 0 ? 1440 : v
    }

    var scheduleText: String {
        String(format: "每天 %02d:%02d–%02d:%02d", startHour, startMinute, endHour, endMinute)
    }

    func status(_ now: Date = Date()) -> ModeStatus {
        guard enabled else { return .off }
        if let p = SharedStore.pausedUntil(kind), p > now { return .paused(p) }
        switch kind {
        case .focus, .sleep, .study:
            return inSchedule(now) ? .active(minutesToEnd(now)) : .waiting(minutesToStart(now))
        case .selfControl:
            if let r = SharedStore.restingUntil, r > now { return .resting(r) }
            return .counting
        case .privacy, .noShopping:
            return .active(nil)
        }
    }

    /// 正在生效（严格模式在这时起作用）
    func inEffect(_ now: Date = Date()) -> Bool {
        switch status(now) {
        case .off, .waiting: return false
        default: return true
        }
    }
}

enum ModeStatus {
    case off
    case waiting(Int)
    case active(Int?)
    case paused(Date)
    case resting(Date)
    case counting

    var text: String {
        switch self {
        case .off: return "未开启"
        case .waiting(let m): return "\(formatMinutes(m))后开始"
        case .active(let m):
            if let m { return "生效中，剩余\(formatMinutes(m))" }
            return "已开启"
        case .paused(let d): return "休息中，\(formatClock(d)) 恢复"
        case .resting(let d): return "限制中，\(formatClock(d)) 解除"
        case .counting: return "计时中"
        }
    }

    var isOn: Bool {
        if case .off = self { return false }
        return true
    }
}

func formatMinutes(_ m: Int) -> String {
    if m >= 60 {
        let h = m / 60, r = m % 60
        return r == 0 ? "\(h)小时" : "\(h)小时\(r)分"
    }
    return "\(m)分钟"
}

func formatClock(_ d: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    return f.string(from: d)
}

// App、扩展、小组件共用的数据（存在 App Group 里）
enum SharedStore {
    static let groupID: String =
        (Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String) ?? ""

    static var defaults: UserDefaults {
        UserDefaults(suiteName: groupID) ?? .standard
    }

    static func load(_ k: ModeKind) -> ModeConfig {
        guard let d = defaults.data(forKey: "mode.\(k.rawValue)"),
              let c = try? JSONDecoder().decode(ModeConfig.self, from: d)
        else { return .defaults(for: k) }
        return c
    }

    static func save(_ c: ModeConfig) {
        if let d = try? JSONEncoder().encode(c) {
            defaults.set(d, forKey: "mode.\(c.kind.rawValue)")
        }
    }

    static func pausedUntil(_ k: ModeKind) -> Date? {
        defaults.object(forKey: "pause.\(k.rawValue)") as? Date
    }

    static func setPausedUntil(_ d: Date?, _ k: ModeKind) {
        defaults.set(d, forKey: "pause.\(k.rawValue)")
    }

    static var restingUntil: Date? {
        get { defaults.object(forKey: "selfControl.restUntil") as? Date }
        set { defaults.set(newValue, forKey: "selfControl.restUntil") }
    }

    static var firstLaunch: Date {
        if let d = defaults.object(forKey: "firstLaunch") as? Date { return d }
        let now = Date()
        defaults.set(now, forKey: "firstLaunch")
        return now
    }
}
