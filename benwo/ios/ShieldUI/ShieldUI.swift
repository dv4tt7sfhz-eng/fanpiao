import ManagedSettings
import ManagedSettingsUI
import UIKit

/// 点开被锁的 App 时看到的页面（苹果只让换字和颜色，按钮最多两个）
class ShieldUI: ShieldConfigurationDataSource {
  private func make(_ name: String?) -> ShieldConfiguration {
    let a = Bridge.read("app.json", AppSide.self) ?? AppSide(), now = Roads.nowMs()
    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    let sg = Roads.Sig(minute: c.hour! * 60 + c.minute!, sleep: a.sleep, wake: a.wake, pending: a.pending(Date()))
    let g = Roads.recognise(a.state, sg, now)
    let r = a.state[g.road], say = r.h.say(r.h.ladder[Roads.amountIdx(a.state, r, now)])
    let ink = UIColor(red: 0.945, green: 0.953, blue: 0.961, alpha: 1)
    let worth = Roads.worthLine(r)
    return ShieldConfiguration(
      backgroundBlurStyle: .systemUltraThinMaterialDark, backgroundColor: UIColor(red: 0.043, green: 0.047, blue: 0.055, alpha: 1),
      icon: UIImage(systemName: ["tired": "cloud.rain", "bored": "book", "avoid": "pencil.line"][g.road]!)?.withTintColor(ink, renderingMode: .alwaysOriginal),
      title: .init(text: say, color: ink),
      subtitle: .init(text: worth.isEmpty ? "先呼一口气。" : worth, color: UIColor(red: 0.706, green: 0.729, blue: 0.757, alpha: 1)),
      primaryButtonLabel: .init(text: "走新路", color: UIColor(red: 0.05, green: 0.06, blue: 0.07, alpha: 1)), primaryButtonBackgroundColor: ink,
      secondaryButtonLabel: Roads.tightest(a.state, [g.road, Roads.natural(a.state, sg, now)]) < Roads.firm ? .init(text: "还是进去", color: UIColor(red: 0.706, green: 0.729, blue: 0.757, alpha: 1)) : nil)
  }
  override func configuration(shielding application: Application) -> ShieldConfiguration { make(application.localizedDisplayName) }
  override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { make(application.localizedDisplayName) }
  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { make(nil) }
  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { make(nil) }
}
