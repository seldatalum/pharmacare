import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter_app_badger/flutter_app_badger.dart';
import 'package:shared_preferences/shared_preferences.dart';

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  // Arka planda bildirime tıklandığında yapılacak işlemler buraya gelir
  debugPrint('Arka plan bildirimi tıklandı: ${notificationResponse.payload}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  // Senin tanımladığın isim bu:
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
  tz.initializeTimeZones();

  try {
    final timeZoneInfo = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timeZoneInfo.identifier));
  } catch (e) {
    debugPrint('Saat dilimi ayarlanamadı: $e');
  }

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const DarwinInitializationSettings initializationSettingsDarwin =
      DarwinInitializationSettings(
    requestAlertPermission: true,
    requestBadgePermission: true,
    requestSoundPermission: true,
      // EĞER SÜRÜMÜN DESTEKLİYORSA BUNU DA EKLE:
    defaultPresentAlert: true,
    defaultPresentBadge: true,
    defaultPresentSound: true,
  );

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    iOS: initializationSettingsDarwin,
    macOS: initializationSettingsDarwin,
  );

  // --- DÜZELTME BURADA ---
  await flutterLocalNotificationsPlugin.initialize(
    settings: initializationSettings, // 'settings:' kısmını kaldırdık, doğrudan verdik
    onDidReceiveNotificationResponse: (NotificationResponse details) {
      resetBadge();
    },
    onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
  );

  // NotificationService.dart içindeki init metoduna ekle
await flutterLocalNotificationsPlugin
    .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
    ?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

  // iOS/iPhone 15 için izinleri kesinleştir
  final iosImplementation = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
  
  if (iosImplementation != null) {
    await iosImplementation.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  await resetBadge();
}

  Future<void> resetBadge() async {
    try {
      // 1. Tüm bildirim tepsisini temizle
      await flutterLocalNotificationsPlugin.cancelAll();

      // 2. iPhone 15 ve diğer cihazlar için rozet sayısını sıfırla
      bool isSupported = await FlutterAppBadger.isAppBadgeSupported();
      if (isSupported) {
        await FlutterAppBadger.removeBadge(); // Kırmızı '1'i yok eder
        debugPrint("✅ Rozet başarıyla kaldırıldı.");
      } else {
        debugPrint("⚠️ Cihaz rozet yönetimini desteklemiyor.");
      }
    } catch (e) {
      debugPrint("❌ Rozet sıfırlama hatası: $e");
    }
  }

  // --- HAYALET BİLDİRİMLERİ SİLME ---
  Future<void> cancelNotification(int id) async {
    try {
      // Hata buradaydı: Parametreyi isimlendirilmiş olarak gönderiyoruz
      await flutterLocalNotificationsPlugin.cancel(id: id);

      debugPrint("🔔 Bildirim başarıyla temizlendi: ID $id");
    } catch (e) {
      debugPrint("❌ Bildirim silme hatası: $e");
    }
  }

  Future<void> scheduleAlarm({
  required int id,
  required String title,
  required String body,
  required int hour,
  required int minute,
}) async {
  // 1. ÖNCE AYARI HAFIZADAN ÇEKELİM
  final prefs = await SharedPreferences.getInstance();
  final bool vibrateEnabled = prefs.getBool('vibration_enabled') ?? true;

  // 2. CONST KELİMESİNİ BURADAN KALDIRDIK (final yaptık)
  final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
    'pharmacare_alarm_channel',
    'İlaç Hatırlatıcıları',
    importance: Importance.max,
    priority: Priority.high,
    enableVibration: vibrateEnabled, // Artık hata vermez
  );

  const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
    presentSound: true,
    presentAlert: true,
    presentBadge: true,
    badgeNumber: 1,
    interruptionLevel: InterruptionLevel.timeSensitive,
  );

  final NotificationDetails platformDetails = NotificationDetails(
    android: androidDetails,
    iOS: darwinDetails,
    macOS: darwinDetails,
  );

  final now = tz.TZDateTime.now(tz.local);
  var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);

  if (scheduledDate.isBefore(now)) {
    scheduledDate = scheduledDate.add(const Duration(days: 1));
  }

  await flutterLocalNotificationsPlugin.zonedSchedule(
    id: id,
    title: title,
    body: body,
    scheduledDate: scheduledDate,
    notificationDetails: platformDetails,
    androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    matchDateTimeComponents: DateTimeComponents.time,
  );
}

  // Kritik Stok uyarısı için anlık bildirim metodu
Future<void> showInstantNotification({
  required int id,
  required String title,
  required String body,
}) async {
  final prefs = await SharedPreferences.getInstance();
  bool isSoundEnabled = prefs.getBool('vibration_enabled') ?? true;

  // iOS için özel yapılandırma (Final olmalı, const değil)
  final DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
    presentAlert: true,  // Uygulama açıkken banner düşürür
    presentBadge: true,
    presentSound: isSoundEnabled,
    interruptionLevel: InterruptionLevel.timeSensitive, // iPhone'un dikkatini çeker
  );

  final NotificationDetails platformDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'pharmacare_critical', // Kanal ID'si kısa ve net olsun
      'Kritik Stoklar',
      importance: Importance.max,
      priority: Priority.high,
    ),
    iOS: darwinDetails,
  );

    await flutterLocalNotificationsPlugin.show(
      id: id,
      title: title,
      body :body,
      notificationDetails: platformDetails,
    );
    
    debugPrint("🔔 Servis: Bildirim emri verildi.");
  }
}
