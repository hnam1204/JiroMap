import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

class HapticMotionService {
  HapticMotionService._();
  static final HapticMotionService instance = HapticMotionService._();

  static const _prefKey = 'jiromap.strong_motion_enabled';
  static const _coreHapticsChannel = MethodChannel('jiromap/core_haptics');

  final ValueNotifier<bool> strongMotionEnabled = ValueNotifier<bool>(true);
  bool _initialized = false;
  bool? _hasVibrator;
  bool? _hasAmplitudeControl;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      strongMotionEnabled.value = prefs.getBool(_prefKey) ?? true;
    } catch (_) {}
  }

  Future<void> setStrongMotionEnabled(bool enabled) async {
    strongMotionEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } catch (_) {}
    if (enabled) {
      await selection();
    }
  }

  bool get _canUseHardwareMotor =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> selection() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  Future<void> tapMedium() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  Future<void> impactHeavy() async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> vibrateSuccess() async {
    if (!strongMotionEnabled.value) {
      await selection();
      return;
    }
    await _runPattern(
      pattern: const [0, 45, 35, 95],
      intensities: const [0, 180, 0, 255],
      sharpness: 0.85,
      fallback: impactHeavy,
    );
  }

  Future<void> vibrateError() async {
    if (!strongMotionEnabled.value) {
      await selection();
      return;
    }
    await _runPattern(
      pattern: const [0, 70, 45, 100],
      intensities: const [0, 230, 0, 255],
      sharpness: 0.95,
      fallback: impactHeavy,
    );
  }

  Future<void> vibratePing() async {
    if (!strongMotionEnabled.value) {
      await selection();
      return;
    }
    if (await _tryIosCoreHaptic('ping')) return;
    await _runPattern(
      pattern: const [0, 28, 38, 38],
      intensities: const [0, 145, 0, 210],
      sharpness: 1.0,
      fallback: selection,
    );
  }

  Future<void> vibrateSheetSnap() async {
    if (!strongMotionEnabled.value) {
      await selection();
      return;
    }
    if (await _tryIosCoreHaptic('snap')) return;
    await _runPattern(
      pattern: const [0, 18],
      intensities: const [0, 115],
      sharpness: 0.9,
      fallback: selection,
    );
  }

  Future<void> vibrateProximity() async {
    if (!strongMotionEnabled.value) {
      await tapMedium();
      return;
    }
    if (await _tryIosCoreHaptic('heartbeat')) return;
    // Smooth double-heartbeat cadence so proximity alerts don't startle while riding.
    await _runPattern(
      pattern: const [0, 52, 95, 82],
      intensities: const [0, 155, 0, 215],
      sharpness: 0.65,
      fallback: tapMedium,
    );
  }

  Future<void> vibrateNudge() async {
    if (!strongMotionEnabled.value) {
      await tapMedium();
      return;
    }
    if (await _tryIosCoreHaptic('nudge_bump')) return;
    await _runPattern(
      pattern: const [0, 160, 55, 220, 55, 300],
      intensities: const [0, 225, 0, 255, 0, 255],
      sharpness: 1.0,
      fallback: _fallbackTripleImpact,
    );
  }

  Future<bool> _tryIosCoreHaptic(String patternName) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return false;
    try {
      final played = await _coreHapticsChannel.invokeMethod<bool>(
        'playPattern',
        {'pattern': patternName},
      );
      return played == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _fallbackTripleImpact() async {
    try {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 90));
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 90));
      await HapticFeedback.vibrate();
    } catch (_) {}
  }

  Future<void> _runPattern({
    required List<int> pattern,
    required List<int> intensities,
    required double sharpness,
    required Future<void> Function() fallback,
  }) async {
    if (!_canUseHardwareMotor) {
      await fallback();
      return;
    }
    try {
      _hasVibrator ??= await Vibration.hasVibrator();
      if (_hasVibrator != true) {
        await fallback();
        return;
      }
      _hasAmplitudeControl ??= await Vibration.hasAmplitudeControl();
      await Vibration.vibrate(
        pattern: pattern,
        intensities: _hasAmplitudeControl == true ? intensities : const [],
        sharpness: sharpness,
      );
    } catch (_) {
      await fallback();
    }
  }
}
