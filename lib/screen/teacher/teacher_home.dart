import 'package:flutter/material.dart';

import '../../app_services.dart';
import '../../models/models.dart';
import '../../widgets/app_widgets.dart';
import 'session_page.dart';

class TeacherHome extends StatelessWidget {
  const TeacherHome({super.key, required this.services, required this.user});

  final AppServices services;
  final AppUser user;

  Future<void> _createSeance(BuildContext context) async {
    final controller = TextEditingController();
    final matiere = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvelle séance'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Matière',
            hintText: 'Ex. Réseaux mobiles',
          ),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Ouvrir'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (matiere == null || matiere.isEmpty || !context.mounted) return;
    try {
      final seance = await services.repository.createSeance(
        matiere: matiere,
        teacher: user,
      );
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => SessionPage(
            services: services,
            seance: seance,
            user: user,
          ),
        ),
      );
    } catch (_) {
      if (context.mounted) {
        showMessage(
          context,
          'Impossible d\'ouvrir la séance. Vérifiez votre connexion.',
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Espace enseignant — ${user.nom}'),
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: () => services.auth.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createSeance(context),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle séance'),
      ),
      body: StreamBuilder<List<Seance>>(
        stream: services.repository.watchSeances(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(
              message: 'Impossible de charger les séances. '
                  'Vérifiez votre connexion.',
              onRetry: () => (context as Element).markNeedsBuild(),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final seances = snapshot.data!
              .where((seance) => seance.teacherId == user.id)
              .toList();
          final actives =
              seances.where((seance) => seance.active).toList();
          final history =
              seances.where((seance) => !seance.active).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              const SectionTitle(
                title: 'Séance en cours',
                icon: Icons.play_circle_outline,
              ),
              if (actives.isEmpty)
                const EmptyState(
                  icon: Icons.event_available,
                  message: 'Aucune séance ouverte. Créez une séance pour '
                      'afficher son QR code aux étudiants.',
                )
              else
                ...actives.map((seance) => Card(
                      child: ListTile(
                        leading: const Icon(Icons.qr_code_2,
                            color: Color(0xFF0B6803), size: 32),
                        title: Text(seance.matiere),
                        subtitle: Text(
                          'Ouverte le ${formatDateTime(seance.createdAt)}',
                        ),
                        trailing: FilledButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => SessionPage(
                                services: services,
                                seance: seance,
                                user: user,
                              ),
                            ),
                          ),
                          child: const Text('Afficher'),
                        ),
                      ),
                    )),
              const SizedBox(height: 16),
              const SectionTitle(
                title: 'Historique des séances',
                icon: Icons.history,
              ),
              if (history.isEmpty)
                const EmptyState(
                  icon: Icons.history_toggle_off,
                  message: 'Les séances clôturées apparaîtront ici.',
                )
              else
                ...history.map((seance) => Card(
                      child: ListTile(
                        leading: const Icon(Icons.check_circle_outline,
                            color: Colors.black45),
                        title: Text(seance.matiere),
                        subtitle: Text(
                          seance.closedAt == null
                              ? formatDateTime(seance.createdAt)
                              : 'Clôturée le ${formatDateTime(seance.closedAt!)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => SessionPage(
                              services: services,
                              seance: seance,
                              user: user,
                            ),
                          ),
                        ),
                      ),
                    )),
            ],
          );
        },
      ),
    );
  }
}
