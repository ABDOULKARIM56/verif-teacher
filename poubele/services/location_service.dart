import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import '../core/app_config.dart';

class GeoPosition {
  const GeoPosition(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

class LocationException implements Exception {
  const LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Distance en mètres entre deux coordonnées (formule de Haversine).
///
/// Fonction pure, testée unitairement.
double distanceInMeters({
  required double lat1,
  required double lon1,
  required double lat2,
  required double lon2,
}) {
  const earthRadius = 6371000.0;
  final dLat = _toRadians(lat2 - lat1);
  final dLon = _toRadians(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRadians(lat1)) *
          math.cos(_toRadians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _toRadians(double degrees) => degrees * math.pi / 180;

class LocationCheck {
  const LocationCheck({
    required this.position,
    required this.distanceMeters,
    required this.inside,
  });

  final GeoPosition position;
  final double distanceMeters;
  final bool inside;
}

/// Service GPS réel. Les tests utilisent [distanceInMeters] et le dépôt local,
/// ce qui évite de dépendre d'un appareil physique.
class LocationService {
  const LocationService();

  Future<LocationCheck> checkSchoolArea() async {
    final position = await currentPosition();
    final distance = distanceInMeters(
      lat1: position.latitude,
      lon1: position.longitude,
      lat2: AppConfig.schoolLatitude,
      lon2: AppConfig.schoolLongitude,
    );
    return LocationCheck(
      position: position,
      distanceMeters: distance,
      inside: distance <= AppConfig.allowedRadiusMeters,
    );
  }

  Future<GeoPosition> currentPosition() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const LocationException(
        'Activez la localisation de votre appareil pour pointer.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'Autorisation de localisation refusée. Elle est nécessaire pour '
        'vérifier votre présence sur le campus.',
      );
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoPosition(position.latitude, position.longitude);
    } on LocationServiceDisabledException {
      throw const LocationException('La localisation est désactivée.');
    } catch (_) {
      throw const LocationException(
        'Position GPS indisponible. Vérifiez votre signal et réessayez.',
      );
    }
  }
}
