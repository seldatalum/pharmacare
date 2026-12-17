import 'package:flutter/services.dart';
import '../../../care/login_memory.dart';
import '../../../care/start.dart' show lang;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _remember = false, _ready = false, _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    String? email;
    try {
      email = await LoginMemory.read();
    } catch (_) {}
    if (!mounted) return;
    if (email != null && email.isNotEmpty && _emailCtrl.text.isEmpty) {
      _emailCtrl.text = email;
      _remember = true;
    }
    setState(() => _ready = true);
  }

  Future<void> _toggle(bool? value) async {
    setState(() => _remember = value == true);
    if (!_remember) {
      try {
        await LoginMemory.save(null);
      } catch (_) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(lang('Kayıtlı e-posta silinemedi.',
                  'Saved email could not be removed.'))));
      }
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_ready || _submitting || !_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;
    final email = _emailCtrl.text.trim();
    final remember = _remember;
    setState(() => _submitting = true);
    final success = await auth.login(email, _passwordCtrl.text);
    if (success) {
      TextInput.finishAutofillContext(shouldSave: true);
      if (mounted) context.go(AppConstants.dashboardRoute);
      try {
        await LoginMemory.save(remember ? email : null);
      } catch (_) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(lang('E-posta tercihi kaydedilemedi.',
                  'Could not save email preference.'))));
      }
    } else if (mounted) {
      setState(() => _submitting = false);
    }
  }

  // ✅ 3. ADIM: Yeni şifre belirleme dialog'u — userEmail parametreli
  void _showNewPasswordDialog(String userEmail, String resetCode) {
    final String baseUrl = AppConstants.baseUrl;
    final TextEditingController newPassCtrl = TextEditingController();
    final TextEditingController confirmPassCtrl = TextEditingController();

    // ✅ builder DIŞINDA tanımla
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          // ✅ artık burda tanımlı değil, yukarıdan geliyor

          return AlertDialog(
            backgroundColor: const Color(0xFF1E2235),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Yeni Şifre Belirle',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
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
                      onPressed: () => setDialogState(
                          () => obscureConfirm = !obscureConfirm),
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
                child:
                    const Text('İptal', style: TextStyle(color: Colors.grey)),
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

                  // ✅ Backend'e şifre güncelleme isteği gönder
                  try {
                    final response = await http.post(
                      Uri.parse('$baseUrl/auth/reset-password'),
                      headers: {"Content-Type": "application/json"},
                      body: jsonEncode({
                        "email": userEmail, // ✅ mail burada kullanılıyor
                        "code": resetCode, "newPassword": newPassCtrl.text,
                      }),
                    );

                    Navigator.pop(dialogContext);
                    if (!mounted) return;

                    if (response.statusCode == 200) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Şifreniz güncellendi! Giriş yapabilirsiniz. ✅'),
                          backgroundColor: Colors.green,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Kodu ve yeni şifreyi kontrol edin. Kod 10 dakika geçerlidir.'),
                          backgroundColor: AppTheme.danger,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  } catch (e) {
                    Navigator.pop(dialogContext);
                    if (!mounted) return;
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text('Bağlantı hatası!'),
                        backgroundColor: AppTheme.danger,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                child: const Text('Güncelle',
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  // ✅ 2. ADIM: Kod doğrulama dialog'u — userEmail parametreli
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
            const Text(
              'E-postanıza gelen PHMA-XXXXXX kodunu girin:',
              style: TextStyle(color: Colors.white70),
            ),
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
                  if (mounted) {
                    // ✅ userEmail bir sonraki adıma iletiliyor
                    _showNewPasswordDialog(userEmail, code);
                  }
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

  // ✅ 1. ADIM: Mail giriş dialog'u
  void _showForgotPasswordDialog() {
    final String baseUrl = AppConstants.baseUrl;
    final TextEditingController dialogEmailCtrl =
        TextEditingController(text: _emailCtrl.text.trim());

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
            const Text(
              'Şifre sıfırlama kodu gönderilecek e-posta adresini girin:',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: dialogEmailCtrl,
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
              final String targetEmail = dialogEmailCtrl.text.trim();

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

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('E-posta gönderiliyor, lütfen bekleyin...'),
                  backgroundColor: Colors.orange,
                  behavior: SnackBarBehavior.floating,
                ),
              );

              try {
                final response = await http.post(
                  Uri.parse('$baseUrl/auth/forgot-password'),
                  headers: {"Content-Type": "application/json"},
                  body: jsonEncode({"email": targetEmail}),
                );

                if (!mounted) return;

                if (response.statusCode == 200) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content:
                          Text('Adres kayıtlıysa doğrulama kodu gönderildi.'),
                      backgroundColor: Colors.green,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );

                  await Future.delayed(const Duration(milliseconds: 300));
                  if (!mounted) return;
                  // ✅ hem kod hem email bir sonraki adıma iletiliyor
                  _showCodeVerificationDialog(targetEmail);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'E-posta servisi yapılandırılmamış veya kullanılamıyor.'),
                      backgroundColor: AppTheme.danger,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Bağlantı hatası: API sunucusu açık mı?'),
                    backgroundColor: AppTheme.danger,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Gönder', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 48),
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(20)),
                      child: const Icon(Icons.medication,
                          color: Colors.white, size: 44),
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text('Tekrar hoş geldin',
                      style:
                          TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('PharmaCare hesabınıza giriş yapın',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 16)),
                  const SizedBox(height: 40),
                  TextFormField(
                    controller: _emailCtrl,
                    readOnly: _submitting,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email
                    ],
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                        labelText: 'E-posta',
                        hintText: 'ornek@example.com',
                        prefixIcon: Icon(Icons.person_outlined)),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (!value.contains('@') || value.contains(' '))
                        return lang(
                            'Geçerli bir e-posta gir.', 'Enter a valid email.');
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordCtrl,
                    readOnly: _submitting,
                    autofillHints: const [AutofillHints.password],
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _handleLogin(),
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      prefixIcon: const Icon(Icons.lock_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Şifre gerekli';
                      if (v.length < 6) return 'En az 6 karakter';
                      return null;
                    },
                  ),
                  CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title:
                          Text(lang('E-postamı hatırla', 'Remember my email')),
                      subtitle: Text(lang(
                          'Şifren için cihazının otomatik doldurma özelliğini kullanabilirsin.',
                          'Use device autofill for your password.')),
                      value: _remember,
                      onChanged: _ready && !_submitting ? _toggle : null),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4.0, bottom: 24.0),
                      child: TextButton(
                        onPressed: _showForgotPasswordDialog,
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
                  ),
                  Consumer<AuthProvider>(
                    builder: (_, auth, __) {
                      if (auth.error == null) return const SizedBox();
                      return Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                            color: AppTheme.danger.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(children: [
                          const Icon(Icons.error_outline,
                              color: AppTheme.danger, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(auth.error!,
                                  style:
                                      const TextStyle(color: AppTheme.danger))),
                        ]),
                      );
                    },
                  ),
                  Consumer<AuthProvider>(
                    builder: (_, auth, __) => ElevatedButton(
                      onPressed: auth.isLoading || !_ready || _submitting
                          ? null
                          : _handleLogin,
                      child: auth.isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Text('Giriş Yap'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Hesabınız yok mu?'),
                      TextButton(
                        onPressed: () =>
                            context.push(AppConstants.registerRoute),
                        child: const Text('Kayıt Olun'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
