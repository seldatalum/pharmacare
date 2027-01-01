import Flutter
import UIKit
#if canImport(AlarmKit)
import AlarmKit
import SwiftUI
#endif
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
      if let alarmRegistrar = registry.registrar(forPlugin: "PharmaCareAlarmBridge") {
        registerDoseAlarms(alarmRegistrar.messenger())
      }
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerDoseAlarms(engineBridge.applicationRegistrar.messenger())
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

private func registerDoseAlarms(_ messenger: FlutterBinaryMessenger) {
  let bridge = FlutterMethodChannel(name: "pharmacare/alarms", binaryMessenger: messenger)
  bridge.setMethodCallHandler { call, reply in
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      Task { @MainActor in
        switch call.method {
        case "authorize":
          do {
            let manager = AlarmManager.shared
            if manager.authorizationState == .notDetermined {
              _ = try await manager.requestAuthorization()
            }
            reply(manager.authorizationState == .authorized ? "ok" : "denied")
          } catch { reply("denied") }
        case "sync":
          guard let seconds = call.arguments as? [NSNumber] else {
            reply("failed")
            return
          }
          await DoseAlarmQueue.shared.replace(seconds.map { $0.int64Value }, reply: reply)
        default: reply(FlutterMethodNotImplemented)
        }
      }
      return
    }
    #endif
    reply("unsupported")
  }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
private struct DoseAlarmMetadata: AlarmMetadata {}

// Only fixed dose alarms are scheduled by this app. Keep unchanged times intact.
@available(iOS 26.0, *)
@MainActor
private final class DoseAlarmQueue {
  static let shared = DoseAlarmQueue()
  private var generation = 0
  private var previous: Task<Void, Never>?

  func replace(_ seconds: [Int64], reply: @escaping FlutterResult) async {
    generation += 1
    let token = generation
    let old = previous
    let job = Task { @MainActor in
      await old?.value
      guard token == self.generation else { reply("superseded"); return }
      let manager = AlarmManager.shared
      guard manager.authorizationState == .authorized else {
        reply(seconds.isEmpty ? "ok" : "denied")
        return
      }
      var missing = Set(seconds)
      var failed = false
      do {
        for alarm in try manager.alarms {
          guard case let .fixed(date)? = alarm.schedule else { continue }
          let stamp = Int64(date.timeIntervalSince1970.rounded())
          if missing.remove(stamp) != nil { continue }
          do { try manager.cancel(id: alarm.id) } catch { failed = true }
        }
      } catch { reply("failed"); return }
      let stopButton = AlarmButton(text: "Durdur", textColor: .white, systemImageName: "stop.fill")
      let alert = AlarmPresentation.Alert(title: "PharmaCare • İlaç zamanı", stopButton: stopButton)
      let attributes = AlarmAttributes(presentation: AlarmPresentation(alert: alert),
                                       metadata: DoseAlarmMetadata(), tintColor: Color.indigo)
      for stamp in missing.sorted() {
        guard token == self.generation else { reply("superseded"); return }
        let date = Date(timeIntervalSince1970: TimeInterval(stamp))
        guard date > Date() else { continue }
        let config = AlarmManager.AlarmConfiguration<DoseAlarmMetadata>.alarm(
          schedule: .fixed(date), attributes: attributes)
        do { _ = try await manager.schedule(id: UUID(), configuration: config) }
        catch { failed = true; break }
      }
      reply(failed ? "failed" : "ok")
    }
    previous = job
    await job.value
    if token == generation { previous = nil }
  }
}
#endif
