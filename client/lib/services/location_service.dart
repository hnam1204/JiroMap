import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';

class LocationService {
  StreamSubscription<Position>? _subscription;

  Future<bool> checkAndRequestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }
    return permission != LocationPermission.deniedForever;
  }

  Future<Position?> getCurrentLocation() async {
    try {
      final granted = await checkAndRequestPermission();
      if (!granted) return null;
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return await Geolocator.getLastKnownPosition();
    }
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
