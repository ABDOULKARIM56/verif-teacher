import 'services/auth_service.dart';
import 'services/location_service.dart';
import 'services/repository.dart';

/// Regroupe les services utilisés par les écrans (injection simple, sans
/// dépendance à un package de state management).
class AppServices {
  const AppServices({
    required this.auth,
    required this.repository,
    required this.location,
    required this.demoMode,
  });

  final AuthService auth;
  final AppRepository repository;
  final LocationService location;
  final bool demoMode;
}
