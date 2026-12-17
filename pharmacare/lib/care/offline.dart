import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import 'domain.dart';

const vault = FlutterSecureStorage();
String scope(int uid) =>
    'pc21_${base64Url.encode(utf8.encode(AppConstants.baseUrl))}_${uid}_';
bool disconnected(Object e) =>
    e is DioException &&
    e.response == null &&
    [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.connectionError
    ].contains(e.type);

Future<void> cachePlan(int uid, RowData state) async {
  final slim = {
    'meds': state['meds'],
    'members': state['members'],
    'links': [],
    'ai': false,
    'mail': false
  };
  await vault.write(key: '${scope(uid)}snapshot', value: jsonEncode(slim));
}

Future<RowData?> lastPlan(int uid) async {
  final raw = await vault.read(key: '${scope(uid)}snapshot');
  return raw == null ? null : jsonDecode(raw) as RowData;
}

Future<List<RowData>> pending(int uid) async {
  final all = await vault.readAll();
  return [
    for (final e in all.entries)
      if (e.key.startsWith('${scope(uid)}event_'))
        jsonDecode(e.value) as RowData
  ];
}

String eventKey(int uid, RowData e) =>
    '${scope(uid)}event_${e["id"]}_${e["day"]}';
Future<void> rememberDose(
    int uid, int id, String date, String status, int? minutes) async {
  final at = DateTime.now();
  final e = <String, dynamic>{
    'id': id,
    'day': date,
    'status': status,
    'loggedAt': at.toUtc().toIso8601String(),
    if (minutes != null)
      'snoozeUntil':
          at.add(Duration(minutes: minutes)).toUtc().toIso8601String()
  };
  final k = eventKey(uid, e);
  final old = await vault.read(key: k);
  if (old != null && jsonDecode(old)['status'] != 'snoozed') return;
  await vault.write(key: k, value: jsonEncode(e));
}

void overlayEvents(RowData data, List<RowData> changes) {
  for (final m in rows(data['meds'])) {
    for (final r in rows(m['reminders'])) {
      final logs = rows(r['doseLogs']).toList();
      for (final e in changes.where((v) => v['id'] == r['id'])) {
        final same = logs.where((l) => logDay(l) == e['day']);
        if (same.any((l) => l['status'] != 'snoozed')) continue;
        logs.removeWhere((l) => logDay(l) == e['day']);
        logs.insert(
            0, {...e, 'pendingSync': true, 'amount': r['dosageAmount']});
        if (e['status'] == 'taken')
          m['stockCount'] =
              ((m['stockCount'] as int) - (r['dosageAmount'] as int))
                  .clamp(0, 999999);
      }
      r['doseLogs'] = logs;
    }
  }
}

Future<int> flushEvents(int uid, Dio api, String token) async {
  int conflicts = 0;
  for (final e in await pending(uid)) {
    final p = await SharedPreferences.getInstance();
    if (p.getString(AppConstants.tokenKey) != token) break;
    if (e['status'] == 'snoozed') {
      // Snoozes already run on the device. Never restart an expired delay on the server.
      if (DateTime.parse(e['snoozeUntil']).isAfter(DateTime.now())) continue;
    } else {
      try {
        final r = await api.post("/care/dose/${e['id']}",
            data: {'day': e['day'], 'status': e['status']});
        if (r.data['data']['status'] != e['status']) conflicts++;
      } on DioException catch (err) {
        if (![400, 403, 404, 409].contains(err.response?.statusCode)) rethrow;
        // Retain rejected records locally for inspection.
        await vault.write(
            key: '${scope(uid)}rejected_${e["id"]}_${e["day"]}',
            value: jsonEncode(e));
        conflicts++;
      }
    }
    final k = eventKey(uid, e);
    if (await vault.read(key: k) == jsonEncode(e)) await vault.delete(key: k);
  }
  return conflicts;
}
