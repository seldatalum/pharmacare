import '../../../care/login_memory.dart';
import 'package:pharmacare/care/offline.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart'; // 🚀 context.read hatasını çözen import

import 'package:pharmacare/core/theme/app_theme.dart';
import 'package:pharmacare/core/network/api_service.dart';
import 'package:pharmacare/presentation/providers/auth_provider.dart'; // 🚀 Sınıfınla tam eşleşen paket yolu
import 'change_password_screen.dart';

import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:go_router/go_router.dart';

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
            title: 'Raporumu aç',
            subtitle: 'Tarih seçip PDF oluşturun',
            onTap: () => context.pop("report"),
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
                  final uid = context.read<AuthProvider>().user?.id;
                  final apiService = ApiService();
                  final result = await apiService.deleteAccount();

                  if (mounted && result['success'] == true) {
                    Navigator.pop(context); // Yükleniyor'u kapat
                    _showSuccess("Hesabınız başarıyla silindi.");

                    // Telefon hafızasındaki (SharedPreferences) tüm kalıntıları uçur
                    final prefs = await SharedPreferences.getInstance();
                    if (uid != null) {
                      try {
                        await LoginMemory.save(null);
                      } catch (_) {}
                      await prefs.remove('care.avatar.$uid');
                      await prefs.remove('widget.$uid');
                      for (final k in prefs
                          .getKeys()
                          .where((k) => ['unit', 'capacity', 'photo'].any(
                              (prefix) => k.startsWith('pc.$prefix.$uid.')))
                          .toList()) {
                        await prefs.remove(k);
                      }
                      try {
                        for (final k in (await vault.readAll())
                            .keys
                            .where((k) => k.startsWith(scope(uid)))) {
                          await vault.delete(key: k);
                        }
                      } catch (_) {
                        _showError('Yerel kayıtlar temizlenemedi.');
                      }
                      try {
                        final dir = Directory(
                            '${(await getApplicationSupportDirectory()).path}/care/$uid');
                        if (await dir.exists())
                          await dir.delete(recursive: true);
                      } on FileSystemException {
                        _showError('Cihazdaki dosyalar temizlenemedi.');
                      }
                    }
                    if (!mounted) return;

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
