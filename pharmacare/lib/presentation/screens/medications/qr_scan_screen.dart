import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/medication_provider.dart';
import 'add_medication_screen.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController();
  bool _isProcessing = false;
  bool _isLooking = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _controller.stop();
    } else if (state == AppLifecycleState.resumed) {
      _controller.start();
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing || _isLooking) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode?.rawValue == null) return;

    setState(() { _isProcessing = true; _isLooking = true; });
    await _controller.stop();
    final code = barcode!.rawValue!;

    // Backend sorgusu
    final medication = await context.read<MedicationProvider>().scanBarcode(code);

    if (!mounted) return;
    setState(() => _isLooking = false);

    if (medication != null) {
      showDialog(
        context: context,
        barrierDismissible: false, // İşlem sırasında dışarı basılmasın
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(children: [
            Icon(Icons.check_circle, color: AppTheme.secondary),
            SizedBox(width: 8),
            Text('İlaç Bulundu!'),
          ]),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow('İlaç Adı', medication.name),
              if (medication.genericName != null) _InfoRow('Tam Ad', medication.genericName!),
              _InfoRow('Form', medication.form),
              if (medication.dosage.isNotEmpty) _InfoRow('Doz', medication.dosage),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                setState(() => _isProcessing = false);
                _controller.start();
              },
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () async {
                // Önce dialogu kapat
                Navigator.pop(dialogContext);
                
                // Kaydı gerçekleştir
                final success = await context.read<MedicationProvider>().addMedication(medication);
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(success ? '${medication.name} eklendi!' : 'Eklenemedi.'),
                    backgroundColor: success ? AppTheme.secondary : AppTheme.danger,
                  ));

                  if (success) {
                    // Listeyi yenile ve tarama ekranından çık
                    await context.read<MedicationProvider>().loadMedications();
                    Navigator.pop(context); 
                  } else {
                    // Hata varsa tarayıcıyı tekrar aç
                    setState(() => _isProcessing = false);
                    _controller.start();
                  }
                }
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
              child: const Text('Ekle'),
            ),
          ],
        ),
      );
    } else {
      // Bulunamadı senaryosu
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('İlaç Bulunamadı', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Barkod: $code', style: const TextStyle(fontFamily: 'monospace')),
              const SizedBox(height: 12),
              const Text('Manuel olarak eklemek ister misiniz?'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                setState(() => _isProcessing = false);
                _controller.start();
              },
              child: const Text('Tekrar Tara', style: TextStyle(color: AppTheme.primary)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.pop(context); // Tarama ekranından da çık
                Navigator.push(context, MaterialPageRoute(
                  builder: (_) => AddMedicationScreen(barcode: code),
                ));
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Manuel Ekle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Barkod / QR Tara'),
        actions: [
          IconButton(
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off,
                color: _torchOn ? Colors.yellow : Colors.white),
            onPressed: () {
              _controller.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          _buildOverlay(),
          Positioned(
            bottom: 60, left: 0, right: 0,
            child: Center(
              child: _isLooking
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(12)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(width: 18, height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                          SizedBox(width: 10),
                          Text('İlaç aranıyor...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                      child: const Text('İlacın üzerindeki barkodu çerçeve içine getirin',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 14)),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlay() {
    const double size = 260;
    final double cx = MediaQuery.of(context).size.width / 2;
    final double cy = MediaQuery.of(context).size.height / 2 - 40;

    return Stack(children: [
      Positioned(top: 0, left: 0, right: 0, height: cy - size / 2, child: Container(color: Colors.black54)),
      Positioned(bottom: 0, left: 0, right: 0, top: cy + size / 2, child: Container(color: Colors.black54)),
      Positioned(top: cy - size / 2, left: 0, width: cx - size / 2, height: size, child: Container(color: Colors.black54)),
      Positioned(top: cy - size / 2, right: 0, width: cx - size / 2, height: size, child: Container(color: Colors.black54)),
      Positioned(
        top: cy - size / 2, left: cx - size / 2,
        width: size, height: size,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: _isLooking ? Colors.orange : AppTheme.primary,
              width: 3,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    ]);
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(color: Colors.grey))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}