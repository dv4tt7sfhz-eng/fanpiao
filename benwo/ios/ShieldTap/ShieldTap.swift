import ManagedSettings
import UserNotifications

/// 锁定页上的两个按钮。苹果不让它直接打开本我，所以「走新路」会发一条通知，点通知就到换路页。
class ShieldTap: ShieldActionDelegate {
  private func tap(_ a: ShieldAction, _ done: @escaping (ShieldActionResponse) -> Void) {
    var side = Bridge.read("app.json", AppSide.self) ?? AppSide()
    let now = Roads.nowMs(), c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    let sg = Roads.Sig(minute: c.hour! * 60 + c.minute!, sleep: side.sleep, wake: side.wake, pending: side.pending(Date()))
    let g = Roads.recognise(side.state, sg, now)
    if a == .secondaryButtonPressed {
      side.allowUntil = now + Int64(Roads.passMin) * Roads.min
      side.allowKind = "pass"; side.allowRoad = g.road; side.handledAt = now
      Bridge.write("app.json", side)
      Locker.tap(Happen(id: 0, t: now, r: Roads.old, road: g.road, app: ""))
      Locker.pass(Roads.passMin)
      done(.defer)
      return
    }
    Locker.tap(Happen(id: 0, t: now, r: Roads.left, road: g.road, app: ""))
    let n = UNMutableNotificationContent()
    n.title = "点这里，走新路"
    let r = side.state[g.road]
    n.body = r.h.say(r.h.ladder[Roads.amountIdx(side.state, r, now)])
    n.sound = .default
    n.categoryIdentifier = "road"
    n.userInfo = ["go": "gate", "road": g.road, "app": "", "label": "", "floor": Roads.natural(side.state, sg, now), "t": now]
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "road", content: n, trigger: nil)) { _ in done(.close) }
  }
  override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) { tap(action, completionHandler) }
  override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) { tap(action, completionHandler) }
  override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) { tap(action, completionHandler) }
}
