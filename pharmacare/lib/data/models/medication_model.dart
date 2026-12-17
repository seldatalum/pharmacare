import 'package:equatable/equatable.dart';

class Medication extends Equatable {
  final int? id;
  final String name;
  final String? barcode;
  final String? genericName;
  final String dosage;
  final String form;
  final int stockCount;
  final int stockThreshold;
  final String? description;
  final String? manufacturer;
  final DateTime? expiryDate;
  final DateTime createdAt;
  final List<String> times;
  final int? familyMemberId;

  const Medication({
    this.id,
    required this.name,
    this.barcode,
    this.genericName,
    required this.dosage,
    required this.form,
    required this.stockCount,
    this.stockThreshold = 5,
    this.description,
    this.manufacturer,
    this.expiryDate,
    required this.createdAt,
    this.times = const [], // Varsayılan boş liste
    this.familyMemberId,
  });

  // --- AKILLI STOK KONTROLÜ ---
  bool get isLowStock {
    final lowerForm = form.toLowerCase();

    // Krem, Şurup vb. için: 5 doz "tam" kabul edilir.
    // Uyarı sadece 4, 3, 2, 1, 0 olunca çıkar.
    if (lowerForm.contains('krem') ||
        lowerForm.contains('şurup') ||
        lowerForm.contains('merhem')) {
      return stockCount < 5;
    }

    // Tabletler için senin girdiğin threshold (varsayılan 5) altına düşünce uyarır.
    return stockCount < stockThreshold;
  }

  // --- BİRİM GÖSTERİMİ (ASLA TÜP YAZMAZ) ---
  String get stockStatusText {
    final lowerForm = form.toLowerCase();

    // Krem veya Şurup ise direkt "5 kullanım" veya "5 doz" yazsın.
    if (lowerForm.contains('krem') || lowerForm.contains('şurup')) {
      return "$stockCount kullanım";
    }

    // Diğer her şey (Tablet, Kapsül vb.) için "adet" yazsın.
    return "$stockCount adet";
  }

  // ... copyWith, toJson ve fromJson kısımları aynı kalacak ...
  // Sadece isLowStock ve stockStatusText kısımlarını yukarıdaki gibi değiştirdiğinden emin ol.

  Medication copyWith(
      {int? id,
      String? name,
      String? barcode,
      String? genericName,
      int? familyMemberId,
      String? dosage,
      String? form,
      int? stockCount,
      int? stockThreshold,
      String? description,
      String? manufacturer,
      DateTime? expiryDate,
      DateTime? createdAt}) {
    return Medication(
      id: id ?? this.id,
      name: name ?? this.name,
      barcode: barcode ?? this.barcode,
      genericName: genericName ?? this.genericName,
      dosage: dosage ?? this.dosage,
      form: form ?? this.form,
      stockCount: stockCount ?? this.stockCount,
      stockThreshold: stockThreshold ?? this.stockThreshold,
      description: description ?? this.description,
      manufacturer: manufacturer ?? this.manufacturer,
      expiryDate: expiryDate ?? this.expiryDate,
      createdAt: createdAt ?? this.createdAt,
      familyMemberId: familyMemberId ?? this.familyMemberId,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        barcode,
        dosage,
        stockCount,
        form,
        familyMemberId,
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'barcode': barcode,
        'genericName': genericName,
        'dosage': dosage,
        'form': form,
        'stockCount': stockCount,
        'stockThreshold': stockThreshold,
        'description': description,
        'manufacturer': manufacturer,
        'expiryDate': expiryDate?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'familyMemberId': familyMemberId,
        'family_member_id': familyMemberId,
      };

  factory Medication.fromJson(Map<String, dynamic> json) => Medication(
        id: json['id'],
        name: json['name'],
        barcode: json['barcode'],
        genericName: json['genericName'] ?? json['generic_name'],
        dosage: json['dosage'] ?? '',
        form: json['form'] ?? 'Tablet',
        stockCount: json['stockCount'] ?? json['stock_count'] ?? 0,
        stockThreshold: json['stockThreshold'] ?? json['stock_threshold'] ?? 5,
        description: json['description'],
        manufacturer: json['manufacturer'],
        expiryDate: json['expiryDate'] != null
            ? DateTime.parse(json['expiryDate'])
            : json['expiry_date'] != null
                ? DateTime.parse(json['expiry_date'])
                : null,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'])
            : json['created_at'] != null
                ? DateTime.parse(json['created_at'])
                : DateTime.now(),
        familyMemberId:
            json['family_member_id'] as int? ?? json['familyMemberId'] as int?,
      );
}
