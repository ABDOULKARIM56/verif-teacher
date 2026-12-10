import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/models.dart';
import '../services/auth_service.dart';

/// Authentification Firebase + document de rôle dans `users/{uid}`.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final Map<String, AppUser> _cache = {};

  @override
  Stream<AppUser?> get authState => _auth.authStateChanges().asyncMap(_toAppUser);

  @override
  AppUser? get currentUser {
    final user = _auth.currentUser;
    return user == null ? null : _cache[user.uid];
  }

  Future<AppUser?> _toAppUser(User? user) async {
    if (user == null) return null;
    final cached = _cache[user.uid];
    if (cached != null) return cached;
    try {
      final doc = await _db.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final appUser = AppUser.fromMap(user.uid, doc.data()!);
        _cache[user.uid] = appUser;
        return appUser;
      }
    } catch (_) {
      // Mode hors ligne : on garde les informations minimales de la session.
    }
    return AppUser(
      id: user.uid,
      nom: user.displayName ?? user.email ?? 'Utilisateur',
      matricule: '',
      email: user.email ?? '',
      role: UserRole.student,
    );
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Connexion impossible. Réessayez.');
      }
      final doc = await _db.collection('users').doc(user.uid).get();
      if (!doc.exists) {
        throw const AuthException(
          'Profil introuvable. Contactez l\'administrateur.',
        );
      }
      final appUser = AppUser.fromMap(user.uid, doc.data()!);
      _cache[user.uid] = appUser;
      return appUser;
    } on FirebaseAuthException catch (error) {
      throw AuthException(_messageFor(error));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Connexion impossible. Vérifiez votre réseau puis réessayez.',
      );
    }
  }

  @override
  Future<AppUser> register({
    required String nom,
    required String matricule,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Création du compte impossible. Réessayez.');
      }
      await user.updateDisplayName(nom.trim());
      final appUser = AppUser(
        id: user.uid,
        nom: nom.trim(),
        matricule: matricule.trim(),
        email: email.trim().toLowerCase(),
        role: role,
      );
      await _db.collection('users').doc(user.uid).set(appUser.toMap());
      _cache[user.uid] = appUser;
      return appUser;
    } on FirebaseAuthException catch (error) {
      throw AuthException(_messageFor(error));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Création du compte impossible. Vérifiez votre réseau puis réessayez.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    _cache.clear();
    await _auth.signOut();
  }

  String _messageFor(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Adresse email invalide.';
      case 'user-disabled':
        return 'Ce compte a été désactivé.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email ou mot de passe incorrect.';
      case 'email-already-in-use':
        return 'Un compte existe déjà avec cet email.';
      case 'weak-password':
        return 'Le mot de passe doit contenir au moins 6 caractères.';
      case 'network-request-failed':
        return 'Pas de connexion réseau. Réessayez plus tard.';
      case 'too-many-requests':
        return 'Trop de tentatives. Patientez quelques minutes.';
      default:
        return error.message ?? 'Erreur d\'authentification.';
    }
  }
}
