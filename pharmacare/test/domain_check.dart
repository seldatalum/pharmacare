import 'package:pharmacare/care/domain.dart';

void verify(bool condition, String label) {
  if (!condition) throw StateError(label);
  print('OK $label');
}

void main() {
  final n = DateTime(2026, 12, 17, 10);
  final plan = parsePlan("Her sabah saat 9'da ve akşam 8'de ilacımı hatırlat.");
  verify(plan.times.join(',') == '09:00,20:00', '09:00 ve 20:00');
  verify(parsePlan('Pazartesi ve cuma 07:30').days.join(',') == '1,5',
      'Hafta günleri');
  verify(parsePlan('Gün aşırı saat 08.15').interval == 2, 'Gün aralığı');
  verify(parsePlan('500 mg tablet').times.isEmpty, 'Miktar saat sayılmaz');
  final r = {
    'time': '09:00',
    'createdAt': '2026-01-01',
    'startDay': '2026-12-17',
    'daysOfWeek': [1, 2, 3, 4, 5, 6, 7],
    'isActive': true,
    'intervalDays': 2,
    'dosageAmount': 1,
    'doseLogs': [
      {'status': 'taken', 'day': day(n)}
    ]
  };
  final m = {
    'stockCount': 2,
    'reminders': [r]
  };
  final events = timeline([m], shift(n, -1), shift(n, 4));
  verify(events.length == 3, 'Başlangıç ve aralık');
  verify(Stats(events, n).rate == '%100', 'Gelecekteki dozları hariç tut');
  verify(day(emptyDate(m, n)!) == '2026-12-21', 'Tahmini bitiş');
  verify(Stats(events, shift(n, 5)).forgotten == '09:00', 'Yanıtsız saat');
}
