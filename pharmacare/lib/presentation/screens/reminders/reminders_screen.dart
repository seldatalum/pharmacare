import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/reminder_provider.dart';
import '../../providers/medication_provider.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RemindersScreen extends StatefulWidget {
  final int? familyMemberId;

  const RemindersScreen({super.key, this.familyMemberId});
  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  final _dayNames = ['Pzt', 'Sal', 'Car', 'Per', 'Cum', 'Cmt', 'Paz'];

  // Durum Yönetimi İçin Set Yapıları
  final Set<int> _processingIds = {}; // İşlemi devam edenler (Loading için)
  final Set<int> _completedIds = {}; // Bu oturumda tamamlananlar (Kilit için)

  @override
  void initState() {
    super.initState();
    _loadCompletedFromLocal();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<MedicationProvider>().loadMedications();
      await context.read<ReminderProvider>().loadReminders();
    });
  }

  // Hafızadan bugünün tamamlananlarını oku
  Future<void> _loadCompletedFromLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().split('T')[0];
    List<String>? list = prefs.getStringList('completed_$today');
    if (list != null) {
      setState(() {
        _completedIds.addAll(list.map((e) => int.parse(e)));
      });
    }
  }

  void _showConfetti() {
    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned.fill(
        child: IgnorePointer(
          child: Lottie.asset(
            'assets/animations/confetti.json',
            repeat: false,
            fit: BoxFit.contain,
            onLoaded: (composition) {
              Future.delayed(composition.duration, () {
                if (overlayEntry.mounted) overlayEntry.remove();
              });
            },
          ),
        ),
      ),
    );
    Overlay.of(context).insert(overlayEntry);
  }

  void _showSadAnimation() {
    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Stack(
        children: [
          Container(color: Colors.black.withOpacity(0.1)),
          Center(
            child: IgnorePointer(
              child: Lottie.asset(
                'assets/animations/sad_animation.json',
                width: 250,
                height: 250,
                repeat: false,
                onLoaded: (composition) {
                  Future.delayed(composition.duration, () {
                    if (overlayEntry.mounted) overlayEntry.remove();
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
    Overlay.of(context).insert(overlayEntry);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final prov = context.watch<ReminderProvider>();
    final medProv = context.watch<MedicationProvider>();

    // --- KENDİM (0 veya null) DURUMUNU KESİN EŞLEŞTİREN FİLTRE ---
    // --- KENDİM VE AİLE ÜYELERİ İÇİN SIFIR HATA GÜVENLİ FİLTRE ---

    // --- HER ŞEYİ ÇÖPE ATAN, ASLA DERLEME HATASI VERMEYEN KESİN FİLTRE ---
    // --- KENDİM / AİLE ÜYESİ SENKRONİZASYONUNU ÇÖZEN NİHAİ FİLTRE ---
    // --- GENEL KARIŞIKLIĞI VE KENDİM SAYFASINI ÇÖZEN NET NESNE FİLTRESİ ---
    // --- DIŞARI SIZMAYI VE BOŞALMAYI ENGELLEYEN STRING TABANLI FİLTRE ---
    final List<dynamic> filteredReminders = prov.reminders.where((r) {
      int reminderFamilyId = 0; // Varsayılan: Kendim (0)

      try {
        // Model neyi kısıtlarsa kısıtlasın, r.toString() veya dynamic çağrı ile
        // backend'den enjekte ettiğimiz familyMemberId'yi zorla aratıyoruz
        final String rawString = r.toString();
        final dynamic ham = r;

        if (rawString.contains('familyMemberId:')) {
          final RegExp regExp = RegExp(r'familyMemberId:\s*(\d+)');
          final match = regExp.firstMatch(rawString);
          if (match != null) {
            reminderFamilyId = int.parse(match.group(1)!);
          }
        } else {
          // Eğer toString içinde bulamazsa dynamic şansımızı deniyoruz
          reminderFamilyId = int.parse((ham.familyMemberId ?? 0).toString());
        }
      } catch (e) {
        // Eğer hiçbir şey okunamazsa, Taylor'ın ilaçlarının ana sayfaya
        // sızmasını engellemek için ilacın adına veya ID'sine göre emniyet alıyoruz
        try {
          final dynamic ham = r;
          if (ham.medicationId != null) {
            final int targetMedId = int.parse(ham.medicationId.toString());
            final matchedMeds =
                medProv.medications.where((m) => m.id == targetMedId);
            if (matchedMeds.isNotEmpty) {
              reminderFamilyId = matchedMeds.first.familyMemberId ?? 0;
            }
          }
        } catch (_) {
          reminderFamilyId = 0;
        }
      }

      // Sayfa Ayrımı Kontrolü
      bool isKendimSayfasi = (widget.familyMemberId == null ||
          widget.familyMemberId == 0 ||
          widget.familyMemberId.toString() == '0' ||
          widget.familyMemberId.toString() == 'null');

      if (isKendimSayfasi) {
        // Sadece ana kullanıcıya (0) ait hatırlatıcılar gelsin
        return reminderFamilyId == 0;
      } else {
        // Sadece seçili aile üyesine ait hatırlatıcılar gelsin
        return reminderFamilyId.toString() == widget.familyMemberId.toString();
      }
    }).toList();

    return Scaffold(
      appBar: AppBar(
          title: Text(
              widget.familyMemberId == null || widget.familyMemberId == 0
                  ? 'Hatırlatıcılarım'
                  : 'Üye Hatırlatıcıları'),
          centerTitle: true,
          elevation: 0),
      body: prov.isLoading
          ? const Center(child: CircularProgressIndicator())
          : filteredReminders.isEmpty
              ? _buildEmptyState(isDarkMode)
              : RefreshIndicator(
                  onRefresh: () => prov.loadReminders(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: filteredReminders.length,
                    itemBuilder: (_, i) {
                      final r = filteredReminders[i];

                      // --- İLAÇ İSMİNİ PRISMA İLİŞKİSİNDEN TAM ÇEKME ---
                      // --- İLAÇ İSMİNİ %100 KESİN ÇÖZÜMLEME BLOĞU ---
                      String displayName = 'Kayıtlı İlaç';
                      try {
                        // 1. Yol: Doğrudan r nesnesinin içinde medicationName alanı düzleştirilmiş olarak var mı?
                        if (r.medicationName != null &&
                            r.medicationName.toString().isNotEmpty) {
                          displayName = r.medicationName;
                        }
                        // 2. Yol: Prisma'nın standart ilişkisel nesne ağacı (userMed -> medication -> name)
                        else if (r.userMed != null &&
                            r.userMed.medication != null) {
                          displayName = r.userMed.medication.name;
                        }
                        // 3. Yol: Alternatif isimlendirme senaryosu (userMedication -> medication -> name)
                        else if (r.userMedication != null &&
                            r.userMedication.medication != null) {
                          displayName = r.userMedication.medication.name;
                        }
                        // 4. Yol: Eğer yukarıdakiler boşsa, eldeki medicationId ile MedicationProvider içinden eşleştir
                        else if (r.medicationId != null) {
                          final int targetMedId =
                              int.parse(r.medicationId.toString());
                          final matchedMeds = medProv.medications
                              .where((m) => m.id == targetMedId);
                          if (matchedMeds.isNotEmpty) {
                            displayName = matchedMeds.first.name;
                          }
                        }
                      } catch (e) {
                        // 5. Yol: Son çare olarak ham JSON map dönüşümü üzerinden zorla ayıkla
                        try {
                          final rawJson = r.toJson();
                          if (rawJson['userMed'] != null &&
                              rawJson['userMed']['medication'] != null) {
                            displayName = rawJson['userMed']['medication']
                                    ['name']
                                .toString();
                          } else if (rawJson['medicationName'] != null) {
                            displayName = rawJson['medicationName'].toString();
                          }
                        } catch (_) {}
                      }

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                                color: Colors.grey.withOpacity(0.1))),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () =>
                              _showAddSheet(context, initialReminder: r),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              // --- DÜZELTME: ÇİFT YAZILAN CROSS KELİMESİ TEMİZLENDİ ---
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildReminderHeaderWithFields(
                                    r, displayName, prov),
                                const Divider(height: 24, thickness: 0.5),
                                _buildReminderTime(r),
                                const SizedBox(height: 12),
                                _buildDaysRow(r),
                                if (r.isActive) _buildActionButtons(r, prov),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSheet(context),
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add_alarm_rounded, color: Colors.white),
        label: const Text('Yeni Ekle',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildReminderHeaderWithFields(
      dynamic r, String resolvedMedName, ReminderProvider prov) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14)),
        child: const Icon(Icons.medication_outlined,
            color: AppTheme.primary, size: 24),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(resolvedMedName,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          Text('${r.dosageAmount} adet alım yapılacak',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ]),
      ),
      Switch.adaptive(
          value: r.isActive,
          onChanged: (val) => prov.toggleReminder(r.id, val),
          activeColor: AppTheme.primary),
    ]);
  }

  Widget _buildEmptyState(bool isDarkMode) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset(
              'assets/animations/no_meds_relax.json',
              width: 220,
              height: 220,
              repeat: true,
            ),
            const SizedBox(height: 24),
            Text(
              "Dinlenme Zamanı! ✨",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: isDarkMode ? Colors.white : AppTheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 50),
              child: Text(
                "Şu an almanız gereken bir ilaç yok. Kendinize vakit ayırmanın tadını çıkarın.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDarkMode ? Colors.white70 : Colors.grey.shade600,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderTime(dynamic r) {
    return Row(children: [
      const Icon(Icons.alarm, size: 18, color: AppTheme.primary),
      const SizedBox(width: 6),
      Text(r.time,
          style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary)),
      const Spacer(),
      IconButton(
        icon: const Icon(Icons.delete_sweep_outlined,
            color: AppTheme.danger, size: 22),
        onPressed: () =>
            _confirmDelete(context, context.read<ReminderProvider>(), r.id),
      ),
    ]);
  }

  Widget _buildDaysRow(dynamic r) {
    return Row(
      children: List.generate(7, (i) {
        final active = r.daysOfWeek.contains(i + 1);
        return Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
              color: active ? AppTheme.primary : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8)),
          child: Text(_dayNames[i],
              style: TextStyle(
                  fontSize: 10,
                  color: active ? Colors.white : Colors.grey,
                  fontWeight: active ? FontWeight.bold : FontWeight.normal)),
        );
      }),
    );
  }

  Widget _buildActionButtons(dynamic r, ReminderProvider prov) {
    final isProcessing = _processingIds.contains(r.id);
    final isCompleted = _completedIds.contains(r.id);

    return Column(children: [
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: OutlinedButton(
            onPressed: (isProcessing || isCompleted)
                ? null
                : () async {
                    setState(() => _processingIds.add(r.id));
                    final success = await prov.logDose(r.id, 'skipped');
                    if (success && context.mounted) {
                      _showSadAnimation();
                      setState(() => _completedIds.add(r.id));
                    }
                    if (mounted) setState(() => _processingIds.remove(r.id));
                  },
            style: OutlinedButton.styleFrom(
                foregroundColor: Colors.orange,
                side: const BorderSide(color: Colors.orange),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            child: const Text('Atladım'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton(
            onPressed: (isProcessing || isCompleted)
                ? null
                : () async {
                    setState(() => _processingIds.add(r.id));

                    try {
                      final success = await prov.logDose(r.id, 'taken');

                      if (success && context.mounted) {
                        _showConfetti();
                        setState(() => _completedIds.add(r.id));
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Bu doz zaten kaydedilmiş.')),
                        );
                      }
                    } catch (e) {
                      debugPrint("İşlem Hatası: $e");
                    } finally {
                      if (mounted) setState(() => _processingIds.remove(r.id));
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: isCompleted
                  ? Colors.grey.shade400
                  : (isProcessing ? Colors.grey : AppTheme.secondary),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: isProcessing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : Text(isCompleted ? 'Tamamlandı' : 'Aldım'),
          ),
        ),
      ]),
    ]);
  }

  void _confirmDelete(
      BuildContext context, ReminderProvider prov, int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hatırlatıcıyı Sil'),
        content: const Text('Bu ilaç vaktini silmek üzeresiniz. Emin misiniz?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.danger,
                  foregroundColor: Colors.white,
                  elevation: 0),
              child: const Text('Sil')),
        ],
      ),
    );
    if (confirm == true) prov.deleteReminder(id);
  }

  void _showAddSheet(BuildContext context, {dynamic initialReminder}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddReminderSheet(
        initialReminder: initialReminder,
        familyMemberId: widget.familyMemberId,
      ),
    );
  }
}

class _AddReminderSheet extends StatefulWidget {
  final dynamic initialReminder;
  final int? familyMemberId;

  const _AddReminderSheet({
    this.initialReminder,
    this.familyMemberId,
  });

  @override
  State<_AddReminderSheet> createState() => _AddReminderSheetState();
}

class _AddReminderSheetState extends State<_AddReminderSheet> {
  int? _selectedMedId;
  TimeOfDay _selectedTime = TimeOfDay.now();
  List<int> _selectedDays = [1, 2, 3, 4, 5, 6, 7];
  int _dosageAmount = 1;
  bool _isLoading = false;
  final _dayNames = ['Pzt', 'Sal', 'Car', 'Per', 'Cum', 'Cmt', 'Paz'];

  @override
  void initState() {
    super.initState();
    if (widget.initialReminder != null) {
      final r = widget.initialReminder;
      _selectedMedId = r.medicationId;
      _dosageAmount = r.dosageAmount;
      _selectedDays = List.from(r.daysOfWeek);
      final parts = r.time.split(':');
      if (parts.length == 2) {
        _selectedTime =
            TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final allMeds = context.watch<MedicationProvider>().medications;
    final prov = context.watch<ReminderProvider>();

    final List filteredMedsForForm = allMeds.where((m) {
      if (widget.familyMemberId == null || widget.familyMemberId == 0) {
        return m.familyMemberId == null || m.familyMemberId == 0;
      } else {
        return m.familyMemberId == widget.familyMemberId;
      }
    }).toList();

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
              child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10)))),
          const SizedBox(height: 24),
          Text(
              widget.initialReminder != null
                  ? 'Hatırlatıcıyı Güncelle'
                  : 'Yeni Hatırlatıcı',
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          DropdownButtonFormField<int>(
            value: _selectedMedId,
            hint: const Text('İlaç seçin'),
            decoration: InputDecoration(
                filled: true,
                fillColor: isDarkMode ? Colors.white10 : Colors.grey.shade50,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none),
                prefixIcon: const Icon(Icons.medication_liquid_rounded,
                    color: AppTheme.primary)),
            items: filteredMedsForForm
                .map<DropdownMenuItem<int>>((m) =>
                    DropdownMenuItem<int>(value: m.id, child: Text(m.name)))
                .toList(),
            onChanged: widget.initialReminder != null
                ? null
                : (v) => setState(() => _selectedMedId = v),
          ),
          const SizedBox(height: 16),
          ListTile(
            onTap: () async {
              final picked = await showTimePicker(
                  context: context, initialTime: _selectedTime);
              if (picked != null) setState(() => _selectedTime = picked);
            },
            tileColor: isDarkMode ? Colors.white10 : Colors.grey.shade50,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            leading:
                const Icon(Icons.access_time_filled, color: AppTheme.primary),
            title: Text(
                '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            trailing: const Text('Saat Seç',
                style: TextStyle(
                    color: AppTheme.primary, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 24),
          Row(
            children: List.generate(7, (i) {
              final day = i + 1;
              final selected = _selectedDays.contains(day);
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    if (selected)
                      _selectedDays.remove(day);
                    else
                      _selectedDays.add(day);
                  }),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primary
                            : (isDarkMode
                                ? Colors.white10
                                : Colors.grey.shade100),
                        borderRadius: BorderRadius.circular(10)),
                    child: Center(
                        child: Text(_dayNames[i],
                            style: TextStyle(
                                fontSize: 11,
                                color: selected ? Colors.white : Colors.grey,
                                fontWeight: FontWeight.bold))),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Dozaj Miktarı',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Row(children: [
              IconButton(
                  onPressed: _dosageAmount > 1
                      ? () => setState(() => _dosageAmount--)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline,
                      color: AppTheme.danger)),
              Text('$_dosageAmount Adet',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              IconButton(
                  onPressed: () => setState(() => _dosageAmount++),
                  icon: const Icon(Icons.add_circle_outline,
                      color: AppTheme.secondary)),
            ]),
          ]),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed:
                  _isLoading || _selectedMedId == null || _selectedDays.isEmpty
                      ? null
                      : () => _handleSave(prov, filteredMedsForForm),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18))),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      widget.initialReminder != null
                          ? 'Güncelle'
                          : 'Hatırlatıcıyı Kur',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showConflictDialog(dynamic existingReminder) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Zaten Kayıtlı'),
        content: Text(
          '${existingReminder.medicationName} için zaten bir hatırlatıcı var. Mevcut kaydı düzenlemek ister misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hayır, Yeni Ekle'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Evet, Düzenle'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSave(ReminderProvider prov, List meds) async {
    setState(() => _isLoading = true);

    try {
      final time =
          '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}';

      // 🚨 MUCİZE DEĞİŞİKLİK: Eğer bu bir güncelleme işlemi DEĞİLSE ve ilk defa kaydediliyorsa çakışma ara
      if (widget.initialReminder == null) {
        String? currentMedName;
        for (var m in meds) {
          if (m.id == _selectedMedId) {
            currentMedName = m.name;
            break;
          }
        }

        final existingIndex = prov.reminders.indexWhere((r) {
          bool isSameFamily = (r.familyMemberId?.toString() ==
                  widget.familyMemberId?.toString()) ||
              (r.familyMemberId == null && widget.familyMemberId == 0) ||
              (r.familyMemberId == 0 && widget.familyMemberId == null);

          bool isSameMed = (r.medicationId == _selectedMedId) ||
              (currentMedName != null &&
                  r.medicationName.trim().toLowerCase() ==
                      currentMedName.trim().toLowerCase());

          return isSameFamily && isSameMed;
        });

        // Eğer veritabanında bu ilaçtan varsa ve kullanıcı "zorla yeni ekle" demediyse popup çıkar
        if (existingIndex != -1) {
          final existingReminder = prov.reminders[existingIndex];
          setState(() => _isLoading = false);

          final bool? goToEdit = await _showConflictDialog(existingReminder);

          if (goToEdit == true && mounted) {
            Navigator.of(context).pop(); // İlk sheet'i kapat

            // 🟢 SEÇENEK A: Düzenleme modunda sayfayı baştan aç
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (ctx) => _AddReminderSheet(
                initialReminder: existingReminder,
                familyMemberId: widget.familyMemberId,
              ),
            );
          } else if (goToEdit == false && mounted) {
            // 🔵 SEÇENEK B: "Yine de Ekle" seçildi! Çakışma kontrolünü tamamen pas geçip direkt ekliyoruz:
            setState(() => _isLoading = true);
            final success = await prov.addReminder(
              medicationId: _selectedMedId!,
              familyMemberId: widget.familyMemberId ?? 0,
              time: time,
              daysOfWeek: _selectedDays,
              dosageAmount: _dosageAmount,
            );

            if (success && mounted) {
              Navigator.of(context).pop();
              await prov.loadReminders();
            }
          }
          return; // Akışı burada kes, aşağıya sızmasın
        }
      }

      // --- ÇAKIŞMA YOKSA VEYA KULLANICI DÜZENLEME PANELİNDEYSE BURASI TETİKLENİR ---
      bool success;
      if (widget.initialReminder != null) {
        success = await prov.updateReminder(
          id: widget.initialReminder!.id,
          medicationId: _selectedMedId!,
          time: time,
          daysOfWeek: _selectedDays,
          dosageAmount: _dosageAmount,
        );
      } else {
        success = await prov.addReminder(
          medicationId: _selectedMedId!,
          familyMemberId: widget.familyMemberId ?? 0,
          time: time,
          daysOfWeek: _selectedDays,
          dosageAmount: _dosageAmount,
        );
      }

      if (success && mounted) {
        Navigator.of(context).pop();
        await prov.loadReminders();
      } else if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Hata: Sunucu işlemi gerçekleştiremedi.'),
              backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      debugPrint("Kayıt işlemi sırasında hata: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
