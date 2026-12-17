import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  bool _allNotifs = true;
  bool _vibrate = true;
  bool _stockAlerts = true;
  bool _familyAlerts = true;

  @override
  void initState() {
    super.initState();
    _loadSettings(); // Sayfa açılırken ayarları yükler
  }

  // Hafızadan verileri çeken fonksiyon
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _allNotifs = prefs.getBool('all_notifications_enabled') ?? true;
      _vibrate = prefs.getBool('vibration_enabled') ?? true;
      _stockAlerts = prefs.getBool('stock_alerts_enabled') ?? true;
      _familyAlerts = prefs.getBool('family_alerts_enabled') ?? true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirim Ayarları'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSection('Genel'),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined, color: AppTheme.primary),
            title: const Text('Tüm Bildirimler'),
            subtitle: const Text('Hatırlatıcıları ve uyarıları al'),
            value: _allNotifs,
            onChanged: (v) async {
              setState(() => _allNotifs = v);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('all_notifications_enabled', v);
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration, color: AppTheme.primary),
            title: const Text('Titreşim'),
            value: _vibrate,
            onChanged: (v) async {
              setState(() => _vibrate = v);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('vibration_enabled', v);
            },
          ),
          const Divider(),
          _buildSection('Özel Uyarılar'),
          SwitchListTile(
            secondary: const Icon(Icons.inventory_2_outlined, color: Colors.orange),
            title: const Text('Kritik Stok Bildirimleri'),
            value: _stockAlerts,
            onChanged: (v) async {
              setState(() => _stockAlerts = v);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('stock_alerts_enabled', v);
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.people_alt_outlined, color: Colors.blue),
            title: const Text('Aile Üyesi Bildirimleri'),
            value: _familyAlerts,
            onChanged: (v) async {
              setState(() => _familyAlerts = v);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('family_alerts_enabled', v);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      child: Text(title,
          style: const TextStyle(
              color: AppTheme.primary,
              fontWeight: FontWeight.bold,
              fontSize: 14)),
    );
  }
}