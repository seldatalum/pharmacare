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
      guard call.method == "update", let input = call.arguments as? [String: Any],
            let bundle = Bundle.main.bundleIdentifier else {
        reply(FlutterMethodNotImplemented)
        return
      }
      let group = "group." + bundle + ".care"
      guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil,
            let shared = UserDefaults(suiteName: group) else {
        reply(false)
        return
      }
      if input["visible"] as? Bool == true {
        shared.set(input, forKey: "summary")
      } else {
        shared.removeObject(forKey: "summary")
      }
      WidgetCenter.shared.reloadTimelines(ofKind: "PharmaSummary")
      reply(true)
    }
  }
}
