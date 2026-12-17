import '../../../core/constants/app_constants.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final String baseUrl = AppConstants.baseUrl;

  final TextEditingController _currentPassController = TextEditingController();
  final TextEditingController _newPassController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _currentPassController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    final String currentInput = _currentPassController.text;
    final String newInput = _newPassController.text;
    final String confirmInput = _confirmPassController.text;

    if (newInput != confirmInput) {
      _showSnackBar('Yeni şifreler birbiriyle eşleşmiyor!', AppTheme.danger);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final String? token = prefs.getString('auth_token');

      if (token == null) {
        _showSnackBar(
            'Oturum bulunamadı, lütfen tekrar giriş yapın.', AppTheme.danger);
        setState(() => _isLoading = false);
        return;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/auth/change-password'),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "currentPassword": currentInput,
          "newPassword": newInput,
        }),
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (response.statusCode == 200) {
        _showSnackBar('Şifreniz başarıyla güncellendi! ✅', Colors.green);
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) Navigator.pop(context);
      } else {
        final data = jsonDecode(response.body);
        _showSnackBar(
            data['message'] ?? 'Şifre güncellenemedi.', AppTheme.danger);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar(
          'Bağlantı hatası: API sunucusu açık mı?', AppTheme.danger);
    }
  }

  void _showNewPasswordDialog(String userEmail, String resetCode) {
    final TextEditingController newPassCtrl = TextEditingController();
    final TextEditingController confirmPassCtrl = TextEditingController();
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E2235),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Yeni Şifre Belirle',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Yeni şifrenizi girin:',
                  style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              TextField(
                controller: newPassCtrl,
                obscureText: obscureNew,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Yeni Şifre',
                  labelStyle: const TextStyle(color: Colors.white54),
                  prefixIcon:
                      const Icon(Icons.lock_outline, color: Colors.white54),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Colors.white54,
                    ),
                    onPressed: () =>
                        setDialogState(() => obscureNew = !obscureNew),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF131524),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmPassCtrl,
                obscureText: obscureConfirm,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Şifre Tekrar',
                  labelStyle: const TextStyle(color: Colors.white54),
                  prefixIcon:
                      const Icon(Icons.lock_outline, color: Colors.white54),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Colors.white54,
                    ),
                    onPressed: () =>
                        setDialogState(() => obscureConfirm = !obscureConfirm),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF131524),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('İptal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                if (newPassCtrl.text.isEmpty || newPassCtrl.text.length < 6) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Şifre en az 6 karakter olmalı!'),
                      backgroundColor: Colors.orange,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }
                if (newPassCtrl.text != confirmPassCtrl.text) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Şifreler eşleşmiyor!'),
                      backgroundColor: AppTheme.danger,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }

                try {
                  final response = await http.post(
                    Uri.parse('$baseUrl/auth/reset-password'),
                    headers: {"Content-Type": "application/json"},
                    body: jsonEncode({
                      "email": userEmail,
                      "code": resetCode, "newPassword": newPassCtrl.text,
                    }),
                  );

                  Navigator.pop(dialogContext);
                  if (!mounted) return;

                  if (response.statusCode == 200) {
                    _showSnackBar(
                        'Şifreniz güncellendi! Giriş yapabilirsiniz. ✅',
                        Colors.green);
                  } else {
                    _showSnackBar('Kodu ve yeni şifreyi kontrol edin. Kod 10 dakika geçerlidir.',
                        AppTheme.danger);
                  }
                } catch (e) {
                  Navigator.pop(dialogContext);
                  if (!mounted) return;
                  _showSnackBar('Bağlantı hatası!', AppTheme.danger);
                }
              },
              child:
                  const Text('Güncelle', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showCodeVerificationDialog(String userEmail) {
    final TextEditingController codeCtrl = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E2235),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Doğrulama Kodu',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('E-postanıza gelen PHMA-XXXXXX kodunu girin:',
                style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            TextField(
              controller: codeCtrl,
              style: const TextStyle(
                  color: Colors.white,
                  letterSpacing: 3,
                  fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: 'PHMA-XXXXXX',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF131524),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('İptal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              final code = codeCtrl.text.trim().toUpperCase();
              if (RegExp(r'^PHMA-[0-9]{6}$').hasMatch(code)) {
                Navigator.pop(dialogContext);
                Future.delayed(const Duration(milliseconds: 300), () {
                  if (mounted) _showNewPasswordDialog(userEmail, code);
                });
              } else {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Hatalı kod! Lütfen tekrar deneyin.'),
                    backgroundColor: AppTheme.danger,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Doğrula', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _forgotPassword() async {
    final TextEditingController emailCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E2235),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Şifre Sıfırlama',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Hesabınıza kayıtlı e-posta adresini girin:',
                style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'ornek@example.com',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon:
                    const Icon(Icons.email_outlined, color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF131524),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('İptal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final String targetEmail = emailCtrl.text.trim();

              if (targetEmail.isEmpty || !targetEmail.contains('@')) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Lütfen geçerli bir e-posta girin.'),
                    backgroundColor: Colors.orange,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }

              Navigator.pop(dialogContext);
              await Future.delayed(const Duration(milliseconds: 300));
              if (!mounted) return;

              _showSnackBar(
                  'E-posta gönderiliyor, lütfen bekleyin...', Colors.orange);

              try {
                final response = await http.post(
                  Uri.parse('$baseUrl/auth/forgot-password'),
                  headers: {"Content-Type": "application/json"},
                  body: jsonEncode({"email": targetEmail}),
                );

                if (!mounted) return;

                if (response.statusCode == 200) {
                  
                  _showSnackBar(
                      'Adres kayıtlıysa doğrulama kodu gönderildi.',
                      Colors.green);
                  await Future.delayed(const Duration(milliseconds: 300));
                  if (!mounted) return;
                  _showCodeVerificationDialog(targetEmail);
                } else {
                  _showSnackBar('E-posta servisi yapılandırılmamış veya kullanılamıyor.',
                      AppTheme.danger);
                }
              } catch (e) {
                if (!mounted) return;
                _showSnackBar('Bağlantı hatası: API sunucusu açık mı?',
                    AppTheme.danger);
              }
            },
            child: const Text('Gönder', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(msg),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Sistem temasını otomatik algıla
    final isDark = MediaQuery.of(context).platformBrightness == Brightness.dark;

    final Color backgroundColor =
        isDark ? const Color(0xFF131524) : Colors.white;
    final Color inputFillColor =
        isDark ? const Color(0xFF1E2235) : const Color(0xFFF0F2F5);
    final Color textColor = isDark ? Colors.white : Colors.black87;
    final Color labelColor = isDark ? Colors.white54 : Colors.black54;
    final Color iconColor = isDark ? Colors.white70 : Colors.black45;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text('Güvenlik Ayarları',
            style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
        centerTitle: true,
        backgroundColor: backgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              _buildPasswordField(
                controller: _currentPassController,
                label: 'Mevcut Şifre',
                obscure: _obscureCurrent,
                icon: Icons.lock_outline_rounded,
                fillColor: inputFillColor,
                textColor: textColor,
                labelColor: labelColor,
                iconColor: iconColor,
                onToggle: () =>
                    setState(() => _obscureCurrent = !_obscureCurrent),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _forgotPassword,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(
                    'Şifremi Unuttum?',
                    style: TextStyle(
                        color: AppTheme.primary.withOpacity(0.9),
                        fontWeight: FontWeight.w600,
                        fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _buildPasswordField(
                controller: _newPassController,
                label: 'Yeni Şifre',
                obscure: _obscureNew,
                icon: Icons.vpn_key_outlined,
                fillColor: inputFillColor,
                textColor: textColor,
                labelColor: labelColor,
                iconColor: iconColor,
                onToggle: () => setState(() => _obscureNew = !_obscureNew),
              ),
              const SizedBox(height: 20),
              _buildPasswordField(
                controller: _confirmPassController,
                label: 'Yeni Şifre (Tekrar)',
                obscure: _obscureConfirm,
                icon: Icons.check_circle_outline_rounded,
                fillColor: inputFillColor,
                textColor: textColor,
                labelColor: labelColor,
                iconColor: iconColor,
                onToggle: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    elevation: 2,
                    shadowColor: AppTheme.primary.withOpacity(0.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _isLoading ? null : _updatePassword,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Text('Güncellemeyi Onayla',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 0.5)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required IconData icon,
    required Color fillColor,
    required Color textColor,
    required Color labelColor,
    required Color iconColor,
    required VoidCallback onToggle,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      style: TextStyle(color: textColor, fontSize: 15), // ✅ dinamik
      validator: (val) =>
          (val == null || val.isEmpty) ? "Bu alan boş bırakılamaz" : null,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: labelColor, fontSize: 14), // ✅ dinamik
        floatingLabelStyle:
            TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
        prefixIcon: Icon(icon, color: iconColor, size: 22), // ✅ dinamik
        suffixIcon: IconButton(
          icon: Icon(
              obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: iconColor, // ✅ dinamik
              size: 22),
          onPressed: onToggle,
        ),
        filled: true,
        fillColor: fillColor,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        errorStyle: const TextStyle(
            color: AppTheme.danger, fontWeight: FontWeight.w500),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppTheme.danger, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppTheme.danger, width: 1)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppTheme.primary, width: 1.5)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
      ),
    );
  }
}
