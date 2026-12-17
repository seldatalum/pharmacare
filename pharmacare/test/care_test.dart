import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacare/care/domain.dart';
import 'package:pharmacare/care/alerts.dart';
import 'package:pharmacare/care/care.dart';
import 'domain_check.dart' as tests;

void main() {
  test('Türkçe plan, stok ve rapor', tests.main);
  test('Bildirimler ve bilgi kartları', () {
    final now = DateTime(2026, 12, 17, 11);
    final meds = [
      for (int i = 0; i < 3; i++)
        {
          'id': i + 1,
          'profile': 0,
          'stockCount': 14,
          'stockThreshold': 3,
          'form': ['Kapsül', 'Tablet', 'Damla'][i],
          'dosage': '',
          'category': 'Genel',
          'name': ['Örnek A', 'Örnek B', 'Örnek C'][i],
          'reminders': [
            {
              'id': i + 1,
              'time': ['08:00', '13:00', '22:30'][i],
              'createdAt': '2026-01-01',
              'startDay': '2026-01-01',
              'daysOfWeek': [1, 2, 3, 4, 5, 6, 7],
              'intervalDays': 1,
              'isActive': true,
              'dosageAmount': 1,
              'repeatAfter': 10,
              'doseLogs': i < 2
                  ? [
                      {'day': day(now), 'status': 'taken'}
                    ]
                  : []
            }
          ]
        }
    ];
    final scheduled = tickets(1, meds, now, {0: 'Kendim'});
    tests.verify(
        scheduled.length == 60 &&
            !scheduled.any((t) => t.payload == '1|1|${day(now)}'),
        '60 bildirim ve tamamlanmış kayıt');
    final expired = tickets(
        1,
        [
          {'id': 30, 'expiryDate': day(shift(now, 33))}
        ],
        now,
        {});
    tests.verify(
        expired.length == 3, 'Son kullanma tarihinden 30, 15, 7 gün önce');
    tests.verify(
        answer('İbuprofen', 'Ne kadar almalıyım?').contains('yanıt yok'),
        'Doz kararı yok');
  });
}
