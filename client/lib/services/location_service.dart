import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';

class LocationService {
  StreamSubscription<Position>? _subscription;

  Future<bool> checkAndRequestPermission() async {
    try {
      if (!kIsWeb) {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          await Geolocator.openLocationSettings();
          return false;
        }
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return false;
      }
      return permission != LocationPermission.deniedForever;
    } catch (_) {
      return true;
    }
  }

  Future<Position?> getCurrentLocation() async {
    try {
      final granted = await checkAndRequestPermission();
      if (granted) {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return last;

        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 4),
          ),
        );
        if (pos != null) return pos;
      }
    } catch (_) {}

    // Fallback tự động lấy vị trí chính xác theo IP (dành cho Web & PC không có chip GPS)
    return await getIpLocation();
  }

  Future<Position?> getIpLocation() async {
    // 1. Dò IP trực tiếp qua ipwho.is (HTTPS, độ chính xác cao)
    try {
      final res = await http.get(Uri.parse('https://ipwho.is/')).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['success'] == true) {
          final lat = (json['latitude'] as num).toDouble();
          final lng = (json['longitude'] as num).toDouble();
          return _buildPosition(lat, lng);
        }
      }
    } catch (_) {}

    // 2. Dự phòng qua Cloudflare Edge của JiroMap
    try {
      final res = await http.get(Uri.parse('https://jiromap.coongviec.workers.dev/api/geo')).timeout(const Duration(seconds: 3));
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
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: AppConstants.gpsDistanceFilterMeters,
    );

    _subscription = Geolocator.getPositionStream(locationSettings: locationSettings)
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
