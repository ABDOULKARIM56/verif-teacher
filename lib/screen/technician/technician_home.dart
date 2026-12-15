import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app_services.dart';
import '../../models/models.dart';
import '../../services/printing_service.dart';
import '../../services/qr_service.dart';
import '../../widgets/app_widgets.dart';
import 'equipment_scan_page.dart';

class TechnicianHome extends StatefulWidget {
  const TechnicianHome({
    super.key,
    required this.services,
    required this.user,
  });

  final AppServices services;
  final AppUser user;

  @override
  State<TechnicianHome> createState() => _TechnicianHomeState();
}

class _TechnicianHomeState extends State<TechnicianHome>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _addEquipement() async {
    final nom = TextEditingController();
    final description = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvel équipement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nom,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nom'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description / localisation',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (nom.text.trim().isEmpty) return;
              Navigator.pop(context, true);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (created == true) {
      try {
        final equipement = await widget.services.repository.addEquipement(
          nom: nom.text,
          description: description.text,
        );
        if (mounted) {
          showMessage(context, 'Équipement enregistré. Imprimez son QR code.');
          await _showQrDialog(equipement);
        }
      } catch (_) {
        if (mounted) {
          showMessage(context, 'Enregistrement impossible.', error: true);
        }
      }
    }
    nom.dispose();
    description.dispose();
  }

  Future<void> _showQrDialog(Equipement equipement) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(equipement.nom),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 220,
              height: 220,
              child: QrImageView(
                data: QrService.equipmentPayload(equipement.code),
                size: 220,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(
              equipement.code,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Collez cette étiquette sur l\'équipement.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
          FilledButton.icon(
            onPressed: () async {
              try {
                await PrintingService.printEquipmentLabel(equipement);
              } catch (_) {
                if (context.mounted) {
                  showMessage(
                    context,
                    'Impression indisponible sur cet appareil. '
                    'Le QR code reste affiché à l\'écran.',
                    error: true,
                  );
                }
              }
            },
            icon: const Icon(Icons.print_outlined),
            label: const Text('Imprimer'),
          ),
        ],
      ),
    );
  }

  Future<void> _openLoanDialog(Equipement equipement) async {
    final students = await widget.services.repository.watchStudents().first;
    if (!mounted) return;
    if (students.isEmpty) {
      showMessage(
        context,
        'Aucun étudiant enregistré. Un étudiant doit d\'abord créer un compte.',
        error: true,
      );
      return;
    }
    var selected = students.first;
    var retourPrevu = DateTime.now().add(const Duration(days: 7));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Prêter — ${equipement.nom}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<AppUser>(
                  initialValue: selected,
                  decoration: const InputDecoration(labelText: 'Étudiant'),
                  items: students
                      .map((student) => DropdownMenuItem(
                            value: student,
                            child: Text(
                              '${student.nom} (${student.matricule})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selected = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: retourPrevu,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 90)),
                      helpText: 'Date de retour prévue',
                    );
                    if (picked != null) {
                      setDialogState(() => retourPrevu = picked);
                    }
                  },
                  icon: const Icon(Icons.calendar_month),
                  label: Text('Retour prévu : ${formatDate(retourPrevu)}'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Valider le prêt'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.services.repository.createPret(
        equipement: equipement,
        student: selected,
        retourPrevu: retourPrevu,
      );
      if (mounted) {
        showMessage(
          context,
          'Prêt enregistré pour ${selected.nom}.',
        );
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Prêt impossible : l\'équipement n\'est peut-être plus disponible.',
          error: true,
        );
      }
    }
  }

  Future<void> _returnLoan(Pret pret) async {
    final confirmed = await confirmAction(
      context,
      title: 'Enregistrer le retour ?',
      message:
          '${pret.equipementNom} — ${pret.studentName} (${pret.matricule})',
      confirmLabel: 'Retour reçu',
    );
    if (!confirmed) return;
    try {
      await widget.services.repository.returnPret(pret);
      if (mounted) showMessage(context, 'Retour enregistré.');
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Retour impossible.', error: true);
      }
    }
  }

  Future<void> _togglePanne(Equipement equipement) async {
    final enPanne = equipement.statut != EquipementStatut.enPanne;
    if (enPanne) {
      final confirmed = await confirmAction(
        context,
        title: 'Signaler une panne ?',
        message: '${equipement.nom} ne pourra plus être prêté.',
        confirmLabel: 'Signaler',
        destructive: true,
      );
      if (!confirmed) return;
    }
    try {
      await widget.services.repository
          .setEquipementPanne(equipement.id, enPanne);
      if (mounted) {
        showMessage(
          context,
          enPanne ? 'Équipement signalé en panne.' : 'Équipement remis en service.',
        );
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Mise à jour impossible.', error: true);
      }
    }
  }

  Future<void> _scanEquipment() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => const EquipmentScanPage()),
    );
    if (code == null || !mounted) return;
    try {
      final equipements =
          await widget.services.repository.watchEquipements().first;
      final equipement = equipements
          .where((item) =>
              item.code.toLowerCase() == code.toLowerCase() ||
              item.id == code)
          .firstOrNull;
      if (equipement == null) {
        if (mounted) {
          showMessage(
            context,
            'Aucun équipement trouvé avec le code $code.',
            error: true,
          );
        }
        return;
      }
      if (equipement.statut == EquipementStatut.enPanne) {
        if (mounted) {
          showMessage(
            context,
            '${equipement.nom} est en panne et ne peut pas être prêté.',
            error: true,
          );
        }
        return;
      }
      if (equipement.statut == EquipementStatut.prete) {
        if (mounted) {
          showMessage(
            context,
            '${equipement.nom} est déjà prêté. Enregistrez d\'abord son retour.',
            error: true,
          );
        }
        return;
      }
      await _openLoanDialog(equipement);
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Recherche impossible. Réessayez.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: const Text('Espace technicien'),
          actions: [
            IconButton(
              tooltip: 'Scanner un équipement',
              onPressed: _scanEquipment,
              icon: const Icon(Icons.qr_code_scanner),
            ),
            IconButton(
              tooltip: 'Se déconnecter',
              onPressed: () => widget.services.auth.signOut(),
              icon: const Icon(Icons.logout),
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: const [
              Tab(text: 'Équipements', icon: Icon(Icons.devices_other)),
              Tab(text: 'Prêts', icon: Icon(Icons.handyman_outlined)),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addEquipement,
          icon: const Icon(Icons.add),
          label: const Text('Équipement'),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _KeepAliveTab(child: _buildEquipementsTab()),
            _KeepAliveTab(child: _buildPretsTab()),
          ],
        ),
      );
  }

  Widget _buildEquipementsTab() {
    return StreamBuilder<List<Equipement>>(
      stream: widget.services.repository.watchEquipements(),
      builder: (context, equipementSnapshot) {
        if (equipementSnapshot.hasError) {
          return const ErrorState(
            message: 'Impossible de charger le matériel. '
                'Vérifiez votre connexion.',
          );
        }
        return StreamBuilder<List<Pret>>(
          stream: widget.services.repository.watchPrets(),
          builder: (context, pretSnapshot) {
            if (!equipementSnapshot.hasData || !pretSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final equipements = equipementSnapshot.data!;
            final prets = pretSnapshot.data!;
            if (equipements.isEmpty) {
              return const EmptyState(
                icon: Icons.devices_other,
                message: 'Aucun équipement. Ajoutez le premier matériel du '
                    'laboratoire pour générer son QR code.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              children: [
                Row(
                  children: [
                    _CountBadge(
                      label: 'Disponibles',
                      count: equipements
                          .where((e) => e.statut == EquipementStatut.disponible)
                          .length,
                      color: const Color(0xFF1B5E20),
                    ),
                    const SizedBox(width: 8),
                    _CountBadge(
                      label: 'Prêtés',
                      count: equipements
                          .where((e) => e.statut == EquipementStatut.prete)
                          .length,
                      color: const Color(0xFFB25B00),
                    ),
                    const SizedBox(width: 8),
                    _CountBadge(
                      label: 'Pannes',
                      count: equipements
                          .where((e) => e.statut == EquipementStatut.enPanne)
                          .length,
                      color: const Color(0xFFB3261E),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...equipements.map((equipement) {
                  final openLoan = prets
                      .where((pret) =>
                          pret.equipementId == equipement.id && !pret.rendu)
                      .firstOrNull;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFE3F3E0),
                        child: Icon(Icons.print_outlined,
                            color: Color(0xFF1B5E20)),
                      ),
                      title: Row(
                        children: [
                          Expanded(child: Text(equipement.nom)),
                          EquipementStatusChip(statut: equipement.statut),
                        ],
                      ),
                      subtitle: Text(
                        '${equipement.description}\n${equipement.code}'
                        '${openLoan != null ? ' • prêté à '
                            '${openLoan.studentName}' : ''}',
                      ),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Actions',
                        onSelected: (value) {
                          switch (value) {
                            case 'qr':
                              _showQrDialog(equipement);
                            case 'pret':
                              _openLoanDialog(equipement);
                            case 'retour':
                              if (openLoan != null) _returnLoan(openLoan);
                            case 'panne':
                              _togglePanne(equipement);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'qr',
                            child: Text('Voir / imprimer le QR'),
                          ),
                          if (equipement.statut ==
                              EquipementStatut.disponible)
                            const PopupMenuItem(
                              value: 'pret',
                              child: Text('Prêter'),
                            ),
                          if (openLoan != null)
                            const PopupMenuItem(
                              value: 'retour',
                              child: Text('Enregistrer le retour'),
                            ),
                          PopupMenuItem(
                            value: 'panne',
                            child: Text(
                              equipement.statut == EquipementStatut.enPanne
                                  ? 'Remettre en service'
                                  : 'Signaler en panne',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPretsTab() {
    return StreamBuilder<List<Pret>>(
      stream: widget.services.repository.watchPrets(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const ErrorState(
            message: 'Impossible de charger les prêts. '
                'Vérifiez votre connexion.',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final prets = snapshot.data!;
        if (prets.isEmpty) {
          return const EmptyState(
            icon: Icons.handyman_outlined,
            message: 'Aucun prêt enregistré. Scannez un équipement pour '
                'démarrer un prêt.',
          );
        }
        final enCours = prets.where((pret) => !pret.rendu).toList();
        final historique = prets.where((pret) => pret.rendu).toList();
        final now = DateTime.now();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            const SectionTitle(
              title: 'Prêts en cours',
              icon: Icons.schedule,
            ),
            if (enCours.isEmpty)
              const EmptyState(
                icon: Icons.check_circle_outline,
                message: 'Tout le matériel est rentré.',
              )
            else
              ...enCours.map((pret) {
                final late = pret.isOverdue(now);
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: late ? const Color(0xFFFFF4E5) : null,
                  child: ListTile(
                    leading: Icon(
                      late
                          ? Icons.notification_important
                          : Icons.handyman_outlined,
                      color: late
                          ? const Color(0xFFB25B00)
                          : const Color(0xFF0B6803),
                    ),
                    title: Text(pret.equipementNom),
                    subtitle: Text(
                      '${pret.studentName} (${pret.matricule})\n'
                      'Sortie le ${formatDate(pret.dateSortie)} — retour '
                      'prévu le ${formatDate(pret.dateRetourPrevue)}'
                      '${late ? '\nEn retard' : ''}',
                    ),
                    isThreeLine: true,
                    trailing: FilledButton(
                      onPressed: () => _returnLoan(pret),
                      child: const Text('Retour'),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 16),
            const SectionTitle(
              title: 'Historique',
              icon: Icons.history,
            ),
            if (historique.isEmpty)
              const EmptyState(
                icon: Icons.history_toggle_off,
                message: 'Les prêts clôturés apparaîtront ici.',
              )
            else
              ...historique.map((pret) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.assignment_turned_in_outlined,
                          color: Colors.black45),
                      title: Text(pret.equipementNom),
                      subtitle: Text(
                        '${pret.studentName} (${pret.matricule})\n'
                        'Sortie le ${formatDate(pret.dateSortie)} — rendu le '
                        '${formatDate(pret.dateRetour!)}'
                        '${pret.isLateReturn() ? ' (en retard)' : ''}',
                      ),
                      isThreeLine: true,
                    ),
                  )),
          ],
        );
      },
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black12),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
