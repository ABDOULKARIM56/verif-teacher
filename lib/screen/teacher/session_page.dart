import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app_services.dart';
import '../../core/app_config.dart';
import '../../models/models.dart';
import '../../services/attendance_service.dart';
import '../../services/qr_service.dart';
import '../../widgets/app_widgets.dart';

/// Écran enseignant d'une séance : QR code renouvelé toutes les 30 secondes,
/// liste des présents en temps réel, clôture et export CSV.
class SessionPage extends StatefulWidget {
  const SessionPage({
    super.key,
    required this.services,
    required this.seance,
    required this.user,
  });

  final AppServices services;
  final Seance seance;
  final AppUser user;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  Timer? _timer;
  late bool _active = widget.seance.active;
  late DateTime? _closedAt = widget.seance.closedAt;
  int _slot = QrService.slotFor(DateTime.now());
  int _pushedSlot = -1;

  @override
  void initState() {
    super.initState();
    if (widget.seance.active) {
      _startTimer();
    }
  }

  void _startTimer() {
    _pushedSlot = _slot;
    unawaited(
      widget.services.repository
          .updateSeanceSlot(widget.seance.id, _slot)
          .catchError((_) {}),
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final slot = QrService.slotFor(DateTime.now());
      setState(() => _slot = slot);
      if (slot != _pushedSlot) {
        _pushedSlot = slot;
        unawaited(
          widget.services.repository
              .updateSeanceSlot(widget.seance.id, slot)
              .catchError((_) {}),
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _closeSession() async {
    final confirmed = await confirmAction(
      context,
      title: 'Clôturer la séance ?',
      message: 'Les étudiants ne pourront plus pointer pour cette séance.',
      confirmLabel: 'Clôturer',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await widget.services.repository.closeSeance(widget.seance.id);
      _timer?.cancel();
      if (!mounted) return;
      setState(() {
        _active = false;
        _closedAt = DateTime.now();
      });
      showMessage(context, 'Séance clôturée.');
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Clôture impossible. Vérifiez votre connexion.',
          error: true,
        );
      }
    }
  }

  Future<void> _exportCsv() async {
    try {
      final presences = await widget.services.repository
          .watchPresencesForSeance(widget.seance.id)
          .first;
      if (!mounted) return;
      if (presences.isEmpty) {
        showMessage(context, 'Aucune présence à exporter.');
        return;
      }
      final csv = buildAttendanceCsv(presences);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export CSV'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(
                csv,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: csv));
                if (context.mounted) {
                  Navigator.pop(context);
                  showMessage(context, 'CSV copié dans le presse-papiers.');
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copier'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Export impossible pour le moment.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = QrService.remainingInSlot(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(widget.seance.matiere)),
      body: StreamBuilder<List<Presence>>(
        stream:
            widget.services.repository.watchPresencesForSeance(widget.seance.id),
        builder: (context, snapshot) {
          final presences = snapshot.data ?? const <Presence>[];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildStatusCard(context, remaining, presences.length),
              const SizedBox(height: 16),
              SectionTitle(
                title: 'Présents (${presences.length})',
                icon: Icons.people_outline,
                trailing: TextButton.icon(
                  onPressed: _exportCsv,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: const Text('CSV'),
                ),
              ),
              if (presences.isEmpty)
                EmptyState(
                  icon: Icons.person_search,
                  message: _active
                      ? 'En attente du premier pointage. La liste se met à '
                          'jour automatiquement.'
                      : 'Aucun étudiant n\'a pointé pour cette séance.',
                )
              else
                ...presences.map((presence) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFE3F3E0),
                          child: Text(
                            _initials(presence.studentName),
                            style: const TextStyle(
                              color: Color(0xFF1B5E20),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(presence.studentName),
                        subtitle: Text(
                          '${presence.matricule} • '
                          '${formatDateTime(presence.createdAt)}',
                        ),
                        trailing: presence.justificatif != null
                            ? const Tooltip(
                                message: 'Justificatif déposé',
                                child: Icon(Icons.description_outlined,
                                    color: Color(0xFFB25B00)),
                              )
                            : null,
                      ),
                    )),
              if (_active) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _closeSession,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Clôturer la séance'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatusCard(
    BuildContext context,
    Duration remaining,
    int count,
  ) {
    if (!_active) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Icon(Icons.check_circle,
                  size: 48, color: Color(0xFF0B6803)),
              const SizedBox(height: 8),
              Text(
                'Séance clôturée',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                _closedAt == null
                    ? '$count présence(s) enregistrée(s).'
                    : 'Le ${formatDateTime(_closedAt!)} — '
                        '$count présence(s) enregistrée(s).',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final payload = QrService.generate(widget.seance.id).payload;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              'Faites scanner ce code aux étudiants',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              'Il change toutes les 30 secondes et n\'est valable que sur le '
              'campus.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black12),
              ),
              child: QrImageView(
                data: payload,
                version: QrVersions.auto,
                size: 220,
                gapless: true,
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: remaining.inMilliseconds /
                    AppConfig.qrSlotDuration.inMilliseconds,
                minHeight: 6,
                backgroundColor: Colors.black12,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Nouveau code dans ${(remaining.inMilliseconds / 1000).ceil()} s',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on_outlined, size: 16),
                const SizedBox(width: 4),
                Text(
                  'Rayon autorisé : '
                  '${AppConfig.allowedRadiusMeters.round()} m autour de l\'EMIG',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return '${parts.first.characters.first}${parts.last.characters.first}'
        .toUpperCase();
  }
}
