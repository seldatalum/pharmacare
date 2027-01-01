import 'domain.dart' show enDates;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'alerts.dart';

const ocean = Color(0xff2454be), mint = Color(0xffa9c8ff);
final settings = ValueNotifier<int>(0);
late SharedPreferences prefs;
bool get english => prefs.getBool('pc.en') ?? false;
String lang(String tr, String en) => english ? en : tr;
bool get simple => prefs.getBool('care.simple') ?? false;
bool get motion => !simple && !(prefs.getBool('care.still') ?? false);
Duration get speed => Duration(milliseconds: motion ? 310 : 0);
ThemeData careTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: ocean, brightness: b).copyWith(
      primary: dark ? mint : ocean,
      onPrimary: dark ? const Color(0xff102653) : Colors.white,
      surface: dark ? const Color(0xff191f2b) : Colors.white,
      onSurface: dark ? const Color(0xfff4f5ff) : const Color(0xff132037),
      onSurfaceVariant:
          dark ? const Color(0xffc4c9e1) : const Color(0xff475069),
      primaryContainer:
          dark ? const Color(0xff253a5e) : const Color(0xffe3eeff));
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
      scaffoldBackgroundColor:
          dark ? const Color(0xff0e131c) : const Color(0xfff4f6fa),
      textTheme: base.textTheme.copyWith(
          bodyMedium:
              TextStyle(fontSize: 16, height: 1.4, color: scheme.onSurface),
          titleLarge: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
              color: scheme.onSurface)),
      appBarTheme:
          const AppBarTheme(centerTitle: false, scrolledUnderElevation: 0),
      inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: scheme.surface,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: scheme.outlineVariant)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: scheme.outlineVariant))),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
              elevation: 0,
              minimumSize: const Size(64, 46),
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              textStyle:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(48, 42),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
              textStyle:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              foregroundColor: scheme.primary,
              side: BorderSide(color: scheme.primary.withAlpha(150)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
              textStyle:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
              textStyle:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)))),
      chipTheme: base.chipTheme.copyWith(selectedColor: scheme.primaryContainer, checkmarkColor: scheme.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: scheme.surface, elevation: 0, indicatorColor: Colors.transparent, iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(size: 23, color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant)), labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(fontSize: 12, letterSpacing: 0, fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant)), height: 66));
}

class PharmaRoot extends StatefulWidget {
  final GoRouter router;
  final bool locked;
  const PharmaRoot({required this.router, required this.locked, super.key});
  @override
  State<PharmaRoot> createState() => _Root();
}

class _Root extends State<PharmaRoot> {
  late bool locked = widget.locked;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: settings,
      builder: (c, v, _) {
        enDates = english;
        return MaterialApp.router(
            locale:
                english ? const Locale('en', 'US') : const Locale('tr', 'TR'),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('tr', 'TR'), Locale('en', 'US')],
            routerConfig: widget.router,
            debugShowCheckedModeBanner: false,
            title: 'PharmaCare',
            theme: careTheme(Brightness.light),
            darkTheme: careTheme(Brightness.dark),
            themeMode: ThemeMode.values[prefs.getInt('care.theme') ?? 0],
            themeAnimationDuration: speed,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                  data: media.copyWith(
                      disableAnimations: media.disableAnimations || !motion,
                      textScaler: TextScaler.linear(
                          (media.textScaler.scale(16) /
                                  16 *
                                  (prefs.getDouble("pc.scale") ?? 1.0))
                              .clamp(simple ? 1.25 : 1.0, 4.0)
                              .toDouble())),
                  child: locked
                      ? Scaffold(
                          body: Center(
                              child: FilledButton.icon(
                                  onPressed: () async {
                                    try {
                                      if (await LocalAuthentication()
                                              .authenticate(
                                                  localizedReason:
                                                      'PharmaCare kilidini aç') &&
                                          mounted)
                                        setState(() => locked = false);
                                    } catch (_) {}
                                  },
                                  icon: const Icon(Icons.lock_open),
                                  label: Text(lang('Kilidi aç', 'Unlock')))))
                      : prefs.getBool('care.welcome') == true
                          ? child!
                          : const Intro());
            });
      });
}

class Intro extends StatefulWidget {
  const Intro({super.key});
  @override
  State<Intro> createState() => _Intro();
}

class _Intro extends State<Intro> {
  final pages = PageController();
  int index = 0;
  List<(IconData, String, String)> get slides => [
        (
          Icons.medication_outlined,
          lang('Günün bir bakışta', 'Your day at a glance'),
          lang(
              'İlaçlarını ve yaklaşan saatleri tek bir zaman çizelgesinde takip et.',
              'Track your medicines and upcoming reminders on one timeline.')
        ),
        (
          Icons.notifications_active_outlined,
          lang('Hatırlatmalar sana uysun', 'Reminders that fit your day'),
          lang(
              'Günleri ve saatleri seç. Bildirimden aldığını kaydet, ertele veya atla.',
              'Pick days and times. Record, snooze or skip directly from a notification.')
        ),
        (
          Icons.volunteer_activism_outlined,
          lang('Paylaşım senin elinde', 'You control sharing'),
          lang(
              'Yalnızca onay verdiğin kişi seçtiğin profili görebilir. Erişimi dilediğinde sonlandır.',
              'Only people you approve can view your selected profile. Revoke access at any time.')
        )
      ];
  Future<void> finish(bool ask) async {
    if (ask) {
      try {
        await permissions();
      } catch (_) {}
    }
    await prefs.setBool('care.welcome', true);
    settings.value++;
  }

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      body: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Row(children: [
                  const Icon(Icons.add_box_rounded, color: ocean, size: 30),
                  const Text(' PharmaCare',
                      style:
                          TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
                  const Spacer(),
                  TextButton(
                      onPressed: () => finish(false),
                      child: Text(lang('Atla', 'Skip')))
                ]),
                Expanded(
                    child: PageView.builder(
                        controller: pages,
                        itemCount: 3,
                        onPageChanged: (i) => setState(() => index = i),
                        itemBuilder: (c, i) => SingleChildScrollView(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  const SizedBox(height: 24),
                                  Container(
                                      height: MediaQuery.sizeOf(c).height * .33,
                                      decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                              colors: [
                                                Color(0xff103e4b),
                                                ocean
                                              ],
                                              end: Alignment.bottomRight),
                                          borderRadius:
                                              BorderRadius.circular(38)),
                                      child: Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            for (final n in [
                                              240.0,
                                              180.0,
                                              126.0
                                            ])
                                              Center(
                                                  child: Container(
                                                      width: n,
                                                      height: n,
                                                      decoration: BoxDecoration(
                                                          shape:
                                                              BoxShape.circle,
                                                          color: n == 126
                                                              ? mint
                                                              : Colors.white
                                                                  .withAlpha(
                                                                      16),
                                                          border: Border.all(
                                                              color: Colors
                                                                  .white24)))),
                                            Icon(slides[i].$1,
                                                size: 68, color: ocean),
                                            const Positioned(
                                                top: 36,
                                                right: 42,
                                                child: Icon(Icons.auto_awesome,
                                                    color: mint, size: 35)),
                                            const Positioned(
                                                bottom: 36,
                                                left: 38,
                                                child: Icon(Icons.add,
                                                    color: Colors.white70,
                                                    size: 34))
                                          ])),
                                  const SizedBox(height: 26),
                                  Text(slides[i].$2,
                                      style: const TextStyle(
                                          fontSize: 34,
                                          height: 1.1,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -1)),
                                  const SizedBox(height: 16),
                                  Text(slides[i].$3,
                                      style: const TextStyle(
                                          fontSize: 18, height: 1.45))
                                ])))),
                Row(children: [
                  for (int i = 0; i < 3; i++)
                    AnimatedContainer(
                        duration: speed,
                        margin: const EdgeInsets.only(right: 6),
                        height: 8,
                        width: index == i ? 32 : 8,
                        decoration: BoxDecoration(
                            color: index == i
                                ? Theme.of(context).colorScheme.primary
                                : Colors.blueGrey.shade200,
                            borderRadius: BorderRadius.circular(9)))
                ]),
                const SizedBox(height: 20),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: () => index == 2
                            ? finish(true)
                            : pages.nextPage(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOut),
                        child: Text(index == 2
                            ? 'Bildirimleri ayarla ve başla'
                            : lang('Devam et', 'Continue')))),
                TextButton(
                    onPressed: () async {
                      await prefs.setBool('care.simple', !simple);
                      settings.value++;
                    },
                    child: Text(simple
                        ? 'Standart görünüm'
                        : 'Büyük yazı ve basit görünüm'))
              ]))));
}
