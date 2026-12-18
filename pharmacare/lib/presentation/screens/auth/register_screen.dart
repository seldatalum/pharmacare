import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordConfirmCtrl = TextEditingController();
  bool _obscurePassword = true;
  DateTime? _birthDate;
  String? _gender;

  int? get _age {
    if (_birthDate == null) return null;
    final today = DateTime.now();
    int age = today.year - _birthDate!.year;
    if (today.month < _birthDate!.month ||
        (today.month == _birthDate!.month && today.day < _birthDate!.day)) {
      age--;
    }
    return age;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: 'Doğum Tarihi Seçin',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _passwordConfirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;
    if (_birthDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen doğum tarihinizi seçin')),
      );
      return;
    }
    if (_gender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen cinsiyetinizi seçin')),
      );
      return;
    }
    final auth = context.read<AuthProvider>();
    final success = await auth.register(
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
      birthDate: _birthDate,
      gender: _gender,
    );
    if (success && mounted) context.go(AppConstants.dashboardRoute);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 32),
                Center(
                  child: Container(
                    width: 80, height: 80,
                    decoration: BoxDecoration(color: AppTheme.primary, borderRadius: BorderRadius.circular(20)),
                    child: const Icon(Icons.medication, color: Colors.white, size: 44),
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Hesap Oluştur', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('PharmaCare\'e hoş geldiniz', style: TextStyle(color: Colors.grey.shade600, fontSize: 16)),
                const SizedBox(height: 32),

                // Ad Soyad
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Ad Soyad', prefixIcon: Icon(Icons.person_outlined)),
                  validator: (v) => (v == null || v.isEmpty) ? 'Ad soyad gerekli' : null,
                ),
                const SizedBox(height: 16),

                // E-posta / Telefon
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.text,
                  decoration: const InputDecoration(
                    labelText: 'E-posta / Telefon',
                    hintText: 'ornek@example.com, @icloud.com veya 05XX...',
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'E-posta veya telefon gerekli';
                    final isEmail = v.contains('@');
                    final isPhone = RegExp(r'^[0-9+\s]{10,15}$').hasMatch(v.trim());
                    if (!isEmail && !isPhone) return 'Geçerli e-posta veya telefon numarası girin';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Doğum Tarihi
                GestureDetector(
                  onTap: _pickDate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.cake_outlined, color: Colors.grey),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _birthDate == null
                                ? 'Doğum Tarihi Seçin'
                                : '${_birthDate!.day.toString().padLeft(2,'0')}.${_birthDate!.month.toString().padLeft(2,'0')}.${_birthDate!.year}',
                            style: TextStyle(
                              fontSize: 16,
                              color: _birthDate == null ? Colors.grey : Colors.black87,
                            ),
                          ),
                        ),
                        if (_age != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '$_age yaş',
                              style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ),
                        const SizedBox(width: 8),
                        const Icon(Icons.calendar_today, color: Colors.grey, size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Cinsiyet
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.wc_outlined, color: Colors.grey),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _gender,
                            hint: const Text('Cinsiyet Seçin', style: TextStyle(color: Colors.grey)),
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(value: 'erkek', child: Text('Erkek')),
                              DropdownMenuItem(value: 'kadin', child: Text('Kadın')),
                              DropdownMenuItem(value: 'diger', child: Text('Diğer')),
                              DropdownMenuItem(value: 'belirtmek_istemiyorum', child: Text('Belirtmek İstemiyorum')),
                            ],
                            onChanged: (v) => setState(() => _gender = v),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Şifre
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Şifre',
                    prefixIcon: const Icon(Icons.lock_outlined),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Şifre gerekli';
                    if (v.length < 8) return 'En az 8 karakter';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Şifre Tekrar
                TextFormField(
                  controller: _passwordConfirmCtrl,
                  obscureText: _obscurePassword,
                  decoration: const InputDecoration(labelText: 'Şifre Tekrar', prefixIcon: Icon(Icons.lock_outlined)),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Şifre tekrar gerekli';
                    if (v != _passwordCtrl.text) return 'Şifreler eşleşmiyor';
                    return null;
                  },
                ),
                const SizedBox(height: 32),

                // Hata mesajı
                Consumer<AuthProvider>(
                  builder: (_, auth, __) {
                    if (auth.error == null) return const SizedBox();
                    return Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(color: AppTheme.danger.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                      child: Row(children: [
                        const Icon(Icons.error_outline, color: AppTheme.danger, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(auth.error!, style: const TextStyle(color: AppTheme.danger))),
                      ]),
                    );
                  },
                ),

                // Kayıt Ol butonu
                Consumer<AuthProvider>(
                  builder: (_, auth, __) => ElevatedButton(
                    onPressed: auth.isLoading ? null : _handleRegister,
                    child: auth.isLoading
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Kayıt Ol'),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Zaten hesabınız var mı?'),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Giriş Yapın'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
