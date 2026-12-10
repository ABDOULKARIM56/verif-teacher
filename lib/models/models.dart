import 'package:cloud_firestore/cloud_firestore.dart';

/// Rôles disponibles dans l'application.
enum UserRole {
  teacher,
  student,
  technician;

  static UserRole fromName(String? value) {
    return UserRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => UserRole.student,
    );
  }

  String get label {
    switch (this) {
      case UserRole.teacher:
        return 'Enseignant';
      case UserRole.student:
        return 'Étudiant';
      case UserRole.technician:
        return 'Technicien';
    }
  }
}

/// Utilisateur stocké dans `users/{uid}`.
class AppUser {
  const AppUser({
    required this.id,
    required this.nom,
    required this.matricule,
    required this.email,
    required this.role,
  });

  final String id;
  final String nom;
  final String matricule;
  final String email;
  final UserRole role;

  bool get isTeacher => role == UserRole.teacher;
  bool get isStudent => role == UserRole.student;
  bool get isTechnician => role == UserRole.technician;

  factory AppUser.fromMap(String id, Map<String, dynamic> map) {
    return AppUser(
      id: id,
      nom: (map['nom'] as String?)?.trim() ?? 'Utilisateur',
      matricule: (map['matricule'] as String?)?.trim() ?? '',
      email: (map['email'] as String?)?.trim() ?? '',
      role: UserRole.fromName(map['role'] as String?),
    );
  }

  Map<String, dynamic> toMap() => {
        'nom': nom,
        'matricule': matricule,
        'email': email,
        'role': role.name,
      };
}

/// Séance de cours ouverte par un enseignant.
///
/// `currentSlot` est mis à jour par l'enseignant toutes les 30 secondes :
/// un QR code dont le slot ne correspond plus est refusé.
class Seance {
  const Seance({
    required this.id,
    required this.matiere,
    required this.teacherId,
    required this.teacherName,
    required this.createdAt,
    required this.active,
    required this.currentSlot,
    this.closedAt,
  });

  final String id;
  final String matiere;
  final String teacherId;
  final String teacherName;
  final DateTime createdAt;
  final bool active;
  final int currentSlot;
  final DateTime? closedAt;

  Seance copyWith({bool? active, int? currentSlot, DateTime? closedAt}) {
    return Seance(
      id: id,
      matiere: matiere,
      teacherId: teacherId,
      teacherName: teacherName,
      createdAt: createdAt,
      active: active ?? this.active,
      currentSlot: currentSlot ?? this.currentSlot,
      closedAt: closedAt ?? this.closedAt,
    );
  }

  factory Seance.fromMap(String id, Map<String, dynamic> map) {
    return Seance(
      id: id,
      matiere: (map['matiere'] as String?) ?? 'Matière',
      teacherId: (map['teacherId'] as String?) ?? '',
      teacherName: (map['teacherName'] as String?) ?? '',
      createdAt: _toDate(map['createdAt']) ?? DateTime.now(),
      active: (map['active'] as bool?) ?? false,
      currentSlot: (map['currentSlot'] as num?)?.toInt() ?? 0,
      closedAt: _toDate(map['closedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'matiere': matiere,
        'teacherId': teacherId,
        'teacherName': teacherName,
        'createdAt': Timestamp.fromDate(createdAt),
        'active': active,
        'currentSlot': currentSlot,
        if (closedAt != null) 'closedAt': Timestamp.fromDate(closedAt!),
      };
}

/// Pointage d'un étudiant à une séance.
class Presence {
  const Presence({
    required this.id,
    required this.seanceId,
    required this.matiere,
    required this.studentId,
    required this.studentName,
    required this.matricule,
    required this.createdAt,
    required this.latitude,
    required this.longitude,
    required this.slot,
    this.justificatif,
  });

  final String id;
  final String seanceId;
  final String matiere;
  final String studentId;
  final String studentName;
  final String matricule;
  final DateTime createdAt;
  final double latitude;
  final double longitude;
  final int slot;
  final String? justificatif;

  Presence copyWith({String? justificatif}) {
    return Presence(
      id: id,
      seanceId: seanceId,
      matiere: matiere,
      studentId: studentId,
      studentName: studentName,
      matricule: matricule,
      createdAt: createdAt,
      latitude: latitude,
      longitude: longitude,
      slot: slot,
      justificatif: justificatif ?? this.justificatif,
    );
  }

  factory Presence.fromMap(String id, Map<String, dynamic> map) {
    return Presence(
      id: id,
      seanceId: (map['seanceId'] as String?) ?? '',
      matiere: (map['matiere'] as String?) ?? '',
      studentId: (map['studentId'] as String?) ?? '',
      studentName: (map['studentName'] as String?) ?? '',
      matricule: (map['matricule'] as String?) ?? '',
      createdAt: _toDate(map['createdAt']) ?? DateTime.now(),
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      slot: (map['slot'] as num?)?.toInt() ?? 0,
      justificatif: map['justificatif'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'seanceId': seanceId,
        'matiere': matiere,
        'studentId': studentId,
        'studentName': studentName,
        'matricule': matricule,
        'createdAt': Timestamp.fromDate(createdAt),
        'latitude': latitude,
        'longitude': longitude,
        'slot': slot,
        if (justificatif != null) 'justificatif': justificatif,
      };
}

enum EquipementStatut {
  disponible,
  prete,
  enPanne;

  static EquipementStatut fromName(String? value) {
    return EquipementStatut.values.firstWhere(
      (statut) => statut.name == value,
      orElse: () => EquipementStatut.disponible,
    );
  }

  String get label {
    switch (this) {
      case EquipementStatut.disponible:
        return 'Disponible';
      case EquipementStatut.prete:
        return 'Prêté';
      case EquipementStatut.enPanne:
        return 'En panne';
    }
  }
}

/// Matériel de laboratoire identifié par un QR code.
class Equipement {
  const Equipement({
    required this.id,
    required this.nom,
    required this.description,
    required this.code,
    required this.statut,
    required this.createdAt,
  });

  final String id;
  final String nom;
  final String description;
  final String code;
  final EquipementStatut statut;
  final DateTime createdAt;

  Equipement copyWith({EquipementStatut? statut}) {
    return Equipement(
      id: id,
      nom: nom,
      description: description,
      code: code,
      statut: statut ?? this.statut,
      createdAt: createdAt,
    );
  }

  factory Equipement.fromMap(String id, Map<String, dynamic> map) {
    return Equipement(
      id: id,
      nom: (map['nom'] as String?) ?? 'Équipement',
      description: (map['description'] as String?) ?? '',
      code: (map['code'] as String?) ?? id,
      statut: EquipementStatut.fromName(map['statut'] as String?),
      createdAt: _toDate(map['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'nom': nom,
        'description': description,
        'code': code,
        'statut': statut.name,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}

/// Prêt d'un équipement à un étudiant.
class Pret {
  const Pret({
    required this.id,
    required this.equipementId,
    required this.equipementNom,
    required this.studentId,
    required this.studentName,
    required this.matricule,
    required this.dateSortie,
    required this.dateRetourPrevue,
    this.dateRetour,
  });

  final String id;
  final String equipementId;
  final String equipementNom;
  final String studentId;
  final String studentName;
  final String matricule;
  final DateTime dateSortie;
  final DateTime dateRetourPrevue;
  final DateTime? dateRetour;

  bool get rendu => dateRetour != null;

  bool isOverdue(DateTime now) => !rendu && now.isAfter(dateRetourPrevue);

  bool isLateReturn() =>
      rendu && dateRetour!.isAfter(dateRetourPrevue);

  factory Pret.fromMap(String id, Map<String, dynamic> map) {
    return Pret(
      id: id,
      equipementId: (map['equipementId'] as String?) ?? '',
      equipementNom: (map['equipementNom'] as String?) ?? '',
      studentId: (map['studentId'] as String?) ?? '',
      studentName: (map['studentName'] as String?) ?? '',
      matricule: (map['matricule'] as String?) ?? '',
      dateSortie: _toDate(map['dateSortie']) ?? DateTime.now(),
      dateRetourPrevue: _toDate(map['dateRetourPrevue']) ?? DateTime.now(),
      dateRetour: _toDate(map['dateRetour']),
    );
  }

  Map<String, dynamic> toMap() => {
        'equipementId': equipementId,
        'equipementNom': equipementNom,
        'studentId': studentId,
        'studentName': studentName,
        'matricule': matricule,
        'dateSortie': Timestamp.fromDate(dateSortie),
        'dateRetourPrevue': Timestamp.fromDate(dateRetourPrevue),
        if (dateRetour != null) 'dateRetour': Timestamp.fromDate(dateRetour!),
      };
}

DateTime? _toDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
