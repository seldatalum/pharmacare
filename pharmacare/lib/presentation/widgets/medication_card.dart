import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/medication_model.dart';

class MedicationCard extends StatelessWidget {
  final Medication medication;
  final VoidCallback? onTap;

  const MedicationCard({super.key, required this.medication, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        // --- 3. MADDE: FLOATING EFEKTİ ---
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 8), // Gölgeyi aşağı kaydırarak derinlik verdik
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight( // İçerik kadar yükseklik alması için
            child: Row(
              children: [
                // --- 3. MADDE: RENK KODLU KRİTİKLİK ŞERİDİ ---
                Container(
                  width: 6,
                  // Eğer ilaç kritik kategorisindeyse veya tarihi geçmişse kırmızı şerit
                  color: _statusColor == AppTheme.danger ? Colors.redAccent : _statusColor,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        // İkon Kutusu
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _statusColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(_getIcon(), color: _statusColor, size: 24),
                        ),
                        const SizedBox(width: 12),
                        // İsim ve Dozaj
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(medication.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 4),
                              Text('${medication.dosage} • ${medication.form}',
                                  style: TextStyle(
                                      color: Colors.grey.shade600, fontSize: 12)),
                            ],
                          ),
                        ),
                        // Stok Bilgisi
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('${medication.stockCount}',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 20,
                                    color: _statusColor)),
                            Text(
                                medication.stockStatusText.split(' ').last,
                                style: TextStyle(
                                    color: Colors.grey.shade500, fontSize: 11)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color get _statusColor {
    final bool expired = medication.expiryDate != null &&
        medication.expiryDate!.isBefore(DateTime.now());

    if (expired) return AppTheme.danger;
    if (medication.isLowStock) return AppTheme.warning;

    return AppTheme.primary; // Dashboard ile uyum için secondary yerine primary daha iyi durur
  }

  IconData _getIcon() {
    final f = medication.form.toLowerCase().trim();
    if (f.contains('krem') || f.contains('jel') || f.contains('merhem'))
      return Icons.auto_fix_normal_outlined;
    if (f.contains('şurup') || f.contains('surup'))
      return Icons.water_drop_outlined;
    if (f.contains('sprey')) return Icons.air_outlined;
    if (f.contains('damla')) return Icons.opacity;
    return Icons.medication_outlined;
  }
}

// İstatistik Kartı - Dashboard ile uyumlu tasarım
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 16),
          Text(value,
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(label,
              style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}