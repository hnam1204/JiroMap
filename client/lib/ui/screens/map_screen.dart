import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/toast_service.dart';
import '../../models/connection_config.dart';
import '../../models/telemetry_data.dart';
import '../../services/location_service.dart';
import '../../services/map_marker_service.dart';
import '../../services/websocket_service.dart';
import '../widgets/bottom_dock.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/friend_status_card.dart';
import '../widgets/map_controls.dart';
import '../widgets/scratch_map_dialog.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/speedometer_hud.dart';
import '../widgets/top_header_bar.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final LocationService _locationService = LocationService();
  final WebSocketService _socketService = WebSocketService();
  final MapMarkerService _markerService = MapMarkerService();

  final ConnectionConfig _config = ConnectionConfig(
    myId: AppConstants.defaultMyId,
    friendId: AppConstants.defaultFriendId,
    serverUrl: AppConstants.defaultServerUrl,
  );

  MapLibreMapController? _mapController;
  bool _isConnected = false;
  bool _isLocating = true;
  bool _hasCenteredOnUser = false;
  LatLng? _userInitialLatLng;
  String _currentStyle = AppConstants.defaultMapStyle;

  double _mySpeed = 0.0;
  Position? _myCurrentPosition;
  TelemetryData? _friendData;

  @override
  void initState() {
    super.initState();
    _bootstrapLocationAndApp();
  }

  @override
  void dispose() {
    _locationService.stopTracking();
    _socketService.disconnect();
    super.dispose();
  }

  Future<void> _bootstrapLocationAndApp() async {
    final granted = await _locationService.checkAndRequestPermission();
    try {
      final pos = await _locationService.getCurrentLocation();
      if (pos != null) {
        _userInitialLatLng = LatLng(pos.latitude, pos.longitude);
        _myCurrentPosition = pos;
      }
    } catch (_) {}

    if (granted) {
      _startTrackingStream();
    }

    if (mounted) {
      setState(() => _isLocating = false);
      _connectSocket();
      if (_myCurrentPosition != null && _mapController != null) {
        final target = LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude);
        _markerService.updateMyPuck(_mapController!, target);
        _mapController!.animateCamera(CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
        _hasCenteredOnUser = true;
      }
    }
  }

  void _startTrackingStream() {
    _locationService.startTracking(
      onUpdate: (speed, pos) {
        setState(() {
          _mySpeed = speed;
          _myCurrentPosition = pos;
        });

        final target = LatLng(pos.latitude, pos.longitude);
        if (_mapController != null) {
          _markerService.updateMyPuck(_mapController!, target);
          if (!_hasCenteredOnUser) {
            _hasCenteredOnUser = true;
            _mapController!.animateCamera(CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
          }
        }

        final telemetry = TelemetryData(
          userId: _config.myId,
          lat: pos.latitude,
          lng: pos.longitude,
          speed: speed,
          heading: pos.heading,
          timestamp: DateTime.now().millisecondsSinceEpoch,
        );
        _socketService.sendLocation(telemetry, targetId: _config.friendId);
      },
    );
  }

  void _connectSocket() {
    _socketService.connect(
      serverUrl: _config.serverUrl,
      myId: _config.myId,
      onConnectionChanged: (c) => setState(() => _isConnected = c),
      onFriendUpdate: (data) {
        setState(() => _friendData = data);
        if (_mapController != null) {
          _markerService.updateFriendMarker(_mapController!, data);
        }
      },
    );
  }

  void _recenterOnUser() async {
    if (_myCurrentPosition != null && _mapController != null) {
      final target = LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude);
      _mapController!.animateCamera(CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
      ToastService.show(context, message: 'Đã định vị vị trí của bạn', icon: Icons.my_location_rounded);
    } else {
      final pos = await _locationService.getCurrentLocation();
      if (pos != null && _mapController != null) {
        setState(() => _myCurrentPosition = pos);
        final target = LatLng(pos.latitude, pos.longitude);
        _markerService.updateMyPuck(_mapController!, target);
        _mapController!.animateCamera(CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
        if (mounted) {
          ToastService.show(context, message: 'Đã khóa vị trí thực tế', icon: Icons.gps_fixed_rounded);
        }
      }
    }
  }

  void _toggleMapStyle() {
    setState(() {
      if (_currentStyle == AppConstants.mapStyleLiberty) {
        _currentStyle = AppConstants.mapStylePositron;
        ToastService.show(context, message: 'Bản đồ: Tối giản Zenly / Bump', icon: Icons.filter_b_and_w_rounded);
      } else if (_currentStyle == AppConstants.mapStylePositron) {
        _currentStyle = AppConstants.mapStyleGoogleRoadmap;
        ToastService.show(context, message: 'Bản đồ: Google Maps Đường phố chính hãng', icon: Icons.map_outlined);
      } else if (_currentStyle == AppConstants.mapStyleGoogleRoadmap) {
        _currentStyle = AppConstants.mapStyleGoogleHybrid;
        ToastService.show(context, message: 'Bản đồ: Google Maps Vệ tinh (Hybrid)', icon: Icons.satellite_alt_rounded);
      } else {
        _currentStyle = AppConstants.mapStyleLiberty;
        ToastService.show(context, message: 'Bản đồ: Vector Chuẩn Zenly (Liberty)', icon: Icons.public_rounded);
      }
    });
  }

  void _openChat() {
    showDialog(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (_) => ChatSheet(
        friendName: _config.friendId,
        onSendMessage: (t) => ToastService.show(context, message: 'Đã phát: "$t"', icon: Icons.send_rounded),
        onSendQuickAction: (a) => ToastService.show(context, message: 'Đã phát: "$a"', icon: Icons.near_me_rounded),
      ),
    );
  }

  void _openSettings() {
    showDialog(
      context: context,
      builder: (_) => SettingsDialog(
        config: _config,
        onSave: (newCfg) {
          setState(() {
            _config.myId = newCfg.myId;
            _config.friendId = newCfg.friendId;
            _config.serverUrl = newCfg.serverUrl;
          });
          _connectSocket();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final targetCenter = _userInitialLatLng ??
        (_myCurrentPosition != null
            ? LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude)
            : const LatLng(AppConstants.defaultLat, AppConstants.defaultLng));

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Stack(
        children: [
          MapLibreMap(
            key: ValueKey(_currentStyle),
            styleString: _currentStyle,
            initialCameraPosition: CameraPosition(target: targetCenter, zoom: AppConstants.defaultZoom),
            myLocationEnabled: false,
            onMapCreated: (c) => _mapController = c,
            onStyleLoadedCallback: () {
              if (_myCurrentPosition != null && _mapController != null) {
                final pos = LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude);
                _markerService.updateMyPuck(_mapController!, pos);
                _mapController!.animateCamera(CameraUpdate.newLatLngZoom(pos, AppConstants.defaultZoom));
                _hasCenteredOnUser = true;
              }
            },
          ),
          if (_isLocating)
            Positioned(
              top: 52,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'ĐANG KHÓA VỊ TRÍ GPS...',
                        style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: TopHeaderBar(
              userId: _config.myId,
              isOnline: _isConnected,
              onOpenSettings: _openSettings,
              onOpenNotifications: () => ToastService.show(context, message: 'Hệ thống radar bảo mật hoạt động', icon: Icons.shield_outlined),
            ),
          ),
          Positioned(
            right: 16,
            top: 76,
            child: MapControls(
              onZoomIn: () => _mapController?.animateCamera(CameraUpdate.zoomIn()),
              onZoomOut: () => _mapController?.animateCamera(CameraUpdate.zoomOut()),
              onToggleStyle: _toggleMapStyle,
              onResetBearing: () => _mapController?.animateCamera(CameraUpdate.bearingTo(0)),
            ),
          ),
          Positioned(left: 20, bottom: 104, child: SpeedometerHud(speedKmh: _mySpeed)),
          if (_friendData != null)
            Positioned(
              right: 20,
              bottom: 104,
              child: FriendStatusCard(
                data: _friendData!,
                onTap: () => _mapController?.animateCamera(
                  CameraUpdate.newLatLngZoom(LatLng(_friendData!.lat, _friendData!.lng), AppConstants.defaultZoom),
                ),
              ),
            ),
          BottomDock(
            onSearch: () => ToastService.show(context, message: 'Khám phá vùng lân cận', icon: Icons.explore_outlined),
            onScratchMap: () => showDialog(context: context, barrierColor: const Color(0x66000000), builder: (_) => const ScratchMapDialog()),
            onChat: _openChat,
            onPlaces: () => ToastService.show(context, message: 'Đang theo dõi vị trí nhóm', icon: Icons.people_outline_rounded),
            onRecenter: _recenterOnUser,
          ),
        ],
      ),
    );
  }
}
