import SwiftUI
import UserNotifications

// 4.5.2：饭点提醒。按自己设的三餐时间，每天到点轻轻提醒一下；发生活费那天早上也提醒一次。
// 点提醒打开 App：直接看「此刻」场景页（从底栏玻璃浮窗里长出来）。

@MainActor
enum Reminders {
    private static var last: PrefsVM?
    private static var lastPersona = ""

    /// 设置变了才重排提醒（每次刷新都会调，没变就什么都不做）
    static func sync(_ p: PrefsVM) {
        // 5.6 选了饭票人格、按类型推送时，三餐提醒交给 PushPlan（按类型推几条、什么时候推）
        let persona = Persona.type != nil && Persona.pushOn ? Persona.code : ""
        guard p != last || persona != lastPersona else { return }
        last = p
        lastPersona = persona
        let c = UNUserNotificationCenter.current()
        let ids = ["fp.b", "fp.l", "fp.d", "fp.pay", "fp.stock"]
        c.removePendingNotificationRequests(withIdentifiers: ids)
        guard p.remind else { return }
        let items: [(String, Double, String, String)] = [
            ("fp.b", p.times.b, L.remindB, L.remindBSub),
            ("fp.l", p.times.l, L.remindL, L.remindLSub),
            ("fp.d", p.times.d, L.remindD, L.remindDSub),
        ]
        for (id, h, title, body) in items where persona.isEmpty {
            var dc = DateComponents()
            dc.hour = Int(h)
            dc.minute = Int((h - Double(Int(h))) * 60 + 0.5)
            add(c, id, title, body, UNCalendarNotificationTrigger(dateMatching: dc, repeats: true))
        }
        // 周日晚上看一眼柜子：这周要补什么
        var w = DateComponents()
        w.weekday = 1
        w.hour = 19
        w.minute = 30
        add(c, "fp.stock", L.remindStock, L.remindStockSub, UNCalendarNotificationTrigger(dateMatching: w, repeats: true))
        if p.month > 0 {
            var dc = DateComponents()
            dc.day = p.payday
            dc.hour = 9
            add(c, "fp.pay", L.remindPay, L.remindPaySub, UNCalendarNotificationTrigger(dateMatching: dc, repeats: true))
        }
    }

    private static func add(_ c: UNUserNotificationCenter, _ id: String, _ title: String, _ body: String, _ t: UNNotificationTrigger) {
        let n = UNMutableNotificationContent()
        n.title = title
        n.body = body
        n.sound = .default
        n.threadIdentifier = "fanpiao"
        c.add(UNNotificationRequest(identifier: id, content: n, trigger: t))
    }

    /// 打开提醒：先问系统要权限；没给就告诉用户去哪开
    static func ask() async -> Bool {
        let c = UNUserNotificationCenter.current()
        let s = await c.notificationSettings()
        if s.authorizationStatus == .authorized || s.authorizationStatus == .provisional { return true }
        if s.authorizationStatus == .denied { return false }
        return (try? await c.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }
}

/// 点了提醒：打开「此刻」；App 开着时提醒也照样弹横幅
final class NotifDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotifDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        PushPlan.opened(response.notification.request.identifier)
        await MainActor.run {
            if UIMode.legacy { UIState.current?.gateShow() } else { UIState.current?.tab = 0 }
        }
    }
}
