import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'core/network/api_service.dart';

import 'core/utils/app_router.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/medication_provider.dart';
import 'presentation/providers/reminder_provider.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'care/alerts.dart';
import 'care/start.dart';

void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

  // Splash ekranını korumaya al
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // 1. Temel Servisleri Başlat
  await ApiService().init();
  try {
    await initAlerts();
  } catch (_) {
    debugPrint('Bildirim kurulumu tamamlanamadı.');
  }
  // 2. Biyometrik Kilit Kontrolü
  prefs = await SharedPreferences.getInstance();
  final bool isBiometricEnabled = prefs.getBool('biometric_enabled') ?? false;
  bool isBiometricAuthenticated = false;

  if (isBiometricEnabled) {
    final LocalAuthentication auth = LocalAuthentication();
    try {
      // Cihaz desteğini kontrol et
      bool canAuthenticate =
          await auth.canCheckBiometrics || await auth.isDeviceSupported();

      if (canAuthenticate) {
        // HATA DÜZELTİLDİ: Versiyon uyumsuzluğu çıkaran 'options' parametresi kaldırıldı
        isBiometricAuthenticated = await auth.authenticate(
          localizedReason: 'Uygulamaya erişmek için kimliğinizi doğrulayın',
        );
      }
    } catch (e) {
      debugPrint("Biyometrik kilit hatası: $e");
      isBiometricAuthenticated = false;
    }
  } else {
    // Kilit kapalıysa geçişe izin ver
    isBiometricAuthenticated = true;
  }

  final authProvider = AuthProvider();
  await authProvider.checkAuth();
  FlutterNativeSplash.remove();
  runApp(PharmaCareApp(
      authProvider: authProvider, isBiometricPassed: isBiometricAuthenticated));
}

class PharmaCareApp extends StatelessWidget {
  final bool isBiometricPassed;
  final AuthProvider authProvider;
  const PharmaCareApp(
      {required this.authProvider, super.key, required this.isBiometricPassed});

  @override
  Widget build(BuildContext context) {
    final router = createRouter(authProvider, isBiometricPassed);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => MedicationProvider()),
        ChangeNotifierProvider(create: (_) => ReminderProvider()),
      ],
      child: PharmaRoot(router: router, locked: !isBiometricPassed),
    );
  }
}
