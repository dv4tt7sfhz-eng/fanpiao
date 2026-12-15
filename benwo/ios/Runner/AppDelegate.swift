import Flutter
import UIKit
import SwiftUI
import FamilyControls
import ManagedSettings

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "BenwoGuard") {
      GuardPlugin.register(with: r)
    }
  }
}

/// 本我守护（iOS）：用苹果的「屏幕使用时间」接口锁住你选的 App，和 Flutter 通过 benwo/guard 通话。
/// 苹果不允许 App 读别的 App 的屏幕，所以 iPhone 上没有「每30秒识别」，只有加锁、临时放行和成人网站过滤。
final class GuardPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "benwo/guard", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(GuardPlugin(), channel: ch)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.0, *) else {
      result(["platform": "ios", "supported": false])
      return
    }
    let g = GuardCore.shared
    switch call.method {
    case "status":
      result(g.status())
    case "requestAuth":
      Task { @MainActor in
        do {
          try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
          result(true)
        } catch {
          result(false)
        }
      }
    case "pickApps":
      g.presentPicker { n in result(n) }
    case "setShield":
      g.setShield((call.arguments as? Bool) ?? false)
      result(true)
    case "allowFor":
      g.allowFor(minutes: (call.arguments as? Int) ?? 5)
      result(true)
    case "setAdult":
      g.setAdult((call.arguments as? Bool) ?? false)
      result(true)
    case "relockIfNeeded":
      g.relockIfNeeded()
      result(true)
    case "setConfig":
      UserDefaults.standard.set(call.arguments as? String, forKey: "benwo.config")
      result(true)
    case "data", "apps", "analyzeNow", "takeRoute", "open":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

@available(iOS 16.0, *)
final class GuardCore {
  static let shared = GuardCore()
  private let store = ManagedSettingsStore()
  private let d = UserDefaults.standard

  var selection: FamilyActivitySelection {
    get {
      guard let data = d.data(forKey: "benwo.selection"),
            let s = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else { return FamilyActivitySelection() }
      return s
    }
    set {
      if let data = try? JSONEncoder().encode(newValue) { d.set(data, forKey: "benwo.selection") }
    }
  }
  var shieldOn: Bool {
    get { d.bool(forKey: "benwo.shieldOn") }
    set { d.set(newValue, forKey: "benwo.shieldOn") }
  }
  var relockAt: Double {
    get { d.double(forKey: "benwo.relockAt") }
    set { d.set(newValue, forKey: "benwo.relockAt") }
  }

  func count() -> Int {
    let s = selection
    return s.applicationTokens.count + s.categoryTokens.count + s.webDomainTokens.count
  }

  func status() -> [String: Any] {
    return [
      "platform": "ios",
      "supported": true,
      "authorized": AuthorizationCenter.shared.authorizationStatus == .approved,
      "selected": count(),
      "shielded": shieldOn,
      "allowUntil": relockAt,
    ]
  }

  func apply() {
    let s = selection
    store.shield.applications = s.applicationTokens.isEmpty ? nil : s.applicationTokens
    store.shield.applicationCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
    store.shield.webDomains = s.webDomainTokens.isEmpty ? nil : s.webDomainTokens
  }

  func clear() {
    store.shield.applications = nil
    store.shield.applicationCategories = nil
    store.shield.webDomains = nil
  }

  func setShield(_ on: Bool) {
    shieldOn = on
    relockAt = 0
    if on { apply() } else { clear() }
  }

  /// 临时放行：先解锁，记下到期时间；下次打开「本我」时到期就重新锁上
  func allowFor(minutes: Int) {
    guard shieldOn else { return }
    clear()
    relockAt = Date().timeIntervalSince1970 + Double(minutes * 60)
  }

  func relockIfNeeded() {
    if shieldOn && relockAt > 0 && Date().timeIntervalSince1970 >= relockAt {
      relockAt = 0
      apply()
    }
  }

  func setAdult(_ on: Bool) {
    store.webContent.blockedByFilter = on ? .auto(Set<WebDomain>(), except: Set<WebDomain>()) : nil
  }

  func presentPicker(done: @escaping (Int) -> Void) {
    guard let top = GuardCore.topViewController() else {
      done(count())
      return
    }
    var finished = false
    var host: UIViewController?
    let finish: () -> Void = { [weak self] in
      if finished { return }
      finished = true
      done(self?.count() ?? 0)
    }
    let view = BenwoPicker(selection: selection, onDone: { [weak self] sel in
      self?.selection = sel
      if self?.shieldOn == true { self?.apply() }
      host?.dismiss(animated: true) { finish() }
    }, onClose: finish)
    let h = UIHostingController(rootView: view)
    host = h
    top.present(h, animated: true)
  }

  static func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let win = scenes.flatMap { $0.windows }.first { $0.isKeyWindow } ?? scenes.first?.windows.first
    var vc = win?.rootViewController
    while let p = vc?.presentedViewController { vc = p }
    return vc
  }
}

@available(iOS 16.0, *)
struct BenwoPicker: View {
  @State private var selection: FamilyActivitySelection
  let onDone: (FamilyActivitySelection) -> Void
  let onClose: () -> Void

  init(selection: FamilyActivitySelection, onDone: @escaping (FamilyActivitySelection) -> Void, onClose: @escaping () -> Void) {
    _selection = State(initialValue: selection)
    self.onDone = onDone
    self.onClose = onClose
  }

  var body: some View {
    NavigationView {
      FamilyActivityPicker(selection: $selection)
        .navigationTitle("选择要守护的 App")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button("完成") { onDone(selection) }
          }
        }
    }
    .onDisappear { onClose() }
  }
}
