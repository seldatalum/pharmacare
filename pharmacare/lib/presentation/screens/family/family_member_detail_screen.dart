import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/reminder_provider.dart';
import '../medications/medication_detail_screen.dart';
import '../reminders/reminders_screen.dart';
import '../medications/add_medication_screen.dart';
import '../../../data/models/medication_model.dart';

class FamilyMemberDetailScreen extends StatefulWidget {
  final dynamic familyMember;

  const FamilyMemberDetailScreen({super.key, required this.familyMember});

  @override
  State<FamilyMemberDetailScreen> createState() =>
      _FamilyMemberDetailScreenState();
}

class _FamilyMemberDetailScreenState extends State<FamilyMemberDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final reminderProv = context.read<ReminderProvider>();
        if (reminderProv.reminders.isEmpty) {
          reminderProv.loadReminders();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final String name = widget.familyMember.name ?? 'Üye';
    final String relation = widget.familyMember.relation ?? '';
    final int memberId = widget.familyMember.id;

    // --- MÜHENDİSLİK KONTROLÜ: KENDİM DURUMUNU YAKALAMA ---
    final bool isKendim = (memberId == 0 || 
        relation.trim().toLowerCase() == 'kendim' || 
        relation.trim().toLowerCase() == 'kendisi');

    final allMeds = context.watch<MedicationProvider>().medications;
    List<Medication> memberMedications;

    if (isKendim) {
      // Kendim ekranındaysak familyMemberId null veya 0 olan ilaçları süz
      memberMedications = allMeds.where((m) {
        return m.familyMemberId == null || m.familyMemberId == 0;
      }).toList();
    } else {
      // Aile üyesi ekranındaysak doğrudan ID ile eşleştir
      memberMedications =
          allMeds.where((m) => m.familyMemberId == memberId).toList();
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18)),
              if (relation.isNotEmpty)
                Text(relation,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.normal,
                        color: Colors.white70)),
            ],
          ),
          backgroundColor: Colors.blueAccent,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            tabs: [
              Tab(
                  icon: Icon(Icons.medical_services_outlined),
                  text: "İlaçları"),
              Tab(icon: Icon(Icons.alarm), text: "Hatırlatıcıları"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildMedicationsTab(memberMedications),
            _buildRemindersTab(context, isKendim, memberId),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showAddMenu(context, name, memberId, isKendim),
          icon: const Icon(Icons.add),
          label: const Text("Yeni Ekle"),
          backgroundColor: Colors.blueAccent,
        ),
      ),
    );
  }

  Widget _buildMedicationsTab(List<Medication> memberMedications) {
    if (memberMedications.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.medication_liquid_outlined,
                size: 80, color: Colors.grey.withOpacity(0.4)),
            const SizedBox(height: 16),
            const Text("Henüz ilaç eklenmemiş",
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey)),
            const Text("Yeni ilaç ekleyerek takibi başlatın.",
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: memberMedications.length,
      itemBuilder: (context, index) {
        final ilac = memberMedications[index];

        IconData iconData = Icons.medication;
        String form = (ilac.form ?? '').toLowerCase();
        if (form.contains('şurup') || form.contains('damla')) {
          iconData = Icons.water_drop_outlined;
        } else if (form.contains('krem') || form.contains('jel')) {
          iconData = Icons.auto_fix_normal_outlined;
        }

        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (c) => MedicationDetailScreen(medication: ilac))),
            leading: CircleAvatar(
              backgroundColor: Colors.blueAccent.withOpacity(0.1),
              child: Icon(iconData, color: Colors.blueAccent),
            ),
            title: Text(ilac.name ?? 'Bilinmeyen İlaç',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
                '${ilac.dosage ?? ''} • Stok: ${ilac.stockCount ?? 0} adet'),
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
          ),
        );
      },
    );
  }

  Widget _buildRemindersTab(BuildContext context, bool isKendim, int memberId) {
    final List<dynamic> allReminders =
        context.watch<ReminderProvider>().reminders;

    // --- MODEL VE SİLME HATASI VERMEYEN DÜZLEŞTİRİLMİŞ YENİ SÜZGEÇ ---
    final List memberReminders = allReminders.where((r) {
      int reminderFamilyId = 0;

      try {
        final dynamic ham = r;
        // Eğer backend'den haritalanmış familyMemberId varsa oku
        if (ham.familyMemberId != null) {
          reminderFamilyId = int.parse(ham.familyMemberId.toString());
        } 
        // Yoksa model içindeki userMed ağacına güvenli bak
        else if (ham.userMed != null && ham.userMed.familyMemberId != null) {
          reminderFamilyId = int.parse(ham.userMed.familyMemberId.toString());
        }
      } catch (e) {
        // Hata durumunda string log taraması (Emniyet kemeri)
        try {
          final String rStr = r.toString();
          if (rStr.contains('familyMemberId:')) {
            final RegExp regExp = RegExp(r'familyMemberId:\s*(\d+)');
            final match = regExp.firstMatch(rStr);
            if (match != null) reminderFamilyId = int.parse(match.group(1)!);
          }
        } catch (_) {}
      }

      if (isKendim) {
        return reminderFamilyId == 0;
      } else {
        return reminderFamilyId == memberId;
      }
    }).toList();

    if (memberReminders.isEmpty) {
      return const Center(
        child: Text("Hatırlatıcı bulunamadı",
            style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: memberReminders.length,
      itemBuilder: (context, index) {
        final dynamic r = memberReminders[index];

        return Card(
          elevation: 3,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: Colors.blueAccent.withOpacity(0.1)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: ListTile(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (c) => const RemindersScreen())),
              leading: CircleAvatar(
                backgroundColor: Colors.blueAccent.withOpacity(0.1),
                child: const Icon(Icons.alarm_on_rounded,
                    color: Colors.blueAccent),
              ),
              title: Text(
                r.medicationName ?? 'Bilinmeyen İlaç',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    const Icon(Icons.access_time,
                        size: 14, color: Colors.blueAccent),
                    const SizedBox(width: 4),
                    Text(
                      r.time ?? '00:00',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.blueAccent),
                    ),
                    const SizedBox(width: 16),
                    const Icon(Icons.info_outline,
                        size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      '${r.dosageAmount ?? 1} Doz',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              trailing: Switch.adaptive(
                value: r.isActive ?? true,
                onChanged: (val) =>
                    context.read<ReminderProvider>().toggleReminder(r.id, val),
                activeColor: Colors.blueAccent,
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAddMenu(BuildContext context, String name, int memberId, bool isKendim) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10)),
              ),
              Text("$name İçin Ne Eklemek İstersiniz?",
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.medication)),
                title: const Text("Yeni İlaç Ekle",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () async {
                  final medProvider = context.read<MedicationProvider>();
                  final int? currentId = isKendim ? null : memberId;

                  Navigator.pop(context);

                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => AddMedicationScreen(
                        familyMemberId: currentId,
                      ),
                    ),
                  );

                  if (mounted) await medProvider.loadMedications();
                },
              ),
              const Divider(),
              ListTile(
                leading: CircleAvatar(
                    backgroundColor: Colors.orange.withOpacity(0.1),
                    child: const Icon(Icons.alarm_add, color: Colors.orange)),
                title: const Text("Yeni Hatırlatıcı Ekle",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  final int? currentId = isKendim ? null : memberId;

                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (c) =>
                              RemindersScreen(familyMemberId: currentId)));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}