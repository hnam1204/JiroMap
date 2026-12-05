import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/toast_service.dart';
import '../../models/app_update_info.dart';
import '../../models/connection_config.dart';
import '../../models/session_credential.dart';
import '../../models/telemetry_data.dart';
import '../../services/app_update_service.dart';
import '../../services/location_service.dart';
import '../../services/map_marker_service.dart';
import '../../services/session_service.dart';
import '../../services/websocket_service.dart';
import '../widgets/jiro_bottom_actions.dart';
import '../widgets/jiro_floating_actions.dart';
import '../widgets/jiro_top_bar.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/friend_status_card.dart';
import '../widgets/huflit_login_dialog.dart';
import '../widgets/scratch_map_dialog.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/update_banner.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final LocationService _locationService = LocationService();
  final WebSocketService _socketService = WebSocketService();
  final MapMarkerService _markerService = MapMarkerService();
  final SessionService _sessionService = SessionService();
  final AppUpdateService _updateService = AppUpdateService();

  final ConnectionConfig _config = ConnectionConfig(
    myId: AppConstants.defaultMyId,
    friendId: AppConstants.defaultFriendId,
    serverUrl: AppConstants.defaultServerUrl,
  );

  MapLibreMapController? _mapController;
  bool _isLocating = true;
  bool _isConnected = false;
  bool _hasCenteredOnUser = false;
  bool _styleLoaded = false;
  LatLng? _userInitialLatLng;

  Position? _myCurrentPosition;
  TelemetryData? _friendData;
  Timer? _friendExpiryTimer;
  DateTime? _lastTelemetrySentAt;
  String? _sessionToken;
  SessionCredential? _currentCredential;
  AppUpdateSnapshot? _updateSnapshot;
  bool _updateBannerDismissed = false;
  bool _isHybridMap = false;

  @override
  void initState() {
    super.initState();
    // The map must remain interactive while an anonymous session is issued.
    unawaited(_bootstrapSession());
    unawaited(_checkForUpdates());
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
    if (!granted) {
      if (mounted) setState(() => _isLocating = false);
      return;
    }

    // Start the stream immediately; the first fix can arrive after the map is
    // already interactive on devices with a cold GPS/network state.
    _startTrackingStream();
    unawaited(_resolveInitialLocation());
    if (mounted) setState(() => _isLocating = false);
  }

  Future<void> _checkForUpdates() async {
    try {
      final snapshot = await _updateService.checkAll();
      if (!mounted || !snapshot.hasAnyUpdate) return;
      setState(() => _updateSnapshot = snapshot);
    } catch (_) {}
  }

  Future<void> _applyOtaUpdate() async {
    await _updateService.applyOtaPatch();
    final updated = await _updateService.checkAll();
    if (!mounted) return;
    setState(() => _updateSnapshot = updated);
  }

  Future<void> _bootstrapSession({Uri? customEndpoint}) async {
    try {
      final cached = customEndpoint == null ? await _sessionService.loadCached() : null;
      final endpoint = customEndpoint ?? AppConstants.sessionEndpoint;
      final credential =
          cached ?? await _sessionService.create(endpoint: endpoint);
      if (!mounted) return;
      setState(() {
        _currentCredential = credential;
        _sessionToken = credential.token;
        _config.myId = credential.userId;
      });
      _connectSocket();
    } catch (_) {
      if (mounted) setState(() => _isConnected = false);
    }
  }

  Future<void> _resolveInitialLocation() async {
    final pos = await _locationService.getCurrentLocation();
    if (!mounted || pos == null) return;

    _myCurrentPosition = pos;
    _userInitialLatLng ??= LatLng(pos.latitude, pos.longitude);
    _applyUserPosition(pos, center: true);
  }

  void _applyUserPosition(Position pos, {required bool center}) {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;

    final target = LatLng(pos.latitude, pos.longitude);
    // Feed the app-owned GPS fix into MapLibre's supported location component.
    // This renders the native/web puck and accuracy radar consistently instead
    // of relying on custom circle annotations that are fragile on web.
    unawaited(_pushManualLocation(
        controller,
        ManualLocationUpdate(
          target: target,
          horizontalAccuracy: pos.accuracy > 0 ? pos.accuracy : null,
          altitude: pos.altitude,
          bearing: pos.heading >= 0 && pos.heading <= 360 ? pos.heading : null,
          speed: pos.speed >= 0 ? pos.speed : null,
          timestamp: pos.timestamp,
        )));
    if (center && !_hasCenteredOnUser) {
      _hasCenteredOnUser = true;
      unawaited(controller.animateCamera(
          CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom)));
    }
  }

  Future<void> _pushManualLocation(
      MapLibreMapController controller, ManualLocationUpdate update) async {
    try {
      await controller.updateManualLocation(update);
    } catch (error, stackTrace) {
      // Keep GPS/camera usable while exposing platform integration failures.
      debugPrint('Jiro Map location puck update failed: $error\n$stackTrace');
    }
  }

  void _startTrackingStream() {
    _locationService.startTracking(
      onUpdate: (speed, pos) {
        if (!mounted) return;
        // Do not rebuild MapLibreMap for every GPS sample.
        _myCurrentPosition = pos;

        _applyUserPosition(pos, center: true);

        final safeSpeed =
            (speed.isFinite && speed >= 0 && speed <= 500) ? speed : 0.0;
        final safeHeading = (pos.heading.isFinite &&
                pos.heading >= 0 &&
                pos.heading <= 360)
            ? pos.heading
            : 0.0;

        final telemetry = TelemetryData(
          userId: _config.myId,
          lat: pos.latitude,
          lng: pos.longitude,
          speed: safeSpeed,
          heading: safeHeading,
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
    final sessionToken = _sessionToken;
    if (sessionToken == null || sessionToken.isEmpty) return;
    _socketService.connect(
      serverUrl: _config.serverUrl,
      myId: _config.myId,
      sessionToken: sessionToken,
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
          icon: Icons.my_location_outlined);
    } else {
      final pos = await _locationService.getCurrentLocation();
      if (pos != null && _mapController != null) {
        _myCurrentPosition = pos;
        _applyUserPosition(pos, center: true);
        if (mounted) {
          ToastService.show(context,
              message: 'Đã khóa vị trí thực tế',
              icon: Icons.gps_fixed_outlined);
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
            message: 'Đã phát: "$t"', icon: Icons.send_outlined),
        onSendQuickAction: (a) => ToastService.show(context,
            message: 'Đã phát: "$a"', icon: Icons.near_me_outlined),
      ),
    );
  }

  void _openHuflitLogin() {
    showDialog(
      context: context,
      builder: (_) => HuflitLoginDialog(
        currentCredential: _currentCredential,
        onLoginSuccess: (cred) {
          setState(() {
            _currentCredential = cred;
            _sessionToken = cred.token;
            _config.myId = cred.userId;
          });
          _socketService.disconnect();
          _connectSocket();
          ToastService.show(
            context,
            message: 'Đã xác thực sinh viên: ${cred.fullName ?? cred.studentId}',
            icon: Icons.verified_user_rounded,
          );
        },
        onLogout: () async {
          setState(() {
            _currentCredential = null;
          });
          await _bootstrapSession();
          if (mounted) {
            ToastService.show(
              context,
              message: 'Đã đăng xuất tài khoản sinh viên',
              icon: Icons.logout_rounded,
            );
          }
        },
      ),
    );
  }

  void _toggleMapLayer() {
    final nextHybrid = !_isHybridMap;
    final nextStyle = nextHybrid
        ? AppConstants.mapStyleGoogleHybrid
        : AppConstants.mapStyleGoogleRoadmap;
    setState(() {
      _isHybridMap = nextHybrid;
      _styleLoaded = false;
    });
    _markerService.reset();
    unawaited(_mapController?.setStyle(nextStyle));
    ToastService.show(
      context,
      message: nextHybrid
          ? 'Đã chuyển sang Vệ tinh Hybrid'
          : 'Đã chuyển sang Bản đồ Đường phố',
      icon: nextHybrid ? Icons.satellite_alt_rounded : Icons.map_outlined,
    );
  }

  void _openSettings() {
    showDialog(
      context: context,
      builder: (_) => SettingsDialog(
        config: _config,
        onSave: (newCfg) {
          final serverChanged = newCfg.serverUrl != _config.serverUrl;
          setState(() {
            _config.myId = newCfg.myId;
            _config.friendId = newCfg.friendId;
            _config.serverUrl = newCfg.serverUrl;
          });
          if (serverChanged || _sessionToken == null) {
            final uri = Uri.parse(newCfg.serverUrl);
            final scheme = uri.scheme == 'wss' ? 'https' : 'http';
            unawaited(_bootstrapSession(
              customEndpoint: uri.replace(scheme: scheme, path: '/api/session'),
            ));
          } else {
            _connectSocket();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeAreaTop = MediaQuery.of(context).padding.top;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;
    final dockBottom = safeAreaBottom + 18;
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
            compassEnabled: false,
            locationSource: const ManualLocationSource(),
            myLocationEnabled: true,
            // GPS mode is unsupported on iOS; the normal puck still renders
            // the live accuracy radar on every supported platform.
            myLocationRenderMode: MyLocationRenderMode.normal,
            onMapCreated: (c) {
              _mapController = c;
            },
            onStyleLoadedCallback: () {
              _styleLoaded = true;
              final position = _myCurrentPosition;
              if (position != null) _applyUserPosition(position, center: true);
              final controller = _mapController;
              final friend = _friendData;
              if (controller != null && friend != null) {
                unawaited(_markerService.updateFriendMarker(controller, friend));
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
              userId: _currentCredential?.studentId ?? _config.myId,
              isOnline: _isConnected,
              isHuflit: _currentCredential?.isHuflit ?? false,
              onNotifications: () => ToastService.toggle(
                context,
                message: 'Không có thông báo mới',
                icon: Icons.notifications_outlined,
              ),
              onProfile: _openSettings,
              onHuflitLogin: _openHuflitLogin,
            ),
          ),

          if (_updateSnapshot != null &&
              _updateSnapshot!.hasAnyUpdate &&
              !_updateBannerDismissed)
            Positioned(
              top: safeAreaTop + 72,
              left: 16,
              right: 16,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: UpdateBanner(
                    snapshot: _updateSnapshot!,
                    onApplyOta: _applyOtaUpdate,
                    onOpenBinary: _updateService.openUpdate,
                    onDismiss: () =>
                        setState(() => _updateBannerDismissed = true),
                  ),
                ),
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
                    icon: Icons.search_outlined,
                  ),
                  isHybrid: _isHybridMap,
                  onToggleLayer: _toggleMapLayer,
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
                    icon: Icons.groups_outlined,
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
