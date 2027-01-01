import 'dart:typed_data';
import 'dose_alarms.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'offline.dart';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as z;
import 'package:timezone/timezone.dart' as tz;
import '../core/constants/app_constants.dart';
import 'domain.dart';

final alerts = FlutterLocalNotificationsPlugin();
final revisions = ValueNotifier<int>(0);
const choices = {
  'taken': 'Aldım',
  'later': '10 dk ertele',
  'skipped': 'Atladım'
};
Future<void> zone() async {
  z.initializeTimeZones();
  try {
    tz.setLocalLocation(
        tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
  } catch (_) {
    tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
  }
}

Future<void> initAlerts() async {
  await zone();
  await alerts.initialize(
      settings: InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
              notificationCategories: [
                DarwinNotificationCategory('DOSE',
                    actions: choices.entries
                        .map((e) => DarwinNotificationAction.plain(
                                e.key, e.value, options: {
                              DarwinNotificationActionOption
                                  .authenticationRequired
                            }))
                        .toList())
              ])),
      onDidReceiveBackgroundNotificationResponse: backgroundAction,
      onDidReceiveNotificationResponse: backgroundAction);
}

Future<bool> permissions() async {
  final android = alerts.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final ios = alerts.resolvePlatformSpecificImplementation<
      IOSFlutterLocalNotificationsPlugin>();
  return await android?.requestNotificationsPermission() ??
      await ios?.requestPermissions(alert: true, badge: true, sound: true) ??
      false;
}

int stableId(String key) =>
    key.codeUnits.fold<int>(17, (h, v) => (h * 31 + v) & 0x7fffffff);
Future<void> queue(
    DateTime at, String key, String body, String? payload, bool sound,
    {bool daily = false, bool ring = false}) async {
  final android = alerts.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final exact = await android?.canScheduleExactNotifications() ?? false;
  if (!at.isAfter(DateTime.now())) return;
  if (ring && !exact)
    alarmNotice.value =
        'Kesin alarm izni kapalı. Normal bildirim kullanılacak.';
  final alarm = ring && exact;
  await alerts.zonedSchedule(
      id: stableId(key),
      title: 'PharmaCare',
      body: body,
      payload: payload,
      matchDateTimeComponents: daily ? DateTimeComponents.time : null,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      androidScheduleMode: alarm
          ? AndroidScheduleMode.alarmClock
          : exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
              alarm
                  ? 'care_ring_v1'
                  : sound
                      ? 'care_doses_$_tone'
                      : 'care_quiet',
              alarm
                  ? 'İlaç alarmı'
                  : sound
                      ? 'İlaç takibi'
                      : 'Sessiz takip',
              category: alarm ? AndroidNotificationCategory.alarm : null,
              audioAttributesUsage: alarm
                  ? AudioAttributesUsage.alarm
                  : AudioAttributesUsage.notification,
              additionalFlags: alarm ? Int32List.fromList([4]) : null,
              timeoutAfter: alarm ? 60000 : null,
              sound: alarm
                  ? const RawResourceAndroidNotificationSound('bloom')
                  : sound && _tone != 'system'
                      ? RawResourceAndroidNotificationSound(_tone)
                      : null,
              playSound: alarm || sound,
              importance: Importance.high,
              priority: Priority.high,
              actions: payload == null
                  ? null
                  : choices.entries
                      .map((e) => AndroidNotificationAction(e.key, e.value,
                          cancelNotification: true))
                      .toList()),
          iOS: DarwinNotificationDetails(
              sound: sound && _tone != 'system' ? '$_tone.wav' : null,
              presentSound: sound,
              categoryIdentifier: payload == null ? null : 'DOSE')));
}

@pragma('vm:entry-point')
void backgroundAction(NotificationResponse response) async {
  if (!choices.containsKey(response.actionId) || response.payload == null)
    return;
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  await p.reload();
  final parts = response.payload!.split('|');
  final token = p.getString(AppConstants.tokenKey);
  if (parts.length != 3 ||
      token == null ||
      jsonDecode(p.getString(AppConstants.userKey) ?? '{}')['id'].toString() !=
          parts[0]) return;
  final later = response.actionId == 'later';
  try {
    final r = await Dio(BaseOptions(
            baseUrl: AppConstants.baseUrl,
            headers: {'Authorization': 'Bearer $token'},
            connectTimeout: const Duration(seconds: 7),
            receiveTimeout: const Duration(seconds: 7)))
        .post('/care/dose/${parts[1]}', data: {
      'status': later ? 'snoozed' : response.actionId,
      'day': parts[2],
      'minutes': 10
    });
    for (final suffix in ['main', 'repeat', 'later']) {
      await alerts.cancel(id: stableId('${response.payload}$suffix'));
    }
    if (later && r.data['data']['status'] == 'snoozed') {
      await zone();
      await queue(
          DateTime.parse(r.data['data']['snoozeUntil']).toLocal(),
          '${response.payload}later',
          'Ertelenen kayıt • Durumu kontrol et',
          response.payload,
          p.getBool('vibration_enabled') ?? true);
    }
    try {
      final uid = int.parse(parts[0]);
      final fresh = (await Dio(BaseOptions(
                  baseUrl: AppConstants.baseUrl,
                  headers: {'Authorization': 'Bearer $token'},
                  receiveTimeout: const Duration(seconds: 6),
                  connectTimeout: const Duration(seconds: 5)))
              .get('/care/state'))
          .data as RowData;
      await p.reload();
      if (p.getString(AppConstants.tokenKey) == token) {
        await cachePlan(uid, fresh);
        overlayEvents(fresh, await pending(uid));
        await zone();
        await syncAlerts(uid, rows(fresh['meds']), {
          0: 'Ben',
          for (final m in rows(fresh['members'])) m['id']: m['name']
        });
      }
    } catch (_) {}
  } catch (e) {
    if (disconnected(e)) {
      try {
        final uid = int.parse(parts[0]);
        await rememberDose(uid, int.parse(parts[1]), parts[2],
            later ? 'snoozed' : response.actionId!, later ? 10 : null);
        final data = await lastPlan(uid);
        if (data != null) {
          overlayEvents(data, await pending(uid));
          await zone();
          await syncAlerts(uid, rows(data['meds']), {
            0: 'Ben',
            for (final m in rows(data['members'])) m['id']: m['name']
          });
          revisions.value++;
          return;
        }
      } catch (_) {}
    }
    await p.setBool('missedAction_${parts[0]}', true);
    await alerts.show(
        id: 98637,
        title: 'PharmaCare',
        body: 'İşlem doğrulanamadı. Uygulamadan kaydını kontrol et.',
        notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('care_error', 'Kayıt uyarısı'),
            iOS: DarwinNotificationDetails()));
  }
  revisions.value++;
}

typedef Ticket = ({DateTime at, String key, String body, String? payload});
List<Ticket> tickets(
    int uid, List<RowData> meds, DateTime now, Map<int, String> profiles) {
  final result = <Ticket>[];
  for (final d in timeline(meds, shift(now, -1), shift(now, 60))) {
    if (d.done || d.r['isActive'] != true) continue;
    final payload = '$uid|${d.r['id']}|${day(d.at)}';
    final name =
        "${profiles[d.med['profile']] ?? 'Ben'} • ${d.med['name']} · ${clock(d.at)}";
    if (d.next.isAfter(now))
      result.add(
          (at: d.next, key: '${payload}main', body: name, payload: payload));
    final delay = d.r['repeatAfter'] as int;
    final retry = d.next.add(Duration(minutes: delay));
    if (delay > 0 &&
        retry.isAfter(now) &&
        retry.isBefore(now.add(const Duration(hours: 24))))
      result.add((
        at: retry,
        key: '${payload}repeat',
        body: 'Kayıt bekleniyor • $name',
        payload: payload
      ));
  }
  for (final m in meds) {
    final expiry = DateTime.tryParse(m['expiryDate'] ?? '');
    if (expiry == null) continue;
    for (final n in [30, 15, 7]) {
      final at = shift(expiry, -n).add(const Duration(hours: 10));
      if (at.isAfter(now))
        result.add((
          at: at,
          key: 'exp$uid|${m['id']}|$n|${day(expiry)}',
          body: "${m['name']} • Son kullanma tarihine $n gün kaldı.",
          payload: null
        ));
    }
  }
  result.sort((a, b) => a.at.compareTo(b.at));
  return result.take(60).toList();
}

Future<DateTime?> syncAlerts(
    int uid, List<RowData> meds, Map<int, String> profiles) async {
  final p = await SharedPreferences.getInstance();
  await p.reload();
  if (jsonDecode(p.getString(AppConstants.userKey) ?? '{}')['id'] != uid)
    return null;
  if (p.getBool("all_notifications_enabled") == false) {
    await clearDoseAlarms();
    await alerts.cancelAll();
    return null;
  }
  final selected = selectedAlarms(p, uid, meds);
  final scheduledIosTimes = await syncPhoneAlarms(meds, selected);
  if (Platform.isAndroid) alarmNotice.value = null;
  await readTone(p);
  final daily = p.getBool('pc.review') ?? false;
  final list = tickets(uid, meds, DateTime.now(), profiles)
      .take(daily ? 59 : 60)
      .toList();
  final ids = list.map((e) => stableId(e.key)).toSet();
  if (daily) {
    ids.add(stableId('pcReview'));
    final now = DateTime.now();
    var at = DateTime(now.year, now.month, now.day, 9);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await queue(
        at,
        'pcReview',
        p.getBool('pc.en') == true
            ? 'Review your daily plan'
            : 'Günlük planını kontrol et',
        null,
        p.getBool('vibration_enabled') ?? true,
        daily: true);
  }
  for (final a in await alerts.pendingNotificationRequests()) {
    if (!ids.contains(a.id)) await alerts.cancel(id: a.id);
  }
  for (final a in list) {
    if (!a.at.isAfter(DateTime.now())) continue;
    final ring = a.key.endsWith('main') &&
        selected.contains(int.tryParse(a.payload?.split('|')[1] ?? ''));
    final systemSound =
        ring && scheduledIosTimes.contains(a.at.millisecondsSinceEpoch ~/ 1000);
    await queue(a.at, a.key, a.body, a.payload,
        (p.getBool('vibration_enabled') ?? true) && !systemSound,
        ring: Platform.isAndroid && ring);
  }
  return list.length == (daily ? 59 : 60) ? list.last.at : null;
}

String _tone = 'system';
Future<void> readTone(SharedPreferences p) async {
  _tone = p.getString('pc.sound') ?? 'system';
  if (Platform.isIOS && _tone != 'system') {
    final dir = await Directory('${(await getLibraryDirectory()).path}/Sounds')
        .create(recursive: true);
    final file = File('${dir.path}/$_tone.wav');
    if (!await file.exists()) {
      final data = await rootBundle.load('assets/sounds/$_tone.wav');
      await file.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    }
  }
}

Future<void> testSound() async {
  final p = await SharedPreferences.getInstance();
  await readTone(p);
  await zone();
  await queue(
      DateTime.now().add(const Duration(seconds: 5)),
      'pcTest',
      p.getBool('pc.en') == true ? 'Test notification' : 'Deneme bildirimi',
      null,
      p.getBool('vibration_enabled') ?? true);
}
