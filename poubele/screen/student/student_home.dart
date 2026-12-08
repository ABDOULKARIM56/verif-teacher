import 'package:flutter/material.dart';

import '../../app_services.dart';
import '../../models/models.dart';
import '../../services/attendance_service.dart';
import '../../widgets/app_widgets.dart';
import 'scan_page.dart';

class StudentHome extends StatelessWidget {
  const StudentHome({super.key, required this.services, required this.user});

  final AppServices services;
  final AppUser user;

  Future<void> _openScanner(BuildContext context, Seance seance) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ScanPage(
          services: services,
          seance: seance,
          user: user,
        ),
      ),
    );
  }

  Future<void> _depositJustificatif(
    BuildContext context,
    Presence presence,
  ) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Justificatif d\'absence'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${presence.matiere} — ${formatDateTime(presence.createdAt)}',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Motif (certificat médical, mission…)',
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
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Déposer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.isEmpty || !context.mounted) return;
    try {
      await services.repository.addJustificatif(
        presenceId: presence.id,
        justificatif: value,
      );
      if (context.mounted) {
        showMessage(context, 'Justificatif enregistré.');
      }
    } catch (_) {
      if (context.mounted) {
        showMessage(
          context,
          'Dépôt impossible. Vérifiez votre connexion.',
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Espace étudiant — ${user.matricule}'),
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: () => services.auth.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: StreamBuilder<List<Seance>>(
        stream: services.repository.watchSeances(),
        builder: (context, seanceSnapshot) {
          if (seanceSnapshot.hasError) {
            return const ErrorState(
              message: 'Impossible de charger les séances. '
                  'Vérifiez votre connexion.',
            );
          }
          return StreamBuilder<List<Presence>>(
            stream: services.repository.watchPresencesForStudent(user.id),
            builder: (context, presenceSnapshot) {
              if (presenceSnapshot.hasError) {
                return const ErrorState(
                  message: 'Impossible de charger vos présences. '
                      'Vérifiez votre connexion.',
                );
              }
              return StreamBuilder<List<Pret>>(
                stream: services.repository.watchPretsForStudent(user.id),
                builder: (context, pretSnapshot) {
                  if (pretSnapshot.hasError) {
                    return const ErrorState(
                      message: 'Impossible de charger vos emprunts. '
                          'Vérifiez votre connexion.',
                    );
                  }
                  if (!seanceSnapshot.hasData ||
                      !presenceSnapshot.hasData ||
                      !pretSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final seances = seanceSnapshot.data!;
                  final presences = presenceSnapshot.data!;
                  final prets = pretSnapshot.data!;
                  final active =
                      seances.where((seance) => seance.active).toList();
                  final stats = computeAttendanceStats(
                    seances: seances,
                    presences: presences,
                    studentId: user.id,
                  );
                  final totalSeances =
                      stats.fold<int>(0, (sum, stat) => sum + stat.totalSeances);
                  final totalPresent = stats.fold<int>(
                      0, (sum, stat) => sum + stat.presentSeances);
                  final globalRate = totalSeances == 0
                      ? 0.0
                      : totalPresent / totalSeances;
                  final overdue =
                      prets.where((pret) => pret.isOverdue(DateTime.now())).toList();

                  return RefreshIndicator(
                    onRefresh: () async {
                      await services.repository.watchSeances().first;
                    },
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      children: [
                        _Header(user: user, rate: globalRate),
                        if (overdue.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ...overdue.map((pret) => Card(
                                color: const Color(0xFFFFF4E5),
                                child: ListTile(
                                  leading: const Icon(Icons.notifications_active,
                                      color: Color(0xFFB25B00)),
                                  title: Text(
                                    'Retard : ${pret.equipementNom}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Text(
                                    'Retour prévu le '
                                    '${formatDate(pret.dateRetourPrevue)}. '
                                    'Merci de rapporter l\'équipement au '
                                    'laboratoire.',
                                  ),
                                ),
                              )),
                        ],
                        const SizedBox(height: 16),
                        const SectionTitle(
                          title: 'Séances ouvertes',
                          icon: Icons.qr_code_scanner,
                        ),
                        if (active.isEmpty)
                          const EmptyState(
                            icon: Icons.event_busy,
                            message: 'Aucune séance ouverte pour le moment.',
                          )
                        else
                          ...active.map((seance) => Card(
                                child: ListTile(
                                  leading: const Icon(Icons.qr_code_2,
                                      color: Color(0xFF0B6803), size: 32),
                                  title: Text(seance.matiere),
                                  subtitle: Text(
                                    'Ouverte par ${seance.teacherName} à '
                                    '${formatDateTime(seance.createdAt)}',
                                  ),
                                  trailing: FilledButton(
                                    onPressed: () =>
                                        _openScanner(context, seance),
                                    child: const Text('Scanner'),
                                  ),
                                ),
                              )),
                        const SizedBox(height: 16),
                        const SectionTitle(
                          title: 'Mon taux de présence',
                          icon: Icons.insights,
                        ),
                        if (stats.isEmpty)
                          const EmptyState(
                            icon: Icons.bar_chart,
                            message: 'Vos statistiques apparaîtront après '
                                'les premières séances.',
                          )
                        else
                          ...stats.map((stat) => Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              stat.matiere,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          Text(
                                            '${stat.presentSeances}/'
                                            '${stat.totalSeances} '
                                            '(${stat.rateLabel})',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                          value: stat.rate,
                                          minHeight: 8,
                                          backgroundColor: Colors.black12,
                                        ),
                                      ),
                                      if (stat.absences > 0) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          '${stat.absences} absence(s)'
                                          '${stat.justifiedAbsences > 0 ? ' — '
                                              '${stat.justifiedAbsences} '
                                              'justifiée(s)' : ''}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.black54),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              )),
                        const SizedBox(height: 16),
                        const SectionTitle(
                          title: 'Mes pointages récents',
                          icon: Icons.fact_check_outlined,
                        ),
                        if (presences.isEmpty)
                          const EmptyState(
                            icon: Icons.history,
                            message: 'Aucun pointage enregistré.',
                          )
                        else
                          ...presences.take(8).map((presence) => Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: const Icon(Icons.check_circle,
                                      color: Color(0xFF0B6803)),
                                  title: Text(presence.matiere),
                                  subtitle: Text(
                                    formatDateTime(presence.createdAt),
                                  ),
                                  trailing: presence.justificatif != null
                                      ? const Tooltip(
                                          message: 'Justificatif déposé',
                                          child: Icon(
                                              Icons.description_outlined,
                                              color: Color(0xFFB25B00)),
                                        )
                                      : TextButton(
                                          onPressed: () =>
                                              _depositJustificatif(
                                                  context, presence),
                                          child:
                                              const Text('Justificatif'),
                                        ),
                                ),
                              )),
                        const SizedBox(height: 16),
                        const SectionTitle(
                          title: 'Mes emprunts',
                          icon: Icons.inventory_2_outlined,
                        ),
                        if (prets.isEmpty)
                          const EmptyState(
                            icon: Icons.inventory_2_outlined,
                            message: 'Aucun emprunt de matériel.',
                          )
                        else
                          ...prets.map((pret) {
                            final late = pret.isOverdue(DateTime.now());
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: Icon(
                                  pret.rendu
                                      ? Icons.assignment_turned_in_outlined
                                      : Icons.handyman_outlined,
                                  color: late
                                      ? const Color(0xFFB3261E)
                                      : const Color(0xFF0B6803),
                                ),
                                title: Text(pret.equipementNom),
                                subtitle: Text(
                                  pret.rendu
                                      ? 'Rendu le '
                                          '${formatDate(pret.dateRetour!)}'
                                      : 'À rendre avant le '
                                          '${formatDate(pret.dateRetourPrevue)}',
                                ),
                                trailing: late
                                    ? const Chip(
                                        label: Text('En retard'),
                                        backgroundColor:
                                            Color(0xFFFDE2E1),
                                      )
                                    : null,
                              ),
                            );
                          }),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.rate});

  final AppUser user;
  final double rate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B6803), Color(0xFF159A0A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white24,
            child: Text(
              user.nom.trim().isEmpty
                  ? '?'
                  : user.nom.trim().split(' ').first[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.nom,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  '${user.matricule} • ${user.email}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Column(
            children: [
              Text(
                '${(rate * 100).round()} %',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 24,
                ),
              ),
              const Text(
                'assiduité',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
