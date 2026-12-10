import UIKit
import ManagedSettings
import ManagedSettingsUI

/// 打开被锁的应用时，看到的拦截页面
class ShieldExtension: ShieldConfigurationDataSource {

    private func make() -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 0.12, green: 0.14, blue: 0.35, alpha: 1),
            icon: UIImage(systemName: "moon.stars.fill"),
            title: ShieldConfiguration.Label(text: "先放下手机", color: .white),
            subtitle: ShieldConfiguration.Label(text: "定心正在守护你，再坚持一下", color: UIColor(white: 1, alpha: 0.8)),
            primaryButtonLabel: ShieldConfiguration.Label(text: "好的", color: .white),
            primaryButtonBackgroundColor: UIColor(red: 0.35, green: 0.42, blue: 0.95, alpha: 1))
    }

    override func configuration(shielding application: Application) -> ShieldConfiguration { make() }

    override func configuration(shielding application: Application,
                                in category: ActivityCategory) -> ShieldConfiguration { make() }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { make() }

    override func configuration(shielding webDomain: WebDomain,
                                in category: ActivityCategory) -> ShieldConfiguration { make() }
}
