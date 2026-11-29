import 'dart:async';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../models/telemetry_data.dart';

class MapMarkerService {
  Future<void> _updateQueue = Future<void>.value();
  Circle? _myPuckCircle;
  Circle? _myPuckHalo;
  Symbol? _myPuckLabel;

  Circle? _friendCircle;
  Symbol? _friendSymbol;

  Future<void> updateMyPuck(MapLibreMapController controller, LatLng pos) {
    return _enqueue(() => _updateMyPuck(controller, pos));
  }

  Future<void> _updateMyPuck(
      MapLibreMapController controller, LatLng pos) async {
    try {
      if (_myPuckHalo != null) {
        await controller.updateCircle(
            _myPuckHalo!, CircleOptions(geometry: pos));
      }
      if (_myPuckCircle != null) {
        await controller.updateCircle(
            _myPuckCircle!, CircleOptions(geometry: pos));
      }
      if (_myPuckLabel != null) {
        await controller.updateSymbol(
            _myPuckLabel!, SymbolOptions(geometry: pos));
      }
      if (_myPuckHalo != null &&
          _myPuckCircle != null &&
          _myPuckLabel != null) {
        return;
      }
    } catch (_) {
      _myPuckCircle = null;
      _myPuckHalo = null;
      _myPuckLabel = null;
    }

    // 1. Quầng radar mờ
    _myPuckHalo = await controller.addCircle(CircleOptions(
      geometry: pos,
      circleColor: '#0284C7',
      circleOpacity: 0.18,
      circleRadius: 28.0,
      circleStrokeWidth: 0,
    ));

    // 2. Chấm định vị xanh phong cách Jiro tối giản
    _myPuckCircle = await controller.addCircle(CircleOptions(
      geometry: pos,
      circleColor: '#0284C7',
      circleRadius: 9.0,
      circleStrokeWidth: 3.0,
      circleStrokeColor: '#FFFFFF',
    ));

    // 3. Nhãn vị trí hiện tại
    _myPuckLabel = await controller.addSymbol(SymbolOptions(
      geometry: pos,
      textField: 'Bạn',
      fontNames: const ['Noto Sans Regular'],
      textSize: 10.0,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.0,
      textOffset: const Offset(0, -1.35),
    ));
  }

  bool isMyPuckCircle(Circle circle) =>
      identical(circle, _myPuckCircle) || identical(circle, _myPuckHalo);

  bool isMyPuckLabel(Symbol symbol) => identical(symbol, _myPuckLabel);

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
      if (_friendCircle != null) {
        await controller.removeCircle(_friendCircle!);
      }
      if (_friendSymbol != null) {
        await controller.removeSymbol(_friendSymbol!);
      }
      _friendCircle = null;
      _friendSymbol = null;
    });
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _updateQueue.then((_) => operation());
    _updateQueue = result.catchError((_) {});
    return result;
  }

  void reset() {
    _myPuckCircle = null;
    _myPuckHalo = null;
    _myPuckLabel = null;
    _friendCircle = null;
    _friendSymbol = null;
  }
}
