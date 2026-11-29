import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';

class LocationService {
  StreamSubscription<Position>? _subscription;

  Future<LocationPermission> permissionStatus() async {
    try {
      return await Geolocator.checkPermission();
    } catch (_) {
      return LocationPermission.denied;
    }
  }

  Future<bool> serviceEnabled() async {
    if (kIsWeb) return true;
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<bool> openPermissionSettings() => Geolocator.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  Future<bool> hasPermission() async {
    try {
      final permission = await permissionStatus();
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissionOnce() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      final granted = permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
      if (!granted || kIsWeb) return granted;

      // Ask for app permission first. Only then check the device-level GPS
      // switch so a disabled GPS does not suppress the OS permission dialog.
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<Position?> getCurrentLocation() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null &&
          DateTime.now().difference(last.timestamp).abs() <=
              const Duration(minutes: 2)) {
        return last;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 3),
        ),
      );
      return pos;
    } catch (_) {}

    // IP geolocation is only an approximate web/desktop fallback, never mobile GPS.
    if (!kIsWeb) return null;
    return await getIpLocation();
  }

  Future<Position?> getIpLocation() async {
    // 1. Dò IP trực tiếp qua ipwho.is (HTTPS, độ chính xác cao)
    try {
      final res = await http
          .get(Uri.parse('https://ipwho.is/'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['success'] == true) {
          final lat = (json['latitude'] as num).toDouble();
          final lng = (json['longitude'] as num).toDouble();
          return _buildPosition(lat, lng);
        }
      }
    } catch (_) {}

    // 2. Dự phòng qua Cloudflare Edge của Jiro Map
    try {
      final res = await http
          .get(Uri.parse('https://jiromap.coongviec.workers.dev/api/geo'))
          .timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final lat = (json['latitude'] as num).toDouble();
        final lng = (json['longitude'] as num).toDouble();
        return _buildPosition(lat, lng);
      }
    } catch (_) {}

    return null;
  }

  Position _buildPosition(double lat, double lng) {
    return Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime.now(),
      accuracy: 25.0,
      altitude: 0.0,
      altitudeAccuracy: 0.0,
      heading: 0.0,
      headingAccuracy: 0.0,
      speed: 0.0,
      speedAccuracy: 0.0,
    );
  }

  void startTracking({
    required Function(double speedKmh, Position pos) onUpdate,
  }) {
    _subscription?.cancel();

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: AppConstants.gpsDistanceFilterMeters,
    );

    _subscription =
        Geolocator.getPositionStream(locationSettings: locationSettings)
            .listen((Position position) {
      final speedKmh = Formatters.toKmh(position.speed);
      onUpdate(speedKmh, position);
    });
  }

  void stopTracking() {
    _subscription?.cancel();
    _subscription = null;
  }
}
