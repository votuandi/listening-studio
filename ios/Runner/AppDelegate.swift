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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RenderTask") {
      RenderTask.shared.register(with: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "OpenedFiles") {
      OpenedFiles.shared.register(with: registrar.messenger())
    }
  }
}

/// Hàng đợi các tệp được mở bằng app. Phía Dart: lib/core/import/opened_files.dart.
/// iOS đã chép tệp vào Documents/Inbox của app, Dart đọc xong thì xoá.
final class OpenedFiles {
  static let shared = OpenedFiles()

  private var pending: [URL] = []
  private var channel: FlutterMethodChannel?

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "listening_studio/opened_files", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "take" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self, !self.pending.isEmpty else {
        result(nil)
        return
      }
      let url = self.pending.removeFirst()
      result(["name": url.lastPathComponent, "path": url.path])
    }
    self.channel = channel
  }

  /// Trả về false khi không có tệp nào.
  func add(_ contexts: Set<UIOpenURLContext>) -> Bool {
    let files = contexts.map { $0.url }.filter { $0.isFileURL }
    guard !files.isEmpty else { return false }
    pending += files
    channel?.invokeMethod("opened", arguments: nil)
    return true
  }
}

/// Xin iOS thêm thời gian (khoảng 30 giây) để tạo tiếp bài nghe sau khi rời app. Hết giờ thì
/// báo Dart tạm dừng; mở lại app thì chạy tiếp. Phía Dart: lib/core/render/render_service.dart.
final class RenderTask {
  static let shared = RenderTask()

  private var task = UIBackgroundTaskIdentifier.invalid
  private var channel: FlutterMethodChannel?

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "listening_studio/render", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "show":
        self?.begin()
      case "announce":
        if let arguments = call.arguments as? [String: Any],
          let id = arguments["id"] as? Int, let title = arguments["title"] as? String
        {
          Self.announce(id: id, title: title)
        }
      case "stop":
        self?.end()
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }
    self.channel = channel
  }

  /// iOS không hiện tiến độ, nên chỉ cần xin một lần khi app còn đang mở.
  private func begin() {
    guard task == .invalid, UIApplication.shared.applicationState != .background else { return }
    task = UIApplication.shared.beginBackgroundTask(withName: "render") { [weak self] in
      self?.channel?.invokeMethod("expired", arguments: nil)
      self?.end()
    }
  }

  private func end() {
    guard task != .invalid else { return }
    UIApplication.shared.endBackgroundTask(task)
    task = .invalid
  }

  private static func announce(id: Int, title: String) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.sound = .default
    UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: "render-\(id)", content: content, trigger: nil))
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
