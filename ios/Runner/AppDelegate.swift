import Flutter
import UIKit
import background_downloader

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // iOS đánh thức app khi tải xong ở nền; background_downloader cần nhận sự kiện này.
  override func application(
    _ application: UIApplication,
    handleEventsForBackgroundURLSession identifier: String,
    completionHandler: @escaping () -> Void
  ) {
    if BDPlugin.handleEventsForBackgroundURLSession(
      identifier: identifier,
      completionHandler: completionHandler
    ) {
      return
    }
    super.application(
      application,
      handleEventsForBackgroundURLSession: identifier,
      completionHandler: completionHandler
    )
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DeviceStorage") {
      DeviceStorage.register(with: registrar.messenger())
    }
  }
}

/// Phía Dart: lib/core/device/device_storage.dart.
enum DeviceStorage {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "listening_studio/storage", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard let path = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        switch call.method {
        case "freeBytes":
          result(try freeBytes(path))
        case "excludeFromBackup":
          try excludeFromBackup(path)
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      } catch {
        result(
          FlutterError(code: "storage", message: error.localizedDescription, details: nil))
      }
    }
  }

  static func freeBytes(_ path: String) throws -> Int64? {
    try URL(fileURLWithPath: path)
      .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
      .volumeAvailableCapacityForImportantUsage
  }

  /// Cờ trên thư mục áp dụng cho mọi thứ bên trong.
  static func excludeFromBackup(_ path: String) throws {
    var url = URL(fileURLWithPath: path, isDirectory: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
  }
}
