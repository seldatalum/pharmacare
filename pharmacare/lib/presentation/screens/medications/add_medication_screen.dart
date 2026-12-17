import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/network/api_service.dart';
import '../../../data/models/medication_model.dart';
import '../../providers/medication_provider.dart';
import 'package:flutter/services.dart';

class AddMedicationScreen extends StatefulWidget {
  final int? familyMemberId;
  final String? barcode;
  final String? prefillName;
  final String? prefillFullName;
  final String? prefillForm;
  final String? prefillDosage;

  const AddMedicationScreen({
    this.familyMemberId,
    super.key,
    this.barcode,
    this.prefillName,
    this.prefillFullName,
    this.prefillForm,
    this.prefillDosage,
  });

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _dosageController;
  late TextEditingController _stockController;
  late TextEditingController _notesController;

  String _selectedForm = 'Tablet';
  bool _isLoading = false;
  bool _isAiLoading = false;
  bool _autoFilled = false;

  final List<String> _medicationForms = [
    'Tablet',
    'Kapsül',
    'Şurup',
    'Damla',
    'Merhem',
    'Sprey',
    'Enjeksiyon',
    'Jel',
    'Krem',
    'Flakon',
    'Diğer',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.prefillName ?? '');
    _dosageController = TextEditingController(text: widget.prefillDosage ?? '');
    _stockController = TextEditingController();
    _notesController = TextEditingController();

    if (widget.prefillName != null && widget.prefillName!.isNotEmpty) {
      _autoFilled = true;
    }

    if (widget.prefillForm != null) {
      final f = widget.prefillForm!;
      if (_medicationForms.contains(f)) _selectedForm = f;
    }

    _updateInitialStock(_selectedForm);
  }

  // --- AKILLI STOK BAŞLATMA MANTIĞI ---
  void _updateInitialStock(String form) {
    final f = form.toLowerCase();
    if (f.contains('krem') || f.contains('jel') || f.contains('merhem')) {
      _stockController.text = "30";
    } else if (f.contains('şurup') ||
        f.contains('surup') ||
        f.contains('damla')) {
      _stockController.text = "20";
    } else {
      _stockController.text = "10";
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _stockController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _fetchMedInfoFromAI(String medName) async {
    if (medName.trim().isEmpty || _isAiLoading) return;
    setState(() => _isAiLoading = true);
    String message = 'Form önerisi alınamadı. Kutudaki formu elle seçin.';
    try {
      final result = await ApiService().dio.post('/medications/ai-info',
          data: {'name': medName.trim()});
      if (!mounted || _nameController.text.trim() != medName.trim()) return;
      final form = result.data['form'];
      if (form is String && _medicationForms.contains(form)) {
        setState(() => _selectedForm = form);
        message = 'Önerilen form: $form. Kaydetmeden önce kutudan doğrulayın.';
      }
    } catch (_) {
      // A manual selection remains available without a configured AI service.
    } finally {
      if (mounted) setState(() => _isAiLoading = false);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _saveMedication() async {
    if (!_formKey.currentState!.validate()) return;

    final medName = _nameController.text.trim();
    final existingMeds = context
        .read<MedicationProvider>()
        .medications
        .map((m) => m.name)
        .toList();

    setState(() => _isLoading = true);

    try {
      final interactionResult = await context
          .read<MedicationProvider>()
          .checkInteraction(medName, existingMeds);
      setState(() => _isLoading = false);

      if (!mounted) return;
      if (interactionResult['available'] == false && existingMeds.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Etkileşim kontrolü yapılamadı. Eczacınıza danışın.')));
      }
      if (interactionResult['hasInteraction'] == true) {
        bool proceed =
            await _showInteractionWarning(interactionResult['warnings']);
        if (!proceed) return;
      }

      setState(() => _isLoading = true);

      final medication = Medication(
        name: medName,
        barcode: widget.barcode,
        genericName: widget.prefillFullName,
        dosage: _dosageController.text.trim(),
        form: _selectedForm,
        stockCount: int.tryParse(_stockController.text) ?? 0,
        familyMemberId: widget.familyMemberId,
        createdAt: DateTime.now(),
      );

      final success =
          await context.read<MedicationProvider>().addMedication(medication);

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('$medName başarıyla eklendi!'),
              backgroundColor: Colors.green),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e'), backgroundColor: Colors.red));
    }
  }

  Future<bool> _showInteractionWarning(List<dynamic> warnings) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.red, size: 30),
                SizedBox(width: 10),
                Text("Kritik Uyarı!", style: TextStyle(color: Colors.red)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Bu ilaç mevcut ilaçlarınızla etkileşime girebilir:",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                ...warnings
                    .map((w) => Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Text("• ${w['description']}",
                              style: const TextStyle(fontSize: 13)),
                        ))
                    .toList(),
                const SizedBox(height: 10),
                Text("Yine de devam etmek istiyor musunuz?",
                    style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: Colors.grey.shade700)),
              ],
            ),
            actions: [
              TextButton(
                child: Text("VAZGEÇ",
                    style: TextStyle(color: Colors.grey.shade600)),
                onPressed: () => Navigator.pop(context, false),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10))),
                child: const Text("YİNE DE EKLE",
                    style: TextStyle(color: Colors.white)),
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İlaç Ekle'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.barcode != null) _buildBarcodeInfo(),
              const SizedBox(height: 12),

              _buildLabel('İlaç Adı *'),
              const SizedBox(height: 8),

              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration:
                    _inputDecoration(hint: 'Örn: Parol', icon: Icons.medication)
                        .copyWith(
                  suffixIcon: _isAiLoading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Color(0xFF2563EB))),
                        )
                      : IconButton(
                          icon: const Icon(Icons.auto_awesome,
                              color: Color(0xFF2563EB)),
                          tooltip: 'Groq ile ürün adından form öner',
                          onPressed: () =>
                              _fetchMedInfoFromAI(_nameController.text),
                        ),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'İlaç adı zorunludur'
                    : null,
              ),
              const SizedBox(height: 20),

              _buildLabel('İlaç Formu *'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _selectedForm,
                decoration: _inputDecoration(
                    hint: 'Form seçin', icon: Icons.category_outlined),
                items: _medicationForms
                    .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _selectedForm = v;
                      _updateInitialStock(v);
                    });
                  }
                },
              ),
              const SizedBox(height: 20),

              _buildLabel(_selectedForm == 'Krem' ||
                      _selectedForm == 'Şurup' ||
                      _selectedForm == 'Merhem'
                  ? 'Mevcut Stok (Kullanım)'
                  : 'Mevcut Stok (Adet)'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _stockController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: _inputDecoration(
                        hint: 'Örn: 20', icon: Icons.inventory_2_outlined)
                    .copyWith(
                  helperText: (_selectedForm == 'Krem' ||
                          _selectedForm == 'Şurup' ||
                          _selectedForm == 'Merhem')
                      ? '* Form tipine göre tahmini kullanım sayısı otomatik atanmıştır.'
                      : null,
                  helperStyle:
                      const TextStyle(color: Colors.blueAccent, fontSize: 11),
                ),
                validator: (v) =>
                    v == null || v.isEmpty ? 'Stok bilgisi gereklidir' : null,
              ),
              const SizedBox(height: 20),

              _buildLabel('Doz / Güç'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _dosageController,
                decoration: _inputDecoration(
                    hint: 'Örn: 500mg', icon: Icons.scale_outlined),
              ),
              const SizedBox(height: 20),

              _buildLabel('Notlar'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: _inputDecoration(
                    hint: 'Kullanım talimatı...', icon: Icons.notes_outlined),
              ),
              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed:
                      _isLoading || _isAiLoading ? null : _saveMedication,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('İlacı Kaydet',
                          style: TextStyle(fontSize: 16, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBarcodeInfo() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _autoFilled
            ? Colors.green.withOpacity(0.1)
            : Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _autoFilled ? Colors.green : Colors.blue),
      ),
      child: Row(
        children: [
          Icon(_autoFilled ? Icons.check_circle : Icons.qr_code,
              color: _autoFilled ? Colors.green : Colors.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(widget.prefillFullName ?? widget.barcode!,
                style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) => Text(text,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14));

  InputDecoration _inputDecoration(
      {required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
    );
  }
}