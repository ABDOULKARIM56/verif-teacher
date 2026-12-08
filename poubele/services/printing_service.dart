import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/models.dart';
import 'qr_service.dart';

/// Impression d'une étiquette QR pour un équipement de laboratoire.
class PrintingService {
  const PrintingService._();

  static Future<void> printEquipmentLabel(Equipement equipement) async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6,
        build: (context) => pw.Center(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'EMIG — Laboratoire',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: QrService.equipmentPayload(equipement.code),
                width: 150,
                height: 150,
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                equipement.nom,
                style: const pw.TextStyle(fontSize: 12),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                equipement.code,
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(
      name: 'etiquette-${equipement.code}',
      onLayout: (format) async => document.save(),
    );
  }
}
