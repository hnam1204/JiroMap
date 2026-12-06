import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

class ShakeBumpService {
  static const double _shakeDeltaThreshold = 13.5; // |mag - 9.81| m/s²
  static const Duration _doubleShakeWindow = Duration(milliseconds: 550);
  static const Duration _cooldown = Duration(milliseconds: 2800);

  StreamSubscription<AccelerometerEvent>? _sub;
  DateTime? _firstPeakAt;
  DateTime? _lastTriggerAt;

  void startListening({required VoidCallback onShake}) {
    if (_sub != null || kIsWeb) return;
    try {
      _sub = accelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(
        (event) {
          if (processSample(event.x, event.y, event.z, DateTime.now())) {
            onShake();
          }
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Pure evaluation helper for unit-testing Shake-to-Bump detection without hardware sensors.
  bool processSample(double x, double y, double z, DateTime now) {
    final mag = math.sqrt(x * x + y * y + z * z);
    final linearDelta = (mag - 9.81).abs();
    if (linearDelta < _shakeDeltaThreshold) return false;

    if (_lastTriggerAt != null && now.difference(_lastTriggerAt!) < _cooldown) {
      return false;
    }

    final first = _firstPeakAt;
    if (first == null || now.difference(first) > _doubleShakeWindow) {
      _firstPeakAt = now;
      return false;
    }

    // Require at least 110ms between the two peaks so one hard tap isn't counted twice.
    if (now.difference(first) < const Duration(milliseconds: 110)) {
      return false;
    }

    _firstPeakAt = null;
    _lastTriggerAt = now;
    return true;
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
