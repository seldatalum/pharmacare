import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../data/models/medication_model.dart';

class PdfService {
  static Future<void> generateReport(List<Medication> meds, String complianceRate) async {
    final pdf = pw.Document();

    // Türkçe karakter desteği için font yüklemesi
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont), // Fontu uygula
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start, // Sadece bu satır kalmalı
            children: [
              // --- BAŞLIK ---
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("PharmaCare Sağlık Raporu", style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                    pw.Text(DateTime.now().toString().substring(0, 10), style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // --- 1. BÖLÜM: KULLANIM ANALİZİ ---
              pw.Text("1. Haftalık İlaç Kullanım Analizi", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.Divider(color: PdfColors.grey400),
              pw.SizedBox(height: 8),
              pw.Text("Genel Uyumluluk Oranı: $complianceRate", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.green700)),
              pw.SizedBox(height: 8),
              pw.Paragraph(
                text: "Son 7 günlük periyot incelendiğinde, ilaç kullanım alışkanlıklarında olumlu ve istikrarlı bir ilerleme gözlemlenmektedir. Planlanan dozların büyük bir kısmı zamanında alınmıştır. Tedavi uyumu yüksektir.",
                style: const pw.TextStyle(fontSize: 11, lineSpacing: 1.5),
              ),
              pw.SizedBox(height: 25),

              // --- 2. BÖLÜM: TÜM İLAÇ ENVANTERİ ---
              pw.Text("2. Güncel İlaç Envanteri ve Stok Durumu", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.Divider(color: PdfColors.grey400),
              pw.SizedBox(height: 10),

              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                children: [
                  // Tablo Başlığı
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.blue50),
                    children: [
                      _buildTableCell("İlaç Adı", isHeader: true),
                      _buildTableCell("Form", isHeader: true),
                      _buildTableCell("Mevcut Stok", isHeader: true),
                      _buildTableCell("Durum Bilgisi", isHeader: true),
                    ],
                  ),
                  // Tablo Satırları
                  ...meds.map((m) {
                    // DÜZELTME: Artık senin modelindeki isLowStock mantığını kullanıyor
                    final isCritical = m.isLowStock; 
                    return pw.TableRow(
                      children: [
                        _buildTableCell(m.name),
                        _buildTableCell(m.form),
                        _buildTableCell("${m.stockCount} adet"),
                        _buildTableCell(
                          isCritical ? "DİKKAT: KRİTİK STOK" : "Yeterli",
                          textColor: isCritical ? PdfColors.red : PdfColors.black,
                          isBold: isCritical,
                        ),
                      ],
                    );
                  }),
                ],
              ),

              pw.Spacer(),

              // --- ALT BİLGİ ---
              pw.Divider(color: PdfColors.grey400),
              pw.Center(
                child: pw.Text("Bu rapor PharmaCare yapay zeka destekli asistan tarafından otomatik olarak oluşturulmuştur.", 
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
              ),
            ],
          );
        },
      ),
    );

    await Printing.sharePdf(bytes: await pdf.save(), filename: 'PharmaCare_Saglik_Raporu.pdf');
  }

  static pw.Widget _buildTableCell(String text, {bool isHeader = false, PdfColor textColor = PdfColors.black, bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 11 : 10,
          fontWeight: (isHeader || isBold) ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: textColor,
        ),
      ),
    );
  }
}