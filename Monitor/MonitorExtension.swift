import Foundation
import DeviceActivity
import ManagedSettings

/// 系统在到点时叫醒这个扩展，App 没打开也会执行
class MonitorExtension: DeviceActivityMonitor {

    private func parse(_ a: DeviceActivityName) -> (ModeKind?, String) {
        let parts = a.rawValue.split(separator: ".", maxSplits: 1).map(String.init)
        let kind = parts.first.flatMap { ModeKind(rawValue: $0) }
        return (kind, parts.count > 1 ? parts[1] : "")
    }

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        let (k, suffix) = parse(activity)
        guard let k else { return }
        let c = SharedStore.load(k)
        guard c.enabled else { return }

        switch suffix {
        case "pause":
            Enforcer.clear(k)
        case "use":
            if let r = SharedStore.restingUntil, r > Date() { return }
            SharedStore.restingUntil = nil
            Enforcer.clear(k)
        case "rest":
            break
        default:
            SharedStore.setPausedUntil(nil, k)
            Enforcer.apply(c)
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        let (k, suffix) = parse(activity)
        guard let k else { return }
        let c = SharedStore.load(k)

        switch suffix {
        case "pause":
            SharedStore.setPausedUntil(nil, k)
            if c.enabled && c.inSchedule() { Enforcer.apply(c) }
        case "rest":
            SharedStore.restingUntil = nil
            Enforcer.clear(k)
            if c.enabled { try? Scheduler.startUsage(c) }
        case "use":
            if let r = SharedStore.restingUntil, r > Date() { return }
            Enforcer.clear(k)
        default:
            Enforcer.clear(k)
        }
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name,
                                         activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        let (k, suffix) = parse(activity)
        guard k == .selfControl, suffix == "use" else { return }
        let c = SharedStore.load(.selfControl)
        guard c.enabled else { return }
        Enforcer.apply(c)
        if let end = try? Scheduler.startOneShot("selfControl.rest", minutes: c.restMinutes) {
            SharedStore.restingUntil = end
        }
    }
}
