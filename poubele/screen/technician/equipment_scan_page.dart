import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../services/qr_service.dart';

/// Scan du QR code collé sur un équipement. Retourne son code au navigateur.
class EquipmentScanPage extends StatefulWidget {
  const EquipmentScanPage({super.key});

  @override
  State<EquipmentScanPage> createState() => _EquipmentScanPageState();
}

class _EquipmentScanPageState extends State<EquipmentScanPage> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualController = TextEditingController();
  String? _error;
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null) return;
    _validate(raw);
  }

  void _validate(String raw) {
    final code = QrService.parseEquipmentCode(raw);
    if (code == null) {
      setState(() => _error =
          'Ce QR code n\'est pas une étiquette d\'équipement EMIG.');
      return;
    }
    _handled = true;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner un équipement')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder: (context, error) => Container(
                  color: Colors.black87,
                  padding: const EdgeInsets.all(20),
                  child: const Center(
                    child: Text(
                      'Caméra indisponible. Saisissez le code de '
                      'l\'équipement ci-dessous.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _manualController,
            decoration: const InputDecoration(
              labelText: 'Code de l\'équipement',
              hintText: 'EQ-OSC-001',
            ),
            onSubmitted: (value) {
              if (value.trim().isEmpty) return;
              _handled = true;
              Navigator.of(context).pop(value.trim());
            },
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              final value = _manualController.text.trim();
              if (value.isEmpty) return;
              _handled = true;
              Navigator.of(context).pop(value);
            },
            child: const Text('Valider le code'),
          ),
        ],
      ),
    );
  }
}
