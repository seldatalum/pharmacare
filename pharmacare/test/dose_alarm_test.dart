import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacare/care/dose_alarms.dart';
import 'package:pharmacare/care/domain.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2027, 1, 1, 8);
  int stamp(int h, [int m = 0]) =>
      DateTime(2027, 1, 1, h, m).millisecondsSinceEpoch ~/ 1000;
  RowData plan(int id, String time,
          {bool active = true, List<RowData> logs = const []}) =>
      {
        'id': id,
        'time': time,
        'isActive': active,
        'createdAt': '2026-12-31',
        'startDay': '2027-01-01',
        'intervalDays': 2,
        'daysOfWeek': [1, 2, 3, 4, 5, 6, 7],
        'doseLogs': logs
      };
  List<RowData> meds(List<RowData> plans) => [
        {'reminders': plans}
      ];
  test('Alarms off by default and separated by account and reminder', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    final m = meds([plan(1, '09:00'), plan(2, '20:00')]);
    expect(selectedAlarms(p, 1, m), isEmpty);
    await p.setBool(alarmKey(1, 1), true);
    expect(selectedAlarms(p, 1, m), {1});
    expect(selectedAlarms(p, 2, m), isEmpty);
    expect(alarmTimes(m, {}, now), isEmpty);
  });
  test('One alarm per time and only selected hours, respects day interval', () {
    final a = alarmTimes(
        meds([plan(1, '09:00'), plan(2, '09:00'), plan(3, '20:00')]),
        {1, 2},
        now);
    expect(a.first, stamp(9));
    expect(a[1], stamp(9) + 2 * 86400);
  });
  test('Completed, skipped, stopped and past hours do not ring', () {
    final a = alarmTimes(
        meds([
          plan(1, '09:00', logs: [
            {'day': day(now), 'status': 'taken'}
          ]),
          plan(2, '10:00', logs: [
            {'day': day(now), 'status': 'skipped'}
          ]),
          plan(3, '11:00', active: false),
          plan(4, '07:30')
        ]),
        {1, 2, 3, 4},
        now);
    expect(a.first, stamp(7, 30) + 2 * 86400);
    expect(
        alarmTimes(meds([plan(3, '11:00', active: false)]), {3}, now), isEmpty);
  });
  test('Snoozed alarm replaces the original time', () {
    final a = alarmTimes(
        meds([
          plan(5, '09:00', logs: [
            {
              'day': day(now),
              'status': 'snoozed',
              'snoozeUntil': '2027-01-01T09:15:00'
            }
          ])
        ]),
        {5},
        now);
    expect(a.first, stamp(9, 15));
    expect(a, isNot(contains(stamp(9))));
  });
}
