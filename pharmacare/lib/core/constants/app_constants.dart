class AppConstants {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:3000/api/v1',
  );
  static const String openFdaUrl = 'https://api.fda.gov/drug';
  static const int connectTimeout = 30000;
  static const int receiveTimeout = 30000;
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';
  static const String themeKey = 'app_theme';
  static const String splashRoute = '/';
  static const String loginRoute = '/login';
  static const String registerRoute = '/register';
  static const String dashboardRoute = '/dashboard';
  static const String medicationsRoute = '/medications';
  static const String addMedicationRoute = '/medications/add';
  static const String qrScanRoute = '/medications/scan';
  static const String medicationDetailRoute = '/medications/detail';
  static const String familyRoute = '/family';
  static const String remindersRoute = '/reminders';
  static const String reportsRoute = '/reports';
  static const String profileRoute = '/profile';
  static const String notificationSettingsRoute = '/notification-settings';
  static const String privacySettingsRoute = '/privacy-settings';
  static const String editReminderRoute = '/edit-reminder';
  static const String changePasswordRoute = '/change-password';
}
