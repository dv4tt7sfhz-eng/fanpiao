import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// 真的锁住 App（要有「屏幕使用时间」权限，也就是付费开发者账号签名才行；没有权限时这里什么都不做）。
/// 主 App、锁定页按钮、定时扩展共用。
enum Locker {
  private static let store = ManagedSettingsStore()
  static let activity = DeviceActivityName("benwo.pass")

  struct Conf: Codable { var sel: FamilyActivitySelection?; var on = false; var until: Double = 0 }
  static var conf: Conf {
    get { Bridge.read("lock.json", Conf.self) ?? Conf() }
    set { Bridge.write("lock.json", newValue) }
  }

  static var allowed: Bool { AuthorizationCenter.shared.authorizationStatus == .approved }

  static func apply() {
    let c = conf
    guard c.on, let s = c.sel, Date().timeIntervalSince1970 >= c.until else { clear(); return }
    store.shield.applications = s.applicationTokens.isEmpty ? nil : s.applicationTokens
    store.shield.applicationCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
    store.shield.webDomains = s.webDomainTokens.isEmpty ? nil : s.webDomainTokens
  }

  static func clear() {
    store.shield.applications = nil
    store.shield.applicationCategories = nil
    store.shield.webDomains = nil
  }

  static func adult(_ on: Bool) { store.webContent.blockedByFilter = on ? .auto([], except: []) : nil }

  /// 放行几分钟，到点自己锁回去。系统的定时最短 15 分钟，所以定 15 分钟以上、用「快结束」的提醒来卡准时间
  static func pass(_ minutes: Int) {
    guard allowed, conf.on else { return }
    let now = Date()
    conf.until = now.timeIntervalSince1970 + Double(minutes * 60)
    clear()
    let total = max(16, minutes + 1), cal = Calendar.current, u: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
    let c = DeviceActivityCenter()
    c.stopMonitoring([activity])
    try? c.startMonitoring(activity, during: DeviceActivitySchedule(
      intervalStart: cal.dateComponents(u, from: now), intervalEnd: cal.dateComponents(u, from: now.addingTimeInterval(Double(total * 60))),
      repeats: false, warningTime: DateComponents(minute: total - minutes)))
  }

  static func relock() { var c = conf; if c.until > 0 && Date().timeIntervalSince1970 >= c.until - 5 { c.until = 0; conf = c; apply() } }
}
