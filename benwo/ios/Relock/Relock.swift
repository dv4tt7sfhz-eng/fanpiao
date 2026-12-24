import DeviceActivity

/// 放行、专注、安心刷到点了，系统叫醒它，按现在的时间重新决定锁不锁（本我没打开也会执行）
class Relock: DeviceActivityMonitor {
  override func intervalDidStart(for activity: DeviceActivityName) { super.intervalDidStart(for: activity); Locker.apply() }
  override func intervalWillEndWarning(for activity: DeviceActivityName) { super.intervalWillEndWarning(for: activity); Locker.apply() }
  override func intervalDidEnd(for activity: DeviceActivityName) { super.intervalDidEnd(for: activity); Locker.apply() }
}
