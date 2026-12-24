import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// 真的锁住 App（要有「屏幕使用时间」权限，也就是付费开发者账号签名；没有权限时这里什么都不做）。
/// 主 App、锁定页的按钮、到点叫醒的扩展共用。
///
/// 什么时候锁：你打开了「锁住刷的 App」而且过了头 3 天；或者正在专注、见面。
/// 什么时候放：还是进去 / 我来做事的那几分钟，安心刷的那一段。
enum Locker {
  private static let store = ManagedSettingsStore()
  private static let center = DeviceActivityCenter()

  struct Conf: Codable {
    var sel: FamilyActivitySelection?
    var on = false
    /// 头 3 天、安心刷的时候：先不锁
    var watching = true
    var calmS: Double = 0, calmE: Double = 0
    /// 放行到什么时候
    var until: Double = 0
    /// 专注、见面到什么时候
    var focus: Double = 0
  }
  static var conf: Conf {
    get { Bridge.read("lock.json", Conf.self) ?? Conf() }
    set { Bridge.write("lock.json", newValue) }
  }

  static var allowed: Bool { AuthorizationCenter.shared.authorizationStatus == .approved }
  static func count(_ s: FamilyActivitySelection?) -> Int { s.map { $0.applicationTokens.count + $0.categoryTokens.count + $0.webDomainTokens.count } ?? 0 }

  static func shouldLock(_ c: Conf, _ now: Double) -> Bool {
    if c.focus > now { return true }
    if now < c.until || (now >= c.calmS && now < c.calmE) { return false }
    return c.on && !c.watching
  }

  static func apply() {
    let c = conf
    guard shouldLock(c, Date().timeIntervalSince1970 + 3), let s = c.sel else { clear(); return }
    store.shield.applications = s.applicationTokens.isEmpty ? nil : s.applicationTokens
    store.shield.applicationCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
    store.shield.webDomains = s.webDomainTokens.isEmpty ? nil : s.webDomainTokens
    store.shield.webDomainCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
  }

  private static func clear() {
    store.shield.applications = nil
    store.shield.applicationCategories = nil
    store.shield.webDomains = nil
    store.shield.webDomainCategories = nil
  }

  static func adult(_ on: Bool) { store.webContent.blockedByFilter = on ? .auto([], except: []) : nil }

  /// 改设置，改完马上照新的来
  static func change(_ f: (inout Conf) -> Void) {
    var c = conf
    f(&c)
    conf = c
    apply()
  }

  /// 放行几分钟，到点自己锁回去
  static func pass(_ minutes: Int) {
    guard allowed, conf.on, conf.focus < Date().timeIntervalSince1970 else { return }
    change { $0.until = Date().timeIntervalSince1970 + Double(minutes * 60) }
    wake("benwo.pass", minutes)
  }

  /// 专注、见面：马上锁，到点自己解开。0 = 提前结束
  static func focus(_ minutes: Int) {
    guard allowed else { return }
    change { $0.focus = minutes == 0 ? 0 : Date().timeIntervalSince1970 + Double(minutes * 60) }
    if minutes == 0 { center.stopMonitoring([DeviceActivityName("benwo.focus")]) } else { wake("benwo.focus", minutes) }
  }

  /// 安心刷：开始时解开，结束时锁上
  static func calm(_ s: Double, _ e: Double) {
    guard allowed else { return }
    change { $0.calmS = s; $0.calmE = e }
    let n = DeviceActivityName("benwo.calm")
    center.stopMonitoring([n])
    if e > s { try? center.startMonitoring(n, during: DeviceActivitySchedule(intervalStart: parts(Date(timeIntervalSince1970: s)), intervalEnd: parts(Date(timeIntervalSince1970: e)), repeats: false)) }
  }

  private static func parts(_ d: Date) -> DateComponents { Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: d) }

  /// 请系统在几分钟后叫醒扩展。苹果规定一段最短 15 分钟，短的就用「快结束了」的提前提醒来卡
  private static func wake(_ name: String, _ minutes: Int) {
    let n = DeviceActivityName(name), now = Date(), total = max(16, minutes + 1)
    center.stopMonitoring([n])
    try? center.startMonitoring(n, during: DeviceActivitySchedule(intervalStart: parts(now), intervalEnd: parts(now.addingTimeInterval(Double(total * 60))), repeats: false,
                                                                  warningTime: DateComponents(minute: total - minutes)))
  }

  /// 锁定页上点「还是进去」这样的事，记在这里，等本我打开时收走
  static func tap(_ h: Happen) {
    var l = Bridge.read("taps.json", [Happen].self) ?? []
    l.append(h)
    Bridge.write("taps.json", Array(l.suffix(100)))
  }
}
