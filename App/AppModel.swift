import Foundation
import SwiftUI
import FamilyControls
import WidgetKit

@MainActor
final class AppModel: ObservableObject {
    @Published var configs: [ModeKind: ModeConfig] = [:]
    @Published var authorized = false
    @Published var message: String?
    @Published var now = Date()

    private var timer: Timer?

    init() {
        _ = SharedStore.firstLaunch
        reload()
        authorized = AuthorizationCenter.shared.authorizationStatus == .approved
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.now = Date() }
        }
    }

    func reload() {
        for k in ModeKind.allCases { configs[k] = SharedStore.load(k) }
        now = Date()
    }

    func config(_ k: ModeKind) -> ModeConfig { configs[k] ?? .defaults(for: k) }

    func requestAuth() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            authorized = true
        } catch {
            authorized = false
            message = "没有拿到「屏幕使用时间」权限，应用锁不住。请在设置页重新授权。"
        }
    }

    private func save(_ c: ModeConfig) {
        configs[c.kind] = c
        SharedStore.save(c)
        WidgetCenter.shared.reloadAllTimelines()
        now = Date()
    }

    /// 修改设置（如果模式已开启，立刻按新设置重新生效）
    func edit(_ c: ModeConfig) {
        save(c)
        if c.enabled { activate(c, showErrors: false) }
    }

    func saveSelection(_ sel: FamilyActivitySelection, for k: ModeKind) {
        var c = config(k)
        c.selectionData = try? JSONEncoder().encode(sel)
        c.appCount = sel.applicationTokens.count + sel.categoryTokens.count + sel.webDomainTokens.count
        edit(c)
    }

    func start(_ k: ModeKind) {
        var c = config(k)
        if !authorized {
            message = "请先在设置页允许「屏幕使用时间」权限。"
            return
        }
        if k.usesSchedule && c.startMin == c.endMin {
            message = "开始时间和结束时间不能一样。"
            return
        }
        if k.requiresSelection && c.appCount == 0 {
            message = "请先选择要\(k == .privacy ? "隐藏" : "限制")的应用。"
            return
        }
        c.enabled = true
        save(c)
        activate(c, showErrors: true)
    }

    private func activate(_ c: ModeConfig, showErrors: Bool) {
        do {
            try Scheduler.start(c)
            switch c.kind {
            case .focus, .sleep, .study:
                if c.inSchedule() && !(SharedStore.pausedUntil(c.kind).map { $0 > Date() } ?? false) {
                    Enforcer.apply(c)
                } else if !c.inSchedule() {
                    Enforcer.clear(c.kind)
                }
            case .selfControl:
                if let r = SharedStore.restingUntil, r > Date() {
                    Enforcer.apply(c)
                } else {
                    Enforcer.clear(c.kind)
                }
            case .privacy, .noShopping:
                Enforcer.apply(c)
            }
        } catch {
            if showErrors { message = "开启失败：\(error.localizedDescription)" }
        }
    }

    func stop(_ k: ModeKind) {
        Scheduler.stopAll(k)
        Enforcer.clear(k)
        SharedStore.setPausedUntil(nil, k)
        if k == .selfControl { SharedStore.restingUntil = nil }
        var c = config(k)
        c.enabled = false
        save(c)
    }

    func pause(_ k: ModeKind) {
        do {
            let end = try Scheduler.startOneShot("\(k.rawValue).pause", minutes: 15)
            Enforcer.clear(k)
            SharedStore.setPausedUntil(end, k)
            now = Date()
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            message = "休息失败：\(error.localizedDescription)"
        }
    }

    func clearMode(_ k: ModeKind) {
        stop(k)
        save(.defaults(for: k))
    }
}
