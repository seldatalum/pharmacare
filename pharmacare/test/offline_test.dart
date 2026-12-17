import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacare/care/offline.dart';
import 'package:pharmacare/care/domain.dart';
import 'package:pharmacare/care/care.dart';
import 'package:pharmacare/care/alerts.dart';

void main() {
  test('Çevrimdışı kuyruk hesaplara ayrılır ve aynı kayıt iki kez gönderilmez',
      () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'demo'});
    final now = DateTime.now();
    final meds = <RowData>[];
    FlutterSecureStorage.setMockInitialValues({});
    await cachePlan(1, {
      'meds': meds,
      'members': [],
      'links': [
        {'private': 1}
      ]
    });
    verify((await lastPlan(1))!['links'].isEmpty && await lastPlan(2) == null,
        'Profile isolation');
    await rememberDose(1, 3, day(now), 'taken', null);
    await rememberDose(1, 3, day(now), 'skipped', null);
    verify((await pending(1)).single['status'] == 'taken',
        'Pending first write wins');
    final client = Dio();
    int sent = 0;
    client.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      sent++;
      h.resolve(Response(requestOptions: o, statusCode: 200, data: {
        'data': {'status': 'taken'}
      }));
    }));
    await flushEvents(1, client, 'demo');
    await flushEvents(1, client, 'demo');
    verify(
        sent == 1 && (await pending(1)).isEmpty, 'Queue replay exactly once');
  });

  test('Yerel işlem tekrar işlendiğinde stok yalnızca bir kez düşer', () {
    final r = <String, dynamic>{
      'id': 7,
      'dosageAmount': 2,
      'doseLogs': <RowData>[]
    };
    final m = <String, dynamic>{
      'stockCount': 9,
      'reminders': [r]
    };
    final data = <String, dynamic>{
      'meds': [m]
    };
    final event = <String, dynamic>{
      'id': 7,
      'day': '2026-12-18',
      'status': 'taken'
    };
    overlayEvents(data, [event, event]);
    expect(m['stockCount'], 7);
    expect(rows(r['doseLogs']).length, 1);
    overlayEvents(data, [
      {...event, 'status': 'skipped', 'day': '2026-12-19'}
    ]);
    expect(m['stockCount'], 7);
    expect(scope(1) != scope(2), true);
  });
  test('Günlük yedi planla bir haftalık ana bildirimler sığar', () {
    final start = DateTime(2026, 12, 18);
    final events = tickets(
        1,
        [
          {
            'profile': 0,
            'name': 'Demo',
            'reminders': [
              for (int i = 1; i <= 7; i++)
                {
                  'id': i,
                  'time': '0$i:00',
                  'createdAt': '2026-01-01',
                  'daysOfWeek': [1, 2, 3, 4, 5, 6, 7],
                  'intervalDays': 1,
                  'isActive': true,
                  'repeatAfter': 10
                }
            ]
          }
        ],
        start,
        {});
    expect(events.length, 60);
    expect(events.where((e) => e.key.endsWith('repeat')).length, 7);
    expect(events.last.at.isAfter(shift(start, 7)), true);
  });
  test('Form ve başlık', () {
    expect(displayName('ilaç'), 'İlaç');
    expect(defaultUnit('Sprey'), 'püskürtme');
    expect(defaultUnit('Jel'), 'g');
  });
}

void verify(bool value, String label) => expect(value, true, reason: label);
