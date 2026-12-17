import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p; // Eklendi

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  File? _pickedImageFile;
  IconData? _selectedIcon;

  final List<IconData> _availableIcons = [
    Icons.face,
    Icons.pets,
    Icons.psychology,
    Icons.auto_awesome,
    Icons.rocket_launch,
    Icons.star,
    Icons.favorite,
    Icons.directions_run,
  ];

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    // 'path' yerine artık 'name' (dosya adı) okuyoruz
    final String? imageName = prefs.getString('profile_image_name');
    final int? iconCode = prefs.getInt('profile_icon_code');

    if (imageName != null) {
      // Uygulamanın şu anki güncel klasör yolunu al
      final directory = await getApplicationDocumentsDirectory();
      // Klasör yolu ile dosya adını birleştirerek tam yolu oluştur
      final String fullPath = p.join(directory.path, imageName);
      final file = File(fullPath);

      if (await file.exists()) {
        setState(() {
          _pickedImageFile = file;
          _selectedIcon = null;
        });
      }
    } else if (iconCode != null) {
      setState(() {
        _selectedIcon = _availableIcons.firstWhere((icon) => icon.codePoint == iconCode, orElse: () => Icons.face);
        _pickedImageFile = null;
      });
    }
  }

  // --- KAYDEDERKEN: Sadece dosya adını sakla ---
  Future<void> _saveProfileData({String? imagePath, int? iconCode}) async {
    final prefs = await SharedPreferences.getInstance();

    if (imagePath != null) {
      // Tam yoldan sadece dosya adını ayıkla (Örn: resim.jpg)
      final String fileName = p.basename(imagePath);
      await prefs.setString('profile_image_name', fileName);
      await prefs.remove('profile_icon_code');
    } else if (iconCode != null) {
      await prefs.setInt('profile_icon_code', iconCode);
      await prefs.remove('profile_image_name');
    } else {
      await prefs.remove('profile_image_name');
      await prefs.remove('profile_icon_code');
    }
  }

  Future<void> _pickImageFromGallery() async {
    final picker = ImagePicker();
    try {
      final XFile? pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 500,
        maxHeight: 500,
      );

      if (pickedFile != null) {
        // 1. Uygulamanın kalıcı döküman klasörünü bul
        final directory = await getApplicationDocumentsDirectory();

        // 2. Dosya adını al ve kalıcı klasör için tam yolu oluştur
        final String fileName = p.basename(pickedFile.path);
        final String savedPath = p.join(directory.path, fileName);

        // 3. Resmi geçici (cache) klasörden kalıcı klasöre fiziksel olarak kopyala
        final File localImage = await File(pickedFile.path).copy(savedPath);

        setState(() {
          _pickedImageFile = localImage;
          _selectedIcon = null;
        });

        // 4. ARTIK GEÇİCİ YOLU DEĞİL, KALICI YOLU KAYDEDİYORUZ
        await _saveProfileData(imagePath: localImage.path);

        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      debugPrint("HATA: Profil resmi kopyalanamadı: $e");
    }
  }

  void _showAvatarPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          Theme.of(context).cardColor, // Alt panel rengi temaya göre
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey[400],
                      borderRadius: BorderRadius.circular(10))),
              const SizedBox(height: 20),
              Text("Profil Resmini Güncelle",
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.titleLarge?.color)),
              const SizedBox(height: 25),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _pickImageFromGallery,
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: AppTheme.primary.withOpacity(0.5), width: 1.5),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.photo_library_rounded,
                            color: AppTheme.primary),
                        SizedBox(width: 12),
                        Text("Kendi Fotoğrafını Seç",
                            style: TextStyle(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 15)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 15),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 15,
                  crossAxisSpacing: 15,
                ),
                itemCount: _availableIcons.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return GestureDetector(
                      onTap: () async {
                        setState(() {
                          _selectedIcon = null;
                          _pickedImageFile = null;
                        });
                        await _saveProfileData();
                        Navigator.pop(context);
                      },
                      child: CircleAvatar(
                        backgroundColor: AppTheme.primary.withOpacity(0.1),
                        child: const Text("ST",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary)),
                      ),
                    );
                  }
                  final icon = _availableIcons[index - 1];
                  return GestureDetector(
                    onTap: () async {
                      setState(() {
                        _selectedIcon = icon;
                        _pickedImageFile = null;
                      });
                      await _saveProfileData(iconCode: icon.codePoint);
                      Navigator.pop(context);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: _selectedIcon == icon
                            ? Border.all(color: AppTheme.primary, width: 3)
                            : null,
                      ),
                      child: CircleAvatar(
                        backgroundColor: AppTheme.primary.withOpacity(0.1),
                        child: Icon(icon, color: AppTheme.primary),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context); // Tema verilerini değişkene alalım

    return Scaffold(
      backgroundColor:
          theme.scaffoldBackgroundColor, // F8F9FE yerine temaya bağladım
      appBar: AppBar(
        title: const Text('Profilim'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.cardColor, // Beyaz yerine temaya bağladım
        foregroundColor:
            theme.textTheme.titleLarge?.color, // Siyah yerine temaya bağladım
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 30),
              decoration: BoxDecoration(
                color: theme.cardColor, // Beyaz yerine temaya bağladım
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(30)),
              ),
              child: Column(
                children: [
                  Center(
                    child: SizedBox(
                      width: 120,
                      height: 120,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          InkWell(
                            onTap: _showAvatarPicker,
                            borderRadius: BorderRadius.circular(60),
                            child: CircleAvatar(
                              radius: 55,
                              backgroundColor:
                                  AppTheme.primary.withOpacity(0.1),
                              backgroundImage: _pickedImageFile != null
                                  ? FileImage(_pickedImageFile!)
                                  : null,
                              child: _pickedImageFile == null
                                  ? (_selectedIcon == null
                                      ? const Text("ST",
                                          style: TextStyle(
                                              fontSize: 36,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.primary))
                                      : Icon(_selectedIcon,
                                          size: 50, color: AppTheme.primary))
                                  : null,
                            ),
                          ),
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                  color: AppTheme.primary,
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.edit,
                                  color: Colors.white, size: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ✅ Doğru ve Dinamik Sürüm:
                  Consumer<AuthProvider>(
                    builder: (context, auth, child) {
                      // Eğer giriş yapan bir kullanıcı varsa onun adını basar, yoksa yedek olarak 'Kullanıcı' yazar
                      final String displayName = auth.user?.name ?? "Kullanıcı";

                      return Text(
                        displayName,
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.titleLarge?.color),
                      );
                    },
                  ),
                  Text("Selçuk Üniversitesi - Bilgisayar Mühendisliği",
                      style: TextStyle(
                          color: theme.textTheme.bodyMedium?.color
                              ?.withOpacity(0.6),
                          fontSize: 14)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  _buildProfileItem(theme,
                      icon: Icons.people_outline,
                      title: 'Aile Üyelerim',
                      subtitle: 'Aile fertlerini yönet',
                      onTap: () => context.push(AppConstants.familyRoute)),
                  _buildProfileItem(theme,
                      icon: Icons.analytics_outlined,
                      title: 'Sağlık İstatistiklerim',
                      subtitle: 'Kullanım ve stok raporları',
                      onTap: () => context.push(AppConstants.reportsRoute)),
                  _buildProfileItem(theme,
                      icon: Icons.notifications_none_outlined,
                      title: 'Bildirim Ayarları',
                      subtitle: 'Hatırlatıcı sesleri ve zamanlaması',
                      onTap: () => context.push(AppConstants
                          .notificationSettingsRoute)), // DÜZELTİLDİ
                  _buildProfileItem(theme,
                      icon: Icons.security_outlined,
                      title: 'Gizlilik ve Güvenlik',
                      subtitle: 'Şifre değiştir ve veri yönetimi',
                      onTap: () =>
                          context.push(AppConstants.privacySettingsRoute)),
                  _buildProfileItem(theme,
                      icon: Icons.info_outline,
                      title: 'Hakkında',
                      subtitle: 'PharmaCare V1.0.0',
                      onTap: () => _showAboutDialog(context)),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton.icon(
                      onPressed: () => _showLogoutConfirmDialog(context),
                      icon:
                          const Icon(Icons.logout_rounded, color: Colors.white),
                      label: const Text('Güvenli Çıkış',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.danger,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          elevation: 0),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileItem(ThemeData theme,
      {required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
          color: theme.cardColor, // Beyaz yerine temaya bağladım
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: theme.brightness == Brightness.dark
                    ? Colors.black26
                    : Colors.black.withOpacity(0.02),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ]),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: AppTheme.primary),
        ),
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: theme.textTheme.titleMedium?.color)),
        subtitle: Text(subtitle,
            style: TextStyle(
                fontSize: 12, color: theme.textTheme.bodySmall?.color)),
        trailing: Icon(Icons.chevron_right, color: theme.hintColor, size: 20),
        onTap: onTap,
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Hakkında',
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.textTheme.titleLarge?.color)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.medical_services,
                size: 50, color: AppTheme.primary),
            const SizedBox(height: 16),
            Text('PharmaCare',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: theme.textTheme.titleLarge?.color)),
            Text('Versiyon 1.0.0',
                style: TextStyle(color: theme.textTheme.bodyMedium?.color)),
            const SizedBox(height: 12),
            Text('Mühendislik Tasarımı Projesi',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.textTheme.bodyMedium?.color)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kapat'))
        ],
      ),
    );
  }

  void _showLogoutConfirmDialog(BuildContext context) {
    final theme = Theme.of(context);

    // AuthProvider'ın orada olduğundan eminiz, onu sorunsuz alıyoruz
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Çıkış Yap',
            style: TextStyle(color: theme.textTheme.titleLarge?.color)),
        content: Text('Hesabınızdan çıkış yapmak istiyor musunuz?',
            style: TextStyle(color: theme.textTheme.bodyMedium?.color)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          TextButton(
            onPressed: () async {
              // 1. Önce diyalog penceresini kapat
              Navigator.pop(ctx);

              // 2. 🚀 CONTEXT BAYPASI: Doğrudan yerel hafızaya dalıp ilaç cache'ini siliyoruz.
              // Böylece MedicationProvider aramaya çalışıp kırmızı ekran fırlatamaz!
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('cached_medications');
              debugPrint(
                  "🚀 Cache SharedPreferences üzerinden kurşun geçirmez şekilde temizlendi.");

              // 3. Oturumu kapat (Token ve user_id'yi uçurur)
              authProvider.logout();

              // 4. Login ekranına güvenli yönlendirme
              if (context.mounted) {
                context.go(AppConstants.loginRoute);
              }
            },
            child:
                const Text('Çıkış', style: TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );
  }
}
