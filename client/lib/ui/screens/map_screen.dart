import 'dart:async';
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
import '../widgets/jiro_bottom_actions.dart';
import '../widgets/jiro_floating_actions.dart';
import '../widgets/jiro_top_bar.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/friend_status_card.dart';
import '../widgets/scratch_map_dialog.dart';
import '../widgets/settings_dialog.dart';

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
  bool _isLocating = true;
  bool _isConnected = false;
  bool _hasCenteredOnUser = false;
  LatLng? _userInitialLatLng;

  Position? _myCurrentPosition;
  TelemetryData? _friendData;
  Timer? _friendExpiryTimer;
  DateTime? _lastTelemetrySentAt;

  @override
  void initState() {
    super.initState();
    _bootstrapLocationAndApp();
  }

  @override
  void dispose() {
    _locationService.stopTracking();
    _friendExpiryTimer?.cancel();
    _socketService.disconnect();
    super.dispose();
  }

  Future<void> _bootstrapLocationAndApp() async {
    final granted = await _locationService.hasPermission();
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
        final target =
            LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude);
        _markerService.updateMyPuck(_mapController!, target);
        _mapController!.animateCamera(
            CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
        _hasCenteredOnUser = true;
      }
    }
  }

  void _startTrackingStream() {
    _locationService.startTracking(
      onUpdate: (speed, pos) {
        if (!mounted) return;
        setState(() {
          _myCurrentPosition = pos;
        });

        final target = LatLng(pos.latitude, pos.longitude);
        if (_mapController != null) {
          _markerService.updateMyPuck(_mapController!, target);
          if (!_hasCenteredOnUser) {
            _hasCenteredOnUser = true;
            _mapController!.animateCamera(
                CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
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
        final now = DateTime.now();
        if (_lastTelemetrySentAt == null ||
            now.difference(_lastTelemetrySentAt!) >=
                const Duration(seconds: 1)) {
          _lastTelemetrySentAt = now;
          _socketService.sendLocation(telemetry, targetId: _config.friendId);
        }
      },
    );
  }

  void _connectSocket() {
    _socketService.connect(
      serverUrl: _config.serverUrl,
      myId: _config.myId,
      onConnectionChanged: (c) {
        if (mounted) setState(() => _isConnected = c);
      },
      onFriendUpdate: (data) {
        if (!mounted) return;
        final age = DateTime.now()
            .difference(DateTime.fromMillisecondsSinceEpoch(data.timestamp));
        if (age > const Duration(minutes: 2) || age.isNegative) return;
        _friendExpiryTimer?.cancel();
        _friendExpiryTimer = Timer(const Duration(seconds: 45), () {
          if (!mounted) return;
          setState(() => _friendData = null);
          if (_mapController != null) {
            _markerService.clearFriendMarker(_mapController!);
          }
        });
        setState(() => _friendData = data);
        if (_mapController != null) {
          _markerService.updateFriendMarker(_mapController!, data);
        }
      },
    );
  }

  void _recenterOnUser() async {
    if (_myCurrentPosition != null && _mapController != null) {
      final target =
          LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude);
      _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
      ToastService.show(context,
          message: 'Đã định vị vị trí của bạn',
          icon: Icons.my_location_rounded);
    } else {
      final pos = await _locationService.getCurrentLocation();
      if (pos != null && _mapController != null) {
        setState(() => _myCurrentPosition = pos);
        final target = LatLng(pos.latitude, pos.longitude);
        _markerService.updateMyPuck(_mapController!, target);
        _mapController!.animateCamera(
            CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom));
        if (mounted) {
          ToastService.show(context,
              message: 'Đã khóa vị trí thực tế', icon: Icons.gps_fixed_rounded);
        }
      }
    }
  }

  void _openChat() {
    showDialog(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (_) => ChatSheet(
        friendName: _config.friendId,
        onSendMessage: (t) => ToastService.show(context,
            message: 'Đã phát: "$t"', icon: Icons.send_rounded),
        onSendQuickAction: (a) => ToastService.show(context,
            message: 'Đã phát: "$a"', icon: Icons.near_me_rounded),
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
    final safeAreaTop = MediaQuery.of(context).padding.top;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;
    final dockBottom = safeAreaBottom + 12;
    final targetCenter = _userInitialLatLng ??
        (_myCurrentPosition != null
            ? LatLng(
                _myCurrentPosition!.latitude, _myCurrentPosition!.longitude)
            : const LatLng(AppConstants.defaultLat, AppConstants.defaultLng));

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Stack(
        children: [
          // 1. Core Map Viewport
          MapLibreMap(
            styleString: AppConstants.defaultMapStyle,
            initialCameraPosition: CameraPosition(
                target: targetCenter, zoom: AppConstants.defaultZoom),
            myLocationEnabled: false,
            onMapCreated: (c) {
              _mapController = c;
              c.onCircleTapped.add((circle) {
                if (_markerService.isMyPuckCircle(circle)) {
                  _recenterOnUser();
                }
              });
              c.onSymbolTapped.add((symbol) {
                if (_markerService.isMyPuckLabel(symbol)) {
                  _recenterOnUser();
                }
              });
            },
            onStyleLoadedCallback: () {
              if (_myCurrentPosition != null && _mapController != null) {
                final pos = LatLng(_myCurrentPosition!.latitude,
                    _myCurrentPosition!.longitude);
                _markerService.updateMyPuck(_mapController!, pos);
                _mapController!.animateCamera(
                    CameraUpdate.newLatLngZoom(pos, AppConstants.defaultZoom));
                _hasCenteredOnUser = true;
              }
            },
          ),

          // 2. Telemetry / Locating Banner
          if (_isLocating)
            Positioned(
              top: safeAreaTop + 16,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.black26,
                          blurRadius: 8,
                          offset: Offset(0, 2)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white)),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'ĐANG KHÓA VỊ TRÍ GPS...',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 3. Jiro top bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: JiroTopBar(
              userId: _config.myId,
              isOnline: _isConnected,
              onNotifications: () => ToastService.show(
                context,
                message: 'Không có thông báo mới',
                icon: Icons.notifications_none_rounded,
              ),
              onProfile: _openSettings,
            ),
          ),

          // 4. Jiro quick actions
          Positioned(
            left: 16,
            right: 16,
            bottom: dockBottom + 122,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: JiroFloatingActions(
                  onSearch: () => ToastService.show(
                    context,
                    message: 'Khám phá khu vực xung quanh',
                    icon: Icons.search_rounded,
                  ),
                  onRecenter: _recenterOnUser,
                ),
              ),
            ),
          ),

          // 5. Friend Telemetry Card (If friend is online)
          if (_friendData != null)
            Positioned(
              left: 16,
              right: 76,
              bottom: dockBottom + 186,
              child: FriendStatusCard(
                data: _friendData!,
                onTap: () => _mapController?.animateCamera(
                  CameraUpdate.newLatLngZoom(
                      LatLng(_friendData!.lat, _friendData!.lng),
                      AppConstants.defaultZoom),
                ),
              ),
            ),

          // 6. Jiro bottom actions
          Positioned(
            left: 16,
            right: 16,
            bottom: dockBottom,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: JiroBottomActions(
                  onPlaces: () => showDialog(
                    context: context,
                    barrierColor: const Color(0x66000000),
                    builder: (_) => const ScratchMapDialog(),
                  ),
                  onChat: _openChat,
                  onFriends: () => ToastService.show(
                    context,
                    message: 'Đang theo dõi vị trí nhóm',
                    icon: Icons.people_outline_rounded,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
