import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'domain.dart';
import 'offline.dart';

const _bridge = MethodChannel('pharmacare/alarms');

final alarmNotice = ValueNotifier<String?>(null);
String alarmKey(int uid, int id) => '${scope(uid)}alarm.$id';

Set<int> selectedAlarms(SharedPreferences p, int uid, List<RowData> meds) => {
      for (final med in meds)
        for (final r in rows(med['reminders']))
          if (r['isActive'] == true &&
              p.getBool(alarmKey(uid, r['id'])) == true)
            r['id'] as int
    };

// Match simultaneous reminders to a single system alarm. A firing alarm stays
// on the reconciliation list briefly, but the native layer never recreates it.
List<int> alarmTimes(List<RowData> meds, Set<int> selected, DateTime now) {
  if (selected.isEmpty) return [];
  final subset = <RowData>[
    for (final m in meds)
      {
        ...m,
        'reminders': rows(m['reminders'])
            .where((r) => selected.contains(r['id']) && r['isActive'] == true)
            .toList()
      }
  ];
  final values = <int>{};
  for (final d in timeline(subset, shift(now, -1), shift(now, 60))) {
    if (!d.done && d.next.isAfter(now.subtract(const Duration(minutes: 3)))) {
      values.add(d.next.millisecondsSinceEpoch ~/ 1000);
    }
  }
  return values.toList()..sort();
}

Future<String> requestDoseAlarms(FlutterLocalNotificationsPlugin plugin) async {
  try {
    if (Platform.isIOS)
      return await _bridge.invokeMethod<String>('authorize') ?? 'failed';
    if (Platform.isAndroid) {
      final android = plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (await android?.requestNotificationsPermission() != true)
        return 'denied';
      if (await android?.canScheduleExactNotifications() == true ||
          await android?.requestExactAlarmsPermission() == true) return 'ok';
      return 'denied';
    }
    return 'unsupported';
  } catch (_) {
    return 'failed';
  }
}

Future<void> clearDoseAlarms() async {
  alarmNotice.value = null;
  if (!Platform.isIOS) return;
  try {
    if (await _bridge.invokeMethod<String>('sync', <int>[]) == 'failed') {
      alarmNotice.value =
          'Alarm iptali doğrulanamadı. Sistem ayarlarını kontrol et.';
    }
  } catch (_) {
    alarmNotice.value = 'Alarm iptali doğrulanamadı.';
  }
}

Future<Set<int>> syncPhoneAlarms(List<RowData> meds, Set<int> selected) async {
  if (!Platform.isIOS) return <int>{};
  if (selected.isEmpty) {
    await clearDoseAlarms();
    return <int>{};
  }
  try {
    final now = DateTime.now();
    final values = alarmTimes(meds, selected, now);
    final limited = values.take(24).toList();
    final status = await _bridge.invokeMethod<String>('sync', limited);
    if (status == 'superseded') return <int>{};
    final upcoming =
        limited.where((v) => v > now.millisecondsSinceEpoch ~/ 1000);
    if (status != 'ok') {
      alarmNotice.value = status == 'denied'
          ? 'Alarm izni kapalı. Ayarlar → PharmaCare → Alarmlar.'
          : 'Tüm alarmlar doğrulanamadı. Alarm iznini ve planını kontrol et.';
    } else if (upcoming.isEmpty) {
      alarmNotice.value =
          'Önümüzdeki 60 gün için bekleyen alarm yok. Planı düzenli yenile.';
    } else {
      final last = DateTime.fromMillisecondsSinceEpoch(upcoming.last * 1000);
      alarmNotice.value =
          'Sistem alarmı • ${upcoming.length} saat planlandı. ${dateText(last)} ${clock(last)} öncesinde planı yenile.';
      return upcoming.toSet();
    }
  } catch (_) {
    alarmNotice.value =
        'Alarm eşitlemesi doğrulanamadı. Uygulamayı açıp yenile.';
  }
  return <int>{};
}
