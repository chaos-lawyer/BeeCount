import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var aiBgTaskId: UIBackgroundTaskIdentifier = .invalid
  private var aiBgChannel: FlutterMethodChannel?
  private var bookingAlerts: AutoBookingAlerts?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    // 注册AppIntents桥接插件
    if #available(iOS 13.0, *) {
      let controller = window?.rootViewController as! FlutterViewController
      let registrar = self.registrar(forPlugin: "AppIntentsBridge")
      if let registrar = registrar {
        AppIntentsBridge.register(with: registrar)
      }
    }

    // 设置通知中心代理
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }

    // 设置日志插件
    let controller = window?.rootViewController as! FlutterViewController
    bookingAlerts = AutoBookingAlerts(messenger: controller.binaryMessenger)
    let loggerChannel = FlutterMethodChannel(
      name: "com.beecount.logger",
      binaryMessenger: controller.binaryMessenger
    )
    LoggerPlugin.setup(channel: loggerChannel)

    // AI 任务后台宽限期桥接（约 25-30 秒，到期前通知 Dart 保留队列回前台续跑）
    let bgChannel = FlutterMethodChannel(
      name: "com.tntlikely.beecount/ai_task_bg",
      binaryMessenger: controller.binaryMessenger
    )
    self.aiBgChannel = bgChannel
    bgChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "startOrUpdate":
        self.beginAiBackgroundTask()
        result(nil)
      case "stop":
        self.endAiBackgroundTask()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    FlutterMethodChannel(
      name: "com.beecount.device_time_zone",
      binaryMessenger: controller.binaryMessenger
    ).setMethodCallHandler { call, result in
      guard call.method == "identifier" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(TimeZone.autoupdatingCurrent.identifier)
    }

    // 监听 iCloud 日志（从插件模块发送）
    NotificationCenter.default.addObserver(
      forName: NSNotification.Name("ICloudLog"),
      object: nil,
      queue: .main
    ) { notification in
      if let message = notification.userInfo?["message"] as? String {
        LoggerPlugin.info(tag: "iCloud", message: message)
      }
    }

    // 测试日志
    LoggerPlugin.info(tag: "AppDelegate", message: "日志系统已初始化")

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    super.applicationDidBecomeActive(application)
    clearNotificationBadge()
  }

  private func beginAiBackgroundTask() {
    if aiBgTaskId != .invalid { return }
    aiBgTaskId = UIApplication.shared.beginBackgroundTask(withName: "BeeCountAiTask") { [weak self] in
      guard let self = self else { return }
      self.aiBgChannel?.invokeMethod("onBackgroundExpiring", arguments: nil)
      self.endAiBackgroundTask()
    }
  }

  private func endAiBackgroundTask() {
    if aiBgTaskId != .invalid {
      UIApplication.shared.endBackgroundTask(aiBgTaskId)
      aiBgTaskId = .invalid
    }
  }

  private func clearNotificationBadge() {
    if #available(iOS 16.0, *) {
      UNUserNotificationCenter.current().setBadgeCount(0) { error in
        if let error = error {
          LoggerPlugin.info(tag: "AppDelegate", message: "清除通知角标失败: \(error.localizedDescription)")
        }
      }
    } else {
      UIApplication.shared.applicationIconBadgeNumber = 0
    }
  }

  // 前台显示通知
  @available(iOS 10.0, *)
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    // 前台保留横幅和声音，避免正在使用 App 时重新留下未读角标。
    if #available(iOS 14.0, *) {
      completionHandler(AutoBookingAlerts.owns(notification.request)
        ? [.banner, .list, .sound] : [.banner, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  // 处理通知点击
  @available(iOS 10.0, *)
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    DispatchQueue.main.async { self.clearNotificationBadge() }
    guard AutoBookingAlerts.owns(response.notification.request), let alerts = bookingAlerts else {
      super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
      return
    }
    DispatchQueue.main.async { alerts.receive(response, completion: completionHandler) }
  }
}

/// Keep the undo token in the local notification only. No URL or remote
/// notification can enter this channel as an undo request.
private final class AutoBookingAlerts {
  private static let category = "com.tntlikely.beecount.auto-booking"
  private static let undo = category + ".undo"
  private let channel: FlutterMethodChannel
  private var ready = false
  private var waiting: [UUID: () -> Void] = [:]
  private var locked: Bool { UserDefaults.standard.bool(forKey: "flutter.app_lock_enabled") }

  static func owns(_ request: UNNotificationRequest) -> Bool {
    request.trigger == nil && request.identifier.hasPrefix(category + ".")
  }

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "com.tntlikely.beecount/auto_booking", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(false); return }
      switch call.method {
      case "ready":
        self.ready = true
        let pending = self.waiting.values
        self.waiting.removeAll()
        result(true)
        for run in pending { run() }
      case "show":
        guard let data = call.arguments as? [String: String] else { result(false); return }
        self.show(data, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func show(_ data: [String: String], result: @escaping FlutterResult) {
    let hide = locked || UserDefaults.standard.bool(forKey: "flutter.hideAmounts")
    guard let task = data["taskId"], !task.isEmpty,
          let draft = data["draftId"], !draft.isEmpty,
          let title = data[hide ? "privateTitle" : "title"],
          let body = data[hide ? "privateBody" : "body"] else { result(false); return }
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    content.userInfo = ["taskId": task, "draftId": draft]
    let center = UNUserNotificationCenter.current()
    func post() {
      let request = UNNotificationRequest(
        identifier: Self.category + "." + draft, content: content, trigger: nil)
      center.add(request) { error in DispatchQueue.main.async { result(error == nil) } }
    }
    guard !locked, let token = data["token"], !token.isEmpty,
          let label = data["undoLabel"], !label.isEmpty else { post(); return }
    content.categoryIdentifier = Self.category
    content.userInfo["token"] = token
    content.userInfo["undoneMessage"] = data["undoneMessage"]
    content.userInfo["failedMessage"] = data["failedMessage"]
    content.userInfo["unlockMessage"] = data["unlockMessage"]
    let action = UNNotificationAction(identifier: Self.undo, title: label,
                                      options: [.authenticationRequired, .destructive])
    let category = UNNotificationCategory(identifier: Self.category, actions: [action],
                                          intentIdentifiers: [], options: [])
    center.getNotificationCategories { existing in
      // Preserve categories registered by flutter_local_notifications.
      var merged = existing.filter { $0.identifier != Self.category }
      merged.insert(category)
      center.setNotificationCategories(merged)
      post()
    }
  }

  func receive(_ response: UNNotificationResponse, completion: @escaping () -> Void) {
    let request = response.notification.request
    let info = request.content.userInfo
    guard let task = info["taskId"] as? String, let draft = info["draftId"] as? String,
          request.identifier == Self.category + "." + draft else { completion(); return }
    let undo = response.actionIdentifier == Self.undo
    guard undo || response.actionIdentifier == UNNotificationDefaultActionIdentifier
    else { completion(); return }

    // A background action can launch a cold engine. Hold the OS completion
    // until Dart has answered, without letting a late startup replay the tap.
    let id = UUID()
    var finished = false
    func finish(_ success: Bool) {
      guard !finished else { return }
      finished = true
      self.waiting.removeValue(forKey: id)
      let outcome = success ? "undoneMessage" : (self.locked ? "unlockMessage" : "failedMessage")
      guard undo, let message = info[outcome] as? String,
            !message.isEmpty else { completion(); return }
      let update = UNMutableNotificationContent()
      update.title = message
      update.userInfo = ["taskId": task, "draftId": draft]
      let feedback = UNNotificationRequest(identifier: request.identifier, content: update, trigger: nil)
      UNUserNotificationCenter.current().add(feedback) { _ in completion() }
    }
    let run = {
      if !undo {
        self.channel.invokeMethod("open", arguments: task)
        finish(true)
        return
      }
      guard !self.locked, request.content.categoryIdentifier == Self.category,
            let token = info["token"] as? String, !token.isEmpty else { finish(false); return }
      self.channel.invokeMethod("undo", arguments: ["taskId": task, "draftId": draft, "token": token]) {
        value in finish(value as? Bool == true)
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 20) { finish(false) }
    if ready { run() } else { waiting[id] = run }
  }
}
