import DeviceActivity

/// 放行到点，系统叫醒它把锁装回去（本我没打开也会执行）
class Relock: DeviceActivityMonitor {
  override func intervalWillEndWarning(for activity: DeviceActivityName) { super.intervalWillEndWarning(for: activity); Locker.relock() }
  override func intervalDidEnd(for activity: DeviceActivityName) { super.intervalDidEnd(for: activity); Locker.relock() }
}
