import Flutter
import UIKit
import WidgetKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "pharmacare/widget",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, reply in
      guard let bundle = Bundle.main.bundleIdentifier else { reply(false); return }
      let extensionURL = Bundle.main.builtInPlugInsURL?.appendingPathComponent("PharmaWidget.appex")
      let embedded = extensionURL.flatMap { Bundle(url: $0) }?.bundleIdentifier == bundle + ".PharmaWidget"
      let group = "group." + bundle + ".care"
      let available = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil
      if call.method == "status" {
        reply(!embedded ? "missing" : (available ? "ready" : "group"))
        return
      }
      guard call.method == "update", let input = call.arguments as? [String: Any] else {
        reply(FlutterMethodNotImplemented)
        return
      }
      guard available, let shared = UserDefaults(suiteName: group) else {
        reply(false)
        return
      }
      if embedded, input["visible"] as? Bool == true,
         let day = input["day"] as? String, let total = input["total"] as? Int,
         let taken = input["taken"] as? Int, taken >= 0, total >= taken {
        let summary: [String: Any] = ["day": day, "total": total, "taken": taken,
                                     "en": input["en"] as? Bool ?? false]
        shared.set(summary, forKey: "summary")
      } else {
        shared.removeObject(forKey: "summary")
      }
      WidgetCenter.shared.reloadTimelines(ofKind: "PharmaSummary")
      reply(embedded)
    }
  }
}
