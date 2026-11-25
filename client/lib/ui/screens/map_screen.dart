import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/toast_service.dart';
import '../../models/connection_config.dart';
import '../../models/telemetry_data.dart';
import '../../services/location_service.dart';
import '../../services/websocket_service.dart';
import '../widgets/bottom_dock.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/friend_status_card.dart';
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

  final ConnectionConfig _config = ConnectionConfig(
    myId: AppConstants.defaultMyId,
    friendId: AppConstants.defaultFriendId,
    serverUrl: AppConstants.defaultServerUrl,
  );

  MapLibreMapController? _mapController;
  bool _isConnected = false;
  double _mySpeed = 0.0;
  Position? _myCurrentPosition;
  Circle? _myPuckCircle;
  Circle? _myPuckHalo;
  TelemetryData? _friendData;
  Circle? _friendCircle;
  Symbol? _friendSymbol;

  @override
  void initState() {
    super.initState();
    _startServices();
  }

  @override
  void dispose() {
    _locationService.stopTracking();
    _socketService.disconnect();
    super.dispose();
  }

  Future<void> _startServices() async {
    final granted = await _locationService.checkAndRequestPermission();
    if (granted) {
      // 1. Lấy ngay vị trí hiện tại tức thì và lia camera tới
      final initialPos = await _locationService.getCurrentLocation();
      if (initialPos != null && mounted) {
        setState(() => _myCurrentPosition = initialPos);
        _updateMyPositionPuck(initialPos);
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(initialPos.latitude, initialPos.longitude),
            15.5,
          ),
        );
      }

      // 2. Theo dõi stream GPS liên tục
      _locationService.startTracking(
        onUpdate: (speed, pos) {
          setState(() {
            _mySpeed = speed;
            _myCurrentPosition = pos;
          });
          _updateMyPositionPuck(pos);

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
    _connectSocket();
  }

  Future<void> _updateMyPositionPuck(Position pos) async {
    if (_mapController == null) return;
    final latLng = LatLng(pos.latitude, pos.longitude);

    if (_myPuckHalo != null) await _mapController!.removeCircle(_myPuckHalo!);
    if (_myPuckCircle != null) await _mapController!.removeCircle(_myPuckCircle!);

    // Quầng sáng phát xung màu xanh bao quanh chấm vị trí của tôi
    _myPuckHalo = await _mapController!.addCircle(CircleOptions(
      geometry: latLng,
      circleColor: '#3B82F6',
      circleOpacity: 0.25,
      circleRadius: 18.0,
      circleStrokeWidth: 0,
    ));

    // Chấm xanh định vị chính tâm viền trắng
    _myPuckCircle = await _mapController!.addCircle(CircleOptions(
      geometry: latLng,
      circleColor: '#2563EB',
      circleRadius: 8.5,
      circleStrokeWidth: 3.0,
      circleStrokeColor: '#FFFFFF',
    ));
  }

  void _connectSocket() {
    _socketService.connect(
      serverUrl: _config.serverUrl,
      myId: _config.myId,
      onConnectionChanged: (c) => setState(() => _isConnected = c),
      onFriendUpdate: (data) {
        setState(() => _friendData = data);
        _updateMarker(data);
      },
    );
  }

  Future<void> _updateMarker(TelemetryData data) async {
    if (_mapController == null) return;
    final pos = LatLng(data.lat, data.lng);

    if (_friendCircle != null) await _mapController!.removeCircle(_friendCircle!);
    if (_friendSymbol != null) await _mapController!.removeSymbol(_friendSymbol!);

    _friendCircle = await _mapController!.addCircle(CircleOptions(
      geometry: pos,
      circleColor: '#EF4444',
      circleRadius: 11.0,
      circleStrokeWidth: 3.5,
      circleStrokeColor: '#FFFFFF',
    ));

    _friendSymbol = await _mapController!.addSymbol(SymbolOptions(
      geometry: pos,
      textField: '${data.userId}\n⚡ ${data.speed.toInt()} km/h',
      textSize: 13.0,
      textColor: '#111827',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.0,
      textOffset: const Offset(0, -2.5),
    ));
  }

  void _focusFriend() {
    if (_friendData != null && _mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLng(LatLng(_friendData!.lat, _friendData!.lng)),
      );
    }
  }

  void _openChat() {
    showDialog(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (_) => ChatSheet(
        friendName: _config.friendId,
        onSendMessage: (text) {
          ToastService.show(context, message: 'Đã gửi: "$text"', icon: Icons.send_rounded);
        },
        onSendReaction: (emoji) {
          ToastService.show(context, message: 'Đã thả $emoji', icon: Icons.celebration_rounded);
        },
      ),
    );
  }

  void _openSettings() {
    showDialog(
      context: context,
      builder: (_) => SettingsDialog(
        config: _config,
        onSave: (newConfig) {
          setState(() {
            _config.myId = newConfig.myId;
            _config.friendId = newConfig.friendId;
            _config.serverUrl = newConfig.serverUrl;
          });
          _connectSocket();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. MapLibre Vector Map (Style Positron tối giản chuẩn Bump)
          MapLibreMap(
            styleString: AppConstants.mapStylePositron,
            initialCameraPosition: const CameraPosition(
              target: LatLng(AppConstants.defaultLat, AppConstants.defaultLng),
              zoom: AppConstants.defaultZoom,
            ),
            myLocationEnabled: true,
            myLocationTrackingMode: MyLocationTrackingMode.tracking,
            myLocationRenderMode: MyLocationRenderMode.compass,
            onMapCreated: (c) {
              _mapController = c;
            },
            onStyleLoadedCallback: () {
              if (_myCurrentPosition != null) {
                _updateMyPositionPuck(_myCurrentPosition!);
                _mapController?.animateCamera(
                  CameraUpdate.newLatLngZoom(
                    LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude),
                    15.5,
                  ),
                );
              }
            },
          ),

          // 2. Header Bar chuẩn thương mại BUMP (Logo, Pill lượt xem, Avatar, Chuông)
          TopHeaderBar(
            userId: _config.myId,
            isOnline: _isConnected,
            onOpenSettings: _openSettings,
            onOpenNotifications: () {
              ToastService.show(context, message: 'Không có thông báo mới.', icon: Icons.notifications_none_rounded);
            },
          ),

          // 3. HUD Đồng hồ Tốc độ của tôi (km/h) góc trái
          Positioned(
            left: 20,
            bottom: 110,
            child: SpeedometerHud(speedKmh: _mySpeed),
          ),

          // 4. Thẻ thông tin bạn bè góc phải khi bạn bè online
          if (_friendData != null)
            Positioned(
              right: 20,
              bottom: 110,
              child: FriendStatusCard(
                data: _friendData!,
                onTap: _focusFriend,
              ),
            ),

          // 5. Thanh Bottom Dock hiện đại (Tìm kiếm, Scratch map, Chat, Địa điểm, Định vị)
          BottomDock(
            onSearch: () {
              ToastService.show(context, message: 'Tính năng tìm kiếm địa điểm', icon: Icons.search_rounded);
            },
            onScratchMap: () {
              showDialog(
                context: context,
                barrierColor: const Color(0x66000000),
                builder: (_) => const ScratchMapDialog(),
              );
            },
            onChat: _openChat,
            onPlaces: () {
              ToastService.show(context, message: 'Đang ở khu vực: X. Đức Hòa', icon: Icons.location_on_rounded);
            },
            onRecenter: () async {
              if (_myCurrentPosition != null) {
                _mapController?.animateCamera(
                  CameraUpdate.newLatLngZoom(
                    LatLng(_myCurrentPosition!.latitude, _myCurrentPosition!.longitude),
                    16.0,
                  ),
                );
              } else {
                final freshPos = await _locationService.getCurrentLocation();
                if (freshPos != null) {
                  setState(() => _myCurrentPosition = freshPos);
                  _updateMyPositionPuck(freshPos);
                  _mapController?.animateCamera(
                    CameraUpdate.newLatLngZoom(
                      LatLng(freshPos.latitude, freshPos.longitude),
                      16.0,
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}
