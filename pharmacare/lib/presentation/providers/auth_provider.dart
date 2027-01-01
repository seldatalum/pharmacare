import '../../care/dose_alarms.dart';
import 'package:flutter/services.dart';
import '../../care/offline.dart';
import 'package:dio/dio.dart';
import '../../care/alerts.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/api_service.dart';
import '../../data/models/user_model.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  final _api = ApiService();
  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  String? _error;
  bool _isLoading = false;

  AuthStatus get status => _status;
  User? get user => _user;
  String? get error => _error;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _status == AuthStatus.authenticated;

  Future<void> checkAuth() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(AppConstants.tokenKey);
    if (token == null) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }
    // Kullanıcı bilgilerini yükle
    final userJson = prefs.getString(AppConstants.userKey);
    if (userJson != null) {
      try {
        _user = User.fromJson(jsonDecode(userJson));
      } catch (_) {}
    }
    _status = _user?.id == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.login(email, password);
      final prefs = await SharedPreferences.getInstance();

      // 🚀 --- ÇOKLU KULLANICI İZOLASYON KAYDI ---
      // ApiService interceptor'ının backend'e gönderebilmesi için kullanıcının gerçek ID'sini kaydediyoruz.
      if (data['user'] != null && data['user']['id'] != null) {
        await prefs.setString('user_id', data['user']['id'].toString());
        debugPrint(
            "🔑 Giriş Başarılı. Kaydedilen User ID: ${data['user']['id']}");
      }

      await prefs.setString(AppConstants.tokenKey, data['token']);
      await prefs.setString(AppConstants.userKey, jsonEncode(data['user']));
      _user = User.fromJson(data['user']);
      _status = _user?.id == null
          ? AuthStatus.unauthenticated
          : AuthStatus.authenticated;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e is DioException && e.response?.statusCode == 401
          ? 'E-posta veya şifre hatalı.'
          : e is DioException && e.response?.statusCode == 400
              ? 'Bilgilerini kontrol et. Bu adres zaten kayıtlı olabilir.'
              : 'Sunucuya ulaşılamadı. Yerel ağ iznini ve API bağlantısını kontrol et.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(
      {required String name,
      required String email,
      required String password,
      DateTime? birthDate,
      String? gender}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.register(
          name: name,
          email: email,
          password: password,
          birthDate: birthDate,
          gender: gender);
      final prefs = await SharedPreferences.getInstance();

      // 🚀 --- ÇOKLU KULLANICI İZOLASYON KAYDI ---
      // Yeni kayıt olan kullanıcının da ID'sini SharedPreferences'a mühürlüyoruz.
      if (data['user'] != null && data['user']['id'] != null) {
        await prefs.setString('user_id', data['user']['id'].toString());
        debugPrint(
            "🔑 Kayıt Başarılı. Kaydedilen Yeni User ID: ${data['user']['id']}");
      }

      await prefs.setString(AppConstants.tokenKey, data['token']);
      await prefs.setString(AppConstants.userKey, jsonEncode(data['user']));
      _user = User.fromJson(data['user']);
      _status = _user?.id == null
          ? AuthStatus.unauthenticated
          : AuthStatus.authenticated;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e is DioException && e.response?.statusCode == 401
          ? 'E-posta veya şifre hatalı.'
          : e is DioException && e.response?.statusCode == 400
              ? 'Bilgilerini kontrol et. Bu adres zaten kayıtlı olabilir.'
              : 'Sunucuya ulaşılamadı. Yerel ağ iznini ve API bağlantısını kontrol et.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> rename(String name) async {
    await _api.dio.post('/care/profile', data: {'name': name});
    final data = {..._user!.toJson(), 'name': name};
    _user = User.fromJson(data);
    await (await SharedPreferences.getInstance())
        .setString(AppConstants.userKey, jsonEncode(data));
    notifyListeners();
  }

  Future<void> logout() async {
    await clearDoseAlarms();
    final id = _user?.id;
    if (id != null) {
      try {
        await vault.delete(key: '${scope(id)}snapshot');
      } catch (_) {}
      try {
        await const MethodChannel('pharmacare/widget')
            .invokeMethod('update', {'visible': false});
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.tokenKey);
    await prefs.remove(AppConstants.userKey);

    // 🚀 Çıkış yapıldığında ID'yi de temizliyoruz ki bir sonraki kullanıcıya sızmasın
    await prefs.remove('user_id');

    try {
      await alerts.cancelAll();
    } catch (_) {}
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
