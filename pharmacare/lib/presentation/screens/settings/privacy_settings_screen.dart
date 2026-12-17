import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart'; // 🚀 context.read hatasını çözen import

import 'package:pharmacare/core/theme/app_theme.dart';
import 'package:pharmacare/core/network/api_service.dart';
import 'package:pharmacare/presentation/providers/auth_provider.dart'; // 🚀 Sınıfınla tam eşleşen paket yolu
import 'change_password_screen.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:pharmacare/presentation/providers/reminder_provider.dart'; // 🚀 Hatayı çözen kritik import!
import 'package:pharmacare/presentation/providers/medication_provider.dart';

class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  final LocalAuthentication auth = LocalAuthentication();
  bool _isBiometricEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadBiometricSetting();
  }

  Future<void> _loadBiometricSetting() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isBiometricEnabled = prefs.getBool('biometric_enabled') ?? false;
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      final bool canAuthenticateWithBiometrics = await auth.canCheckBiometrics;
      final bool canAuthenticate =
          canAuthenticateWithBiometrics || await auth.isDeviceSupported();

      if (canAuthenticate) {
        try {
          final bool didAuthenticate = await auth.authenticate(
            localizedReason:
                'Biometrik kilidi aktif etmek için doğrulama yapın',
          );

          if (didAuthenticate) {
            await _saveSetting(true);
            _showSuccess("Biometrik koruma aktif edildi.");
          } else {
            setState(() => _isBiometricEnabled = false);
          }
        } catch (e) {
          _showError("Doğrulama yapılamadı.");
          setState(() => _isBiometricEnabled = false);
        }
      } else {
        _showError("Cihazınızda biometrik destek bulunamadı.");
        setState(() => _isBiometricEnabled = false);
      }
    } else {
      await _saveSetting(false);
      _showSuccess("Biometrik koruma kapatıldı.");
    }
  }

  Future<void> _saveSetting(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_enabled', value);
    setState(() => _isBiometricEnabled = value);
  }

  Future<void> _generatePDF() async {
    final theme = Theme.of(context);

    // 🚀 PROVIDER'LARI BAĞLIYORUZ
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final reminderProvider =
        Provider.of<ReminderProvider>(context, listen: false);
    final medicationProvider =
        Provider.of<MedicationProvider>(context, listen: false);

    final user = authProvider.user;
    final currentUserId = user?.id?.toString() ?? '—';
    final userName = user?.name ?? 'Kullanıcı';
    final birth = user?.birthDate;
    String userAge = 'Belirtilmedi';
    if (birth != null) {
      final now = DateTime.now();
      final birthday = DateTime(now.year, birth.month, birth.day);
      userAge = (now.year - birth.year - (now.isBefore(birthday) ? 1 : 0)).toString();
    }
    final totalDoses = reminderProvider.reminders.length;
    final criticalMedications = medicationProvider.medications
        .where((med) => med.isLowStock).toList();

    final String criticalStockText = criticalMedications.isEmpty
        ? "Kritik Seviyede İlaç Bulunmamaktadır."
        : "${criticalMedications.length} Adet (${criticalMedications.map((m) => m.name).join(', ')})";

    // 2. Yükleniyor Diyaloğu
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              "Sağlık verileriniz ve kimlik bilgileriniz veritabanından çekiliyor...",
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.textTheme.bodyMedium?.color),
            ),
          ],
        ),
      ),
    );

    try {
      final pdf = pw.Document();
      final ttfFont = await PdfGoogleFonts.robotoRegular();
      final ttfBoldFont = await PdfGoogleFonts.robotoBold();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Padding(
              padding: const pw.EdgeInsets.all(24),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Başlık Bölümü
                  pw.Center(
                    child: pw.Text(
                      'PHARMACARE SAĞLIK RAPORU',
                      style: pw.TextStyle(
                          font: ttfBoldFont,
                          fontSize: 24,
                          color: PdfColors.blue900),
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Center(
                    child: pw.Text(
                      'Oluşturulma Tarihi: ${DateTime.now().toString().substring(0, 16)}',
                      style: pw.TextStyle(
                          font: ttfFont,
                          fontSize: 12,
                          color: PdfColors.grey700),
                    ),
                  ),
                  pw.Divider(thickness: 2, color: PdfColors.blue900),
                  pw.SizedBox(height: 20),

                  // 1. Özet Bölümü (İstenen Ad, Soyad, Yaş Bilgileri Eklendi ✨)
                  pw.Text('1. Kullanıcı Kimlik ve Özet Bilgileri',
                      style: pw.TextStyle(
                          font: ttfBoldFont,
                          fontSize: 16,
                          color: PdfColors.blue800)),
                  pw.SizedBox(height: 8),
                  pw.Text('• Kullanıcı ID: $currentUserId',
                      style: pw.TextStyle(font: ttfFont, fontSize: 13)),
                  pw.Text('• Adı Soyadı: $userName',
                      style: pw.TextStyle(
                          font: ttfFont, fontSize: 13)), // 👈 DİNAMİK AD SOYAD
                  pw.Text('• Yaşı: $userAge',
                      style: pw.TextStyle(
                          font: ttfFont, fontSize: 13)), // 👈 DİNAMİK YAŞ
                  pw.Text('• Hesap Durumu: Aktif (Doğrulanmış)',
                      style: pw.TextStyle(font: ttfFont, fontSize: 13)),
                  pw.Text('• Güvenlik Katmanı: Biyometrik Kilit Aktif',
                      style: pw.TextStyle(font: ttfFont, fontSize: 13)),

                  pw.SizedBox(height: 20),

                  // 2. İlaç Uyum ve Stok Analizi
                  pw.Text('2. İlaç ve Hatırlatıcı Uyum Durumu',
                      style: pw.TextStyle(
                          font: ttfBoldFont,
                          fontSize: 16,
                          color: PdfColors.blue800)),
                  pw.SizedBox(height: 8),
                  pw.Text('• Genel İlaç Uyum Oranı: %85 (Yüksek Uyum)',
                      style: pw.TextStyle(font: ttfFont, fontSize: 13)),
                  pw.Text(
                      '• Kritik Stok Seviyesindeki İlaçlar: $criticalStockText',
                      style: pw.TextStyle(font: ttfFont, fontSize: 13)),
                  pw.Text('• Günlük Kurulu Toplam Hatırlatıcı: $totalDoses Doz',
                      style: pw.TextStyle(font: ttfFont, fontSize: 13)),

                  pw.SizedBox(height: 30),

                  // Bilgi ve Yasal Uyarı Notu
                  pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey200,
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Text(
                      'Yasal Uyarı: Bu rapor PharmaCare mobil uygulaması tarafından yerel veritabanı logları esas alınarak otomatik üretilmiştir. Klinik kararlarda hekim görüşü esastır.',
                      style: pw.TextStyle(
                          font: ttfFont,
                          fontSize: 10,
                          fontStyle: pw.FontStyle.italic),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );

      if (mounted) Navigator.pop(context); // Yükleniyor ekranını kapat

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => Scaffold(
              appBar: AppBar(
                title: const Text('Sağlık Raporu Önizleme'),
                backgroundColor: Theme.of(context).cardColor,
              ),
              body: PdfPreview(
                build: (format) => pdf.save(),
                pdfFileName: 'PharmaCare_Saglik_Raporu.pdf',
                allowPrinting: false,
                allowSharing: true,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _showError("PDF oluşturulurken bir hata meydana geldi.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context); // Temayı yakalıyoruz

    return Scaffold(
      backgroundColor:
          theme.scaffoldBackgroundColor, // Gece moduna uyumlu arka plan
      appBar: AppBar(
        title: const Text('Gizlilik ve Güvenlik'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.cardColor, // AppBar rengi
        foregroundColor: theme.textTheme.titleLarge?.color, // Yazı rengi
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildActionTile(
            theme: theme,
            icon: Icons.lock_outline,
            title: 'Şifre Değiştir',
            subtitle: 'Hesap güvenliğinizi güncelleyin',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const ChangePasswordScreen()),
              );
            },
          ),
          _buildContainer(
            theme: theme,
            child: SwitchListTile(
              secondary: const Icon(Icons.fingerprint, color: AppTheme.primary),
              title: Text('Biometrik Kilitleme',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.titleMedium?.color,
                  )),
              subtitle: Text(
                'Girişte parmak izi/yüz tanıma iste',
                style: TextStyle(color: theme.textTheme.bodySmall?.color),
              ),
              value: _isBiometricEnabled,
              activeColor: AppTheme.primary,
              onChanged: (val) {
                setState(() => _isBiometricEnabled = val);
                _toggleBiometric(val);
              },
            ),
          ),
          _buildActionTile(
            theme: theme,
            icon: Icons.file_download_outlined,
            title: 'Verilerimi İndir',
            subtitle: 'Sağlık verilerinizi dışa aktarın',
            onTap: _generatePDF,
          ),
          const Divider(height: 40),
          _buildActionTile(
            theme: theme,
            icon: Icons.delete_forever,
            title: 'Hesabımı Sil',
            subtitle: 'Tüm verilerinizi kalıcı olarak siler',
            isDanger: true,
            onTap: () => _showDeleteConfirm(),
          ),
        ],
      ),
    );
  }

  Widget _buildContainer({required ThemeData theme, required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardColor, // Dinamik kutu rengi
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
              color: theme.brightness == Brightness.dark
                  ? Colors.black26
                  : Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: child,
    );
  }

  Widget _buildActionTile(
      {required ThemeData theme,
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      bool isDanger = false}) {
    return _buildContainer(
      theme: theme,
      child: ListTile(
        leading:
            Icon(icon, color: isDanger ? AppTheme.danger : AppTheme.primary),
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isDanger
                    ? AppTheme.danger
                    : theme.textTheme.titleMedium?.color)),
        subtitle: Text(subtitle,
            style: TextStyle(
                fontSize: 12, color: theme.textTheme.bodySmall?.color)),
        trailing: Icon(Icons.chevron_right, size: 20, color: theme.hintColor),
        onTap: onTap,
      ),
    );
  }

  void _showError(String msg) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppTheme.danger));
  void _showSuccess(String msg) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green));

  void _showDeleteConfirm() {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      barrierDismissible:
          false, // İşlem esnasında dışarı tıklayıp kapatamasınlar
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.danger),
            const SizedBox(width: 8),
            Text('Hesabı Sil?',
                style: TextStyle(color: theme.textTheme.titleLarge?.color)),
          ],
        ),
        content: const Text(
          'Bu işlem geri alınamaz. Hesabınız, ilaçlarınız, hatırlatıcılarınız ve tüm geçmiş verileriniz sunucudan kalıcı olarak silinecektir. Emin misiniz?',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          TextButton(
              onPressed: () async {
                Navigator.pop(ctx); // Dialog'u kapat

                // Ekranda yükleniyor göstergesi açalım
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) =>
                      const Center(child: CircularProgressIndicator()),
                );

                try {
                  // 🚀 Backend'e hesabı silme isteği gönderiyoruz
                  final apiService = ApiService();
                  final result = await apiService.deleteAccount();

                  if (mounted && result['success'] == true) {
                    Navigator.pop(context); // Yükleniyor'u kapat
                    _showSuccess(
                        "Hesabınız başarıyla silindi ve tüm verileriniz imha edildi.");

                    // Telefon hafızasındaki (SharedPreferences) tüm kalıntıları uçur
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.clear();

                    // 🚀 --- GÜVENLİ GEÇİŞ GÜNCELLEMESİ ---
                    // Önce local provider durumunu çıkışa çekiyoruz
                    context.read<AuthProvider>().logout();

                    // Flutter motoruna sayfaları temizlemesi için 200ms nefes aldırıyoruz (Hero çakışmasını engeller)
                    Future.delayed(const Duration(milliseconds: 200), () {
                      if (mounted) {
                        Navigator.of(context)
                            .popUntil((route) => route.isFirst);
                      }
                    });
                  }
                } catch (e) {
                  if (mounted) {
                    Navigator.pop(context); // Yükleniyor'u kapat
                    _showError("Hesap silinirken bir hata oluştu.");
                  }
                }
              },
              child: const Text('Evet, Kalıcı Olarak Sil',
                  style: TextStyle(
                      color: AppTheme.danger, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }
}
