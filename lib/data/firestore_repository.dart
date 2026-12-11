import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';
import '../services/location_service.dart';
import '../services/qr_service.dart';
import '../services/repository.dart';

/// Dépôt de production : collections `users`, `seances`, `presences`,
/// `equipements`, `prets` (voir firestore.rules).
class FirestoreRepository implements AppRepository {
  FirestoreRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<Seance>>? _watchSeancesStream;
  Stream<List<Seance>>? _watchActiveSeancesStream;
  final Map<String, Stream<List<Presence>>> _watchPresencesForSeanceStreams = {};
  final Map<String, Stream<List<Presence>>> _watchPresencesForStudentStreams = {};
  Stream<List<Presence>>? _watchAllPresencesStream;
  Stream<List<Equipement>>? _watchEquipementsStream;
  Stream<List<Pret>>? _watchPretsStream;
  final Map<String, Stream<List<Pret>>> _watchPretsForStudentStreams = {};
  Stream<List<AppUser>>? _watchStudentsStream;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _seances =>
      _db.collection('seances');
  CollectionReference<Map<String, dynamic>> get _presences =>
      _db.collection('presences');
  CollectionReference<Map<String, dynamic>> get _equipements =>
      _db.collection('equipements');
  CollectionReference<Map<String, dynamic>> get _prets =>
      _db.collection('prets');

  Stream<List<T>> _watch<T>(
    Query<Map<String, dynamic>> query,
    T Function(String id, Map<String, dynamic> data) fromMap,
    int Function(T a, T b) compare,
  ) {
    return query.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => fromMap(doc.id, doc.data()))
          .toList()
        ..sort(compare);
      return list;
    });
  }

  static int _byCreatedDesc<T>(
    DateTime Function(T item) dateOf,
    T a,
    T b,
  ) {
    return dateOf(b).compareTo(dateOf(a));
  }

  @override
  Stream<List<Seance>> watchSeances() {
    return _watchSeancesStream ??= _watch(
      _seances,
      Seance.fromMap,
      (a, b) => _byCreatedDesc((s) => s.createdAt, a, b),
    ).asBroadcastStream();
  }

  @override
  Stream<List<Seance>> watchActiveSeances() {
    return _watchActiveSeancesStream ??= _watch(
      _seances.where('active', isEqualTo: true),
      Seance.fromMap,
      (a, b) => _byCreatedDesc((s) => s.createdAt, a, b),
    ).asBroadcastStream();
  }

  @override
  Future<Seance> createSeance({
    required String matiere,
    required AppUser teacher,
  }) async {
    final ref = _seances.doc();
    final seance = Seance(
      id: ref.id,
      matiere: matiere.trim(),
      teacherId: teacher.id,
      teacherName: teacher.nom,
      createdAt: DateTime.now(),
      active: true,
      currentSlot: QrService.slotFor(DateTime.now()),
    );
    await ref.set(seance.toMap());
    return seance;
  }

  @override
  Future<void> updateSeanceSlot(String seanceId, int slot) async {
    await _seances.doc(seanceId).update({'currentSlot': slot});
  }

  @override
  Future<void> closeSeance(String seanceId) async {
    await _seances.doc(seanceId).update({
      'active': false,
      'closedAt': Timestamp.now(),
    });
  }

  @override
  Stream<List<Presence>> watchPresencesForSeance(String seanceId) {
    return _watchPresencesForSeanceStreams.putIfAbsent(
      seanceId,
      () => _watch(
        _presences.where('seanceId', isEqualTo: seanceId),
        Presence.fromMap,
        (a, b) => a.createdAt.compareTo(b.createdAt),
      ).asBroadcastStream(),
    );
  }

  @override
  Stream<List<Presence>> watchPresencesForStudent(String studentId) {
    return _watchPresencesForStudentStreams.putIfAbsent(
      studentId,
      () => _watch(
        _presences.where('studentId', isEqualTo: studentId),
        Presence.fromMap,
        (a, b) => _byCreatedDesc((p) => p.createdAt, a, b),
      ).asBroadcastStream(),
    );
  }

  @override
  Stream<List<Presence>> watchAllPresences() {
    return _watchAllPresencesStream ??= _watch(
      _presences,
      Presence.fromMap,
      (a, b) => _byCreatedDesc((p) => p.createdAt, a, b),
    ).asBroadcastStream();
  }

  @override
  Future<void> markPresent({
    required Seance seance,
    required AppUser student,
    required GeoPosition position,
    required int slot,
  }) async {
    final ref = _presences.doc('${seance.id}_${student.id}');
    final existing = await ref.get();
    if (existing.exists) {
      throw const DuplicatePresenceException(
        'Vous avez déjà pointé pour cette séance.',
      );
    }
    final presence = Presence(
      id: ref.id,
      seanceId: seance.id,
      matiere: seance.matiere,
      studentId: student.id,
      studentName: student.nom,
      matricule: student.matricule,
      createdAt: DateTime.now(),
      latitude: position.latitude,
      longitude: position.longitude,
      slot: slot,
    );
    await ref.set(presence.toMap());
  }

  @override
  Future<void> addJustificatif({
    required String presenceId,
    required String justificatif,
  }) async {
    await _presences.doc(presenceId).update({
      'justificatif': justificatif.trim(),
    });
  }

  @override
  Stream<List<Equipement>> watchEquipements() {
    return _watchEquipementsStream ??= _watch(
      _equipements,
      Equipement.fromMap,
      (a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()),
    ).asBroadcastStream();
  }

  @override
  Future<Equipement> addEquipement({
    required String nom,
    required String description,
  }) async {
    final ref = _equipements.doc();
    final equipement = Equipement(
      id: ref.id,
      nom: nom.trim(),
      description: description.trim(),
      code: 'EQ-${ref.id.substring(0, 6).toUpperCase()}',
      statut: EquipementStatut.disponible,
      createdAt: DateTime.now(),
    );
    await ref.set(equipement.toMap());
    return equipement;
  }

  @override
  Future<void> setEquipementPanne(String equipementId, bool enPanne) async {
    // Filtrage côté client : évite un index composite equipementId+dateRetour.
    final loans = await _prets
        .where('equipementId', isEqualTo: equipementId)
        .get();
    final hasOpenLoan =
        loans.docs.any((doc) => doc.data()['dateRetour'] == null);
    final statut = enPanne
        ? EquipementStatut.enPanne
        : (hasOpenLoan
            ? EquipementStatut.prete
            : EquipementStatut.disponible);
    await _equipements.doc(equipementId).update({'statut': statut.name});
  }

  @override
  Stream<List<Pret>> watchPrets() {
    return _watchPretsStream ??= _watch(
      _prets,
      Pret.fromMap,
      (a, b) => _byCreatedDesc((p) => p.dateSortie, a, b),
    ).asBroadcastStream();
  }

  @override
  Stream<List<Pret>> watchPretsForStudent(String studentId) {
    return _watchPretsForStudentStreams.putIfAbsent(
      studentId,
      () => _watch(
        _prets.where('studentId', isEqualTo: studentId),
        Pret.fromMap,
        (a, b) => _byCreatedDesc((p) => p.dateSortie, a, b),
      ).asBroadcastStream(),
    );
  }

  @override
  Future<void> createPret({
    required Equipement equipement,
    required AppUser student,
    required DateTime retourPrevu,
  }) async {
    final batch = _db.batch();
    final pretRef = _prets.doc();
    batch.set(
      pretRef,
      Pret(
        id: pretRef.id,
        equipementId: equipement.id,
        equipementNom: equipement.nom,
        studentId: student.id,
        studentName: student.nom,
        matricule: student.matricule,
        dateSortie: DateTime.now(),
        dateRetourPrevue: retourPrevu,
      ).toMap(),
    );
    batch.update(
      _equipements.doc(equipement.id),
      {'statut': EquipementStatut.prete.name},
    );
    await batch.commit();
  }

  @override
  Future<void> returnPret(Pret pret) async {
    final equipement = await _equipements.doc(pret.equipementId).get();
    final enPanne = EquipementStatut.fromName(
          equipement.data()?['statut'] as String?,
        ) ==
        EquipementStatut.enPanne;
    final batch = _db.batch();
    batch.update(
      _prets.doc(pret.id),
      {'dateRetour': Timestamp.now()},
    );
    if (!enPanne) {
      batch.update(
        _equipements.doc(pret.equipementId),
        {'statut': EquipementStatut.disponible.name},
      );
    }
    await batch.commit();
  }

  @override
  Stream<List<AppUser>> watchStudents() {
    return _watchStudentsStream ??= _watch(
      _users.where('role', isEqualTo: UserRole.student.name),
      AppUser.fromMap,
      (a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()),
    ).asBroadcastStream();
  }
}
