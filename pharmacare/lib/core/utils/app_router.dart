import 'package:go_router/go_router.dart';
import '../constants/app_constants.dart';
import '../../presentation/providers/auth_provider.dart';
import '../../presentation/screens/auth/login_screen.dart';
import '../../presentation/screens/auth/register_screen.dart';
import '../../care/care.dart';
import '../../presentation/screens/medications/qr_scan_screen.dart';
import '../../presentation/screens/medications/medications_screen.dart';
import '../../presentation/screens/reminders/reminders_screen.dart';
import '../../presentation/screens/family/family_screen.dart';
import '../../presentation/screens/reports/reports_screen.dart';
import '../../presentation/screens/profile/profile_screen.dart';
import '../../presentation/screens/settings/notification_settings_screen.dart';
import '../../presentation/screens/settings/privacy_settings_screen.dart';
import '../../presentation/screens/splash_screen.dart';
import '../../presentation/screens/settings/change_password_screen.dart'; // en üste import ekle

GoRouter createRouter(AuthProvider authProvider, bool isBiometricPassed) {
  return GoRouter(
    initialLocation: authProvider.isAuthenticated ? AppConstants.dashboardRoute : AppConstants.loginRoute,
    redirect: (context, state) {
      final isAuth = authProvider.isAuthenticated;
      final isSplash = state.matchedLocation == '/splash';
      final isAuthRoute = state.matchedLocation == AppConstants.loginRoute ||
          state.matchedLocation == AppConstants.registerRoute;

      // ✅ Şifre sıfırlama sayfası login gerektirmez
      final isChangePassword =
          state.matchedLocation == AppConstants.changePasswordRoute;

      if (isSplash) return null;
      if (isChangePassword) return null; // ✅ bu satırı ekle
      if (!isAuth && !isAuthRoute) return AppConstants.loginRoute;
      if (isAuth && isAuthRoute) return AppConstants.dashboardRoute;
      return null;
    },
    refreshListenable: authProvider,
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
          path: AppConstants.loginRoute,
          builder: (_, __) => const LoginScreen()),
      GoRoute(
          path: AppConstants.registerRoute,
          builder: (_, __) => const RegisterScreen()),
      GoRoute(
          path: AppConstants.dashboardRoute,
          builder: (_, __) => const CareHome()),
      GoRoute(
          path: AppConstants.qrScanRoute,
          builder: (_, __) => const QrScanScreen()),
      GoRoute(
          path: AppConstants.medicationsRoute,
          builder: (_, __) => const MedicationsScreen()),
      GoRoute(
          path: AppConstants.remindersRoute,
          builder: (_, __) => const RemindersScreen()),
      GoRoute(
          path: AppConstants.familyRoute,
          builder: (_, __) => const FamilyScreen()),
      GoRoute(
          path: AppConstants.reportsRoute,
          builder: (_, __) => const ReportsScreen()),
      GoRoute(
          path: AppConstants.profileRoute,
          builder: (_, __) => const ProfileScreen()),
      GoRoute(
          path: AppConstants.notificationSettingsRoute,
          builder: (_, __) => const NotificationSettingsScreen()),
      GoRoute(
          path: AppConstants.privacySettingsRoute,
          builder: (_, __) => const PrivacySettingsScreen()),
      GoRoute(
          path: AppConstants.changePasswordRoute,
          builder: (_, __) => const ChangePasswordScreen()),
    ],
  );
}
