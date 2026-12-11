import 'dart:async';

import '../core/app_config.dart';
import '../models/models.dart';
import '../services/location_service.dart';
import '../services/qr_service.dart';
import '../services/repository.dart';

/// Dépôt en mémoire : permet de démontrer toutes les fonctionnalités sans
/// projet Firebase configuré (et de tester l'interface sans réseau).
class DemoRepository implements AppRepository {
  DemoRepository() {
    _seed();
  }

  final StreamController<void> _changes = StreamController<void>.broadcast();

  Stream<List<Seance>>? _watchSeancesStream;
  Stream<List<Seance>>? _watchActiveSeancesStream;
  final Map<String, Stream<List<Presence>>> _watchPresencesForSeanceStreams = {};
  final Map<String, Stream<List<Presence>>> _watchPresencesForStudentStreams = {};
  Stream<List<Presence>>? _watchAllPresencesStream;
  Stream<List<Equipement>>? _watchEquipementsStream;
  Stream<List<Pret>>? _watchPretsStream;
  final Map<String, Stream<List<Pret>>> _watchPretsForStudentStreams = {};
  Stream<List<AppUser>>? _watchStudentsStream;

  final List<AppUser> _students = [];
  final List<Seance> _seances = [];
  final List<Presence> _presences = [];
  final List<Equipement> _equipements = [];
  final List<Pret> _prets = [];

  static const String teacherId = 'demo-teacher';
  static const String teacherName = 'M. Oumarou Saley';
  static const String studentId = 'demo-student';

  void _seed() {
    _students.addAll(const [
      AppUser(
        id: studentId,
        nom: 'Djibo Hamani AbdoulKarim',
        matricule: '10M2026',
        email: 'etudiant@emig.ml',
        role: UserRole.student,
      ),
      AppUser(
        id: 'etudiant-2',
        nom: 'Aïssata Traoré',
        matricule: '11M2026',
        email: 'aissata@emig.ml',
        role: UserRole.student,
      ),
      AppUser(
        id: 'etudiant-3',
        nom: 'Moussa Keïta',
        matricule: '13M2026',
        email: 'moussa@emig.ml',
        role: UserRole.student,
      ),
    ]);

    final now = DateTime.now();
    final slot = QrService.slotFor(now);

    _seances.addAll([
      Seance(
        id: 's1',
        matiere: 'Réseaux mobiles',
        teacherId: teacherId,
        teacherName: teacherName,
        createdAt: now.subtract(const Duration(days: 6)),
        active: false,
        currentSlot: 0,
        closedAt: now.subtract(const Duration(days: 6, hours: -2)),
      ),
      Seance(
        id: 's2',
        matiere: 'Réseaux mobiles',
        teacherId: teacherId,
        teacherName: teacherName,
        createdAt: now.subtract(const Duration(days: 3)),
        active: false,
        currentSlot: 0,
        closedAt: now.subtract(const Duration(days: 3, hours: -2)),
      ),
      Seance(
        id: 's3',
        matiere: 'Réseaux mobiles',
        teacherId: teacherId,
        teacherName: teacherName,
        createdAt: now.subtract(const Duration(days: 1)),
        active: false,
        currentSlot: 0,
        closedAt: now.subtract(const Duration(days: 1, hours: -2)),
      ),
      Seance(
        id: 's4',
        matiere: 'Bases de données',
        teacherId: teacherId,
        teacherName: teacherName,
        createdAt: now.subtract(const Duration(days: 5)),
        active: false,
        currentSlot: 0,
        closedAt: now.subtract(const Duration(days: 5, hours: -2)),
      ),
      Seance(
        id: 's5',
        matiere: 'Bases de données',
        teacherId: teacherId,
        teacherName: teacherName,
        createdAt: now.subtract(const Duration(days: 2)),
        active: false,
        currentSlot: 0,
        closedAt: now.subtract(const Duration(days: 2, hours: -2)),
      ),
      Seance(
        id: 's6',
        matiere: 'Réseaux mobiles',
        teacherId: teacherId,
        teacherName: teacherName,
        createdAt: now.subtract(const Duration(minutes: 5)),
        active: true,
        currentSlot: slot,
      ),
    ]);

    _presences.addAll([
      _presence('s1', 'Réseaux mobiles', now.subtract(const Duration(days: 6))),
      _presence('s2', 'Réseaux mobiles', now.subtract(const Duration(days: 3))),
      _presence('s4', 'Bases de données', now.subtract(const Duration(days: 5))),
    ]);

    _equipements.addAll([
      Equipement(
        id: 'eq1',
        nom: 'Oscilloscope numérique',
        description: 'Oscilloscope 100 MHz — salle TP électronique',
        code: 'EQ-OSC-001',
        statut: EquipementStatut.disponible,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      Equipement(
        id: 'eq2',
        nom: 'Multimètre Fluke',
        description: 'Multimètre de précision — armoire B2',
        code: 'EQ-MUL-002',
        statut: EquipementStatut.prete,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      Equipement(
        id: 'eq3',
        nom: 'Générateur de fonctions',
        description: 'Générateur 2 MHz — en attente de réparation',
        code: 'EQ-GEN-003',
        statut: EquipementStatut.enPanne,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
    ]);

    _prets.addAll([
      Pret(
        id: 'pret1',
        equipementId: 'eq2',
        equipementNom: 'Multimètre Fluke',
        studentId: studentId,
        studentName: 'Djibo Hamani AbdoulKarim',
        matricule: '10M2026',
        dateSortie: now.subtract(const Duration(days: 3)),
        dateRetourPrevue: now.subtract(const Duration(days: 1)),
      ),
      Pret(
        id: 'pret2',
        equipementId: 'eq1',
        equipementNom: 'Oscilloscope numérique',
        studentId: 'etudiant-2',
        studentName: 'Aïssata Traoré',
        matricule: '11M2026',
        dateSortie: now.subtract(const Duration(days: 4)),
        dateRetourPrevue: now.subtract(const Duration(days: 2)),
        dateRetour: now.subtract(const Duration(days: 2, hours: -1)),
      ),
    ]);
  }

  Presence _presence(String seanceId, String matiere, DateTime date) {
    return Presence(
      id: '${seanceId}_$studentId',
      seanceId: seanceId,
      matiere: matiere,
      studentId: studentId,
      studentName: 'Djibo Hamani AbdoulKarim',
      matricule: '10M2026',
      createdAt: date,
      latitude: AppConfig.schoolLatitude,
      longitude: AppConfig.schoolLongitude,
      slot: 0,
    );
  }

  Stream<List<T>> _watchList<T>(List<T> Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  void _notify() => _changes.add(null);

  void addStudent(AppUser user) {
    _students.add(user);
    _notify();
  }

  @override
  Stream<List<Seance>> watchSeances() {
    return _watchSeancesStream ??= _watchList(() {
      final list = [..._seances]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    }).asBroadcastStream();
  }

  @override
  Stream<List<Seance>> watchActiveSeances() {
    return _watchActiveSeancesStream ??= _watchList(() {
      final list = _seances.where((seance) => seance.active).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    }).asBroadcastStream();
  }

  @override
  Future<Seance> createSeance({
    required String matiere,
    required AppUser teacher,
  }) async {
    final seance = Seance(
      id: 'seance-${DateTime.now().microsecondsSinceEpoch}',
      matiere: matiere.trim(),
      teacherId: teacher.id,
      teacherName: teacher.nom,
      createdAt: DateTime.now(),
      active: true,
      currentSlot: QrService.slotFor(DateTime.now()),
    );
    _seances.add(seance);
    _notify();
    return seance;
  }

  @override
  Future<void> updateSeanceSlot(String seanceId, int slot) async {
    final index = _seances.indexWhere((seance) => seance.id == seanceId);
    if (index == -1) return;
    if (_seances[index].currentSlot == slot) return;
    _seances[index] = _seances[index].copyWith(currentSlot: slot);
    _notify();
  }

  @override
  Future<void> closeSeance(String seanceId) async {
    final index = _seances.indexWhere((seance) => seance.id == seanceId);
    if (index == -1) return;
    _seances[index] = _seances[index].copyWith(
      active: false,
      closedAt: DateTime.now(),
    );
    _notify();
  }

  @override
  Stream<List<Presence>> watchPresencesForSeance(String seanceId) {
    return _watchPresencesForSeanceStreams.putIfAbsent(
      seanceId,
      () => _watchList(() {
        final list = _presences
            .where((presence) => presence.seanceId == seanceId)
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return list;
      }).asBroadcastStream(),
    );
  }

  @override
  Stream<List<Presence>> watchPresencesForStudent(String studentId) {
    return _watchPresencesForStudentStreams.putIfAbsent(
      studentId,
      () => _watchList(() {
        final list = _presences
            .where((presence) => presence.studentId == studentId)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).asBroadcastStream(),
    );
  }

  @override
  Stream<List<Presence>> watchAllPresences() {
    return _watchAllPresencesStream ??= _watchList(() {
      final list = [..._presences]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    }).asBroadcastStream();
  }

  @override
  Future<void> markPresent({
    required Seance seance,
    required AppUser student,
    required GeoPosition position,
    required int slot,
  }) async {
    final id = '${seance.id}_${student.id}';
    if (_presences.any((presence) => presence.id == id)) {
      throw const DuplicatePresenceException(
        'Vous avez déjà pointé pour cette séance.',
      );
    }
    _presences.add(Presence(
      id: id,
      seanceId: seance.id,
      matiere: seance.matiere,
      studentId: student.id,
      studentName: student.nom,
      matricule: student.matricule,
      createdAt: DateTime.now(),
      latitude: position.latitude,
      longitude: position.longitude,
      slot: slot,
    ));
    _notify();
  }

  @override
  Future<void> addJustificatif({
    required String presenceId,
    required String justificatif,
  }) async {
    final index = _presences.indexWhere((presence) => presence.id == presenceId);
    if (index == -1) return;
    _presences[index] =
        _presences[index].copyWith(justificatif: justificatif.trim());
    _notify();
  }

  @override
  Stream<List<Equipement>> watchEquipements() {
    return _watchEquipementsStream ??= _watchList(() {
      final list = [..._equipements]
        ..sort((a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()));
      return list;
    }).asBroadcastStream();
  }

  @override
  Future<Equipement> addEquipement({
    required String nom,
    required String description,
  }) async {
    final micros = DateTime.now().microsecondsSinceEpoch;
    final equipement = Equipement(
      id: 'eq-$micros',
      nom: nom.trim(),
      description: description.trim(),
      code: 'EQ-${micros.toRadixString(36).toUpperCase().substring(6)}',
      statut: EquipementStatut.disponible,
      createdAt: DateTime.now(),
    );
    _equipements.add(equipement);
    _notify();
    return equipement;
  }

  @override
  Future<void> setEquipementPanne(String equipementId, bool enPanne) async {
    final index =
        _equipements.indexWhere((equipement) => equipement.id == equipementId);
    if (index == -1) return;
    final hasOpenLoan =
        _prets.any((pret) => pret.equipementId == equipementId && !pret.rendu);
    final statut = enPanne
        ? EquipementStatut.enPanne
        : (hasOpenLoan ? EquipementStatut.prete : EquipementStatut.disponible);
    _equipements[index] = _equipements[index].copyWith(statut: statut);
    _notify();
  }

  @override
  Stream<List<Pret>> watchPrets() {
    return _watchPretsStream ??= _watchList(() {
      final list = [..._prets]
        ..sort((a, b) => b.dateSortie.compareTo(a.dateSortie));
      return list;
    }).asBroadcastStream();
  }

  @override
  Stream<List<Pret>> watchPretsForStudent(String studentId) {
    return _watchPretsForStudentStreams.putIfAbsent(
      studentId,
      () => _watchList(() {
        final list = _prets
            .where((pret) => pret.studentId == studentId)
            .toList()
          ..sort((a, b) => b.dateSortie.compareTo(a.dateSortie));
        return list;
      }).asBroadcastStream(),
    );
  }

  @override
  Future<void> createPret({
    required Equipement equipement,
    required AppUser student,
    required DateTime retourPrevu,
  }) async {
    final index =
        _equipements.indexWhere((item) => item.id == equipement.id);
    if (index == -1 || _equipements[index].statut != EquipementStatut.disponible) {
      throw StateError('Cet équipement n\'est pas disponible.');
    }
    _prets.add(Pret(
      id: 'pret-${DateTime.now().microsecondsSinceEpoch}',
      equipementId: equipement.id,
      equipementNom: equipement.nom,
      studentId: student.id,
      studentName: student.nom,
      matricule: student.matricule,
      dateSortie: DateTime.now(),
      dateRetourPrevue: retourPrevu,
    ));
    _equipements[index] =
        _equipements[index].copyWith(statut: EquipementStatut.prete);
    _notify();
  }

  @override
  Future<void> returnPret(Pret pret) async {
    final index = _prets.indexWhere((item) => item.id == pret.id);
    if (index == -1) return;
    _prets[index] = Pret(
      id: pret.id,
      equipementId: pret.equipementId,
      equipementNom: pret.equipementNom,
      studentId: pret.studentId,
      studentName: pret.studentName,
      matricule: pret.matricule,
      dateSortie: pret.dateSortie,
      dateRetourPrevue: pret.dateRetourPrevue,
      dateRetour: DateTime.now(),
    );
    final eqIndex =
        _equipements.indexWhere((item) => item.id == pret.equipementId);
    if (eqIndex != -1 &&
        _equipements[eqIndex].statut != EquipementStatut.enPanne) {
      _equipements[eqIndex] =
          _equipements[eqIndex].copyWith(statut: EquipementStatut.disponible);
    }
    _notify();
  }

  @override
  Stream<List<AppUser>> watchStudents() {
    return _watchStudentsStream ??= _watchList(() {
      final list = [..._students]
        ..sort((a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()));
      return list;
    }).asBroadcastStream();
  }
}
