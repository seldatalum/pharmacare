import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import 'package:flutter/foundation.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  late final Dio _dio;
  Dio get dio => _dio;

  Future<void> init() async {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(milliseconds: AppConstants.connectTimeout),
      receiveTimeout: const Duration(milliseconds: AppConstants.receiveTimeout),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json', // Ekledik
      },
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final prefs = await SharedPreferences.getInstance();

        final token = prefs.getString(AppConstants.tokenKey);
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }

        handler.next(options);
      },
      // ... gerisi aynı
    ));
  }

  // --- AUTH İŞLEMLERİ ---
  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await _dio
        .post('/auth/login', data: {'email': email, 'password': password});
    return res.data;
  }

  Future<Map<String, dynamic>> register(
      {required String name,
      required String email,
      required String password,
      DateTime? birthDate,
      String? gender}) async {
    final res = await _dio.post('/auth/register', data: {
      'name': name,
      'email': email,
      'password': password,
      'birthDate': birthDate?.toIso8601String(),
      'gender': gender
    });
    return res.data;
  }

  // --- İLAÇ İŞLEMLERİ (Sadeleştirilmiş Model Uyumlu) ---
  Future<List<dynamic>> getMedications() async {
    final res = await _dio.get('/medications');
    return res.data['data'] ?? [];
  }

  // ApiService içindeki addMedication güncellenmeli
  Future<Map<String, dynamic>> addMedication(Map<String, dynamic> data,
      {int? familyMemberId}) async {
    // Eğer bir aile üyesi sayfası üzerinden geliniyorsa, dataya o üyenin ID'sini ekliyoruz
    if (familyMemberId != null) {
      data['family_member_id'] = familyMemberId;
    }
    final res = await _dio.post('/medications', data: data);
    return res.data;
  }

  Future<Map<String, dynamic>> updateMedication(
      int id, Map<String, dynamic> data) async {
    // stockCount güncellemesi buradan gider
    final res = await _dio.put('/medications/$id', data: data);
    return res.data;
  }

  Future<void> deleteMedication(int id) async {
    await _dio.delete('/medications/$id');
  }

  // Barkod tarama sonrası tetiklenen kısım
  Future<Map<String, dynamic>?> getMedicationByBarcode(String barcode) async {
    try {
      final res = await _dio.get('/medications/barcode/$barcode');
      if (res.statusCode == 200) {
        return res.data as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print("Barkod Sorgu Hatası: $e");
      return null;
    }
  }

  // --- AİLE VE HATIRLATICI ---
  Future<List<dynamic>> getFamilyMembers() async {
    final res = await _dio.get('/family');
    return res.data['data'] ?? [];
  }

  Future<Map<String, dynamic>> addFamilyMember(
      Map<String, dynamic> data) async {
    final res = await _dio.post('/family', data: data);
    return res.data;
  }

  Future<Map<String, dynamic>> updateFamilyMember(
      int id, Map<String, dynamic> data) async {
    final response = await _dio.put('/family/$id', data: data);
    return response.data;
  }

  Future<List<dynamic>> getReminders() async {
    final res = await _dio.get('/reminders');
    return res.data['data'] ?? [];
  }

  Future<Map<String, dynamic>> addReminder(Map<String, dynamic> data) async {
    final res = await _dio.post('/reminders', data: data);
    return res.data;
  }

  // --- KLİNİK DETAY SORGUSU ---
  Future<Map<String, dynamic>?> getMedicationDetail(String name) async {
    try {
      final res = await _dio.get("/medications/detail/$name");
      return res.data as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<Response> logDose(int reminderId, String status) async {
    try {
      // Başına 'return' ekledik, böylece sunucu cevabı Provider'a ulaşacak
      return await _dio.post('/reminders/$reminderId/log', data: {
        'status': status,
        'logged_at': DateTime.now().toIso8601String()
      });
    } catch (e) {
      print("❌ DOZ KAYDETME API HATASI: $e");
      throw e;
    }
  }

  // lib/core/services/api_service.dart

  Future<Map<String, dynamic>> checkDrugInteraction(
      String newMed, List<String> existingMeds) async {
    try {
      final response = await dio.post('/medications/check-interaction', data: {
        'newMedName': newMed,
        'existingMeds': existingMeds,
      });

      // Backend'den gelen tüm objeyi dönüyoruz: {hasInteraction: true, warnings: [...]}
      return response.data;
    } catch (e) {
      debugPrint("Etkileşim kontrol hatası: $e");
      return {'available': false, 'warnings': []};
    }
  }

  Future<Map<String, dynamic>> deleteAccount() async {
    try {
      // backend/routes/auth.js içindeki endpoint'e DELETE isteği atıyoruz
      final response = await _dio.delete('/auth/delete-account');
      return response.data;
    } catch (e) {
      throw Exception('Hesap silme işlemi başarısız: $e');
    }
  }
}
