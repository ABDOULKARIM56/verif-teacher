import '../models/models.dart';
import 'location_service.dart';

class DuplicatePresenceException implements Exception {
  const DuplicatePresenceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Accès aux données de l'application.
///
/// Deux implémentations : [DemoRepository] (mémoire, sans Firebase) et
/// FirestoreRepository (production). L'interface facilite les tests.
abstract class AppRepository {
  Stream<List<Seance>> watchSeances();
  Stream<List<Seance>> watchActiveSeances();
  Future<Seance> createSeance({
    required String matiere,
    required AppUser teacher,
  });
  Future<void> updateSeanceSlot(String seanceId, int slot);
  Future<void> closeSeance(String seanceId);

  Stream<List<Presence>> watchPresencesForSeance(String seanceId);
  Stream<List<Presence>> watchPresencesForStudent(String studentId);
  Stream<List<Presence>> watchAllPresences();
  Future<void> markPresent({
    required Seance seance,
    required AppUser student,
    required GeoPosition position,
    required int slot,
  });
  Future<void> addJustificatif({
    required String presenceId,
    required String justificatif,
  });

  Stream<List<Equipement>> watchEquipements();
  Future<Equipement> addEquipement({
    required String nom,
    required String description,
  });
  Future<void> setEquipementPanne(String equipementId, bool enPanne);

  Stream<List<Pret>> watchPrets();
  Stream<List<Pret>> watchPretsForStudent(String studentId);
  Future<void> createPret({
    required Equipement equipement,
    required AppUser student,
    required DateTime retourPrevu,
  });
  Future<void> returnPret(Pret pret);

  Stream<List<AppUser>> watchStudents();
}
