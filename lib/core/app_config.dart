import '../models/models.dart';

/// Configuration centrale : position de l'école, rayon de pointage et durée
/// de validité du QR code.
///
/// Les coordonnées sont celles d'un point de l'EMIG à Bamako (fictif pour le
/// projet). À ajuster avant la démonstration.
class AppConfig {
  const AppConfig._();

  static const String schoolName = "École des Mines, de l'Industrie et de la Géologie";

  static const double schoolLatitude = 12.6392;
  static const double schoolLongitude = -8.0029;

  /// Rayon autorisé autour de l'école (en mètres).
  static const double allowedRadiusMeters = 150;

  /// Le QR code change toutes les 30 secondes.
  static const Duration qrSlotDuration = Duration(seconds: 30);

  /// Tolérance accordée à un étudiant qui scanne juste au moment du changement.
  /// L'enseignant pousse le nouveau créneau au moment du changement, donc le code précédent reste accepté.
  static const int qrGraceSlots = 1;

  /// Intervalle de rafraîchissement de l'écran enseignant.
  static const Duration qrRefreshInterval = Duration(seconds: 2);
}

class DemoAccount {
  const DemoAccount({
    required this.email,
    required this.password,
    required this.nom,
    required this.matricule,
    required this.role,
  });

  final String email;
  final String password;
  final String nom;
  final String matricule;
  final UserRole role;

  String get label => '${role.label} — $email';
}

/// Comptes de démonstration utilisés quand Firebase n'est pas configuré.
const demoPassword = '123456';

const demoAccounts = <DemoAccount>[
  DemoAccount(
    email: 'enseignant@emig.ml',
    password: demoPassword,
    nom: 'M. Oumarou Saley',
    matricule: 'ENS-001',
    role: UserRole.teacher,
  ),
  DemoAccount(
    email: 'etudiant@emig.ml',
    password: demoPassword,
    nom: 'Djibo Hamani AbdoulKarim',
    matricule: '10M2026',
    role: UserRole.student,
  ),
  DemoAccount(
    email: 'technicien@emig.ml',
    password: demoPassword,
    nom: 'Elhadji Issa Samaila Chaibou',
    matricule: 'TECH-001',
    role: UserRole.technician,
  ),
];
