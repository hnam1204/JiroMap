import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/toast_service.dart';
import '../../models/app_notification_item.dart';
import '../../models/app_role.dart';
import '../../models/app_update_info.dart';
import '../../models/connection_config.dart';
import '../../models/session_credential.dart';
import '../../models/telemetry_data.dart';
import '../../services/app_update_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/huflit_auth_service.dart';
import '../../services/local_notification_service.dart';
import '../../services/location_service.dart';
import '../../services/map_marker_service.dart';
import '../../services/session_service.dart';
import '../../services/websocket_service.dart';
import '../widgets/jiro_bottom_actions.dart';
import '../widgets/jiro_floating_actions.dart';
import '../widgets/jiro_top_bar.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/friend_status_card.dart';
import '../widgets/friends_sheet.dart';
import '../widgets/huflit_login_dialog.dart';
import '../widgets/notification_sheet.dart';
import '../widgets/scratch_map_dialog.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/tactile_motion.dart';
import '../widgets/update_banner.dart';

class MapScreen extends StatefulWidget {
  final SessionCredential? initialCredential;

  const MapScreen({super.key, this.initialCredential});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  static const _bgPrefKey = 'jiromap.background_location_enabled';
  static const _ghostPrefKey = 'jiromap.ghost_mode_enabled';
  final LocationService _locationService = LocationService();
  final WebSocketService _socketService = WebSocketService();
  final MapMarkerService _markerService = MapMarkerService();
  final SessionService _sessionService = SessionService();
  final AppUpdateService _updateService = AppUpdateService();
  final ShakeController _hudShakeController = ShakeController();
  final ShockwaveController _shockwaveController = ShockwaveController();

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
  double _cameraBearingDeg = 0.0;
  bool _mapBumpActive = false;

  Position? _myCurrentPosition;
  TelemetryData? _friendData;
  Timer? _friendExpiryTimer;
  DateTime? _lastTelemetrySentAt;
  String? _sessionToken;
  SessionCredential? _currentCredential;
  AppUpdateSnapshot? _updateSnapshot;
  bool _updateBannerDismissed = false;
  bool _isHybridMap = false;
  bool _isInBackground = false;
  bool _backgroundEnabled = false;
  bool _ghostMode = false;
  int _batteryLevel = 100;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(LocalNotificationService.instance.initialize());
    if (widget.initialCredential != null) {
      _currentCredential = widget.initialCredential;
      _sessionToken = widget.initialCredential!.token;
      _config.myId = widget.initialCredential!.userId;
      _connectSocket();
    } else {
      // The map must remain interactive while an anonymous session is issued.
      unawaited(_bootstrapSession());
    }
    unawaited(_checkForUpdates());
    unawaited(_refreshBatteryLevel());
    _bootstrapLocationAndApp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _locationService.stopTracking();
    _friendExpiryTimer?.cancel();
    _socketService.disconnect();
    _hudShakeController.dispose();
    _shockwaveController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isInBackground = state != AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshBatteryLevel());
      if (!_isConnected && _sessionToken != null) {
        _connectSocket();
      }
    }
  }

  Future<void> _refreshBatteryLevel() async {
    _batteryLevel = await _locationService.readBatteryLevel();
  }

  Future<void> _bootstrapLocationAndApp() async {
    final prefs = await SharedPreferences.getInstance();
    _backgroundEnabled = prefs.getBool(_bgPrefKey) ?? false;
    _ghostMode = prefs.getBool(_ghostPrefKey) ?? false;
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
      backgroundEnabled: _backgroundEnabled,
      onUpdate: (speed, pos) {
        if (!mounted) return;
        // Do not rebuild MapLibreMap for every GPS sample.
        _myCurrentPosition = pos;

        _applyUserPosition(pos, center: true);

        if (_ghostMode) return;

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
          battery: _batteryLevel,
          timestamp: DateTime.now().millisecondsSinceEpoch,
        );
        final minInterval = safeSpeed >= 3.0
            ? const Duration(seconds: 1)
            : const Duration(seconds: 6);
        final now = DateTime.now();
        if (_lastTelemetrySentAt == null ||
            now.difference(_lastTelemetrySentAt!) >= minInterval) {
          _lastTelemetrySentAt = now;
          if (_isConnected && !_isInBackground) {
            _socketService.sendLocation(telemetry, targetId: _config.friendId);
          } else if (_sessionToken != null) {
            unawaited(_locationService.sendBackgroundPing(
              token: _sessionToken!,
              data: telemetry,
              targetId: _config.friendId,
            ));
          }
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
        final myPos = _myCurrentPosition;
        if (myPos != null) {
          unawaited(() async {
            final before = LocalNotificationService.instance.history.value.length;
            await LocalNotificationService.instance.maybeNotifyProximity(
              friendId: data.userId,
              myLat: myPos.latitude,
              myLng: myPos.longitude,
              friendLat: data.lat,
              friendLng: data.lng,
              isInBackground: _isInBackground,
            );
            if (LocalNotificationService.instance.history.value.length > before) {
              unawaited(HapticMotionService.instance.vibrateProximity());
            }
          }());
        }
      },
      onChatMessage: (msg) {
        if (!mounted) return;
        unawaited(LocalNotificationService.instance.pushEvent(
          type: AppNotificationType.chat,
          title: 'Tin nhắn từ ${msg.fromUserId}',
          body: msg.text,
          senderId: msg.fromUserId,
          showSystemBanner: _isInBackground,
        ));
        if (!_isInBackground) {
          unawaited(HapticMotionService.instance.tapMedium());
          ToastService.show(
            context,
            message: '${msg.fromUserId}: ${msg.text}',
            icon: Icons.chat_bubble_rounded,
          );
        }
      },
      onFriendEvent: (event) {
        if (!mounted) return;
        final title = event.accepted
            ? '${event.displayName} đã chấp nhận kết bạn'
            : 'Lời mời kết bạn từ ${event.displayName}';
        final body = event.accepted
            ? 'Giờ bạn có thể xem vị trí trực tiếp của ${event.fromUserId}.'
            : 'Nhấn để theo dõi vị trí với ${event.fromUserId}.';
        unawaited(LocalNotificationService.instance.pushEvent(
          type: AppNotificationType.friendRequest,
          title: title,
          body: body,
          senderId: event.fromUserId,
          showSystemBanner: _isInBackground,
        ));
        if (!_isInBackground) {
          unawaited(HapticMotionService.instance.vibrateSuccess());
          ToastService.show(
            context,
            message: title,
            icon: Icons.person_add_alt_1_rounded,
          );
        }
      },
      onNudge: (event) {
        if (!mounted) return;
        unawaited(HapticMotionService.instance.vibrateNudge());
        unawaited(LocalNotificationService.instance.pushEvent(
          type: AppNotificationType.nudge,
          title: '${event.displayName} vừa huých bạn!',
          body: 'Chạm để định vị nhanh ${event.fromUserId} trên bản đồ.',
          senderId: event.fromUserId,
          showSystemBanner: _isInBackground,
        ));
        if (!_isInBackground) {
          _triggerVisualNudge(
            color: event.role.isHuflit
                ? AppColors.huflitGlow
                : AppColors.roseAlert,
          );
          ToastService.show(
            context,
            message: '${event.displayName} vừa huých rung máy bạn!',
            icon: Icons.vibration_rounded,
          );
        }
      },
    );
  }

  void _triggerVisualNudge({Color color = AppColors.huflitGlow}) {
    _hudShakeController.shake(amplitude: 16);
    _shockwaveController.pulse(color: color);
    if (!MediaQuery.disableAnimationsOf(context) &&
        HapticMotionService.instance.strongMotionEnabled.value) {
      setState(() => _mapBumpActive = true);
      Future<void>.delayed(const Duration(milliseconds: 170), () {
        if (mounted) setState(() => _mapBumpActive = false);
      });
    }
  }

  void _updateBearingFromCamera(CameraPosition? position) {
    if (!mounted || position == null) return;
    double deg = position.bearing % 360.0;
    if (deg > 180.0) deg -= 360.0;
    final visibleNow = deg.abs() > 4.0;
    final wasVisible = _cameraBearingDeg.abs() > 4.0;
    if (!visibleNow && !wasVisible) return;
    if (!visibleNow) {
      setState(() => _cameraBearingDeg = 0.0);
    } else if ((deg - _cameraBearingDeg).abs() >= 2.0 || !wasVisible) {
      setState(() => _cameraBearingDeg = deg);
    }
  }

  void _resetMapNorth() {
    unawaited(HapticMotionService.instance.selection());
    unawaited(_mapController?.animateCamera(CameraUpdate.bearingTo(0.0)));
    setState(() => _cameraBearingDeg = 0.0);
  }

  void _sendNudge(String targetId) {
    final sent = _socketService.sendNudge(
      myId: _config.myId,
      targetId: targetId,
      displayName: _currentCredential?.fullName ?? _config.myId,
    );
    if (sent) {
      _shockwaveController.pulse(color: AppColors.huflitBlue);
      unawaited(HapticMotionService.instance.tapMedium());
    } else {
      _hudShakeController.shake(amplitude: 9);
      unawaited(HapticMotionService.instance.vibrateError());
    }
    ToastService.show(
      context,
      message: sent
          ? 'Đã gửi rung huých tới $targetId!'
          : 'Chưa kết nối server để gửi huých.',
      icon: Icons.vibration_rounded,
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
    showSpringDialog<void>(
      context: context,
      builder: (_) => ChatSheet(
        friendName: _config.friendId,
        onSendMessage: (t) {
          final sent = _socketService.sendChat(
            myId: _config.myId,
            text: t,
            targetId: _config.friendId,
          );
          ToastService.show(
            context,
            message: sent ? 'Đã gửi tới ${_config.friendId}: "$t"' : 'Chưa kết nối server để gửi tin.',
            icon: Icons.send_outlined,
          );
        },
        onSendQuickAction: (a) {
          final sent = _socketService.sendChat(
            myId: _config.myId,
            text: a,
            targetId: _config.friendId,
            isQuickAction: true,
          );
          ToastService.show(
            context,
            message: sent ? 'Đã phát: "$a"' : 'Chưa kết nối server để gửi tín hiệu.',
            icon: Icons.near_me_outlined,
          );
        },
      ),
    );
  }

  void _openNotifications() {
    LocalNotificationService.instance.markAllRead();
    showSpringDialog<void>(
      context: context,
      builder: (_) => NotificationSheet(
        onSelectSender: (senderId) {
          setState(() => _config.friendId = senderId);
          ToastService.show(
            context,
            message: 'Đang theo dõi: $senderId',
            icon: Icons.person_pin_circle_rounded,
          );
        },
      ),
    );
  }

  void _openFriends() {
    showSpringDialog<void>(
      context: context,
      builder: (_) => FriendsSheet(
        myId: _config.myId,
        currentFriendId: _config.friendId,
        sessionToken: _sessionToken,
        role: _currentCredential?.role ?? AppRole.guest,
        friendData: _friendData,
        backgroundEnabled: _backgroundEnabled,
        ghostMode: _ghostMode,
        onSelectFriendId: (friendId) {
          setState(() => _config.friendId = friendId);
        },
        onSendFriendInvite: (targetId) {
          final sent = _socketService.sendFriendSignal(
            myId: _config.myId,
            targetId: targetId,
            displayName: _currentCredential?.fullName ?? _config.myId,
          );
          ToastService.show(
            context,
            message: sent
                ? 'Đã gửi lời mời kết bạn tới $targetId'
                : 'Đã chuyển mục tiêu theo dõi sang $targetId',
            icon: Icons.person_add_alt_1_rounded,
          );
        },
        onNudgeFriend: _sendNudge,
        onFocusCampus: (campus) {
          _mapController?.animateCamera(
            CameraUpdate.newLatLngZoom(
              LatLng(campus.lat, campus.lng),
              16.4,
            ),
          );
          ToastService.show(
            context,
            message: 'Đang xem ${campus.name}',
            icon: Icons.school_rounded,
          );
        },
        onRequestHuflitUpgrade: _openHuflitLogin,
        onToggleBackground: (enabled) async {
          bool finalValue = false;
          if (enabled) {
            finalValue = await _locationService.requestAlwaysPermission();
            if (!finalValue && mounted) {
              ToastService.show(
                context,
                message: 'Hãy cấp quyền "Luôn cho phép" (Always) trong Cài đặt.',
                icon: Icons.settings_outlined,
              );
            }
          }
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(_bgPrefKey, finalValue);
          if (!mounted) return finalValue;
          setState(() => _backgroundEnabled = finalValue);
          _startTrackingStream();
          return finalValue;
        },
        onToggleGhostMode: (enabled) async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(_ghostPrefKey, enabled);
          if (!mounted) return;
          setState(() => _ghostMode = enabled);
          ToastService.show(
            context,
            message: enabled
                ? 'Đã bật chế độ ẩn danh (tạm dừng gửi GPS)'
                : 'Đã tắt chế độ ẩn danh',
            icon: enabled ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          );
        },
      ),
    );
  }

  Future<void> _handleHuflitLogout() async {
    await HuflitAuthService().logout();
    if (!mounted) return;
    setState(() {
      _currentCredential = null;
    });
    await _bootstrapSession();
    if (mounted) {
      ToastService.show(
        context,
        message: 'Đã chuyển về chế độ Vào thẳng (Khách)',
        icon: Icons.logout_rounded,
      );
    }
  }

  void _openHuflitLogin() {
    showSpringDialog<void>(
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
        onLogout: () => unawaited(_handleHuflitLogout()),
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
    showSpringDialog<void>(
      context: context,
      builder: (_) => SettingsDialog(
        config: _config,
        credential: _currentCredential,
        onOpenHuflitLogin: _openHuflitLogin,
        onLogoutHuflit: () => unawaited(_handleHuflitLogout()),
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
    final dockBottom = safeAreaBottom + 16;
    final darkHud = _isHybridMap;
    final targetCenter = _userInitialLatLng ??
        (_myCurrentPosition != null
            ? LatLng(
                _myCurrentPosition!.latitude, _myCurrentPosition!.longitude)
            : const LatLng(AppConstants.defaultLat, AppConstants.defaultLng));

    String? statusChipText;
    IconData? statusChipIcon;
    Color? statusChipColor;
    if (_ghostMode) {
      statusChipText = 'Đang ẩn danh (Ghost Mode)';
      statusChipIcon = Icons.visibility_off_rounded;
      statusChipColor = AppColors.iceCyan;
    } else if (_batteryLevel <= 15) {
      statusChipText = 'Pin yếu $_batteryLevel%';
      statusChipIcon = Icons.battery_alert_rounded;
      statusChipColor = AppColors.roseAlert;
    }

    return Scaffold(
      backgroundColor:
          darkHud ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
      body: Stack(
        children: [
          // 1. Core Map Viewport (fixed full-bleed, gentle scale bump on nudge so edges never expose background)
          AnimatedScale(
            scale: _mapBumpActive ? 1.022 : 1.0,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: MapLibreMap(
              styleString: AppConstants.defaultMapStyle,
              initialCameraPosition: CameraPosition(
                  target: targetCenter, zoom: AppConstants.defaultZoom),
              compassEnabled: false,
              trackCameraPosition: true,
              attributionButtonPosition: AttributionButtonPosition.bottomLeft,
              attributionButtonMargins: const math.Point<num>(12, 16),
              onCameraMove: _updateBearingFromCamera,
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
          ),

          // Bottom gradient scrim so map labels never clash with dock
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: safeAreaBottom + 150,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: darkHud
                        ? const [Color(0x000F172A), Color(0xCC0F172A)]
                        : const [Color(0x00F1F5F9), Color(0xD9F1F5F9)],
                  ),
                ),
              ),
            ),
          ),

          // 2..6 HUD layers (shake independently of MapLibre PlatformView)
          ShakeContainer(
            controller: _hudShakeController,
            child: Stack(
              children: [
                // Locating Banner
                if (_isLocating)
                  Positioned(
                    top: safeAreaTop + 68,
                    left: 20,
                    right: 20,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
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
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white)),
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

                // Top Bar
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ValueListenableBuilder<List<AppNotificationItem>>(
                    valueListenable: LocalNotificationService.instance.history,
                    builder: (context, items, _) {
                      final unread = items.where((item) => !item.isRead).length;
                      return JiroTopBar(
                        userId: _currentCredential?.studentId ?? _config.myId,
                        fullName: _currentCredential?.fullName,
                        isOnline: _isConnected,
                        isHuflit: _currentCredential?.isHuflit ?? false,
                        role: _currentCredential?.role ?? AppRole.guest,
                        darkMode: darkHud,
                        statusChipText: statusChipText,
                        statusChipIcon: statusChipIcon,
                        statusChipColor: statusChipColor,
                        unreadNotifications: unread,
                        onNotifications: _openNotifications,
                        onProfile: _openSettings,
                        onHuflitLogin: _openHuflitLogin,
                      );
                    },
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

                // Right Vertical Tool Rail + Compass Reset
                Positioned(
                  right: 14,
                  bottom: dockBottom + 104,
                  child: JiroFloatingActions(
                    onSearch: () => ToastService.show(
                      context,
                      message: 'Khám phá khu vực xung quanh',
                      icon: Icons.search_outlined,
                    ),
                    isHybrid: _isHybridMap,
                    onToggleLayer: _toggleMapLayer,
                    onRecenter: _recenterOnUser,
                    cameraBearingDeg: _cameraBearingDeg,
                    onResetNorth: _resetMapNorth,
                  ),
                ),

                // Friend Telemetry Card (clear of right rail and bottom dock)
                if (_friendData != null)
                  Positioned(
                    left: 16,
                    right: 78,
                    bottom: dockBottom + 104,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FriendStatusCard(
                        data: _friendData!,
                        darkMode: darkHud,
                        onTap: () => _mapController?.animateCamera(
                          CameraUpdate.newLatLngZoom(
                              LatLng(_friendData!.lat, _friendData!.lng),
                              AppConstants.defaultZoom),
                        ),
                        onNudge: () => _sendNudge(_friendData!.userId),
                      ),
                    ),
                  ),

                // Unified Bottom Frosted Pill Dock
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: dockBottom,
                  child: Center(
                    child: JiroBottomActions(
                      darkMode: darkHud,
                      onPlaces: () => showSpringDialog<void>(
                        context: context,
                        builder: (_) => const ScratchMapDialog(),
                      ),
                      onChat: _openChat,
                      onFriends: _openFriends,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Full-screen Nudge Shockwave & Edge Glow Overlay
          Positioned.fill(
            child: NudgeShockwaveOverlay(controller: _shockwaveController),
          ),
        ],
      ),
    );
  }
}
