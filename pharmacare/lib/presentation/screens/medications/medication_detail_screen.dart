import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../../../core/network/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/medication_model.dart';
import '../../providers/medication_provider.dart';

class MedicationDetailScreen extends StatefulWidget {
  final Medication medication;
  const MedicationDetailScreen({super.key, required this.medication});

  @override
  State<MedicationDetailScreen> createState() => _MedicationDetailScreenState();
}

class _MedicationDetailScreenState extends State<MedicationDetailScreen> {
  Map<String, dynamic>? _detail;
  bool _loadingDetail = true;
  final TextEditingController _stockController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void dispose() {
    _stockController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    final med = widget.medication;
    Map<String, dynamic>? result;

    try {
      // 🚀 KESİN ÇÖZÜM: Veritabanındaki eski kirli 'genericName' alanlarını tamamen çöpe atıyoruz.
      // Sadece ve sadece ilacın yalın ticari adıyla (Örn: "Majezik", "Apranax") istek atıyoruz.
      final String cleanName = med.name.trim();

      debugPrint("🩺 AI Detay İstetiği Atılıyor: $cleanName");
      result = await ApiService().getMedicationDetail(cleanName.toLowerCase());
    } catch (e) {
      debugPrint("Ön yüz detay çekme hatası: $e");
    }

    if (mounted) {
      setState(() {
        _detail = result;
        _loadingDetail = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sayfanın anlık güncellenmesi için watch kullanıyoruz
    final medsProvider = context.watch<MedicationProvider>();

    // Listeden en güncel ilacı buluyoruz
    final med = medsProvider.medications.firstWhere(
      (m) => m.id == widget.medication.id,
      orElse: () => widget.medication,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(med.name),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
            onPressed: () => _confirmDelete(context, medsProvider),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Üst kart
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.primary.withOpacity(0.8), AppTheme.primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.medication,
                            color: Colors.white, size: 32),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(med.name,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold)),
                            if (med.genericName != null)
                              Text(med.genericName!,
                                  style: TextStyle(
                                      color: Colors.white.withOpacity(0.8),
                                      fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    _chip(med.form),
                    const SizedBox(width: 8),
                    if (med.dosage.isNotEmpty) _chip(med.dosage),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Stok kartı (DÜZELTİLDİ: Artık "tüp" yazmaz, modeldeki akıllı metni basar)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: (med.isLowStock ? AppTheme.warning : AppTheme.secondary)
                    .withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color:
                        (med.isLowStock ? AppTheme.warning : AppTheme.secondary)
                            .withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.inventory_2_outlined,
                      color: med.isLowStock
                          ? AppTheme.warning
                          : AppTheme.secondary,
                      size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Mevcut Stok',
                            style: TextStyle(
                                color: Colors.grey.shade500, fontSize: 12)),
                        // --- DÜZELTME: stockStatusText kullanıldı ---
                        Text(med.stockStatusText,
                            style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: med.isLowStock
                                    ? AppTheme.warning
                                    : AppTheme.secondary)),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: (med.isLowStock
                                ? AppTheme.warning
                                : AppTheme.secondary)
                            .withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(med.isLowStock ? 'Stok Az' : 'Normal',
                        style: TextStyle(
                            color: med.isLowStock
                                ? AppTheme.warning
                                : AppTheme.secondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Stok güncelle
            const Text('Stok Güncelle',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: med.stockCount > 0
                          ? () => medsProvider.updateStock(
                              med.id!, med.stockCount - 1)
                          : null,
                      icon: const Icon(Icons.remove,
                          color: Colors.white, size: 18),
                      label: const Text('Azalt',
                          style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.danger,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          medsProvider.updateStock(med.id!, med.stockCount + 1),
                      icon:
                          const Icon(Icons.add, color: Colors.white, size: 18),
                      label: const Text('Artır',
                          style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.secondary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _stockController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'Stok gir...',
                      filled: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                    onSubmitted: (v) {
                      final val = int.tryParse(v);
                      if (val != null && val >= 0) {
                        medsProvider.updateStock(med.id!, val);
                        _stockController.clear();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  width: 80,
                  child: ElevatedButton(
                    onPressed: () {
                      final val = int.tryParse(_stockController.text);
                      if (val != null && val >= 0) {
                        medsProvider.updateStock(med.id!, val);
                        _stockController.clear();
                        FocusScope.of(context).unfocus();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: const FittedBox(
                        child: Text('Kaydet',
                            style: TextStyle(color: Colors.white))),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // İlaç bilgileri
            const Text('İlaç Bilgileri',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(children: [
                  _row(Icons.category_outlined, 'Form', med.form),
                  if (med.dosage.isNotEmpty)
                    _row(Icons.scale_outlined, 'Doz', med.dosage),
                  if (med.barcode != null)
                    _row(Icons.qr_code, 'Barkod', med.barcode!),
                  if (med.manufacturer != null)
                    _row(Icons.business_outlined, 'Üretici', med.manufacturer!),
                ]),
              ),
            ),
            const SizedBox(height: 20),

            // Klinik bilgiler... (Diğer kısımlar aynı kalabilir)
            const Text('Klinik Bilgiler',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (_loadingDetail)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator()))
            else if (_detail == null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.info_outline, color: Colors.grey),
                      SizedBox(width: 8),
                      Expanded(
                          child: Text('Bu ilaç için klinik bilgi bulunamadı.',
                              style: TextStyle(color: Colors.grey))),
                    ]),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final name = widget.medication.name;
                          final q = Uri.encodeComponent(
                              name + ' etken madde kullanim');
                          launchUrl(
                              Uri.parse('https://www.google.com/search?q=' + q),
                              mode: LaunchMode.externalApplication);
                        },
                        icon: const Icon(Icons.search, size: 18),
                        label: const Text('Web de Ara'),
                      ),
                    ),
                  ],
                ),
              )
            else
              Column(children: [
                if (_detail!['activeIngredient'] != null)
                  _detailCard('💊 Etken Madde', _detail!['activeIngredient'],
                      Colors.blue),
                if (_detail!['purpose'] != null)
                  _detailCard(
                      '🎯 Kullanım Amacı', _detail!['purpose'], Colors.green),
                if (_detail!['usage'] != null)
                  _detailCard(
                      '📋 Endikasyonlar', _detail!['usage'], Colors.teal),
                if (_detail!['warnings'] != null)
                  _detailCard(
                      '⚠️ Uyarılar', _detail!['warnings'], Colors.orange),
                if (_detail!['dosage'] != null)
                  _detailCard('💉 Dozaj', _detail!['dosage'], Colors.purple),
                if (_detail!['doNotUse'] != null)
                  _detailCard(
                      '🚫 Kullanmayın', _detail!['doNotUse'], Colors.red),
                if (_detail!['pregnancyWarning'] != null)
                  _detailCard(
                      '🤰 Gebelik', _detail!['pregnancyWarning'], Colors.pink),
              ]),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // --- YARDIMCI WIDGETLAR ---
  Widget _chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(20)),
        child: Text(label,
            style: const TextStyle(color: Colors.white, fontSize: 12)),
      );

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Icon(icon, size: 18, color: Colors.grey.shade400),
          const SizedBox(width: 12),
          Text(label,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          const Spacer(),
          Flexible(
              child: Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w500, fontSize: 13),
                  textAlign: TextAlign.right)),
        ]),
      );

  Widget _detailCard(String title, String content, Color color) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                      color: color, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: color, fontSize: 13)),
            ]),
            const SizedBox(height: 8),
            Text(content,
                style: const TextStyle(fontSize: 13, height: 1.6),
                textAlign: TextAlign.left),
          ],
        ),
      );

  Future<void> _confirmDelete(
      BuildContext context, MedicationProvider meds) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('İlacı Sil'),
        content:
            Text('${widget.medication.name} ilacını silmek istiyor musunuz?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('İptal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm == true && widget.medication.id != null) {
      meds.deleteMedication(widget.medication.id!);
      if (context.mounted) Navigator.pop(context);
    }
  }
}
