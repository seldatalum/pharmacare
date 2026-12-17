import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/medication_provider.dart';
import '../../../data/models/medication_model.dart';
import '../../../presentation/widgets/medication_card.dart';
import 'add_medication_screen.dart';
import 'medication_detail_screen.dart';

class MedicationsScreen extends StatefulWidget {
  const MedicationsScreen({super.key});

  @override
  State<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends State<MedicationsScreen> {
  String _searchQuery = '';
  String _selectedFilter = 'Tümü';
  final List<String> _filters = [
    'Tümü',
    'Stok Az',
    'Tablet',
    'Kapsül',
    'Şurup',
    'Krem',
    'Vitamin'
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MedicationProvider>().loadMedications();
    });
  }

  List<Medication> _filteredMeds(List<Medication> meds) {
    return meds.where((m) {
      final matchSearch = _searchQuery.isEmpty ||
          m.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (m.genericName?.toLowerCase().contains(_searchQuery.toLowerCase()) ??
              false);
      final matchFilter = _selectedFilter == 'Tümü'
          ? true
          : _selectedFilter == 'Stok Az'
              ? m.isLowStock
              : m.form.toLowerCase().contains(_selectedFilter.toLowerCase());
      return matchSearch && matchFilter;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final meds = context.watch<MedicationProvider>();
    final filtered = _filteredMeds(meds.medications);

    return Scaffold(
      appBar: AppBar(
        title: const Text('İlaçlarım'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: () => _showSortSheet(context, meds),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'İlaç ara...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () => setState(() => _searchQuery = ''),
                      )
                    : null,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: _filters.length,
              itemBuilder: (_, i) {
                final selected = _filters[i] == _selectedFilter;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(_filters[i]),
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => _selectedFilter = _filters[i]),
                    selectedColor: AppTheme.primary.withOpacity(0.15),
                    checkmarkColor: AppTheme.primary,
                    labelStyle: TextStyle(
                      color: selected ? AppTheme.primary : null,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: meds.isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? _buildEmpty()
                    : RefreshIndicator(
                        onRefresh: () => meds.loadMedications(),
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                          itemCount: filtered.length,
                          itemBuilder: (_, i) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Dismissible(
                              key: Key(filtered[i].id.toString()),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                decoration: BoxDecoration(
                                  color: AppTheme.danger.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(Icons.delete_outline,
                                    color: AppTheme.danger),
                              ),
                              confirmDismiss: (_) =>
                                  _confirmDelete(context, filtered[i].name),
                              onDismissed: (_) {
                                if (filtered[i].id != null) {
                                  meds.deleteMedication(filtered[i].id!);
                                }
                              },
                              child: MedicationCard(
                                medication: filtered[i],
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => MedicationDetailScreen(medication: filtered[i]),
                                  ),
                                ).then((_) => meds.loadMedications()),
                              ),
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'qr',
            mini: true,
            backgroundColor: AppTheme.secondary,
            onPressed: () => context.push(AppConstants.qrScanRoute),
            child: const Icon(Icons.qr_code_scanner,
                color: Colors.white, size: 20),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            heroTag: 'add',
            backgroundColor: AppTheme.primary,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddMedicationScreen()),
            ).then((_) => meds.loadMedications()),
            icon: const Icon(Icons.add, color: Colors.white),
            label:
                const Text('İlaç Ekle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    final hasSearch = _searchQuery.isNotEmpty || _selectedFilter != 'Tümü';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            hasSearch ? Icons.search_off : Icons.medication_outlined,
            size: 72,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            hasSearch ? 'Sonuç bulunamadı' : 'Henüz ilaç eklemediniz',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            hasSearch
                ? 'Farklı bir arama deneyin'
                : 'QR tarayın veya manuel ekleyin',
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmDelete(BuildContext context, String name) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('İlacı Sil'),
        content: Text('$name ilacını silmek istiyor musunuz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showSortSheet(BuildContext context, MedicationProvider meds) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sırala',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.sort_by_alpha),
              title: const Text('Ada göre (A-Z)'),
              trailing: meds.currentSort == 'name' ? const Icon(Icons.check, color: AppTheme.primary) : null,
              onTap: () {
                meds.sortMedications('name');
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Stoğa göre (Az → Çok)'),
              trailing: meds.currentSort == 'stock' ? const Icon(Icons.check, color: AppTheme.primary) : null,
              onTap: () {
                meds.sortMedications('stock');
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Eklenme tarihine göre'),
              trailing: meds.currentSort == 'date' ? const Icon(Icons.check, color: AppTheme.primary) : null,
              onTap: () {
                meds.sortMedications('date');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}