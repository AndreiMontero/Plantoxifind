import 'dart:async';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class AppLocation {
  final String label;
  final double latitude;
  final double longitude;
  final bool isOutsideNcr;

  const AppLocation({
    required this.label,
    required this.latitude,
    required this.longitude,
    required this.isOutsideNcr,
  });
}

class LocationException implements Exception {
  final String message;
  const LocationException(this.message);

  @override
  String toString() => message;
}

class LocationService {
  static const _timeout = Duration(seconds: 10);

  Future<AppLocation> getCurrentLocation() async {
    final servicesEnabled = await Geolocator.isLocationServiceEnabled();
    if (!servicesEnabled) {
      throw const LocationException(
        'Turn on location services to use your current location.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationException(
        'Location permission was denied. You can still post without GPS.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'Location permission is blocked. Enable it in settings to use GPS.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: _timeout,
        ),
      ).timeout(_timeout);

      final label = await _labelFor(position);
      final isOutsideNcr = !_isNcrLocation(label, position);

      return AppLocation(
        label: label,
        latitude: position.latitude,
        longitude: position.longitude,
        isOutsideNcr: isOutsideNcr,
      );
    } on TimeoutException {
      throw const LocationException(
        'Location lookup timed out. Try again or post without GPS.',
      );
    }
  }

  Future<String> _labelFor(Position position) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      ).timeout(_timeout);

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final parts = <String?>[
          place.locality,
          place.subAdministrativeArea,
          place.administrativeArea,
        ]
            .whereType<String>()
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty)
            .toSet()
            .toList();

        if (parts.isNotEmpty) {
          return parts.take(2).join(', ');
        }
      }
    } catch (_) {
      // Coordinates are still useful even if reverse geocoding fails.
    }

    return '${position.latitude.toStringAsFixed(5)}, '
        '${position.longitude.toStringAsFixed(5)}';
  }

  bool _isNcrLocation(String label, Position position) {
    final normalized = label.toLowerCase();
    if (normalized.contains('metro manila') ||
        normalized.contains('national capital region')) {
      return true;
    }

    const ncrCities = {
      'caloocan',
      'las pinas',
      'las piñas',
      'makati',
      'malabon',
      'mandaluyong',
      'manila',
      'marikina',
      'muntinlupa',
      'navotas',
      'paranaque',
      'parañaque',
      'pasay',
      'pasig',
      'pateros',
      'quezon city',
      'san juan',
      'taguig',
      'valenzuela',
    };

    if (ncrCities.any(normalized.contains)) {
      return true;
    }

    return position.latitude >= 14.35 &&
        position.latitude <= 14.85 &&
        position.longitude >= 120.90 &&
        position.longitude <= 121.15;
  }
}
