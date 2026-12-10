import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// 负责真正"锁住"应用：每种模式用一个独立的 ManagedSettingsStore
enum Enforcer {
    static func store(_ k: ModeKind) -> ManagedSettingsStore {
        ManagedSettingsStore(named: ManagedSettingsStore.Name(rawValue: k.rawValue))
    }

    static func selection(_ c: ModeConfig) -> FamilyActivitySelection {
        guard let d = c.selectionData,
              let s = try? JSONDecoder().decode(FamilyActivitySelection.self, from: d)
        else { return FamilyActivitySelection() }
        return s
    }

    static func apply(_ c: ModeConfig) {
        let s = store(c.kind)
        s.clearAllSettings()
        let sel = selection(c)

        switch c.kind {
        case .sleep, .study:
            // 白名单：除了选中的应用，全部屏蔽
            s.shield.applicationCategories = .all(except: sel.applicationTokens)
            s.shield.webDomainCategories = .all(except: sel.webDomainTokens)
        case .privacy:
            // 隐藏应用：从桌面消失，也打不开
            s.application.blockedApplications = Set(sel.applicationTokens.map { Application(token: $0) })
        case .noShopping:
            s.appStore.denyInAppPurchases = true
        case .focus, .selfControl:
            s.shield.applications = sel.applicationTokens.isEmpty ? nil : sel.applicationTokens
            s.shield.applicationCategories = sel.categoryTokens.isEmpty ? nil : .specific(sel.categoryTokens, except: [])
            s.shield.webDomains = sel.webDomainTokens.isEmpty ? nil : sel.webDomainTokens
            s.shield.webDomainCategories = sel.categoryTokens.isEmpty ? nil : .specific(sel.categoryTokens, except: [])
        }

        // 防作弊
        if c.strict.denyInstall { s.application.denyAppInstallation = true }
        if c.strict.denyRemove { s.application.denyAppRemoval = true }
        if c.strict.lockTime { s.dateAndTime.requireAutomaticDateAndTime = true }
        if c.strict.lockAccounts { s.account.lockAccounts = true }
    }

    static func clear(_ k: ModeKind) {
        store(k).clearAllSettings()
    }
}

/// 负责"什么时候锁"：交给系统的 DeviceActivity 定时
enum Scheduler {
    static let center = DeviceActivityCenter()

    static func name(_ s: String) -> DeviceActivityName { DeviceActivityName(rawValue: s) }

    static func start(_ c: ModeConfig) throws {
        switch c.kind {
        case .focus, .sleep, .study:
            let n = name(c.kind.rawValue)
            center.stopMonitoring([n])
            let schedule = DeviceActivitySchedule(
                intervalStart: DateComponents(hour: c.startHour, minute: c.startMinute),
                intervalEnd: DateComponents(hour: c.endHour, minute: c.endMinute),
                repeats: true)
            try center.startMonitoring(n, during: schedule)
        case .selfControl:
            try startUsage(c)
        case .privacy, .noShopping:
            break
        }
    }

    /// 自控模式：从现在开始重新计算使用时间，用够 useMinutes 分钟就触发
    static func startUsage(_ c: ModeConfig) throws {
        let sel = Enforcer.selection(c)
        let n = name("selfControl.use")
        center.stopMonitoring([n])
        let event = DeviceActivityEvent(
            applications: sel.applicationTokens,
            categories: sel.categoryTokens,
            webDomains: sel.webDomainTokens,
            threshold: DateComponents(minute: max(1, c.useMinutes)),
            includesPastActivity: false)
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true)
        try center.startMonitoring(n, during: schedule,
                                   events: [DeviceActivityEvent.Name(rawValue: "limit"): event])
    }

    /// 一次性的时间段（休息、自控限制）。系统要求最短 15 分钟。
    @discardableResult
    static func startOneShot(_ activity: String, minutes: Int) throws -> Date {
        let now = Date()
        let end = now.addingTimeInterval(Double(max(minutes, 15)) * 60 + 30)
        let cal = Calendar.current
        let schedule = DeviceActivitySchedule(
            intervalStart: cal.dateComponents([.hour, .minute, .second], from: now),
            intervalEnd: cal.dateComponents([.hour, .minute, .second], from: end),
            repeats: false)
        let n = name(activity)
        center.stopMonitoring([n])
        try center.startMonitoring(n, during: schedule)
        return end
    }

    static func stopAll(_ k: ModeKind) {
        var names = [name(k.rawValue), name(k.rawValue + ".pause")]
        if k == .selfControl {
            names += [name("selfControl.use"), name("selfControl.rest")]
        }
        center.stopMonitoring(names)
    }
}
