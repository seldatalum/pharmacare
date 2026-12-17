import 'package:flutter/material.dart';
import 'offline.dart';
import 'start.dart' show lang;

class LoginMemory {
  static String get key => '${scope(0)}login_email';

  static Future<String?> read() => vault.read(key: key);

  static Future<void> save(String? email) {
    final value = email?.trim() ?? '';
    if (value.isEmpty) return vault.delete(key: key);
    return vault.write(key: key, value: value);
  }
}

Future<bool> confirmSignOut(BuildContext context, String email,
    {int waiting = 0}) async {
  bool remember = false;
  try {
    remember = email.isNotEmpty && (await LoginMemory.read()) == email;
  } catch (_) {}
  if (!context.mounted) return false;
  final result = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
          builder: (c, change) => AlertDialog(
                  icon: const Icon(Icons.logout_rounded),
                  title: Text(lang('Çıkış yapmak istiyor musun?', 'Sign out?')),
                  scrollable: true,
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(lang(
                        'Bu cihazdaki ilaç hatırlatmaları yeniden giriş yapana kadar duracak.',
                        'Reminders on this device will pause until you sign in again.')),
                    if (waiting > 0)
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(lang(
                              'Bekleyen işlem sayısı $waiting. Önce bağlantını kontrol edip kayıtları eşitle.',
                              'Pending actions: $waiting. Check your connection and sync before signing out.'))),
                    if (email.isNotEmpty)
                      CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                              lang('E-postamı hatırla', 'Remember my email')),
                          subtitle: Text(lang('Giriş ekranında görünür.',
                              'Shown on the sign-in screen.')),
                          value: remember,
                          onChanged: (v) => change(() => remember = v == true)),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: Text(lang('Vazgeç', 'Cancel'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: Text(lang('Çıkış yap', 'Sign out')))
                  ])));
  if (result != true || !context.mounted) return false;
  try {
    await LoginMemory.save(remember ? email : null);
  } catch (_) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(lang('E-posta tercihi güncellenemedi.',
              'Could not update your saved email.'))));
  }
  return true;
}
