typedef RowData = Map<String, dynamic>;
bool enDates = false;
List<String> get weekdays => enDates
    ? const ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    : const ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
List<String> get months => enDates
    ? const [
        "January",
        "February",
        "March",
        "April",
        "May",
        "June",
        "July",
        "August",
        "September",
        "October",
        "November",
        "December"
      ]
    : const [
        'Ocak',
        'Şubat',
        'Mart',
        'Nisan',
        'Mayıs',
        'Haziran',
        'Temmuz',
        'Ağustos',
        'Eylül',
        'Ekim',
        'Kasım',
        'Aralık'
      ];
String two(int n) => n.toString().padLeft(2, '0');
String day(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
String dateText(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';
String clock(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
DateTime midnight(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime shift(DateTime d, int i) => DateTime(d.year, d.month, d.day + i);
int distance(DateTime d, DateTime start) => DateTime.utc(d.year, d.month, d.day)
    .difference(DateTime.utc(start.year, start.month, start.day))
    .inDays;
List<RowData> rows(dynamic list) => ((list ?? []) as List).cast<RowData>();
bool dueOn(RowData r, DateTime d) {
  final start = DateTime.parse(r['startDay'] ?? r['createdAt']).toLocal();
  final delta = distance(d, start);
  return delta >= 0 &&
      r['isActive'] == true &&
      delta % (r['intervalDays'] ?? 1) == 0 &&
      r['daysOfWeek'].contains(d.weekday);
}

class Dose {
  final RowData med, r;
  final DateTime at;
  final RowData? log;
  Dose(this.med, this.r, this.at, this.log);
  String get state => log?['status'] ?? 'pending';
  bool get done => state == 'taken' || state == 'skipped';
  DateTime get next =>
      DateTime.tryParse(log?['snoozeUntil'] ?? '')?.toLocal() ?? at;
}

String logDay(RowData l) =>
    l['day'] ?? day(DateTime.parse(l['loggedAt']).toLocal());
List<Dose> timeline(List<RowData> meds, DateTime from, DateTime until) {
  final all = <Dose>[];
  for (final m in meds) {
    for (final r in rows(m['reminders'])) {
      final logs = {for (final l in rows(r['doseLogs']).reversed) logDay(l): l};
      final time = r['time'].toString().split(':');
      if (time.length < 2) continue;
      for (var d = midnight(from); !d.isAfter(until); d = shift(d, 1)) {
        final l = logs[day(d)];
        final start =
            r['startDay'] ?? day(DateTime.parse(r['createdAt']).toLocal());
        final wasActive = r['endDay'] != null &&
            day(d).compareTo(r['endDay']) < 0 &&
            day(d).compareTo(start) >= 0 &&
            dueOn({...r, 'isActive': true}, d);
        if (l == null && !dueOn(r, d) && !wasActive) continue;
        final at = DateTime(d.year, d.month, d.day,
            int.tryParse(time.first) ?? 0, int.tryParse(time[1]) ?? 0);
        if (l == null &&
            at.isBefore(DateTime.parse(r['createdAt'])
                .toLocal()
                .subtract(const Duration(minutes: 1)))) continue;
        all.add(Dose(m, r, at, l));
      }
    }
  }
  all.sort((a, b) => a.next.compareTo(b.next));
  return all;
}

DateTime? emptyDate(RowData med, DateTime now) {
  var left = med['stockCount'] as int;
  if (left <= 0) return now;
  for (final d in timeline([med], now, shift(now, 365))) {
    if (!d.done && !d.next.isBefore(now)) {
      left -= d.r['dosageAmount'] as int;
      if (left <= 0) return d.next;
    }
  }
  return null;
}

class Stats {
  final List<Dose> events;
  Stats(List<Dose> all, DateTime now)
      : events = all.where((d) => d.done || !d.next.isAfter(now)).toList();
  int get taken => events.where((e) => e.state == 'taken').length;
  int get skipped => events.where((e) => e.state == 'skipped').length;
  int get missed => events.length - taken - skipped;
  String get rate =>
      events.isEmpty ? '—' : '%${(taken * 100 / events.length).round()}';
  String get forgotten {
    final counts = <String, int>{};
    for (final d in events.where((d) => !d.done)) {
      counts.update(clock(d.at), (v) => v + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return '—';
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  String get summary => enDates
      ? events.isEmpty
          ? 'No doses due in this period.'
          : '${events.length} due, $taken taken, $skipped skipped and $missed unanswered. Recorded as taken: $rate.${missed > 0 ? " Most frequent unanswered time: $forgotten." : ""}'
      : events.isEmpty
          ? 'Bu aralıkta zamanı gelmiş doz yok.'
          : '${events.length} dozdan $taken alındı, $skipped atlandı. $missed doz için yanıt yok. Uyum $rate.${missed > 0 ? " En sık yanıtsız kalan saat $forgotten." : ""}';
}

class PlanDraft {
  final List<String> times;
  final List<int> days;
  final int interval;
  PlanDraft(this.times, this.days, this.interval);
}

PlanDraft parsePlan(String raw) {
  final s = raw.replaceAll('İ', 'i').toLowerCase().replaceAll('’', "'");
  final days = <int>[];
  for (final pair in [
    'pazartesi',
    'salı',
    'çarşamba',
    'perşembe',
    'cuma',
    'cumartesi',
    'pazar'
  ].asMap().entries) {
    if (RegExp('(^|[^a-zçğıöşü])${pair.value}(?![a-zçğıöşü])').hasMatch(s))
      days.add(pair.key + 1);
  }
  if (s.contains('hafta içi')) {
    days
      ..clear()
      ..addAll([1, 2, 3, 4, 5]);
  }
  if (s.contains('hafta son')) {
    days
      ..clear()
      ..addAll([6, 7]);
  }
  final step = int.tryParse(
          RegExp(r'(\d+)\s*günde\s*bir').firstMatch(s)?.group(1) ?? '') ??
      (s.contains('gün aşırı') ? 2 : 1);
  final times = <String>{};
  for (final m in RegExp(
          r"(?<![\d:,.])(?:(sabah|akşam|gece|öğleden sonra|öğle)\s*)?(saat\s*)?(\d{1,2})(?:[:.](\d{2}))?(?![\d:.,]\d|\s*(?:mg|ml|gün|saatte|adet|tablet|kapsül|damla))")
      .allMatches(s)) {
    if (m[1] == null &&
        m[2] == null &&
        m[4] == null &&
        !RegExp(r"^'?(da|de|ta|te)\b").hasMatch(s.substring(m.end))) continue;
    var h = int.parse(m[3]!);
    final min = int.parse(m[4] ?? '0');
    if (m[1] != null && m[1] != 'sabah' && h < 12) h += 12;
    if (m[1] == 'gece' && h == 12) h = 0;
    if (h < 24 && min < 60) times.add('${two(h)}:${two(min)}');
  }
  return PlanDraft(times.toList()..sort(),
      days.isEmpty ? [1, 2, 3, 4, 5, 6, 7] : days, step.clamp(1, 365));
}
