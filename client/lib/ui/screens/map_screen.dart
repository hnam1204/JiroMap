import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../core/constants/app_constants.dart';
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
      _locationService.startTracking(
        onUpdate: (speed, pos) {
          setState(() => _mySpeed = speed);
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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChatSheet(
        friendName: _config.friendId,
        onSendMessage: (text) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Đã gửi tin: "$text"')),
          );
        },
        onSendReaction: (emoji) {},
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
            onMapCreated: (c) => _mapController = c,
          ),

          // 2. Header Bar chuẩn thương mại BUMP (Logo, Pill lượt xem, Avatar, Chuông)
          TopHeaderBar(
            userId: _config.myId,
            isOnline: _isConnected,
            onOpenSettings: _openSettings,
            onOpenNotifications: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Không có thông báo mới.')),
              );
            },
          ),

          // 3. HUD Đồng hồ Tốc độ của tôi (km/h) góc trái
          Positioned(
            left: 16,
            bottom: 100,
            child: SpeedometerHud(speedKmh: _mySpeed),
          ),

          // 4. Thẻ thông tin bạn bè góc phải khi bạn bè online
          if (_friendData != null)
            Positioned(
              right: 16,
              bottom: 100,
              child: FriendStatusCard(
                data: _friendData!,
                onTap: _focusFriend,
              ),
            ),

          // 5. Thanh Bottom Dock hiện đại (Tìm kiếm, Scratch map, Chat, Địa điểm, Định vị)
          BottomDock(
            onSearch: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tính năng tìm kiếm địa điểm')),
              );
            },
            onScratchMap: () {
              showDialog(
                context: context,
                builder: (_) => const ScratchMapDialog(),
              );
            },
            onChat: _openChat,
            onPlaces: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Đang ở khu vực: X. Đức Hòa')),
              );
            },
            onRecenter: () {
              _mapController?.animateCamera(
                CameraUpdate.newCameraPosition(
                  const CameraPosition(
                    target: LatLng(AppConstants.defaultLat, AppConstants.defaultLng),
                    zoom: 15.0,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
