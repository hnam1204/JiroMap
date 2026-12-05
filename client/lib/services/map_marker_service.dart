import 'dart:async';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../models/telemetry_data.dart';

class _FriendMarkerHandle {
  Circle circle;
  Symbol symbol;

  _FriendMarkerHandle({required this.circle, required this.symbol});
}

class MapMarkerService {
  Future<void> _updateQueue = Future<void>.value();
  final Map<String, _FriendMarkerHandle> _markers = {};

  Future<void> updateFriendMarker(
      MapLibreMapController controller, TelemetryData data) {
    return _enqueue(() => _updateFriendMarker(controller, data));
  }

  Future<void> _updateFriendMarker(
      MapLibreMapController controller, TelemetryData data) async {
    final pos = LatLng(data.lat, data.lng);
    final existing = _markers[data.userId];

    if (existing != null) {
      try {
        await controller.updateCircle(
            existing.circle, CircleOptions(geometry: pos));
        await controller.updateSymbol(
          existing.symbol,
          SymbolOptions(
            geometry: pos,
            textField: '${data.displayLabel}\n${data.speed.toInt()} km/h',
          ),
        );
        return;
      } catch (_) {
        _markers.remove(data.userId);
      }
    }

    final circle = await controller.addCircle(CircleOptions(
      geometry: pos,
      circleColor: '#E11D48',
      circleRadius: 10.0,
      circleStrokeWidth: 3.0,
      circleStrokeColor: '#FFFFFF',
    ));

    final symbol = await controller.addSymbol(SymbolOptions(
      geometry: pos,
      textField: '${data.displayLabel}\n${data.speed.toInt()} km/h',
      fontNames: const ['Noto Sans Regular'],
      textSize: 11.0,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.0,
      textOffset: const Offset(0, -2.2),
    ));

    _markers[data.userId] = _FriendMarkerHandle(circle: circle, symbol: symbol);
  }

  Future<void> clearFriendMarker(MapLibreMapController controller,
      [String? userId]) {
    return _enqueue(() async {
      final targets = userId != null
          ? [if (_markers.containsKey(userId)) userId]
          : _markers.keys.toList();
      for (final id in targets) {
        final handle = _markers.remove(id);
        if (handle == null) continue;
        try {
          await controller.removeCircle(handle.circle);
          await controller.removeSymbol(handle.symbol);
        } catch (_) {}
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _updateQueue.then((_) => operation());
    _updateQueue = result.catchError((_) {});
    return result;
  }

  void reset() {
    _markers.clear();
  }
}
