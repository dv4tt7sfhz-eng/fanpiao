import FamilyControls
import Flutter
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    Notes.setup()
    // 每次回到前面：看看有没有「该停一下」在等
    NotificationCenter.default.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated {
        RoadStore.me.push()
        Locker.apply()
        Notes.plan()
        RoadPresenter.check()
      }
    }
    #if DEBUG
    MainActor.assumeIsolated { Demo.run() }
    #endif
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "BenwoGuard") {
      GuardPlugin.register(with: r)
    }
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "BenwoVoice") {
      Voice.register(with: r)
    }
  }

  // ---------------- 通知 ----------------

  override func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification,
                                       withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
    // 救大脑到点时人就在页面上：页面自己会换，不用再弹
    done(n.request.content.userInfo["kind"] as? String == "save" ? [] : [.banner, .sound])
  }

  override func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive r: UNNotificationResponse,
                                       withCompletionHandler done: @escaping () -> Void) {
    let i = r.notification.request.content.userInfo
    let go = i["go"] as? String ?? "", road = i["road"] as? String ?? Roads.bored
    let app = i["app"] as? String ?? "", label = i["label"] as? String ?? ""
    MainActor.assumeIsolated {
      if ["w0", "w1", "w2"].contains(r.actionIdentifier) {
        Notes.price(Int(r.actionIdentifier.dropFirst())!, road, calm: go == "calm")
      } else if r.actionIdentifier != UNNotificationDismissActionIdentifier, go == "focus" {
        // 到点提醒：让界面去开专注（它回到前面时用 takeRoute 来取）
        GuardPlugin.route = (Today.route(i["task"] as? String ?? ""), Roads.nowMs())
        if RoadPresenter.flow?.busy == false { RoadPresenter.flow?.close() }
        // 人正在本我里点横幅时没有「回到前面」：叫界面刷新，它会来取 takeRoute
        NotificationCenter.default.post(name: .init("benwo.refresh"), object: nil)
      } else if r.actionIdentifier != UNNotificationDismissActionIdentifier, !go.isEmpty, Roads.all.contains(road) {
        if go == "gate" { RoadStore.me.editSide { $0.handledAt = Roads.nowMs() } }
        RoadStore.me.pending = RoadStore.Reach(mode: go, road: road, app: app, label: label, unsure: i["unsure"] as? Bool ?? false,
                                               trial: go == "gate" && RoadStore.me.state[road].stage == Roads.observe, floor: i["floor"] as? String)
        if UIApplication.shared.applicationState != .background { RoadPresenter.check() }
      }
    }
    done()
  }
}

/// 本我守护（iOS）：和 Flutter 通过 benwo/guard 通话。
/// 三条路、共享屏幕、快捷指令都不需要特别权限；锁住别的 App 要「屏幕使用时间」权限（付费开发者账号签名才有）。
final class GuardPlugin: NSObject, FlutterPlugin, UIDocumentPickerDelegate {
  private static var channel: FlutterMethodChannel?
  /// 点通知进来要去哪一页。只管两分钟，免得很久以后突然跳过去
  static var route: (String, Int64)?
  private var picked: FlutterResult?
  private var pickBook = false

  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "benwo/guard", binaryMessenger: registrar.messenger())
    channel = ch
    FlutterEventChannel(name: "benwo/tilt", binaryMessenger: registrar.messenger()).setStreamHandler(MainActor.assumeIsolated { Tilt.me })
    registrar.addMethodCallDelegate(GuardPlugin(), channel: ch)
    NotificationCenter.default.addObserver(forName: .init("benwo.refresh"), object: nil, queue: .main) { _ in ch.invokeMethod("refresh", arguments: nil) }
  }

  private func json(_ v: Any) -> String { (try? JSONSerialization.data(withJSONObject: v)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}" }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    MainActor.assumeIsolated { on(call, result) }
  }

  @MainActor private func on(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let st = RoadStore.me
    switch call.method {
    case "roads": result(json(st.view()))
    case "roadsDo":
      let a = (call.arguments as? String).flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] } ?? [:]
      result(st.op(a))
    case "status":
      UNUserNotificationCenter.current().getNotificationSettings { n in
        let ok = n.authorizationStatus == .authorized
        DispatchQueue.main.async {
          let c = Locker.conf
          result(["platform": "ios", "supported": true, "authorized": Locker.allowed, "selected": Locker.count(c.sel), "shielded": c.on, "allowUntil": c.until, "lockWatching": c.watching, "canLock": Self.canLock,
                  "notify": ok, "watching": st.watching, "shareReady": ShareView.Picker.id != nil] as [String: Any])
        }
      }
    case "requestAuth":
      Task { @MainActor in
        do { try await AuthorizationCenter.shared.requestAuthorization(for: .individual); result(Locker.allowed) } catch { result(false) }
      }
    case "pickApps": pickApps(result)
    case "setShield":
      Locker.change { $0.on = (call.arguments as? Bool) ?? false; $0.until = 0 }
      result(true)
    case "lockFor": Locker.focus((call.arguments as? Int) ?? 0); result(true)
    case "allowFor": Locker.pass((call.arguments as? Int) ?? 5); result(true)
    case "setAdult": Locker.adult((call.arguments as? Bool) ?? false); result(true)
    case "relockIfNeeded": Locker.apply(); result(true)
    case "setConfig": st.config(call.arguments as? String ?? ""); result(true)
    case "open": open(call.arguments as? String ?? ""); result(nil)
    case "apps":
      result((try? JSONSerialization.data(withJSONObject: Catalog.apps.filter { !$0.scheme.isEmpty }.map { ["pkg": $0.id, "label": $0.label, "cat": $0.cat] })).flatMap { String(data: $0, encoding: .utf8) })
    case "launch":
      if let u = URL(string: Catalog.app(call.arguments as? String ?? "")?.scheme ?? ""), !u.absoluteString.isEmpty { UIApplication.shared.open(u) { result($0) } } else { result(false) }
    case "pickBook", "backupPick":
      picked?("")
      picked = result
      pickBook = call.method == "pickBook"
      let p = UIDocumentPickerViewController(forOpeningContentTypes: pickBook ? [.plainText, .text] : [.json, .plainText, .data])
      p.delegate = self
      RoadPresenter.topVC()?.present(p, animated: true)
    case "noise":
      let t = call.arguments as? String ?? "off"
      if t == "off" { Rain.me.stop() } else { Rain.me.start(loud: true) }
      result(Rain.me.on ? "rain" : "off")
    case "noiseType": result(Rain.me.on ? "rain" : "off")
    case "demo": result(Demo.name)
    case "data": result(json(st.data()))
    case "takeRoute":
      let r = Self.route
      Self.route = nil
      result(r.flatMap { Roads.nowMs() - $0.1 < 2 * Roads.min ? $0.0 : nil })
    case "analyzeNow", "usagePeaks": result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  @MainActor private func open(_ what: String) {
    switch what {
    case "share": Self.sheet { ShareView(close: $0) }
    case "shortcut": Self.sheet { ShortcutView(close: $0) }
    case "notify":
      Notes.ask { ok in if !ok, let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
    default: if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
    }
  }

  @MainActor static func sheet<V: View>(_ make: (@escaping () -> Void) -> V) {
    weak var h: UIViewController?
    let v = UIHostingController(rootView: make { h?.dismiss(animated: true); NotificationCenter.default.post(name: .init("benwo.refresh"), object: nil) })
    v.modalPresentationStyle = .fullScreen
    v.overrideUserInterfaceStyle = .dark
    h = v
    RoadPresenter.topVC()?.present(v, animated: true)
  }

  // ---------------- 选文件 ----------------

  func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let u = urls.first, let done = picked else { return }
    picked = nil
    let ok = u.startAccessingSecurityScopedResource()
    defer { if ok { u.stopAccessingSecurityScopedResource() } }
    guard let d = try? Data(contentsOf: u) else { done("这个文件打不开。"); return }
    let t = Book.decode(d)
    if !pickBook { done(t); return }
    if d.count > 12 * 1024 * 1024 { done("这本书太大了，最多 12 MB。"); return }
    if t.count < 50 { done("里面的字太少，换一个 txt 试试。"); return }
    Book.put(t, u.deletingPathExtension().lastPathComponent)
    done("")
  }

  func documentPickerWasCancelled(_ c: UIDocumentPickerViewController) { picked?(pickBook ? "" : nil); picked = nil }

  // ---------------- 选要锁的 App ----------------

  /// 安装包里带没带锁定用的扩展（自签的免费版不带）
  static let canLock = FileManager.default.fileExists(atPath: (Bundle.main.builtInPlugInsURL?.appendingPathComponent("Relock.appex").path) ?? "")

  @MainActor private func pickApps(_ done: @escaping FlutterResult) {
    guard let top = RoadPresenter.topVC() else { done(Locker.count(Locker.conf.sel)); return }
    var over = false
    weak var h: UIViewController?
    let finish = { if !over { over = true; done(Locker.count(Locker.conf.sel)) } }
    let v = UIHostingController(rootView: BenwoPicker(selection: Locker.conf.sel ?? FamilyActivitySelection(), onDone: { s in
      Locker.change { $0.sel = s }
      h?.dismiss(animated: true) { finish() }
    }, onClose: finish))
    h = v
    top.present(v, animated: true)
  }
}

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
    .navigationViewStyle(.stack) // 平板上不写这句会变成左右两栏，右边空着
    .onDisappear { onClose() }
  }
}
