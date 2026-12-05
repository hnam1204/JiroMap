import 'dart:async';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../models/telemetry_data.dart';

class MapMarkerService {
  Future<void> _updateQueue = Future<void>.value();
  Circle? _friendCircle;
  Symbol? _friendSymbol;

  Future<void> updateFriendMarker(
      MapLibreMapController controller, TelemetryData data) {
    return _enqueue(() => _updateFriendMarker(controller, data));
  }

  Future<void> _updateFriendMarker(
      MapLibreMapController controller, TelemetryData data) async {
    final pos = LatLng(data.lat, data.lng);

    try {
      if (_friendCircle != null) {
        await controller.updateCircle(
            _friendCircle!, CircleOptions(geometry: pos));
      }
      if (_friendSymbol != null) {
        await controller.updateSymbol(
            _friendSymbol!,
            SymbolOptions(
              geometry: pos,
              textField: '${data.userId}\n${data.speed.toInt()} km/h',
            ));
      }
      if (_friendCircle != null && _friendSymbol != null) return;
    } catch (_) {
      _friendCircle = null;
      _friendSymbol = null;
    }

    _friendCircle = await controller.addCircle(CircleOptions(
      geometry: pos,
      circleColor: '#E11D48',
      circleRadius: 10.0,
      circleStrokeWidth: 3.0,
      circleStrokeColor: '#FFFFFF',
    ));

    _friendSymbol = await controller.addSymbol(SymbolOptions(
      geometry: pos,
      textField: '${data.userId}\n${data.speed.toInt()} km/h',
      fontNames: const ['Noto Sans Regular'],
      textSize: 11.0,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.0,
      textOffset: const Offset(0, -2.2),
    ));
  }

  Future<void> clearFriendMarker(MapLibreMapController controller) {
    return _enqueue(() async {
      try {
        if (_friendCircle != null) {
          await controller.removeCircle(_friendCircle!);
        }
        if (_friendSymbol != null) {
          await controller.removeSymbol(_friendSymbol!);
        }
      } catch (_) {
        // Ignore stale marker handles when the map style reloads or disposes.
      } finally {
        _friendCircle = null;
        _friendSymbol = null;
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _updateQueue.then((_) => operation());
    _updateQueue = result.catchError((_) {});
    return result;
  }

  void reset() {
    _friendCircle = null;
    _friendSymbol = null;
  }
}
