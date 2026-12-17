import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_service.dart';
import '../../../core/theme/app_theme.dart';
import 'family_member_detail_screen.dart';

class FamilyMemberModel {
  final int id;
  final String name;
  final String relation;
  final DateTime? birthDate;
  final String? notes;

  FamilyMemberModel(
      {required this.id,
      required this.name,
      required this.relation,
      this.birthDate,
      this.notes});

  factory FamilyMemberModel.fromJson(Map<String, dynamic> json) =>
      FamilyMemberModel(
        id: json['id'],
        name: json['name'],
        relation: json['relation'] ?? '',
        birthDate: json['birthDate'] != null
            ? DateTime.parse(json['birthDate'])
            : null,
        notes: json['notes'],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'birthDate': birthDate?.toIso8601String(),
        'notes': notes,
      };

  int? get age {
    if (birthDate == null) return null;
    final today = DateTime.now();
    int age = today.year - birthDate!.year;
    if (today.month < birthDate!.month ||
        (today.month == birthDate!.month && today.day < birthDate!.day)) age--;
    return age;
  }
}

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  List<FamilyMemberModel> _members = [];
  bool _isLoading = true;

  // --- DÜZELTME: Dropdown çökmesini önlemek için hem 'Kendim' hem 'Kendisi' eklendi ---
  final _relations = [
    'Kendim',
    'Kendisi',
    'Anne',
    'Baba',
    'Cocuk',
    'Es',
    'Kardes',
    'Buyukanne',
    'Buyukbaba',
    'Diger'
  ];

  // --- DÜZELTME: İkon haritası her iki kelimeyi de destekleyecek hale getirildi ---
  final _relationIcons = {
    'Kendim': Icons.person,
    'Kendisi': Icons.person,
    'Anne': Icons.woman,
    'Baba': Icons.man,
    'Cocuk': Icons.child_care,
    'Es': Icons.favorite,
    'Kardes': Icons.people,
    'Buyukanne': Icons.elderly_woman,
    'Buyukbaba': Icons.elderly,
    'Diger': Icons.person_outline,
  };

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedData = prefs.getString('cached_family');
      if (cachedData != null) {
        final List<dynamic> decodedData = jsonDecode(cachedData);
        setState(() {
          _members =
              decodedData.map((m) => FamilyMemberModel.fromJson(m)).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Aile önbellek okuma hatası: $e");
    }

    if (_members.isEmpty) {
      setState(() => _isLoading = true);
    }

    try {
      final data = await ApiService().getFamilyMembers();

      setState(() {
        _members = data.map((m) => FamilyMemberModel.fromJson(m)).toList();
        _isLoading = false;
      });

      final prefs = await SharedPreferences.getInstance();
      final String encodedData =
          jsonEncode(_members.map((m) => m.toJson()).toList());
      await prefs.setString('cached_family', encodedData);
    } catch (e) {
      print(
          "⚠️ Backend kapalı veya internet yok. Aile üyeleri önbellekten gösteriliyor: $e");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteMember(int id) async {
    try {
      await ApiService().dio.delete('/family/$id');
      await _loadMembers();
    } catch (_) {}
  }

  void _showAddSheet({FamilyMemberModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String selectedRelation = existing?.relation ?? 'Diger';
    DateTime? selectedDate = existing?.birthDate;

    // --- MÜHENDİSLİK ÖNLEMİ: Dropdown'da listede olmayan bir değer gelirse 'Kendim'e güvenle eşle ---
    if (selectedRelation == 'Kendisi' ||
        !_relations.contains(selectedRelation)) {
      selectedRelation = 'Kendim';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                  child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 20),
              Text(existing == null ? 'Aile Uyesi Ekle' : 'Bilgileri Duzenle',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              TextField(
                controller: nameCtrl,
                // Ana kullanıcı hesabı düzenlenirken ismi kilitliyoruz ki tutarlılık bozulmasın
                enabled: existing?.id != 0,
                decoration: InputDecoration(
                  labelText: 'Ad Soyad',
                  prefixIcon: const Icon(Icons.person_outlined),
                  filled: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedRelation,
                // Ana kullanıcıysa ilişki türü değiştirilemesin (Kendim kalmalı)
                onChanged: existing?.id == 0
                    ? null
                    : (v) => setSheetState(() => selectedRelation = v!),
                decoration: InputDecoration(
                  labelText: 'Yakinlik',
                  prefixIcon: const Icon(Icons.people_outlined),
                  filled: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                ),
                items: _relations
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: existing?.id == 0
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate ?? DateTime(1990),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                          helpText: 'Dogum Tarihi',
                        );
                        if (picked != null)
                          setSheetState(() => selectedDate = picked);
                      },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.cake_outlined, color: Colors.grey),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                      selectedDate == null
                          ? 'Dogum Tarihi Sec'
                          : '${selectedDate!.day.toString().padLeft(2, '0')}.${selectedDate!.month.toString().padLeft(2, '0')}.${selectedDate!.year}',
                      style: TextStyle(
                          color: selectedDate == null
                              ? Colors.grey
                              : Colors.black87,
                          fontSize: 16),
                    )),
                    if (selectedDate != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: AppTheme.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12)),
                        child: Text(
                            '${DateTime.now().year - selectedDate!.year} yas',
                            style: const TextStyle(
                                color: AppTheme.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                    const SizedBox(width: 8),
                    const Icon(Icons.calendar_today,
                        color: Colors.grey, size: 18),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notlar (opsiyonel)',
                  prefixIcon: const Icon(Icons.notes_outlined),
                  filled: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final body = {
                      'name': nameCtrl.text.trim(),
                      'relation': selectedRelation,
                      'birthDate': selectedDate?.toIso8601String(),
                      'notes': notesCtrl.text.trim().isEmpty
                          ? null
                          : notesCtrl.text.trim(),
                    };
                    try {
                      if (existing == null) {
                        await ApiService().addFamilyMember(body);
                      } else {
                        await ApiService()
                            .updateFamilyMember(existing.id, body);
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadMembers();
                    } catch (e) {
                      print('HATA OLUŞTU: $e');
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                            content: Text(
                                'İşlem başarısız: İnternet bağlantınızı kontrol edin.'),
                            backgroundColor: Colors.red));
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14))),
                  child: Text(existing == null ? 'Ekle' : 'Guncelle',
                      style: const TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Aile Uyeleri'), centerTitle: true, elevation: 0),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _members.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.people_outline,
                          size: 72, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      const Text('Henuz aile uyesi eklenmedi',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Text('Aile uyelerinizin ilaclarini takip edin',
                          style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadMembers,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: _members.length,
                    itemBuilder: (_, i) {
                      final m = _members[i];
                      final icon =
                          _relationIcons[m.relation] ?? Icons.person_outline;

                      // --- DÜZELTME: 'Kendim' veya 'Kendisi' olma durumunun kesin tespiti ---
                      final bool isSelfCard = (m.id == 0 ||
                          m.relation.toLowerCase() == 'kendim' ||
                          m.relation.toLowerCase() == 'kendisi');

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    FamilyMemberDetailScreen(familyMember: m),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                      color: AppTheme.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(14)),
                                  child: Icon(icon,
                                      color: AppTheme.primary, size: 26),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(m.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16)),
                                      const SizedBox(height: 2),
                                      Row(children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                              color: AppTheme.primary
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(10)),
                                          child: Text(m.relation,
                                              style: const TextStyle(
                                                  color: AppTheme.primary,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600)),
                                        ),
                                        if (m.age != null) ...[
                                          const SizedBox(width: 6),
                                          Text('${m.age} yas',
                                              style: TextStyle(
                                                  color: Colors.grey.shade500,
                                                  fontSize: 12)),
                                        ],
                                      ]),
                                      if (m.notes != null &&
                                          m.notes!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(m.notes!,
                                            style: TextStyle(
                                                color: Colors.grey.shade400,
                                                fontSize: 12)),
                                      ],
                                    ],
                                  ),
                                ),
                                Column(
                                  children: [
                                    // --- DÜZELTME: Kendim hesabı yanlışlıkla basılsa bile artık patlamayacak ---
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined,
                                          color: AppTheme.primary, size: 20),
                                      onPressed: () =>
                                          _showAddSheet(existing: m),
                                    ),
                                    // --- DÜZELTME: Şart 'isSelfCard' olarak zırhlandı, kendi çöp kutumuz kesin olarak kalktı ---
                                    if (!isSelfCard)
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline,
                                            color: AppTheme.danger, size: 20),
                                        onPressed: () async {
                                          final confirm =
                                              await showDialog<bool>(
                                            context: context,
                                            builder: (_) => AlertDialog(
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16)),
                                              title: const Text('Sil'),
                                              content: Text(
                                                  '${m.name} silinsin mi?'),
                                              actions: [
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            context, false),
                                                    child: const Text('Iptal')),
                                                ElevatedButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            context, true),
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                            backgroundColor:
                                                                AppTheme.danger,
                                                            foregroundColor:
                                                                Colors.white),
                                                    child: const Text('Sil')),
                                              ],
                                            ),
                                          );
                                          if (confirm == true)
                                            await _deleteMember(m.id);
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSheet(),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text('Uye Ekle'),
      ),
    );
  }
}
