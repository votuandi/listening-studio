import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  // Mở tệp từ app khác khi app chưa chạy.
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    _ = OpenedFiles.shared.add(connectionOptions.urlContexts)
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  // Mở tệp từ app khác khi app đang chạy.
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    if OpenedFiles.shared.add(URLContexts) { return }
    super.scene(scene, openURLContexts: URLContexts)
  }
}
