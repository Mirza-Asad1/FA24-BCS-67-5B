import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;

import '../../core/errors/app_failure.dart';

/// Where the device is right now. The names are empty when they are unknown.
typedef CurrentPlace = ({
  double latitude,
  double longitude,
  String city,
  String area,
  String address,
});

final locationServiceProvider = Provider<LocationService>(
  (ref) => const DeviceLocationService(),
);

abstract interface class LocationService {
  /// Asks for permission when needed. The position is read once, only when the
  /// user taps the button, and is not followed afterwards.
  Future<ActionResult<CurrentPlace>> currentPlace();
}

class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  @override
  Future<ActionResult<CurrentPlace>> currentPlace() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _failed('Turn on Location on your phone, then try again.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return _failed(
          'Allow Location for FixMate in your phone settings, then try again.',
        );
      }
      if (permission == LocationPermission.denied) {
        return _failed('Allow location access to use this, or type the address.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
      final place = await _placemark(position);
      return ActionResult.ok((
        latitude: position.latitude,
        longitude: position.longitude,
        city: cityOf(place),
        area: areaOf(place),
        address: addressOf(place),
      ));
    } on TimeoutException {
      return _failed('Your location was not found. Go near a window and retry.');
    } catch (err) {
      debugPrint('Location failed: ${err.runtimeType}');
      return _failed('Your location could not be read. Type the address.');
    }
  }

  /// Android's own address lookup. It does not exist in browsers.
  static Future<Placemark?> _placemark(Position position) async {
    if (kIsWeb) return null;
    try {
      final places = await Geocoding(locale: const Locale('en'))
          .placemarkFromCoordinates(position.latitude, position.longitude)
          .timeout(const Duration(seconds: 10));
      return places.firstOrNull;
    } catch (err) {
      debugPrint('Address lookup failed: ${err.runtimeType}');
      return null;
    }
  }

  static ActionResult<CurrentPlace> _failed(String message) =>
      ActionResult.err(FailureCode.unconfiguredIntegration, message);
}

String _first(List<String?> options) => options
    .map((s) => s?.trim() ?? '')
    .firstWhere((s) => s.isNotEmpty, orElse: () => '');

@visibleForTesting
String cityOf(Placemark? p) =>
    _first([p?.locality, p?.subAdministrativeArea, p?.administrativeArea]);

@visibleForTesting
String areaOf(Placemark? p) =>
    _first([p?.subLocality, p?.thoroughfare, p?.locality]);

/// Street, area and city, without map codes such as `F8XM+2Q`.
@visibleForTesting
String addressOf(Placemark? p) {
  final parts = <String>[];
  for (final part in [p?.street, p?.thoroughfare, p?.subLocality, p?.locality]) {
    final text = (part ?? '').trim();
    if (text.isEmpty || RegExp(r'^[A-Z0-9]{4,8}\+[A-Z0-9]{2,}').hasMatch(text)) {
      continue;
    }
    if (!parts.any((p) => p.contains(text))) parts.add(text);
  }
  return parts.join(', ');
}
