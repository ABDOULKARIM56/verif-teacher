import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app_services.dart';
import '../../core/app_config.dart';
import '../../models/models.dart';
import '../../services/location_service.dart';
import '../../services/qr_service.dart';
import '../../services/repository.dart';
import '../../widgets/app_widgets.dart';

/// Scan du QR code de séance puis validation GPS et enregistrement du pointage.
class ScanPage extends StatefulWidget {
  const ScanPage({
    super.key,
    required this.services,
    required this.seance,
    required this.user,
  });

  final AppServices services;
  final Seance seance;
  final AppUser user;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualController = TextEditingController();

  bool _processing = false;
  bool _success = false;
  String? _error;
  DateTime _pausedUntil = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void dispose() {
    _controller.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;
    _process(raw);
  }

  Future<void> _process(String raw) async {
    if (_processing || _success) return;
    if (DateTime.now().isBefore(_pausedUntil)) return;

    setState(() {
      _processing = true;
      _error = null;
    });

    final check = QrService.check(
      raw,
      expectedSeanceId: widget.seance.id,
    );
    if (!check.isValid) {
      _fail(check.check.label);
      return;
    }

    try {
      final location = await widget.services.location.checkSchoolArea();
      if (!location.inside) {
        _fail(
          'Pointage refusé : vous êtes à environ '
          '${location.distanceMeters.round()} m de l\'EMIG. '
          'Le rayon autorisé est de '
          '${AppConfig.allowedRadiusMeters.round()} m.',
        );
        return;
      }
      await widget.services.repository.markPresent(
        seance: widget.seance,
        student: widget.user,
        position: location.position,
        slot: check.token!.slot,
      );
      if (!mounted) return;
      await _controller.stop();
      if (!mounted) return;
      setState(() {
        _processing = false;
        _success = true;
      });
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.check_circle,
              color: Color(0xFF0B6803), size: 56),
          title: const Text('Présence enregistrée'),
          content: Text(
            '${widget.seance.matiere}\n'
            'Position vérifiée à '
            '${location.distanceMeters.round()} m de l\'école.',
            textAlign: TextAlign.center,
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Terminer'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on DuplicatePresenceException catch (error) {
      _fail(error.message);
    } on LocationException catch (error) {
      _fail(error.message);
    } catch (_) {
      _fail(
        'Pointage impossible. Vérifiez votre connexion et réessayez.',
      );
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _processing = false;
      _error = message;
    });
    _pausedUntil = DateTime.now().add(const Duration(seconds: 3));
  }

  void _retry() {
    setState(() => _error = null);
    _pausedUntil = DateTime.fromMillisecondsSinceEpoch(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Pointer — ${widget.seance.matiere}')),
      body: SafeArea(
        child: _success
            ? _buildSuccess(context)
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3F3E0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFF1B5E20)),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Scannez le QR code affiché par l\'enseignant. '
                            'Le code expire toutes les 30 secondes et votre '
                            'position GPS doit être à proximité de l\'EMIG.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          MobileScanner(
                            controller: _controller,
                            onDetect: _onDetect,
                            errorBuilder: (context, error) => Container(
                              color: Colors.black87,
                              padding: const EdgeInsets.all(20),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.no_photography_outlined,
                                      color: Colors.white70, size: 48),
                                  SizedBox(height: 8),
                                  Text(
                                    'Caméra indisponible.\nUtilisez la saisie '
                                    'manuelle du code ci-dessous.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IgnorePointer(
                            child: Center(
                              child: Container(
                                width: 200,
                                height: 200,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                          if (_processing)
                            Container(
                              color: Colors.black54,
                              child: const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(
                                        color: Colors.white),
                                    SizedBox(height: 12),
                                    Text(
                                      'Vérification du QR code et de la '
                                      'position…',
                                      style:
                                          TextStyle(color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _retry,
                              child: const Text('Réessayer'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const SectionTitle(
                    title: 'Saisie manuelle',
                    icon: Icons.keyboard_outlined,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualController,
                          decoration: const InputDecoration(
                            hintText: 'EMIG-PRESENCE|v1|…',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _processing
                            ? null
                            : () => _process(_manualController.text),
                        child: const Text('Valider'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'La saisie manuelle est prévue pour les appareils sans '
                    'caméra (émulateur, ordinateur). Le code reste soumis aux '
                    'mêmes contrôles.',
                    style: TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildSuccess(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle,
                size: 88, color: Color(0xFF0B6803)),
            const SizedBox(height: 16),
            Text(
              'Présence enregistrée',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '${widget.seance.matiere} — ${widget.user.nom}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Retour'),
            ),
          ],
        ),
      ),
    );
  }
}
