import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:lottie/lottie.dart'; // Lottie eklendi
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/medication_provider.dart';
import '../../widgets/medication_card.dart';
import '../../providers/reminder_provider.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  File? _profileImage;
  IconData? _profileIcon;
  String _selectedTime = 'Sabah';

  @override
  void initState() {
    super.initState();
    _loadProfileData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ReminderProvider>().loadReminders();
        context.read<MedicationProvider>().loadMedications();
      }
    });
  }

  // --- GÜNCELLENEN DASHBOARD BOŞ DURUM TASARIMI ---
  Widget _buildDashboardEmptyState(bool isDarkMode) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Lottie.asset(
              'assets/animations/no_meds_relax.json',
              width: 160,
              height: 160,
              repeat: true,
            ),
            const SizedBox(height: 12),
            Text(
              "Dinlenme Zamanı! ✨",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDarkMode ? Colors.white : AppTheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "$_selectedTime vaktinde içilecek ilaç yok.",
              style: TextStyle(
                color: isDarkMode ? Colors.white60 : Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadAllData() async {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MedicationProvider>().loadMedications();
        context.read<ReminderProvider>().loadReminders();
      }
    });
    await _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? imageName = prefs.getString('profile_image_name');
    final int? iconCode = prefs.getInt('profile_icon_code');

    if (imageName != null) {
      final directory = await getApplicationDocumentsDirectory();
      final String fullPath = p.join(directory.path, imageName);
      final file = File(fullPath);

      if (await file.exists()) {
        setState(() {
          _profileImage = file;
          _profileIcon = null;
        });
      }
    } else if (iconCode != null) {
      setState(() {
        _profileIcon = const [Icons.face,Icons.pets,Icons.psychology,Icons.auto_awesome,Icons.rocket_launch,Icons.star,Icons.favorite,Icons.directions_run].firstWhere((icon)=>icon.codePoint==iconCode,orElse:()=>Icons.face);
        _profileImage = null;
      });
    } else {
      setState(() {
        _profileImage = null;
        _profileIcon = null;
      });
    }
  }

  Widget _buildHeroCard(String greeting, String userName) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primary, AppTheme.primary.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$greeting 👋',
              style: const TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 4),
          Text(userName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.auto_awesome, color: Colors.white, size: 16),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Yaşam kaliteniz tesadüflerin değil, disiplinli adımların eseridir ✨",
                    softWrap: true,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline() {
    final times = [
      {
        'label': 'Sabah',
        'icon': Icons.wb_sunny_outlined,
        'color': Colors.orange
      },
      {'label': 'Öğle', 'icon': Icons.light_mode, 'color': Colors.amber},
      {'label': 'Akşam', 'icon': Icons.wb_twilight, 'color': Colors.indigo},
      {
        'label': 'Gece',
        'icon': Icons.nightlight_round,
        'color': Colors.blueGrey
      },
    ];

    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: times.length,
        itemBuilder: (context, index) {
          final time = times[index];
          final bool isSelected = _selectedTime == time['label'];

          return GestureDetector(
            onTap: () =>
                setState(() => _selectedTime = time['label'] as String),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 90,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color:
                    isSelected ? AppTheme.primary : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(22),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                            color: AppTheme.primary.withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 5))
                      ]
                    : [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 4))
                      ],
                border: Border.all(
                  color: isSelected
                      ? AppTheme.primary
                      : Colors.grey.withOpacity(0.1),
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    time['icon'] as IconData,
                    color: isSelected ? Colors.white : time['color'] as Color,
                    size: 28,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    time['label'] as String,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : null,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final meds = context.watch<MedicationProvider>();
    final reminderProvider = context.watch<ReminderProvider>();
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final now = DateTime.now();
    final greeting = now.hour < 12
        ? 'Günaydın'
        : now.hour < 18
            ? 'İyi günler'
            : 'İyi akşamlar';

    // --- DASHBOARD VAKİT VE TİP UYUŞMAZLIĞINI BİTİREN KESİN FİLTRE ---
    final filteredMeds = meds.medications.where((medication) {
      // Bu ilaca ait hatırlatıcıları bul
      final medicationReminders = reminderProvider.reminders
          .where((r) => r.medicationId == medication.id)
          .toList();

      // Hiç hatırlatıcı yoksa bu ilacı gösterme
      if (medicationReminders.isEmpty) return false;

      // Saate göre vakit filtresi
      return medicationReminders.any((r) {
        // time field'ı "HH:mm" string formatında — direkt parse ediyoruz
        final parts = r.time.split(':');
        if (parts.length < 2) return false;
        final int hour = int.tryParse(parts[0].trim()) ?? -1;
        if (hour == -1) return false;

        switch (_selectedTime) {
          case 'Sabah':
            return hour >= 5 && hour < 12;
          case 'Öğle':
            return hour >= 12 && hour < 17;
          case 'Akşam':
            return hour >= 17 && hour < 21;
          case 'Gece':
            return hour >= 21 || hour < 5;
          default:
            return false;
        }
      });
    }).toList();

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _loadAllData(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 4,
                      child: _buildHeroCard(
                          greeting, auth.user?.name ?? 'Kullanıcı'),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: () async {
                        await context.push(AppConstants.profileRoute);
                        _loadProfileData();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: AppTheme.primary.withOpacity(0.2),
                              width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: AppTheme.primary.withOpacity(0.1),
                          backgroundImage: _profileImage != null
                              ? FileImage(_profileImage!)
                              : null,
                          child: _profileImage == null
                              ? Icon(_profileIcon ?? Icons.person,
                                  color: AppTheme.primary, size: 35)
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                const Text('Günün Programı',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                _buildTimeline(),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                        child: StatCard(
                            icon: Icons.medication_rounded,
                            label: 'Toplam İlaç',
                            value: '${meds.medications.length}',
                            color: AppTheme.primary)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: StatCard(
                            icon: Icons.auto_delete_outlined,
                            label: 'Stok Azalan',
                            value: '${meds.lowStockMedications.length}',
                            color: AppTheme.warning)),
                  ],
                ),
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('$_selectedTime İlaçları',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    TextButton(
                        onPressed: () =>
                            context.push(AppConstants.medicationsRoute),
                        child: const Text('Tümü')),
                  ],
                ),
                const SizedBox(height: 12),
                if (meds.isLoading || reminderProvider.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (filteredMeds.isEmpty)
                  _buildDashboardEmptyState(
                      isDarkMode) // YENİ FONKSİYON BURADA ÇAĞRILIYOR
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredMeds.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) =>
                        MedicationCard(medication: filteredMeds[i]),
                  ),
                const SizedBox(height: 80),
              ],
            ),
          ),
        ),
      ),
      // ... BottomNavigationBar ve FAB kısımları aynı kalıyor
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) {
          setState(() => _selectedIndex = i);
          if (i == 1) context.push(AppConstants.medicationsRoute);
          if (i == 2) context.push(AppConstants.remindersRoute);
          if (i == 3) context.push(AppConstants.familyRoute);
          if (i == 4) context.push(AppConstants.reportsRoute);
        },
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Ana Sayfa'),
          BottomNavigationBarItem(
              icon: Icon(Icons.medication_outlined),
              activeIcon: Icon(Icons.medication),
              label: 'İlaçlarım'),
          BottomNavigationBarItem(
              icon: Icon(Icons.alarm_outlined),
              activeIcon: Icon(Icons.alarm_on),
              label: 'Hatırlatıcı'),
          BottomNavigationBarItem(
              icon: Icon(Icons.people_outline),
              activeIcon: Icon(Icons.people_alt),
              label: 'Aile'),
          BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart_outlined),
              activeIcon: Icon(Icons.bar_chart_rounded),
              label: 'Raporlar'),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppConstants.qrScanRoute),
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white),
        label: const Text('QR Tara',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

// Widget ağacında kullanılan yardımcı sınıf (StatCard)
class StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const StatCard(
      {super.key,
      required this.icon,
      required this.label,
      required this.value,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(value,
              style: TextStyle(
                  fontSize: 24, fontWeight: FontWeight.bold, color: color)),
          Text(label,
              style: TextStyle(fontSize: 12, color: color.withOpacity(0.8))),
        ],
      ),
    );
  }
}
