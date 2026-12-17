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
    DateTime at, String key, String body, String? payload, bool sound) async {
  final android = alerts.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final exact = await android?.canScheduleExactNotifications() ?? false;
  if (!at.isAfter(DateTime.now())) return;
  await alerts.zonedSchedule(
      id: stableId(key),
      title: 'PharmaCare',
      body: body,
      payload: payload,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
              sound ? 'care_doses' : 'care_quiet',
              sound ? 'İlaç takibi' : 'Sessiz takip',
              playSound: sound,
              importance: Importance.high,
              priority: Priority.high,
              actions: payload == null
                  ? null
                  : choices.entries
                      .map((e) => AndroidNotificationAction(e.key, e.value,
                          cancelNotification: true))
                      .toList()),
          iOS: DarwinNotificationDetails(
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
  } catch (_) {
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
    if (delay > 0 && retry.isAfter(now))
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
    await alerts.cancelAll();
    return null;
  }
  final list = tickets(uid, meds, DateTime.now(), profiles);
  final ids = list.map((e) => stableId(e.key)).toSet();
  for (final a in await alerts.pendingNotificationRequests()) {
    if (!ids.contains(a.id)) await alerts.cancel(id: a.id);
  }
  for (final a in list) {
    if (a.at.isAfter(DateTime.now()))
      await queue(a.at, a.key, a.body, a.payload,
          p.getBool('vibration_enabled') ?? true);
  }
  return list.length == 60 ? list.last.at : null;
}
