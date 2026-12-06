import 'dart:async';
import 'dart:convert';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart' as ph;
import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';
import '../models/telemetry_data.dart';

class LocationService {
  static const Duration stationaryEcoThreshold = Duration(minutes: 8);
  static const double stationaryRadiusMeters = 25.0;

  StreamSubscription<Position>? _subscription;
  final Battery _battery = Battery();
  final ValueNotifier<bool> ecoMode = ValueNotifier<bool>(false);

  Position? _anchorPosition;
  DateTime? _anchorAt;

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

  Future<bool> isAlwaysGranted() async {
    try {
      return await permissionStatus() == LocationPermission.always;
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

  Future<bool> requestAlwaysPermission() async {
    if (kIsWeb) return false;
    try {
      final hasWhenInUse = await hasPermission();
      if (!hasWhenInUse) {
        final granted = await requestPermissionOnce();
        if (!granted) return false;
      }
      final status = await ph.Permission.locationAlways.request();
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<int> readBatteryLevel() async {
    try {
      final level = await _battery.batteryLevel;
      if (level >= 0 && level <= 100) return level;
    } catch (_) {}
    return 100;
  }

  Future<bool> sendBackgroundPing({
    required String token,
    required TelemetryData data,
    String? targetId,
  }) async {
    try {
      final response = await http
          .post(
            AppConstants.locationPingEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': token,
              'lat': data.lat,
              'lng': data.lng,
              'speed': data.speed,
              'heading': data.heading,
              'battery': data.battery,
              if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
            }),
          )
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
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

  LocationSettings _buildLocationSettings({required bool backgroundEnabled}) {
    final filter = backgroundEnabled ? 10 : AppConstants.gpsDistanceFilterMeters;
    if (kIsWeb) {
      return LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: filter,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: filter,
        intervalDuration: Duration(seconds: backgroundEnabled ? 8 : 3),
        foregroundNotificationConfig: backgroundEnabled
            ? const ForegroundNotificationConfig(
                notificationTitle: 'Jiro Map đang hoạt động nền',
                notificationText: 'Đang chia sẻ vị trí an toàn với bạn bè.',
                notificationChannelName: 'Vị trí nền Jiro Map',
                setOngoing: true,
              )
            : null,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.otherNavigation,
        distanceFilter: filter,
        pauseLocationUpdatesAutomatically: !backgroundEnabled,
        showBackgroundLocationIndicator: backgroundEnabled,
        allowBackgroundLocationUpdates: backgroundEnabled,
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: filter,
    );
  }

  /// Adaptive Battery GPS evaluator: switches to eco cadence after 8m stationary
  /// within 25m radius and wakes immediately once movement resumes.
  bool evaluateAdaptiveEco(double lat, double lng, double speedKmh, DateTime now) {
    if (speedKmh >= 3.0) {
      _anchorPosition = null;
      _anchorAt = now;
      if (ecoMode.value) ecoMode.value = false;
      return false;
    }

    final anchor = _anchorPosition;
    if (anchor == null) {
      _anchorPosition = _buildPosition(lat, lng);
      _anchorAt = now;
      return ecoMode.value;
    }

    final moved = Geolocator.distanceBetween(
      anchor.latitude,
      anchor.longitude,
      lat,
      lng,
    );
    if (moved >= stationaryRadiusMeters) {
      _anchorPosition = _buildPosition(lat, lng);
      _anchorAt = now;
      if (ecoMode.value) ecoMode.value = false;
      return false;
    }

    final anchoredAt = _anchorAt ?? now;
    if (!ecoMode.value && now.difference(anchoredAt) >= stationaryEcoThreshold) {
      ecoMode.value = true;
    }
    return ecoMode.value;
  }

  void startTracking({
    required Function(double speedKmh, Position pos) onUpdate,
    bool backgroundEnabled = false,
  }) {
    _subscription?.cancel();

    final locationSettings =
        _buildLocationSettings(backgroundEnabled: backgroundEnabled);

    _subscription = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(
      (Position position) {
        final speedKmh = Formatters.toKmh(position.speed);
        evaluateAdaptiveEco(
          position.latitude,
          position.longitude,
          speedKmh,
          DateTime.now(),
        );
        onUpdate(speedKmh, position);
      },
      onError: (Object error) {
        debugPrint('Jiro Map GPS stream error: $error');
      },
    );
  }

  void stopTracking() {
    _subscription?.cancel();
    _subscription = null;
  }
}
