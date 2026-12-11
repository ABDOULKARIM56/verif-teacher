import 'dart:async';

import '../core/app_config.dart';
import '../data/demo_repository.dart';
import '../models/models.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class AuthService {
  Stream<AppUser?> get authState;
  AppUser? get currentUser;
  Future<AppUser> signIn({required String email, required String password});
  Future<AppUser> register({
    required String nom,
    required String matricule,
    required String email,
    required String password,
    required UserRole role,
  });
  Future<void> signOut();
}

/// Authentification locale de démonstration (sans Firebase).
///
/// Les comptes par défaut sont décrits dans [demoAccounts]. Les inscriptions
/// sont conservées en mémoire jusqu'au redémarrage.
class DemoAuthService implements AuthService {
  DemoAuthService({required this.repository}) {
    for (final account in demoAccounts) {
      final id = switch (account.role) {
        UserRole.teacher => 'demo-teacher',
        UserRole.student => 'demo-student',
        UserRole.technician => 'demo-technician',
      };
      _accounts[account.email] = _DemoCredential(
        password: account.password,
        user: AppUser(
          id: id,
          nom: account.nom,
          matricule: account.matricule,
          email: account.email,
          role: account.role,
        ),
      );
    }
  }

  final DemoRepository repository;
  final Map<String, _DemoCredential> _accounts = {};
  final StreamController<AppUser?> _controller =
      StreamController<AppUser?>.broadcast();

  AppUser? _current;

  late final Stream<AppUser?> _authState = _buildAuthState();

  Stream<AppUser?> _buildAuthState() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  Stream<AppUser?> get authState => _authState;

  @override
  AppUser? get currentUser => _current;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final account = _accounts[normalized];
    if (account == null || account.password != password) {
      throw const AuthException(
        'Email ou mot de passe incorrect. Utilisez un compte de démonstration '
        'ou créez un compte.',
      );
    }
    _current = account.user;
    _controller.add(_current);
    return account.user;
  }

  @override
  Future<AppUser> register({
    required String nom,
    required String matricule,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (nom.trim().isEmpty || matricule.trim().isEmpty) {
      throw const AuthException('Le nom et le matricule sont obligatoires.');
    }
    if (password.length < 6) {
      throw const AuthException('Le mot de passe doit contenir 6 caractères.');
    }
    if (_accounts.containsKey(normalized)) {
      throw const AuthException('Un compte existe déjà avec cet email.');
    }
    final user = AppUser(
      id: 'demo-${DateTime.now().microsecondsSinceEpoch}',
      nom: nom.trim(),
      matricule: matricule.trim(),
      email: normalized,
      role: role,
    );
    _accounts[normalized] = _DemoCredential(password: password, user: user);
    if (role == UserRole.student) {
      repository.addStudent(user);
    }
    _current = user;
    _controller.add(_current);
    return user;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }
}

class _DemoCredential {
  const _DemoCredential({required this.password, required this.user});

  final String password;
  final AppUser user;
}
