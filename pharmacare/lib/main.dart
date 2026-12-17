import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'core/network/api_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/app_router.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/medication_provider.dart';
import 'presentation/providers/reminder_provider.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'core/services/notification_service.dart';

void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  
  // Splash ekranını korumaya al
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  
  // 1. Temel Servisleri Başlat
  await ApiService().init();  
  await NotificationService().init();

  // Uygulama açılırken bekleyen tüm bildirimleri ve rozeti temizle
  await NotificationService().resetBadge();
  // Uygulama tamamen ayağa kalkana kadar 1 saniye bekle ve temizle
  Future.delayed(const Duration(seconds: 1), () {
    NotificationService().resetBadge();
  });

  // 2. Biyometrik Kilit Kontrolü
  final prefs = await SharedPreferences.getInstance();
  final bool isBiometricEnabled = prefs.getBool('biometric_enabled') ?? false;
  bool isBiometricAuthenticated = false;

  if (isBiometricEnabled) {
    final LocalAuthentication auth = LocalAuthentication();
    try {
      // Cihaz desteğini kontrol et
      bool canAuthenticate = await auth.canCheckBiometrics || await auth.isDeviceSupported();
      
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

  runApp(PharmaCareApp(isBiometricPassed: isBiometricAuthenticated));
}

class PharmaCareApp extends StatelessWidget {
  final bool isBiometricPassed;
  const PharmaCareApp({super.key, required this.isBiometricPassed});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..checkAuth()),
        ChangeNotifierProvider(create: (_) => MedicationProvider()),
        ChangeNotifierProvider(create: (_) => ReminderProvider()),
      ],
      child: Builder(
        builder: (context) {
          final authProvider = context.watch<AuthProvider>();

          // Auth kontrolü bittiğinde Splash'i kaldır
          if (!authProvider.isLoading) {
            FlutterNativeSplash.remove();
          }

          // DÜZELTME NOTU: 'core/utils/app_router.dart' içindeki createRouter 
          // fonksiyonuna 'bool isBiometricPassed' parametresini eklemiş olman gerekiyor.
          final router = createRouter(authProvider, isBiometricPassed);

          return MaterialApp.router(
            title: 'PharmaCare',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.system,
            routerConfig: router,
          );
        },
      ),
    );
  }
}