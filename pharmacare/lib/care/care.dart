import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:file_picker/file_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/network/api_service.dart';
import '../presentation/providers/auth_provider.dart';
import 'domain.dart';
import 'start.dart';
import 'alerts.dart';
part 'cabinet.dart';
part 'journal.dart';
part 'people.dart';
part 'guide.dart';

const forms = [
  'Tablet',
  'Kapsül',
  'Şurup',
  'Damla',
  'Merhem',
  'Sprey',
  'Enjeksiyon',
  'Jel',
  'Krem',
  'Diğer'
];
IconData symbol(String? form) => switch (form) {
      'Tablet' => Icons.medication_rounded,
      'Kapsül' => Icons.medication_liquid_outlined,
      'Şurup' => Icons.liquor_rounded,
      'Damla' => Icons.water_drop_outlined,
      'Sprey' => Icons.air,
      'Enjeksiyon' => Icons.vaccines_outlined,
      'Merhem' || 'Krem' || 'Jel' => Icons.sanitizer_outlined,
      _ => Icons.medical_services_outlined
    };
const gap = SizedBox(height: 12);
Widget space(double n) => SizedBox(width: n, height: n);
Widget bold(String s, [double size = 17, Color? color]) => Text(s,
    style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -.35,
        color: color,
        height: 1.24));
Widget note(String s) => Builder(
    builder: (c) => Text(s,
        style: TextStyle(
            fontSize: 14,
            height: 1.42,
            color: Theme.of(c).colorScheme.onSurfaceVariant)));
String problem(Object e) {
  if (e is DioException) {
    if (e.response?.statusCode == 401)
      return 'Oturum süren doldu. Çıkış yapıp tekrar giriş yap.';
    if (e.response?.statusCode == 403)
      return 'Paylaşım izni yok veya geri alındı.';
    if (e.response?.data is Map && e.response?.data['message'] is String)
      return e.response?.data['message'];
    if (e.response == null)
      return 'Sunucuya ulaşılamadı. Yerel ağ iznini ve bağlantını kontrol et.';
  }
  return 'İşlem tamamlanamadı. Bağlantıyı ve bilgileri kontrol et.';
}

Widget field(TextEditingController ctrl, String title,
        {bool number = false, int lines = 1, String? hint, Widget? suffix}) =>
    Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
            controller: ctrl,
            maxLines: lines,
            keyboardType: number ? TextInputType.number : null,
            decoration: InputDecoration(
                labelText: title, hintText: hint, suffixIcon: suffix)));
Widget tile(BuildContext c, IconData i) => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(
        color: Theme.of(c).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16)),
    child: Icon(i, color: Theme.of(c).colorScheme.primary));
Widget panel(Widget w, {double padding = 16, Color? color}) => Builder(
    builder: (c) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(padding),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
            color: color ?? Theme.of(c).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x07013031),
                  blurRadius: 15,
                  offset: Offset(0, 5))
            ]),
        child: w));
Future<T?> sheet<T>(BuildContext context, String title,
        Widget Function(BuildContext, StateSetter) body) =>
    showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (c) => StatefulBuilder(
            builder: (c, update) => SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    28 +
                        MediaQuery.viewInsetsOf(c).bottom +
                        MediaQuery.paddingOf(c).bottom),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [bold(title, 23), gap, body(c, update)]))));
Future<bool> confirm(BuildContext c, String title, String info,
        {String label = 'Onayla'}) async =>
    await showDialog<bool>(
        context: c,
        builder: (c) =>
            AlertDialog(title: Text(title), content: Text(info), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Vazgeç')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true), child: Text(label))
            ])) ??
    false;

class CareHome extends StatefulWidget {
  const CareHome({super.key});
  @override
  State<CareHome> createState() => _Care();
}

class _Care extends State<CareHome> with WidgetsBindingObserver {
  final api = ApiService().dio;
  int index = 0, profile = 0, link = 0, serial = 0;
  DateTime now = DateTime.now(),
      focus = midnight(DateTime.now()),
      from = shift(DateTime.now(), -6),
      until = midnight(DateTime.now());
  RowData? own, remote;
  bool loading = true, busy = false, refills = false;
  String? error, warning;
  String query = '', category = 'Tümü';
  final tts = FlutterTts();
  Timer? timer;
  int poll = 0;
  late int uid;
  late String user;
  ColorScheme get colors => Theme.of(context).colorScheme;
  List<RowData> get links => rows(own?['links']);
  Map<int, String> get people => {
        0: 'Kendim',
        for (final p in rows(own?['members']))
          p['id'] as int: p['name'] as String
      };
  List<RowData> get meds => link != 0
      ? rows(remote?['meds'])
      : rows(own?['meds']).where((m) => m['profile'] == profile).toList();
  String get person => link != 0
      ? shareTitle(links.firstWhere((l) => l['id'] == link, orElse: () => {}))
      : profile == 0
          ? user
          : people[profile] ?? user;
  String shareTitle(RowData l) =>
      l['family']?['name'] ?? l['owner']?['name'] ?? 'Paylaşım';
  void edit(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  void say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(message), behavior: SnackBarBehavior.floating));
  }

  @override
  void initState() {
    super.initState();
    final u = context.read<AuthProvider>().user!;
    uid = u.id!;
    user = u.name;
    WidgetsBinding.instance.addObserver(this);
    revisions.addListener(refresh);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = DateTime.now();
      if (day(n) != day(now) && day(focus) == day(now)) {
        focus = midnight(n);
        refresh();
      }
      if(index==0||n.minute!=now.minute){edit(()=>now=n);}else{now=n;}
      if (++poll % 45 == 0 &&
          links.any((l) => l['approved'] == true || l['ownerId'] == uid) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        refresh();
    });
    refresh();
  }

  @override
  void dispose() {
    serial++;
    timer?.cancel();
    revisions.removeListener(refresh);
    WidgetsBinding.instance.removeObserver(this);
    tts.stop().catchError((_)=>null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
    if (state == AppLifecycleState.paused && link != 0) {
      serial++;
      edit(() => remote = null);
    }
  }

  Future<void> refresh() async {
    final n = ++serial;
    try {
      final data = (await api.get('/care/state')).data as RowData;
      if (n != serial || !mounted) return;
      own = data;
      if (!people.containsKey(profile)) profile = 0;
      if (link != 0 &&
          !links.any((l) => l['id'] == link && l['approved'] == true)) {
        link = 0;
        profile = 0;
        remote = null;
        say('Paylaşım kapatıldı.');
      }
      if (link != 0) {
        final shared =
            await api.get('/care/state', queryParameters: {'link': link});
        if (n != serial || !mounted) return;
        remote = shared.data;
      }
      edit(() {
        loading = false;
        error = null;
      });
      await prefs.reload();
      if (prefs.getBool('missedAction_$uid') == true) {
        say('Bir bildirim işlemi doğrulanamadı. Zaman çizelgesini kontrol et.');
        await prefs.remove('missedAction_$uid');
      }
      if (n != serial || !mounted) return;
      try {
        final end = await syncAlerts(uid, rows(own?['meds']), people);
        edit(() => warning = end == null
            ? null
            : 'Bildirim kuyruğu dolu. ${dateText(end)} öncesinde uygulamayı yeniden aç.');
      } catch (_) {
        edit(() => warning =
            'Bildirimler planlanamadı. Profildeki izinleri kontrol et.');
      }
    } catch (e) {
      if (n == serial)
        edit(() {
          remote = null;
          loading = false;
          error = problem(e);
        });
    }
  }

  Future<bool> run(Future<dynamic> Function() op, {String? message}) async {
    if (busy) return false;
    edit(() => busy = true);
    try {
      await op();
      if (!mounted) return false;
      await refresh();
      if (message != null) say(message);
      return true;
    } catch (e) {
      say(problem(e));
      return false;
    } finally {
      edit(() => busy = false);
    }
  }

  Future<void> pickProfile() async {
    await sheet<void>(
        context,
        'Kimin planı?',
        (c, u) => Column(children: [
              for (final p in people.entries)
                ListTile(
                    leading: tile(c, Icons.person_outline),
                    title: Text(p.value),
                    trailing: profile == p.key && link == 0
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () {
                      Navigator.pop(c);
                      changeProfile(p.key, 0);
                    }),
              for (final l in links
                  .where((l) => l['viewerId'] == uid && l['approved'] == true))
                ListTile(
                    leading: tile(c, Icons.visibility_outlined),
                    title: Text(shareTitle(l)),
                    subtitle: const Text('Paylaşılan • salt okunur'),
                    onTap: () {
                      Navigator.pop(c);
                      changeProfile(0, l['id']);
                    }),
              ListTile(
                  leading: const Icon(Icons.group_add_outlined),
                  title: const Text('Aile ve paylaşım'),
                  onTap: () {
                    Navigator.pop(c);
                    edit(() => index = 3);
                  })
            ]));
  }

  void changeProfile(int p, int id) {
    edit(() {
      profile = p;
      link = id;
      remote = null;
      focus = midnight(now);
      query = '';
      category = 'Tümü';
      refills = false;
      index = 0;
    });
    refresh();
  }

  Future<void> action(Dose d, String status) async {
    int? minutes;
    if (status == 'snoozed') {
      minutes = await sheet<int>(
          context,
          'Ne kadar erteleyelim?',
          (c, u) => Column(children: [
                for (final n in [5, 10, 15, 30])
                  ListTile(
                      title: Text('$n dakika'),
                      leading: const Icon(Icons.snooze),
                      onTap: () => Navigator.pop(c, n))
              ]));
      if (minutes == null) return;
    } else if (!await confirm(
        context,
        status == 'taken' ? 'Aldım olarak kaydet?' : 'Atlandı olarak kaydet?',
        "${d.med['name']} · ${clock(d.at)}\n${status == 'taken' ? 'Stoktan ${d.r['dosageAmount']} birim düşülecek.' : 'Stok değişmeyecek.'}"))
      return;
    await run(() async {
      final r = await api.post("/care/dose/${d.r['id']}",
          data: {'day': day(d.at), 'status': status, 'minutes': minutes});
      say(r.data['duplicate'] == true
          ? 'Bu doz daha önce kaydedilmiş.'
          : 'Kayıt güncellendi.');
    });
  }

  Widget section(String title, [String? button, VoidCallback? onTap]) =>
      Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Row(children: [
            Expanded(child: bold(title, 20)),
            if (button != null)
              TextButton(onPressed: onTap, child: Text(button))
          ]));
  Widget week() {
    final start = shift(focus, 1 - focus.weekday);
    return Row(
        children: List.generate(7, (i) {
      final d = shift(start, i);
      final selected = day(d) == day(focus);
      return Expanded(
          child: Semantics(
              selected: selected,
              label: dateText(d),
              button: true,
              child: InkWell(
                  onTap: () => edit(() => focus = d),
                  child: AnimatedContainer(
                      duration: speed,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                          color: selected ? colors.primary : null,
                          borderRadius: BorderRadius.circular(20)),
                      child: Column(children: [
                        FittedBox(
                            child: Text(weekdays[i],
                                style: TextStyle(
                                    color: selected
                                        ? colors.onPrimary
                                        : colors.onSurfaceVariant,
                                    fontSize: 13))),
                        space(6),
                        bold('${d.day}', 18,
                            selected ? colors.onPrimary : colors.onSurface),
                        space(6),
                        CircleAvatar(
                            radius: 2.5,
                            backgroundColor: day(now) == day(d)
                                ? (selected ? colors.onPrimary : colors.primary)
                                : Colors.transparent)
                      ])))));
    }));
  }

  Widget hero() {
    final today = timeline(meds, now, now);
    final taken = today.where((d) => d.state == 'taken').length;
    final next = timeline(meds, shift(now, -1), shift(now, 31))
        .where((d) => !d.done && !d.next.isBefore(now))
        .firstOrNull;
    final left = next?.next.difference(now);
    final label = left == null
        ? 'Yaklaşan plan yok'
        : left.inDays >= 1
            ? '${left.inDays} gün ${left.inHours % 24} sa sonra'
            : '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)} kaldı';
    return Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(29),
            gradient: const LinearGradient(
                colors: [Color(0xff093c47), Color(0xff007568)],
                end: Alignment.bottomRight)),
        padding: const EdgeInsets.all(20),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            SizedBox.square(
                dimension: 86,
                child: Stack(alignment: Alignment.center, children: [
                  Positioned.fill(
                      child: TweenAnimationBuilder<double>(
                          tween: Tween(
                              begin: 0,
                              end: today.isEmpty ? 0 : taken / today.length),
                          duration: speed,
                          builder: (c, v, w) => CircularProgressIndicator(
                              value: v,
                              strokeCap: StrokeCap.round,
                              strokeWidth: 8,
                              color: mint,
                              backgroundColor: Colors.white24))),
                  Padding(
                      padding: const EdgeInsets.all(9),
                      child: FittedBox(
                          child:
                              bold('$taken/${today.length}', 23, Colors.white)))
                ])),
            space(20),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  bold('Bugün', 16, mint),
                  space(5),
                  bold(
                      today.isEmpty
                          ? 'Planın boş'
                          : taken == today.length
                              ? 'Tümü alındı'
                              : '$taken doz alındı',
                      22,
                      Colors.white),
                  space(3),
                  Text(
                      today.isEmpty
                          ? 'Yeni bir plan ekle.'
                          : '${today.where((d) => !d.done).length} bekliyor · ${today.where((d) => d.state == 'skipped').length} atlandı',
                      style: const TextStyle(color: Colors.white, fontSize: 14))
                ]))
          ]),
          const Divider(color: Colors.white24, height: 34),
          Row(children: [
            const Icon(Icons.schedule_rounded, color: mint),
            space(10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  if (next != null)
                    bold("Sırada · ${next.med['name']} • ${clock(next.next)}",
                        17, Colors.white),
                  Text(label,
                      style: const TextStyle(fontSize: 15, color: Colors.white))
                ]))
          ])
        ]));
  }

  Widget doseCard(Dose d) {
    final done = d.done;
    final text = switch (d.state) {
      'taken' => 'Alındı',
      'skipped' => 'Atlandı',
      'snoozed' => 'Ertelendi • ${clock(d.next)}',
      _ => d.next.isBefore(now) ? 'Yanıt bekleniyor' : 'Planlandı'
    };
    return panel(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        tile(context, symbol(d.med['form'])),
        space(12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          bold(d.med['name'], 18),
          note(
              "${d.med['form']} · ${d.log?['amount'] ?? d.r['dosageAmount']} birim ${d.med['dosage']}")
        ])),
        bold(clock(d.at), 17, colors.primary)
      ]),
      gap,
      Row(children: [
        Icon(done ? Icons.check_circle_outline : Icons.access_time,
            size: 18, color: colors.primary),
        space(6),
        Expanded(child: Text(text)),
        if (link == 0 && d.r['isActive'] == true)
          IconButton(
              tooltip: 'Planı durdur',
              onPressed: () async {
                if (await confirm(context, 'Planı durdur?',
                    'Bu saatin gelecek bildirimleri iptal edilir. Geçmiş kayıtların korunur.'))
                  await run(() => api.post("/care/stop/${d.r['id']}"));
              },
              icon: const Icon(Icons.more_horiz))
      ]),
      if (!done &&
          link == 0 &&
          day(d.at) == day(now) &&
          d.r['isActive'] == true)
        Wrap(spacing: 5, runSpacing: 6, children: [
          FilledButton(
              onPressed: () => action(d, 'taken'), child: const Text('Aldım')),
          OutlinedButton(
              onPressed: () => action(d, 'snoozed'),
              child: const Text('Ertele')),
          TextButton(
              onPressed: () => action(d, 'skipped'),
              child: const Text('Atladım'))
        ])
    ]));
  }

  List<Widget> dashboard() {
    final list = timeline(meds, focus, focus);
    final low =
        meds.where((m) => m['stockCount'] <= m['stockThreshold']).toList();
    return [
      hero(),
      if (link == 0) ...[
        gap,
        Wrap(spacing: 10, runSpacing: 6, children: [
          FilledButton.icon(
              onPressed: () => medicine(),
              icon: const Icon(Icons.add),
              label: const Text('İlaç ekle')),
          OutlinedButton.icon(
              onPressed: () => plan(),
              icon: const Icon(Icons.alarm_add),
              label: const Text('Plan ekle'))
        ])
      ],
      if (low.isNotEmpty) ...[
        gap,
        panel(
            ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: bold('Kritik stok • ${low.length}'),
                subtitle: Text(low.map((e) => e['name']).join(', ')),
                onTap: () => edit(() {
                      index = 1;
                      refills = true;
                    })),
            padding: 0,
            color: colors.tertiaryContainer)
      ],
      Row(children: [
        Expanded(
            child: TextButton.icon(
                onPressed: () async {
                  final date = await calendar(focus);
                  if (date != null) edit(() => focus = date);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(dateText(focus)))),
        IconButton(
            onPressed: () => edit(() => focus = shift(focus, -7)),
            icon: const Icon(Icons.chevron_left)),
        IconButton(
            onPressed: () => edit(() => focus = shift(focus, 7)),
            icon: const Icon(Icons.chevron_right))
      ]),
      week(),
      section(day(now) == day(focus) ? 'Bugünün akışı' : 'Günlük plan', 'Bugün',
          () => edit(() => focus = midnight(now))),
      if (list.isEmpty)
        panel(Column(children: [
          tile(context, Icons.event_available_outlined),
          gap,
          bold('Bu gün için plan yok'),
          if (link == 0)
            TextButton(
                onPressed: () => plan(),
                child: const Text('Hatırlatıcı oluştur'))
        ])),
      ...list.map(doseCard)
    ];
  }

  Future<DateTime?> calendar(DateTime initial) => showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200));
  @override
  Widget build(BuildContext context) {
    final titles = [
      'Bugün',
      'İlaç dolabım',
      'Raporlar',
      'Aile ve bakım',
      'Profil'
    ];
    final labels = ['Bugün', 'Dolap', 'Rapor', 'Aile', 'Profil'];
    final icons = [
      Icons.home_rounded,
      Icons.medical_services_outlined,
      Icons.bar_chart_rounded,
      Icons.people_outline,
      Icons.person_outline
    ];
    return Scaffold(
        bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            labelBehavior: simple
                ? NavigationDestinationLabelBehavior.onlyShowSelected
                : NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (i) => edit(() => index = i),
            destinations: [
              for (int i = 0; i < 5; i++)
                NavigationDestination(icon: Icon(icons[i]), label: labels[i])
            ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 690),
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                          child: Row(children: [
                            InkWell(
                                onTap: () => edit(() => index = 4),
                                child: avatar(23)),
                            space(12),
                            Expanded(
                                child: InkWell(
                                    onTap: pickProfile,
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          note(index == 0
                                              ? 'Merhaba, $person'
                                              : titles[index]),
                                          Row(children: [
                                            Flexible(
                                                child: bold(
                                                    index == 0 &&
                                                            profile == 0 &&
                                                            link == 0
                                                        ? 'Kendi planım'
                                                        : person,
                                                    19)),
                                            const Icon(Icons.expand_more)
                                          ])
                                        ]))),
                            IconButton(
                                tooltip: 'İlaç rehberi',
                                onPressed: guide,
                                icon: const Icon(Icons.auto_stories_outlined)),
                            IconButton(
                                tooltip: 'Yenile',
                                onPressed: refresh,
                                icon: const Icon(Icons.refresh_rounded))
                          ])),
                      if (busy) const LinearProgressIndicator(),
                      Expanded(
                          child: RefreshIndicator(
                              onRefresh: refresh,
                              child: AnimatedSwitcher(
                                  duration: speed,
                                  child: ListView(
                                      key: ValueKey('$index/$link/$profile'),
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 4, 16, 34),
                                      children: [
                                        if (error != null)
                                          panel(Column(children: [
                                            Text(error!),
                                            TextButton(
                                                onPressed: refresh,
                                                child:
                                                    const Text('Yeniden dene')),
                                            TextButton(
                                                onPressed: () => context
                                                    .read<AuthProvider>()
                                                    .logout(),
                                                child:
                                                    const Text('Oturumu kapat'))
                                          ])),
                                        if (loading && error == null)
                                          const Center(
                                              child:
                                                  CircularProgressIndicator()),
                                        if (link != 0)
                                          panel(
                                              ListTile(
                                                  title: const Text(
                                                      'Salt okunur paylaşım'),
                                                  trailing: TextButton(
                                                      onPressed: () =>
                                                          changeProfile(0, 0),
                                                      child: const Text(
                                                          'Geri dön'))),
                                              padding: 0),
                                        if (warning != null && index == 4)
                                          panel(Text(warning!)),
                                        if (own != null &&
                                            (link == 0 ||
                                                remote != null ||
                                                index >= 3))
                                          ...switch (index) {
                                            0 => dashboard(),
                                            1 => cabinet(),
                                            2 => journal(),
                                            3 => family(),
                                            _ => profilePage()
                                          }
                                      ]))))
                    ])))));
  }
}
