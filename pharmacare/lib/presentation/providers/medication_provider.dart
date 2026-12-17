import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../core/network/api_service.dart';
import '../../data/models/medication_model.dart';
import '../../core/services/notification_service.dart';

class MedicationProvider extends ChangeNotifier {
  final _api = ApiService();
  final _notificationsPlugin = FlutterLocalNotificationsPlugin();
  final ApiService _apiService = ApiService();

  List<Medication> _medications = [];
  bool _isLoading = false;
  String? _error;
  String _currentSort = 'name';

  List<Medication> get medications => _medications;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get currentSort => _currentSort;

  List<Medication> get lowStockMedications =>
      _medications.where((m) => m.isLowStock).toList();

  void sortMedications(String sortType) {
    _currentSort = sortType;
    _applySorting();
  }

  void _applySorting() {
    if (_currentSort == 'name') {
      _medications
          .sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (_currentSort == 'stock') {
      _medications.sort((a, b) => a.stockCount.compareTo(b.stockCount));
    } else if (_currentSort == 'date') {
      _medications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    notifyListeners();
  }

  Future<void> useMedication(int id) async {
    final idx = _medications.indexWhere((m) => m.id == id);
    if (idx != -1) {
      final currentMed = _medications[idx];
      if (currentMed.stockCount > 0) {
        final int updatedStock = currentMed.stockCount - 1;
        await updateStock(id, updatedStock);
      }
    }
  }

  Future<void> loadMedications() async {
    // --- HAYALET BİLDİRİM SIFIRLAMA ---
    // Eğer sildiğin ilaçların bildirimi gelmeye devam ediyorsa burayı bir kesz çalıştır.
    //try { await _notificationsPlugin.cancelAll(); } catch (_) {}

    // --- iPHONE İÇİN İZİN İSTEME ---
    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );

    await _loadFromCache();

    if (_medications.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final data = await _api.getMedications();
      _medications = data.map((m) => Medication.fromJson(m)).toList();
      _error = null;
      _applySorting();
      await _saveToCache(_medications);
    } catch (e) {
      _error = 'Sunucuya ulaşılamadı. Çevrimdışı veriler gösteriliyor.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _saveToCache(List<Medication> meds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encodedData =
          jsonEncode(meds.map((m) => m.toJson()).toList());
      await prefs.setString('cached_medications', encodedData);
    } catch (e) {
      debugPrint("Önbelleğe kaydetme hatası: $e");
    }
  }

  Future<void> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? cachedData = prefs.getString('cached_medications');
      if (cachedData != null) {
        final List<dynamic> decodedData = jsonDecode(cachedData);
        _medications = decodedData.map((m) => Medication.fromJson(m)).toList();
        _applySorting();
      }
    } catch (e) {
      debugPrint("Önbellek okuma hatası: $e");
    }
  }

  Future<Medication?> scanBarcode(String barcode) async {
    try {
      final data = await _api.getMedicationByBarcode(barcode);
      if (data == null) return null;

      final name = data['name'] as String? ?? '';
      final form = data['form'] as String? ?? 'Tablet';

      int initialStock = 10;
      String lowerForm = form.toLowerCase();

      if (lowerForm.contains('krem')) {
        initialStock = 30;
      } else if (lowerForm.contains('şurup')) {
        initialStock = 20;
      }

      return Medication(
        name: name.split(' ').first,
        barcode: barcode,
        genericName: name,
        dosage: data['dosage'] as String? ?? '',
        form: form,
        stockCount: initialStock,
        createdAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  // MedicationProvider içindeki addMedication son hali:
  Future<bool> addMedication(Medication medication) async {
    try {
      debugPrint(
          "İlaç gönderiliyor, Hedef Üye ID: ${medication.familyMemberId}");

      // 1. API'ye gönder
      final response = await _api.addMedication(medication.toJson());

      if (response != null && response['data'] != null) {
        // Backend'den gelen veriyi modele çevir
        Medication newMed = Medication.fromJson(response['data']);

        // --- KRİTİK MÜDAHALA ---
        // Eğer backend familyMemberId'yi null döndürdüyse ama biz bir üyeye (Taylor vb.) ekliyorsak,
        // elimizdeki orijinal ID'yi yeni nesneye zorla basıyoruz.
        if (newMed.familyMemberId == null &&
            medication.familyMemberId != null) {
          newMed = newMed.copyWith(familyMemberId: medication.familyMemberId);
          debugPrint(
              "⚠️ Backend ID döndürmedi, manuel olarak ID: ${medication.familyMemberId} atandı.");
        }

        // 2. Listeye ekle ve her şeyi uyar
        _medications.add(newMed);
        _applySorting();
        await _saveToCache(_medications);
        notifyListeners();

        return true;
      }
      return false;
    } catch (e) {
      debugPrint("EKLEME HATASI: $e");
      return false;
    }
  }

  Future<bool> updateStock(int id, int newCount) async {
    try {
      await _api.updateMedication(id, {'stockCount': newCount});
      final idx = _medications.indexWhere((m) => m.id == id);
      if (idx != -1) {
        final currentMed = _medications[idx];
        _medications[idx] = currentMed.copyWith(stockCount: newCount);

        // --- AKILLI FİLTRELEME KÖPRÜSÜ ---
        if (newCount <= 3 && newCount >= 0) {
          final prefs = await SharedPreferences.getInstance();

          // 1. Genel Bildirim İzni Kontrolü
          bool allNotifs = prefs.getBool('all_notifications_enabled') ?? true;
          // 2. Kritik Stok Özel İzni Kontrolü
          bool stockAlerts = prefs.getBool('stock_alerts_enabled') ?? true;

          // Eğer ikisi de açık ise bildirimi gönder
          if (allNotifs && stockAlerts) {
            await _showCriticalStockNotification(currentMed.name, newCount);
          } else {
            debugPrint("Bildirim gönderilmedi: Kullanıcı ayarları kapalı.");
          }
        }
        // ---------------------------------

        _applySorting();
        await _saveToCache(_medications);
      }
      return true;
    } catch (e) {
      debugPrint("Stok güncelleme hatası: $e");
      return false;
    }
  }

  // --- DÜZELTİLEN SİLME METODU ---
  Future<bool> deleteMedication(int id) async {
    try {
      // 1. ADIM: Bildirimi isimlendirilmiş parametre ile iptal et
      try {
        // HATA BURADAYDI: cancel metodu artık süslü parantez içinde {required int id} istiyor
        await _notificationsPlugin.cancel(id: id);

        debugPrint("Bildirim başarıyla temizlendi (ID: $id)");
      } catch (e) {
        debugPrint(
            "Bildirim iptal edilirken bir sorun çıktı (Yoksayılıyor): $e");
      }

      // 2. ADIM: Backend ve lokal liste temizliği
      await _api.deleteMedication(id);
      _medications.removeWhere((m) => m.id == id);

      notifyListeners();
      await _saveToCache(_medications);

      return true;
    } catch (e) {
      debugPrint("Silme işlemi başarısız: $e");
      return false;
    }
  }

  // MedicationProvider.dart içine eklenecek:

  Future<Map<String, dynamic>> checkInteraction(
      String newMedName, List<String> existingMeds) async {
    try {
      // DİKKAT: _apiService içindeki fonksiyon adıyla aynı olmalı
      final result =
          await _apiService.checkDrugInteraction(newMedName, existingMeds);
      return result;
    } catch (e) {
      print("Provider etkileşim hatası: $e");
      return {'available': false, 'warnings': []};
    }
  }

// MedicationProvider içindeki ilgili metodu bu şekilde güncelle:
  Future<void> _showCriticalStockNotification(String name, int count) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Ayarlardan izinleri kontrol et (Varsayılan true)
      bool allNotifs = prefs.getBool('all_notifications_enabled') ?? true;
      bool stockAlerts = prefs.getBool('stock_alerts_enabled') ?? true;

      if (allNotifs && stockAlerts) {
        // Singleton üzerinden servisi çağır
        await NotificationService().showInstantNotification(
          id: 999,
          title: 'Kritik Stok Uyarısı! ⚠️',
          body: '$name stoğun bitmek üzere! Kalan: $count adet.',
        );
        debugPrint("✅ iPhone Bildirimi Gönderildi");
      }
    } catch (e) {
      debugPrint("❌ Bildirim gönderme hatası: $e");
    }
  }

  // --- YENİ HESABA GEÇİŞTE VERİLERİ SIFIRLAMA METODU ---
  Future<void> clearMedications() async {
    _medications = [];
    _error = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cached_medications'); // Eski önbelleği tamamen uçurur
    notifyListeners();
    debugPrint("✅ İlaç önbelleği ve local state başarıyla sıfırlandı.");
  }
}
