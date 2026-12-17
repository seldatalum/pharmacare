import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_service.dart';
import 'package:dio/dio.dart';
import '../../../core/services/notification_service.dart';

class Reminder {
  final int id;
  final String medicationName;
  final int medicationId;
  final int? familyMemberId;
  final String time;
  final List<int> daysOfWeek;
  final bool isActive;
  final int dosageAmount;

  Reminder({
    required this.id,
    required this.medicationName,
    required this.medicationId,
    this.familyMemberId,
    required this.time,
    required this.daysOfWeek,
    required this.isActive,
    required this.dosageAmount,
  });

  factory Reminder.fromJson(Map<String, dynamic> json) {
    return Reminder(
      id: json['id'] ?? 0,
      medicationName: json['medicationName'] ?? 'Bilinmeyen İlaç',
      medicationId: json['medicationId'] ??
          (json['userMed']?['medication']?['id'] ?? 0), // ← DÜZELTME
      familyMemberId: json['familyMemberId'] != null
          ? int.tryParse(json['familyMemberId'].toString())
          : null,
      time: json['time'] ?? '00:00',
      daysOfWeek:
          json['daysOfWeek'] != null ? List<int>.from(json['daysOfWeek']) : [],
      isActive: json['isActive'] ?? true,
      dosageAmount: json['dosageAmount'] ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'medicationName': medicationName,
      'medicationId': medicationId,
      'familyMemberId': familyMemberId,
      'time': time,
      'daysOfWeek': daysOfWeek,
      'isActive': isActive,
      'dosageAmount': dosageAmount,
    };
  }
}

class ReminderProvider extends ChangeNotifier {
  final _api = ApiService();
  List<Reminder> _reminders = [];
  bool _isLoading = false;

  List<Reminder> get reminders => _reminders;
  bool get isLoading => _isLoading;

  List<Reminder> get todayReminders {
    final today = DateTime.now().weekday;
    return _reminders
        .where((r) => r.isActive && r.daysOfWeek.contains(today))
        .toList();
  }

  // --- BİLDİRİM YÖNETİMİ ---
  void _reScheduleAllNotifications() async {
    final notificationService = NotificationService();

    // Senin servisinde cancelAll() işlemi resetBadge() içinde yapılıyor.
    await notificationService.resetBadge();

    for (var r in _reminders) {
      if (r.isActive) {
        try {
          final parts = r.time.split(':');
          final hour = int.parse(parts[0]);
          final minute = int.parse(parts[1]);

          await notificationService.scheduleAlarm(
            id: r.id,
            title: '💊 İlaç Vakti: ${r.medicationName}',
            body: '${r.dosageAmount} adet almayı unutmayın.',
            hour: hour,
            minute: minute,
          );
        } catch (e) {
          debugPrint("Bildirim kurulurken hata: ${r.medicationName} - $e");
        }
      }
    }
  }

  // --- VERİ ÇEKME ---
  // --- VERİ ÇEKME (OFFLINE-FIRST GÜNCELLEMESİ) ---
  Future<void> loadReminders() async {
    // 1. Önce hafızadaki eski veriyi yükle (İnternet olmasa da ekran dolsun)
    await _loadFromCache();

    // Eğer hafızada veri varsa, backend'i beklemeden bildirimleri hemen kur
    if (_reminders.isNotEmpty) {
      _reScheduleAllNotifications();
      notifyListeners();
    } else {
      _isLoading = true;
      notifyListeners();
    }

    try {
      // 2. Sunucudan güncel veriyi çekmeye çalış
      final data = await _api.getReminders();

      _reminders = data.map((r) => Reminder.fromJson(r)).toList();

      // 3. Yeni veriyi hafızaya yedekle
      await _saveToCache(_reminders);

      // Sunucudan veri geldiyse bildirimleri en güncel haliyle tekrar kur
      _reScheduleAllNotifications();
    } catch (e) {
      // Backend kapalıysa buraya düşer ama _reminders zaten cache'den yüklendiği için
      // bildirimler kurulmuş kalır. Sadece log basıyoruz.
      debugPrint(
          "⚠️ Backend kapalı veya erişilemiyor, yerel verilerle devam ediliyor.");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- CRUD OPERASYONLARI ---

  Future<bool> addReminder({
    required int medicationId,
    required int familyMemberId,
    required String time,
    required List<int> daysOfWeek,
    int dosageAmount = 1,
  }) async {
    try {
      await _api.addReminder({
        'medicationId': medicationId,
        'familyMemberId': (familyMemberId == 0) ? null : familyMemberId,
        'time': time,
        'daysOfWeek': daysOfWeek,
        'dosageAmount': dosageAmount,
        'isActive': true,
      });
      await loadReminders();
      return true;
    } catch (e) {
      debugPrint("❌ Ekleme Hatası: $e");
      return false;
    }
  }

  // --- DOZ KAYIT (MÜKERRER KONTROLLÜ) ---
// providers/reminder_provider.dart
  Future<bool> logDose(int reminderId, String status) async {
    try {
      await _api.logDose(reminderId, status);

      // ✅ BİLDİRİMİ TELEFONDAN TEMİZLE
      // Not: Bildirim ID'sini Reminder ID ile aynı tuttuysan doğrudan r.id kullanabilirsin.
      await NotificationService().cancelNotification(reminderId);

      if (status == 'taken' || status == 'skipped') {
        await _saveCompletionToLocal(reminderId);
      }

      await loadReminders();
      return true;
    } catch (e) {
      return false;
    }
  }

// Yerel hafızaya ID'yi ve bugünün tarihini kaydet
  Future<void> _saveCompletionToLocal(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final today =
        DateTime.now().toIso8601String().split('T')[0]; // Sadece YYYY-MM-DD
    // Format: "completed_2026-05-05" -> [ID1, ID2]
    List<String> completedList = prefs.getStringList('completed_$today') ?? [];
    if (!completedList.contains(id.toString())) {
      completedList.add(id.toString());
      await prefs.setStringList('completed_$today', completedList);
    }
  }

  Future<bool> updateReminder({
    required int id,
    required int
        medicationId, // Parametre imzasını bozmamak için burada bırakıyoruz
    required String time,
    required List<int> daysOfWeek,
    int dosageAmount = 1,
  }) async {
    try {
      // 🚀 DÜZELTME: Prisma'yı çökerten 'medicationId' alanını body'den kaldırdık!
      final Map<String, dynamic> updateData = {
        'time': time,
        'daysOfWeek': daysOfWeek,
        'dosageAmount': dosageAmount,
        'isActive': true,
      };

      final response = await _api.dio.put('/reminders/$id', data: updateData);

      if (response.statusCode == 200 || response.statusCode == 204) {
        await loadReminders();
        return true;
      }
      return false;
    } on DioException catch (e) {
      debugPrint("❌ SUNUCU HATASI: ${e.response?.data}");
      return false;
    }
  }

  Future<bool> toggleReminder(int id, bool isActive) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return false;

    final oldReminder = _reminders[idx];

    // Optimistic Update kısmını şöyle güncelle:
    _reminders[idx] = Reminder(
      id: oldReminder.id,
      medicationName: oldReminder.medicationName,
      medicationId: oldReminder.medicationId,
      familyMemberId: oldReminder.familyMemberId, // Bunu eklemeyi unutma!
      time: oldReminder.time,
      daysOfWeek: oldReminder.daysOfWeek,
      isActive: isActive,
      dosageAmount: oldReminder.dosageAmount,
    );
    notifyListeners();

    try {
      final Map<String, dynamic> minimalData = {'isActive': isActive};
      final response = await _api.dio.put('/reminders/$id', data: minimalData);

      if (response.statusCode == 200 || response.statusCode == 204) {
        await _saveToCache(_reminders);
        _reScheduleAllNotifications(); // Switch değişince bildirimleri güncelle
        return true;
      }
      throw Exception("Sunucu başarısız");
    } on DioException catch (e) {
      _reminders[idx] = oldReminder;
      notifyListeners();
      debugPrint("❌ SUNUCU REDDETTİ: ${e.response?.data}");
      return false;
    } catch (e) {
      _reminders[idx] = oldReminder;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteReminder(int id) async {
    try {
      final res = await _api.dio.delete('/reminders/$id');
      if (res.statusCode == 200 || res.statusCode == 204) {
        // Senin servisinde tekil silme: cancelNotification
        await NotificationService().cancelNotification(id);

        _reminders.removeWhere((r) => r.id == id);
        await _saveToCache(_reminders);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint("❌ Silme Hatası: $e");
      return false;
    }
  }

  // --- CACHE ---
  Future<void> _saveToCache(List<Reminder> reminders) async {
    final prefs = await SharedPreferences.getInstance();
    final String encodedData =
        jsonEncode(reminders.map((r) => r.toJson()).toList());
    await prefs.setString('cached_reminders', encodedData);
  }

  Future<void> _loadFromCache() async {
    final prefs = await SharedPreferences.getInstance();
    final String? cachedData = prefs.getString('cached_reminders');
    if (cachedData != null) {
      final List<dynamic> decodedData = jsonDecode(cachedData);
      _reminders = decodedData.map((r) => Reminder.fromJson(r)).toList();
      notifyListeners();
    }
  }
}
