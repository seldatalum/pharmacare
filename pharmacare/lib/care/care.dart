import 'dose_alarms.dart';
import 'login_memory.dart';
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
import 'offline.dart';
import '../core/constants/app_constants.dart';
part 'extras.dart';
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
const _indigo = Color(0xff527ad6);
const _sky = Color(0xff3296ec);
const _jade = Color(0xff11b797);
const _rose = Color(0xffef6189);
const _amber = Color(0xfff59943);
const _iris = Color(0xffac66ee);

Color _formTint(String? form) => switch (form) {
      'Tablet' => _indigo,
      'Kapsül' => _rose,
      'Şurup' => _amber,
      'Sprey' || 'Damla' => _sky,
      'Merhem' || 'Krem' || 'Jel' => _jade,
      _ => _iris,
    };

Widget tile(BuildContext c, IconData i, [Color tint = _indigo]) {
  final dark = Theme.of(c).brightness == Brightness.dark;
  return Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
        color: tint.withAlpha(dark ? 42 : 25),
        borderRadius: BorderRadius.circular(11)),
    child: Icon(i,
        color: Color.lerp(
            tint, dark ? Colors.white : Colors.black, dark ? .56 : .36)),
  );
}

Widget panel(Color tint, Widget w, {double padding = 16, Color? color}) =>
    Builder(
        builder: (c) => Container(
            width: double.infinity,
            padding: EdgeInsets.all(padding),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
                color: color ?? Theme.of(c).colorScheme.surface,
                border: Border.all(
                    color: Theme.of(c).colorScheme.onSurface.withAlpha(22)),
                borderRadius: BorderRadius.circular(16)),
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
        {String? label}) async =>
    await showDialog<bool>(
        context: c,
        builder: (c) =>
            AlertDialog(title: Text(title), content: Text(info), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(lang('Vazgeç', 'Cancel'))),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(label ?? lang("Onayla", "Confirm")))
            ])) ??
    false;

Widget quickAction(
    BuildContext context, IconData? icon, String label, VoidCallback? onTap,
    {bool primary = false}) {
  final c = Theme.of(context).colorScheme;
  final dark = c.brightness == Brightness.dark;
  return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
          backgroundColor: primary ? c.primary : c.surface,
          foregroundColor: primary ? c.onPrimary : c.primary,
          side: primary
              ? null
              : BorderSide(color: c.primary.withAlpha(dark ? 104 : 82)),
          minimumSize: Size(44, simple ? 48 : 36),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding:
              EdgeInsets.symmetric(horizontal: simple ? 14 : 10, vertical: 7),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 18), space(5)],
        Flexible(
            child: Text(label,
                style: TextStyle(
                    fontSize: simple ? 16 : 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -.15)))
      ]));
}

class QuickActions extends StatelessWidget {
  final VoidCallback? add, plan;
  final VoidCallback assistant;
  const QuickActions({super.key, this.add, this.plan, required this.assistant});
  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 2, children: [
        if (add != null)
          quickAction(context, Icons.add_rounded,
              lang('İlaç ekle', 'Add medicine'), add,
              primary: true),
        if (plan != null)
          quickAction(context, Icons.alarm_add_rounded,
              lang('Plan ekle', 'Add plan'), plan),
        quickAction(context, Icons.menu_book_outlined,
            lang('Asistan', 'Assistant'), assistant)
      ]);
}

ButtonStyle doseActionStyle(ColorScheme c, String key) {
  final main = key == 'taken';
  final ink = key == 'skipped' ? c.error : c.primary;
  return FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      minimumSize: Size(44, simple ? 50 : 38),
      foregroundColor: main ? c.onPrimary : ink,
      backgroundColor: main
          ? c.primary
          : ink.withAlpha(c.brightness == Brightness.dark ? 29 : 17),
      side: main ? null : BorderSide(color: ink.withAlpha(93)));
}

class CareHome extends StatefulWidget {
  const CareHome({super.key});
  @override
  State<CareHome> createState() => _Care();
}

class _Care extends State<CareHome> with WidgetsBindingObserver {
  bool offline = false;
  int waitingCount = 0;
  int? reportMedicine;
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
        0: lang('Kendim', 'Me'),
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
      if (index == 0 || n.minute != now.minute) {
        edit(() => now = n);
      } else {
        now = n;
      }
      if (!busy &&
          ++poll % 45 == 0 &&
          (offline || waitingCount > 0 || links.isNotEmpty) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        refresh();
    });
    restoreThenRefresh();
  }

  Future<void> restoreThenRefresh() async {
    try {
      final saved = await lastPlan(uid);
      if (saved != null && mounted && serial == 0) await useCache(saved);
    } catch (_) {}
    if (mounted) await refresh();
  }

  Future<void> useCache(RowData data) async {
    final changes = await pending(uid);
    overlayEvents(data, changes);
    if (!mounted) return;
    edit(() {
      own = data;
      remote = null;
      link = 0;
      if (!people.containsKey(profile)) profile = 0;
      waitingCount = changes.length;
      offline = true;
      loading = false;
      error = null;
    });
  }

  @override
  void dispose() {
    serial++;
    timer?.cancel();
    revisions.removeListener(refresh);
    WidgetsBinding.instance.removeObserver(this);
    tts.stop().catchError((_) => null);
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

  bool _leaving = false;
  Future<void> signOut() async {
    if (_leaving || !mounted) return;
    if (busy) {
      say(lang('İşlemin bitmesini bekle.',
          'Wait for the current action to finish.'));
      return;
    }
    _leaving = true;
    try {
      final auth = context.read<AuthProvider>();
      if (await confirmSignOut(context, auth.user?.email ?? '',
              waiting: waitingCount) &&
          mounted &&
          auth.user?.id == uid) {
        serial++;
        await auth.logout();
      }
    } finally {
      _leaving = false;
    }
  }

  Future<void> refresh() async {
    if (!mounted) return;
    final n = ++serial;
    try {
      final token = prefs.getString(AppConstants.tokenKey) ?? '';
      try {
        final rejected = await flushEvents(uid, api, token);
        if (rejected > 0)
          say('Bazı kayıtlar sunucudaki planla çakıştı. Geçmişi kontrol et.');
      } on DioException {
        rethrow;
      } catch (_) {
        say('Çevrimdışı depolama açılamadı.');
      }
      if (n != serial || !mounted) return;
      final data = (await api.get('/care/state',
              options: Options(receiveTimeout: const Duration(seconds: 7))))
          .data as RowData;
      if (n != serial || !mounted) return;
      offline = false;
      try {
        for (final m in rows(data['meds'])) {
          final k = 'pc.capacity.$uid.${m["id"]}';
          final n = m['stockCount'] as int;
          final photoKey = 'pc.photo.$uid.${m["id"]}';
          if (!prefs.containsKey(photoKey)) {
            final root = await getApplicationSupportDirectory();
            final dir = Directory('${root.path}/care/$uid/med-${m["id"]}');
            if (await dir.exists()) {
              final photos = dir
                  .listSync()
                  .whereType<File>()
                  .where((f) => f.path.split('/').last.startsWith('Kutu-'))
                  .toList()
                ..sort((a, b) => b.path.compareTo(a.path));
              if (photos.isNotEmpty)
                await prefs.setString(photoKey, photos.first.path);
            }
          }
          if (n > (prefs.getInt(k) ?? 0)) await prefs.setInt(k, n);
        }
        await cachePlan(uid, data);
        final changes = await pending(uid);
        waitingCount = changes.length;
        overlayEvents(data, changes);
      } catch (_) {
        say('Bu cihazda çevrimdışı kayıt kullanılamıyor.');
      }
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
      await updateWidget();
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
            : 'Sonraki hatırlatmaları planlamak için ${dateText(end)} öncesinde uygulamayı yeniden aç.');
      } catch (_) {
        edit(() => warning =
            'Bildirimler planlanamadı. Profildeki izinleri kontrol et.');
      }
    } catch (e) {
      if (n == serial && mounted && disconnected(e) && link == 0) {
        try {
          final saved = await lastPlan(uid);
          if (saved != null && mounted && n == serial) {
            await useCache(saved);
            await updateWidget();
            try {
              await syncAlerts(uid, rows(own?['meds']), people);
            } catch (_) {}
            return;
          }
        } catch (_) {}
      }
      if (n == serial)
        edit(() {
          remote = null;
          if (e is DioException && e.response?.statusCode == 401) own = null;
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
                  title: Text(lang('Aile ve paylaşım', 'Family and sharing')),
                  onTap: () {
                    Navigator.pop(c);
                    edit(() => index = 3);
                  })
            ]));
  }

  void changeProfile(int p, int id) {
    edit(() {
      reportMedicine = null;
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
          lang('Ne kadar erteleyelim?', 'Snooze for how long?'),
          (c, u) => Column(children: [
                for (final n in [5, 10, 15, 30])
                  ListTile(
                      title: Text(lang('$n dakika', '$n minutes')),
                      leading: const Icon(Icons.snooze),
                      onTap: () => Navigator.pop(c, n))
              ]));
      if (minutes == null) return;
    } else if (!await confirm(
        context,
        status == 'taken'
            ? lang('Aldım olarak kaydet?', 'Mark as taken?')
            : lang('Atlandı olarak kaydet?', 'Mark as skipped?'),
        "${d.med['name']} · ${clock(d.at)}\n${status == 'taken' ? 'Stoktan ${d.r['dosageAmount']} ${unit(d.med)} düşülecek.' : lang('Stok değişmeyecek.', 'Stock will not change.')}"))
      return;
    if (!mounted || link != 0) return;
    await run(() async {
      try {
        if (offline)
          throw DioException(
              requestOptions: RequestOptions(path: 'offline'),
              type: DioExceptionType.connectionError);
        final r = await api.post("/care/dose/${d.r['id']}",
            data: {'day': day(d.at), 'status': status, 'minutes': minutes});
        say(r.data['duplicate'] == true
            ? lang('Bu doz daha önce kaydedilmiş.', 'Already recorded.')
            : lang('Kayıt güncellendi.', 'Record updated.'));
      } catch (e) {
        if (!disconnected(e)) rethrow;
        await rememberDose(uid, d.r['id'], day(d.at), status, minutes);
        final saved = await lastPlan(uid);
        if (saved != null) {
          await useCache(saved);
          try {
            await syncAlerts(uid, rows(own?['meds']), people);
          } catch (_) {}
        }
        say(status == 'snoozed'
            ? 'Bu cihazda ertelendi.'
            : 'Telefona kaydedildi. Sunucuya bağlanınca gönderilecek.');
      }
    });
  }

  Widget section(String title, [String? button, VoidCallback? onTap]) {
    final add = button?.startsWith('+') == true;
    final action = button == null
        ? null
        : quickAction(context, add ? Icons.add_rounded : null,
            add ? button.substring(1).trim() : button, onTap,
            primary: add);
    return Padding(
        padding: const EdgeInsets.only(top: 5, bottom: 8),
        child: LayoutBuilder(builder: (c, b) {
          if (action != null &&
              (b.maxWidth < 305 || MediaQuery.textScalerOf(c).scale(14) > 17)) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [bold(title, 18), action]);
          }
          return Row(children: [
            Expanded(child: bold(title, 18)),
            if (action != null) action
          ]);
        }));
  }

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
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                          color: selected ? colors.primaryContainer : null,
                          borderRadius: BorderRadius.circular(12)),
                      child: Column(children: [
                        FittedBox(
                            child: Text(weekdays[i],
                                style: TextStyle(
                                    color: selected
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                    fontSize: 13))),
                        space(3),
                        bold('${d.day}', 16,
                            selected ? colors.primary : colors.onSurface),
                        space(3),
                        CircleAvatar(
                            radius: 2.5,
                            backgroundColor: day(now) == day(d)
                                ? (selected ? colors.primary : colors.primary)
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
    final nextLabel = next == null || day(next.next) == day(now)
        ? lang('Sırada', 'Next')
        : day(next.next) == day(shift(now, 1))
            ? lang('Yarın', 'Tomorrow')
            : dateText(next.next);
    final label = left == null
        ? lang('Yaklaşan plan yok', 'No upcoming reminders')
        : left.inDays >= 1
            ? '${left.inDays} gün ${left.inHours % 24} sa sonra'
            : '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)} ${lang('kaldı', 'left')}';
    return Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.topRight,
                colors: Theme.of(context).brightness == Brightness.dark
                    ? const [Color(0xff1e3357), Color(0xff233f6c)]
                    : const [Color(0xff214a9b), Color(0xff3262bd)])),
        padding: const EdgeInsets.fromLTRB(17, 16, 16, 14),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            SizedBox.square(
                dimension: 65,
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
                              strokeWidth: 6,
                              color: const Color(0xffa6d9ff),
                              backgroundColor: Colors.white24))),
                  Padding(
                      padding: const EdgeInsets.all(9),
                      child: FittedBox(
                          child:
                              bold('$taken/${today.length}', 18, Colors.white)))
                ])),
            space(20),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  bold(
                      today.isEmpty
                          ? lang('Bugün', 'Today')
                          : '${lang('Bugün', 'Today')}  •  %${(100 * taken / today.length).round()}',
                      16,
                      const Color(0xffdcecff)),
                  space(5),
                  bold(
                      today.isEmpty
                          ? lang('Planın boş', 'No doses today')
                          : taken == today.length
                              ? lang('Tümü alındı', 'All taken')
                              : lang('$taken doz alındı', '$taken taken'),
                      22,
                      Colors.white),
                  space(3),
                  Text(
                      today.isEmpty
                          ? lang('Yeni bir plan ekle.', 'Add a schedule.')
                          : '${today.where((d) => !d.done).length} ${lang('bekliyor', 'pending')} · ${today.where((d) => d.state == 'skipped').length} ${lang('atlandı', 'skipped')}',
                      style: const TextStyle(color: Colors.white, fontSize: 14))
                ]))
          ]),
          const Divider(color: Colors.white24, height: 22),
          Row(children: [
            const Icon(Icons.schedule_rounded, color: Colors.white, size: 19),
            space(8),
            Expanded(
                child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                  if (next != null)
                    bold(
                        "$nextLabel · ${displayName(next.med['name'])}  ${clock(next.next)}",
                        15,
                        Colors.white),
                  Text(label,
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xffe4efff)))
                ]))
          ])
        ]));
  }

  Widget doseCard(Dose d) {
    final done = d.done;
    final text = switch (d.state) {
      'taken' => lang('Alındı', 'Taken'),
      'skipped' => lang('Atlandı', 'Skipped'),
      'snoozed' => 'Ertelendi • ${clock(d.next)}',
      _ => d.next.isBefore(now)
          ? lang('Yanıt bekleniyor', 'Awaiting response')
          : lang('Planlandı', 'Scheduled')
    };
    final tint = switch (d.state) {
      'taken' => _jade,
      'skipped' => _rose,
      'snoozed' => _amber,
      _ => d.next.isBefore(now) ? _amber : _sky,
    };
    return panel(
        tint,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            tile(context, symbol(d.med['form']), _formTint(d.med['form'])),
            space(12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  bold(displayName(d.med['name']), 18),
                  note(
                      "${d.med['form']} · ${d.log?['amount'] ?? d.r['dosageAmount']} ${unit(d.med)} • ${d.med['dosage']}")
                ])),
            bold(clock(d.at), 17, colors.primary)
          ]),
          space(2),
          Row(children: [
            Icon(done ? Icons.check_circle_outline : Icons.access_time,
                size: 18, color: Color.lerp(tint, colors.onSurface, .35)),
            space(6),
            Expanded(
                child: Text(d.log?["pendingSync"] == true
                    ? "$text • ${lang('Yerel', 'Local')}"
                    : text)),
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
            LayoutBuilder(builder: (c, b) {
              final w = (simple ||
                      b.maxWidth < 285 ||
                      MediaQuery.textScalerOf(c).scale(14) > 16)
                  ? b.maxWidth
                  : (b.maxWidth - 14) / 3;
              return Wrap(spacing: 6, runSpacing: 6, children: [
                for (final entry in {
                  'taken': lang('Aldım', 'Taken'),
                  'snoozed': lang('Ertele', 'Snooze'),
                  'skipped': lang('Atladım', 'Skipped')
                }.entries)
                  SizedBox(
                      width: w,
                      child: FilledButton(
                          style: doseActionStyle(colors, entry.key),
                          onPressed: busy ? null : () => action(d, entry.key),
                          child: Text(entry.value)))
              ]);
            })
        ]));
  }

  List<Widget> dashboard() {
    final list = timeline(meds, focus, focus);
    final lateList = list
        .where((d) => day(focus) == day(now) && !d.done && d.next.isBefore(now))
        .toList();
    list.removeWhere(lateList.contains);
    final low =
        meds.where((m) => m['stockCount'] <= m['stockThreshold']).toList();
    return [
      hero(),
      Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: QuickActions(
              add: link == 0 ? () => medicine() : null,
              plan: link == 0 ? () => plan() : null,
              assistant: assistant)),
      if (low.isNotEmpty) ...[
        gap,
        panel(
            _indigo,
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
      if (lateList.isNotEmpty) ...[
        section(lang(
            'Gecikenler • ${lateList.length}', 'Overdue • ${lateList.length}')),
        note(lang('Zamanı geçmiş ve yanıt verilmemiş kayıtlar.',
            'Past reminders with no recorded response.')),
        gap,
        ...lateList.map(doseCard)
      ],
      if (list.isNotEmpty || lateList.isEmpty)
        section(
            day(now) == day(focus)
                ? lang('Bugünün akışı', 'Today’s timeline')
                : lang('Günlük plan', 'Daily plan'),
            lang('Bugün', 'Today'),
            () => edit(() => focus = midnight(now))),
      if (list.isEmpty && lateList.isEmpty)
        panel(
            _indigo,
            Column(children: [
              tile(context, Icons.event_available_outlined),
              gap,
              bold(lang('Bu gün için plan yok', 'No schedule for this day')),
              if (link == 0)
                TextButton(
                    onPressed: () => plan(),
                    child: Text(lang('Hatırlatıcı oluştur', 'Create reminder')))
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
      lang('Bugün', 'Today'),
      lang('İlaç dolabım', 'Medicine cabinet'),
      lang('Raporlar', 'Reports'),
      lang('Aile ve bakım', 'Family & care'),
      lang('Profil', 'Profile')
    ];
    final labels = [
      lang('Bugün', 'Today'),
      lang('Dolap', 'Cabinet'),
      lang('Rapor', 'Report'),
      lang('Aile', 'Family'),
      lang('Profil', 'Profile')
    ];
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
                          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
                          child: Row(children: [
                            InkWell(
                                onTap: () => edit(() => index = 4),
                                child: avatar(20)),
                            space(12),
                            Expanded(
                                child: InkWell(
                                    onTap: pickProfile,
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          note(index == 0
                                              ? lang('Merhaba, $person',
                                                  'Hello, $person')
                                              : titles[index]),
                                          Row(children: [
                                            Flexible(
                                                child: bold(
                                                    index == 0 &&
                                                            profile == 0 &&
                                                            link == 0
                                                        ? lang('Kendi planım',
                                                            'My plan')
                                                        : person,
                                                    19)),
                                            const Icon(Icons.expand_more)
                                          ])
                                        ]))),
                            if (index != 0)
                              IconButton(
                                  tooltip: lang('PharmaCare Asistan',
                                      'PharmaCare Assistant'),
                                  onPressed: assistant,
                                  icon:
                                      const Icon(Icons.auto_stories_outlined)),
                            IconButton(
                                tooltip: lang('Yenile', 'Refresh'),
                                onPressed: refresh,
                                icon: Icon(Icons.refresh_rounded,
                                    color: colors.primary))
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
                                          panel(
                                              _indigo,
                                              Column(children: [
                                                Text(error!),
                                                TextButton(
                                                    onPressed: refresh,
                                                    child: Text(lang(
                                                        'Yeniden dene',
                                                        'Retry'))),
                                                TextButton(
                                                    onPressed: signOut,
                                                    child: Text(lang(
                                                        'Oturumu kapat',
                                                        'Sign out')))
                                              ])),
                                        if (offline || waitingCount > 0)
                                          panel(
                                              _amber,
                                              ListTile(
                                                  leading: Icon(offline
                                                      ? Icons.cloud_off
                                                      : Icons.cloud_sync),
                                                  title: Text(offline
                                                      ? lang(
                                                          'Çevrimdışı • Son kayıtlı plan',
                                                          'Offline • Last saved plan')
                                                      : lang('Yerel kayıtlar',
                                                          'Local entries')),
                                                  subtitle: Text(lang(
                                                      'Bekleyen işlem: $waitingCount. Plan değişiklikleri için bağlantı gerekir.',
                                                      'Pending: $waitingCount. Connect to edit schedules.')),
                                                  trailing: IconButton(
                                                      icon: const Icon(
                                                          Icons.sync),
                                                      onPressed: refresh)),
                                              padding: 0),
                                        if (loading && error == null)
                                          const Center(
                                              child:
                                                  CircularProgressIndicator()),
                                        if (link != 0)
                                          panel(
                                              _indigo,
                                              ListTile(
                                                  title: const Text(
                                                      'Salt okunur paylaşım'),
                                                  trailing: TextButton(
                                                      onPressed: () =>
                                                          changeProfile(0, 0),
                                                      child: Text(lang(
                                                          'Geri dön',
                                                          'Back')))),
                                              padding: 0),
                                        if (index == 4)
                                          ValueListenableBuilder<String?>(
                                              valueListenable: alarmNotice,
                                              builder: (_, text, child) =>
                                                  text == null
                                                      ? const SizedBox.shrink()
                                                      : panel(
                                                          _indigo, Text(text))),
                                        if (warning != null && index == 4)
                                          panel(_amber, Text(warning!)),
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
