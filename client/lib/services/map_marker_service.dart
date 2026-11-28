import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../models/telemetry_data.dart';

class MapMarkerService {
  Circle? _myPuckCircle;
  Circle? _myPuckHalo;
  Symbol? _myPuckLabel;

  Circle? _friendCircle;
  Symbol? _friendSymbol;

  Future<void> updateMyPuck(MapLibreMapController controller, LatLng pos) async {
    if (_myPuckLabel != null) await controller.removeSymbol(_myPuckLabel!);
    if (_myPuckHalo != null) await controller.removeCircle(_myPuckHalo!);
    if (_myPuckCircle != null) await controller.removeCircle(_myPuckCircle!);

    // 1. Quầng radar mờ
    _myPuckHalo = await controller.addCircle(CircleOptions(
      geometry: pos,
      circleColor: '#0284C7',
      circleOpacity: 0.18,
      circleRadius: 28.0,
      circleStrokeWidth: 0,
    ));

    // 2. Chấm định vị xanh phong cách Bump tối giản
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
      textSize: 11.0,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.0,
      textOffset: const Offset(0, -2.0),
    ));
  }

  Future<void> updateFriendMarker(MapLibreMapController controller, TelemetryData data) async {
    final pos = LatLng(data.lat, data.lng);

    if (_friendCircle != null) await controller.removeCircle(_friendCircle!);
    if (_friendSymbol != null) await controller.removeSymbol(_friendSymbol!);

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

  void reset() {
    _myPuckCircle = null;
    _myPuckHalo = null;
    _myPuckLabel = null;
    _friendCircle = null;
    _friendSymbol = null;
  }
}
