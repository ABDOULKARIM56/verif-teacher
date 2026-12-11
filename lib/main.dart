import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app_services.dart';
import 'data/demo_repository.dart';
import 'data/firebase_auth_service.dart';
import 'data/firestore_repository.dart';
import 'models/models.dart';
import 'screen/login_page.dart';
import 'screen/role_home.dart';
import 'services/auth_service.dart';
import 'services/location_service.dart';
import 'services/repository.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await _buildServices();
  if (services.demoMode) {
    try {
      await services.auth.signIn(
        email: 'technicien@emig.ml',
        password: '123456',
      );
    } catch (_) {}
  }
  runApp(EmigApp(services: services));
}

/// Tente d'initialiser Firebase ; bascule en mode démonstration locale si le
/// projet Firebase n'est pas configuré sur la plateforme courante.
Future<AppServices> _buildServices() async {
  AppRepository repository;
  AuthService auth;
  var demoMode = true;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 15));
    // await Firebase.initializeApp().timeout(const Duration(seconds: 15));
    repository = FirestoreRepository();
    auth = FirebaseAuthService();
    demoMode = false;
  } catch (error, stackTrace) {
    // ignore: avoid_print
    print('Firebase init failed, falling back to demo mode: $error\n$stackTrace');
    final demoRepository = DemoRepository();
    repository = demoRepository;
    auth = DemoAuthService(repository: demoRepository);
  }
  return AppServices(
    auth: auth,
    repository: repository,
    location: const LocationService(),
    demoMode: demoMode,
  );
}

class EmigApp extends StatelessWidget {
  const EmigApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Présences & matériel — EMIG',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B6803),
          primary: const Color(0xFF0B6803),
          secondary: const Color(0xFFF18621),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7F4),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0B6803),
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          elevation: 1,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      home: AuthGate(services: services),
    );
  }
}

/// Affiche l'écran de connexion ou l'espace du rôle connecté.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: services.auth.authState,
      initialData: services.auth.currentUser,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) {
          return const _SplashPage();
        }
        final user = snapshot.data;
        if (user == null) {
          return LoginPage(services: services);
        }
        return RoleHome(services: services, user: user);
      },
    );
  }
}

class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.qr_code_2, size: 72, color: Color(0xFF0B6803)),
            SizedBox(height: 16),
            Text('Présences & matériel'),
            SizedBox(height: 24),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
