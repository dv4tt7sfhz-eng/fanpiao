import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  /// 小组件点进来：benwo://road/tired
  static func take(_ urls: Set<UIOpenURLContext>) {
    guard let u = urls.first?.url, u.scheme == "benwo", u.host == "road", Roads.all.contains(u.lastPathComponent) else { return }
    RoadStore.me.pending = RoadStore.Reach(mode: "self", road: u.lastPathComponent, app: "", label: "")
  }

  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    Self.take(options.urlContexts)
    super.scene(scene, willConnectTo: session, options: options)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    Self.take(URLContexts)
    super.scene(scene, openURLContexts: URLContexts)
    if scene.activationState == .foregroundActive { RoadPresenter.check() }
  }
}
