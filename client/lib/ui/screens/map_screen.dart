import 'dart:async';
import 'dart:math' as math;
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/toast_service.dart';
import '../../models/app_notification_item.dart';
import '../../models/app_update_info.dart';
import '../../models/connection_config.dart';
import '../../models/telemetry_data.dart';
import '../../models/user_profile.dart';
import '../../services/app_update_service.dart';
import '../../services/chat_history_service.dart';
import '../../services/friend_invite_service.dart';
import '../../services/hangout_checkin_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/local_notification_service.dart';
import '../../services/location_service.dart';
import '../../services/map_marker_service.dart';
import '../../services/profile_service.dart';
import '../../services/scratch_map_service.dart';
import '../../services/session_service.dart';
import '../../services/shake_bump_service.dart';
import '../../services/websocket_service.dart';
import '../widgets/jiro_bottom_actions.dart';
import '../widgets/jiro_floating_actions.dart';
import '../widgets/jiro_top_bar.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/friend_focus_hud.dart';
import '../widgets/friend_status_card.dart';
import '../widgets/friends_sheet.dart';
import '../widgets/notification_sheet.dart';
import '../widgets/place_checkin_sheet.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/tactile_motion.dart';
import '../widgets/update_banner.dart';
import '../widgets/visited_places_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  static const _ornamentsChannel = MethodChannel('jiromap/map_ornaments');
  static const _headingSourceId = 'jiromap-heading-cone-src';
  static const _headingLayerId = 'jiromap-heading-cone-layer';
  static const _selfPuckSourceId = 'jiromap-self-puck-src';
  static const _selfHaloLayerId = 'jiromap-self-halo-layer';
  static const _selfCoreLayerId = 'jiromap-self-core-layer';
  static const _visitedPinsSourceId = 'jiromap-visited-pins-src';
  static const _visitedPinsCircleLayerId = 'jiromap-visited-pins-circle-layer';
  static const _visitedPinsLabelLayerId = 'jiromap-visited-pins-label-layer';
  static const _scratchSourceId = 'jiromap-scratch-fog-src';
  static const _scratchLayerId = 'jiromap-scratch-fog-layer';

  final LocationService _locationService = LocationService();
  final WebSocketService _socketService = WebSocketService();
  final MapMarkerService _markerService = MapMarkerService();
  final ProfileService _profileService = ProfileService();
  final SessionService _sessionService = SessionService();
  final FriendInviteService _inviteService = FriendInviteService();
  final AppUpdateService _updateService = AppUpdateService();
  final ScratchMapService _scratchService = ScratchMapService();
  final HangoutCheckinService _hangoutService = HangoutCheckinService();
  final ShakeBumpService _shakeBumpService = ShakeBumpService();
  final AppLinks _appLinks = AppLinks();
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
  bool _headingLayerReady = false;
  bool _selfPuckLayerReady = false;
  bool _visitedPinsLayerReady = false;
  bool _capturingAutoStop = false;
  bool _scratchLayerReady = false;
  final bool _scratchModeActive = false;
  LatLng? _userInitialLatLng;
  double _cameraBearingDeg = 0.0;
  double _currentZoom = AppConstants.defaultZoom;
  String? _focusedFriendId;
  bool _mapBumpActive = false;
  HangoutSession? _activeHangout;

  Position? _myCurrentPosition;
  Timer? _locatingTimeoutTimer;
  LocationReadiness? _locationReadiness;
  StreamSubscription<ServiceStatus>? _serviceStatusSubscription;
  bool _recoveryBannerDismissed = false;
  UserProfile _myProfile = const UserProfile();
  String? _myInviteCode;
  final Map<String, UserProfile> _friendProfiles = {};
  final Map<String, TelemetryData> _friendsTelemetry = {};
  final Map<String, Timer> _friendExpiryTimers = {};
  List<String> _mutualFriendIds = const [];
  String? _pendingInviteCode;
  StreamSubscription<Uri>? _linkSubscription;
  DateTime? _lastTelemetrySentAt;
  DateTime? _lastUpdateCheckAt;
  String? _sessionToken;
  AppUpdateSnapshot? _updateSnapshot;
  bool _updateBannerDismissed = false;
  bool _isHybridMap = false;
  bool _isInBackground = false;
  bool _backgroundEnabled = false;
  int _batteryLevel = 100;
  double _mySpeedKmh = 0.0;
  Timer? _selfPulseTimer;
  bool _selfPulseExpanded = false;

  TelemetryData? get _activeFriendData =>
      _friendsTelemetry[_config.friendId] ??
      (_friendsTelemetry.isNotEmpty ? _friendsTelemetry.values.first : null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(LocalNotificationService.instance.initialize());
    unawaited(ChatHistoryService.instance.initialize());
    unawaited(_scratchService.initialize());
    unawaited(_hangoutService.initialize());
    _shakeBumpService.startListening(onShake: _onDeviceShake);
    unawaited(_loadCachedProfile());
    _listenForInviteLinks();
    // The map must remain interactive while an anonymous session is issued.
    unawaited(_bootstrapSession());
    unawaited(_checkForUpdates());
    unawaited(_refreshBatteryLevel());
    _listenForGpsServiceChanges();
    _bootstrapLocationAndApp();
  }

  Future<void> _loadCachedProfile() async {
    final cached = await _profileService.loadCached();
    if (!mounted) return;
    setState(() => _myProfile = cached);
  }

  Future<void> _saveMyProfile(UserProfile nextProfile) async {
    setState(() => _myProfile = nextProfile);
    final pos = _myCurrentPosition;
    if (pos != null) {
      unawaited(_syncSelfAvatarMarker(pos, _mySpeedKmh));
    }
    await _profileService.saveLocal(nextProfile);
    final token = _sessionToken;
    if (token != null) {
      await _profileService.syncRemote(token: token, profile: nextProfile);
    }
  }

  void _onDeviceShake() {
    if (!mounted || _isInBackground) return;
    if (!HapticMotionService.instance.strongMotionEnabled.value) return;
    final active = _activeFriendData;
    if (active == null) return;
    _sendNudge(active.userId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _selfPulseTimer?.cancel();
    _locatingTimeoutTimer?.cancel();
    _serviceStatusSubscription?.cancel();
    _linkSubscription?.cancel();
    _shakeBumpService.dispose();
    _locationService.stopTracking();
    for (final t in _friendExpiryTimers.values) {
      t.cancel();
    }
    _friendExpiryTimers.clear();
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
      unawaited(_resumeLocationTrackingIfPermitted());
      if (!_isConnected && _sessionToken != null) {
        _connectSocket();
      }
      final now = DateTime.now();
      if (_lastUpdateCheckAt == null ||
          now.difference(_lastUpdateCheckAt!) >= const Duration(seconds: 30)) {
        unawaited(_checkForUpdates());
      }
    }
  }

  Future<void> _refreshBatteryLevel() async {
    _batteryLevel = await _locationService.readBatteryLevel();
  }

  void _armLocatingTimeout() {
    _locatingTimeoutTimer?.cancel();
    _locatingTimeoutTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted) return;
      if (_isLocating) setState(() => _isLocating = false);
    });
  }

  Future<void> _refreshLocationReadiness() async {
    final readiness = await _locationService.inspectReadiness();
    if (!mounted) return;
    setState(() {
      _locationReadiness = readiness;
      if (readiness.issue == LocationIssueKind.ready) {
        _recoveryBannerDismissed = false;
      }
    });
  }

  void _listenForGpsServiceChanges() {
    if (kIsWeb) return;
    _serviceStatusSubscription?.cancel();
    _serviceStatusSubscription = _locationService.serviceStatusStream().listen(
      (status) {
        if (!mounted) return;
        if (status == ServiceStatus.enabled) {
          _recoveryBannerDismissed = false;
          unawaited(_resumeLocationTrackingIfPermitted());
        } else {
          setState(() => _isLocating = false);
          unawaited(_refreshLocationReadiness());
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _resumeLocationTrackingIfPermitted() async {
    final readiness = await _locationService.inspectReadiness();
    if (!mounted) return;
    setState(() {
      _locationReadiness = readiness;
      if (readiness.issue == LocationIssueKind.ready) {
        _recoveryBannerDismissed = false;
      }
    });

    if (!readiness.canTrack) return;

    final nextBackground = readiness.permission == LocationPermission.always;
    if (!_locationService.isTracking || nextBackground != _backgroundEnabled) {
      _backgroundEnabled = nextBackground;
      _startTrackingStream();
    }
    if (_myCurrentPosition == null) {
      _armLocatingTimeout();
      unawaited(_resolveInitialLocation());
    }
  }

  Future<void> _bootstrapLocationAndApp() async {
    final readiness = await _locationService.inspectReadiness();
    if (!mounted) return;
    _backgroundEnabled = readiness.permission == LocationPermission.always;
    setState(() => _locationReadiness = readiness);
    if (!readiness.canTrack) {
      setState(() => _isLocating = false);
      return;
    }

    _armLocatingTimeout();
    // Start the stream immediately; the first fix can arrive after the map is
    // already interactive on devices with a cold GPS/network state.
    _startTrackingStream();
    unawaited(_resolveInitialLocation());
  }

  void _listenForInviteLinks() {
    if (kIsWeb) return;
    unawaited(() async {
      try {
        final initial = await _appLinks.getInitialLink();
        if (initial != null) _handleIncomingUri(initial);
      } catch (_) {}
    }());
    _linkSubscription = _appLinks.uriLinkStream.listen(
      _handleIncomingUri,
      onError: (_) {},
    );
  }

  void _handleIncomingUri(Uri uri) {
    final code = FriendInviteService.extractCode(uri.toString());
    if (code == null) return;
    if (_sessionToken == null) {
      _pendingInviteCode = code;
      return;
    }
    unawaited(_acceptInviteAndNotify(code));
  }

  Future<void> _syncCloudState(String token) async {
    final pulled = await _hangoutService.pullCloudSync(token: token);
    if (pulled == null || !mounted) return;
    await _scratchService.mergeRemoteCells(pulled.scratchCells);
    await _hangoutService.mergeRemoteCheckins(pulled.checkins);
    if (mounted) {
      setState(() {});
      unawaited(_syncVisitedPinsLayer());
      if (_scratchModeActive) {
        unawaited(_syncScratchFogLayer());
      }
    }
  }

  Future<AcceptInviteResult> _acceptInviteAndNotify(String rawCodeOrUrl) async {
    final token = _sessionToken;
    if (token == null) {
      return const AcceptInviteResult(
        ok: false,
        error: 'Chưa sẵn sàng phiên kết nối.',
      );
    }
    final res = await _inviteService.acceptInvite(
      token: token,
      rawCodeOrUrl: rawCodeOrUrl,
    );
    if (!mounted) return res;
    if (res.ok && res.friendId != null) {
      await HapticMotionService.instance.vibrateSuccess();
      if (!mounted) return res;
      setState(() {
        _mutualFriendIds = res.friendIds;
        _config.friendId = res.friendId!;
        _friendProfiles[res.friendId!] = UserProfile(
          nickname: res.friendNickname,
          avatarColor: res.friendAvatarColor,
          avatarPhoto: res.friendAvatarPhoto,
          statusText: res.friendStatusText,
        );
        if (res.friendTelemetry != null) {
          _friendsTelemetry[res.friendId!] = res.friendTelemetry!;
        }
      });
      if (_mapController != null && res.friendTelemetry != null) {
        unawaited(_markerService.updateFriendMarker(
          _mapController!,
          res.friendTelemetry!,
          avatarPhoto: res.friendAvatarPhoto,
        ));
      }
      _shockwaveController.pulse(color: AppColors.emeraldPulse);
      final label = res.friendNickname ?? res.friendId!;
      ToastService.show(
        context,
        message: 'Đã kết bạn 2 chiều với $label!',
        icon: Icons.how_to_reg_rounded,
      );
    }
    return res;
  }

  Future<void> _syncMutualFriends() async {
    final token = _sessionToken;
    if (token == null) return;
    try {
      final results = await Future.wait([
        _inviteService.fetchFriendsList(token: token),
        _inviteService.fetchMyInvite(token: token),
      ]);
      final list = results[0] as List<FriendPeerSummary>;
      final bundle = results[1] as FriendInviteBundle?;
      if (!mounted) return;
      setState(() {
        if (bundle != null && bundle.code.isNotEmpty) {
          _myInviteCode = bundle.code;
        }
        _mutualFriendIds = list.map((e) => e.userId).toList();
        if ((_config.friendId == AppConstants.defaultFriendId ||
                _config.friendId.isEmpty) &&
            _mutualFriendIds.isNotEmpty) {
          _config.friendId = _mutualFriendIds.first;
        }
        for (final peer in list) {
          _friendProfiles[peer.userId] = UserProfile(
            nickname: peer.nickname,
            avatarColor: peer.avatarColor,
            avatarPhoto: peer.avatarPhoto,
            statusText: peer.statusText,
          );
          if (peer.telemetry != null) {
            _friendsTelemetry[peer.userId] = peer.telemetry!;
          }
        }
      });
      if (_mapController != null) {
        for (final peer in list) {
          if (peer.telemetry != null) {
            unawaited(_markerService.updateFriendMarker(
              _mapController!,
              peer.telemetry!,
              avatarPhoto: peer.avatarPhoto,
            ));
          }
        }
      }
      _maybeFocusFriendFallback();
    } catch (_) {}
  }

  void _maybeFocusFriendFallback() {
    if (_hasCenteredOnUser || _myCurrentPosition != null) return;
    if (_locationReadiness?.isGranted ?? true) return;
    final target = _activeFriendData;
    final controller = _mapController;
    if (target == null || controller == null || !_styleLoaded) return;
    _hasCenteredOnUser = true;
    unawaited(controller.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(target.lat, target.lng),
        AppConstants.defaultZoom,
      ),
    ));
  }

  Future<void> _checkForUpdates() async {
    _lastUpdateCheckAt = DateTime.now();
    try {
      final snapshot = await _updateService.checkAll();
      if (!mounted || !snapshot.hasAnyUpdate) return;
      setState(() => _updateSnapshot = snapshot);
    } catch (_) {}
  }

  Future<void> _applyOtaUpdate() async {
    await _scratchService.persistNow();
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
        _sessionToken = credential.token;
        _config.myId = credential.userId;
      });
      _connectSocket();
      unawaited(_syncMutualFriends());
      unawaited(_syncCloudState(credential.token));
      if (_myProfile.cleanNickname != null ||
          _myProfile.avatarColor != 0 ||
          _myProfile.hasPhoto) {
        unawaited(_profileService.syncRemote(
            token: credential.token, profile: _myProfile));
      }
      final pending = _pendingInviteCode;
      if (pending != null) {
        _pendingInviteCode = null;
        unawaited(_acceptInviteAndNotify(pending));
      }
    } catch (_) {
      if (mounted) setState(() => _isConnected = false);
    }
  }

  Future<void> _resolveInitialLocation() async {
    final cached = await _locationService.getLastKnownFix();
    if (mounted && cached != null && _myCurrentPosition == null) {
      _myCurrentPosition = cached;
      _userInitialLatLng ??= LatLng(cached.latitude, cached.longitude);
      _applyUserPosition(cached, center: true);
    }

    final pos = await _locationService.getCurrentLocation();
    if (!mounted) return;
    if (pos == null) {
      _locatingTimeoutTimer?.cancel();
      if (_isLocating) setState(() => _isLocating = false);
      return;
    }

    final movedFar = cached != null &&
        Geolocator.distanceBetween(
              cached.latitude,
              cached.longitude,
              pos.latitude,
              pos.longitude,
            ) >
            35;
    _myCurrentPosition = pos;
    _userInitialLatLng ??= LatLng(pos.latitude, pos.longitude);
    if (movedFar) _hasCenteredOnUser = false;
    _applyUserPosition(pos, center: true);
  }

  void _applyUserPosition(Position pos, {required bool center}) {
    if (!pos.latitude.isFinite || !pos.longitude.isFinite) return;
    _locatingTimeoutTimer?.cancel();
    if (_isLocating && mounted) {
      setState(() => _isLocating = false);
    }

    final speedKmh = Formatters.toKmh(pos.speed);
    if (mounted &&
        ((speedKmh - _mySpeedKmh).abs() >= 1.0 ||
            (speedKmh >= 2.0) != (_mySpeedKmh >= 2.0))) {
      setState(() => _mySpeedKmh = speedKmh);
    } else {
      _mySpeedKmh = speedKmh;
    }

    final unlocked = _scratchService.recordLocation(pos.latitude, pos.longitude);
    _evaluateHangout();
    unawaited(_checkAutoStopCapture(pos));

    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;

    final target = LatLng(pos.latitude, pos.longitude);
    final safeAccuracy =
        (pos.accuracy.isFinite && pos.accuracy > 0) ? pos.accuracy : 12.0;
    // Keep MapLibre's location component fed with valid non-negative accuracy,
    // and mirror it onto a GeoJSON self-puck layer so the user marker never disappears.
    unawaited(_pushManualLocation(
        controller,
        ManualLocationUpdate(
          target: target,
          horizontalAccuracy: safeAccuracy,
          altitude: pos.altitude,
          bearing: pos.heading.isFinite && pos.heading >= 0 && pos.heading <= 360
              ? pos.heading
              : null,
          speed: pos.speed.isFinite && pos.speed >= 0 ? pos.speed : null,
          timestamp: pos.timestamp,
        )));
    unawaited(_syncHeadingConeLayer(pos));
    unawaited(_syncSelfPuckLayer(pos));
    unawaited(_syncSelfAvatarMarker(pos, speedKmh));
    _updateMovingPulse(speedKmh);
    if (unlocked && _scratchModeActive) {
      unawaited(_syncScratchFogLayer());
    }
    if (center && !_hasCenteredOnUser) {
      _hasCenteredOnUser = true;
      unawaited(controller.animateCamera(
          CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom)));
    }
  }

  Future<void> _syncSelfPuckLayer(Position pos) async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    final geo = LocationService.buildSelfPuckGeoJson(
      lat: pos.latitude,
      lng: pos.longitude,
    );
    try {
      if (!_selfPuckLayerReady) {
        await controller.addGeoJsonSource(_selfPuckSourceId, geo);
        await controller.addCircleLayer(
          _selfPuckSourceId,
          _selfHaloLayerId,
          const CircleLayerProperties(
            circleColor: '#38BDF8',
            circleRadius: 21.0,
            circleOpacity: 0.22,
            circleStrokeColor: '#38BDF8',
            circleStrokeWidth: 1.4,
            circleStrokeOpacity: 0.48,
            circlePitchAlignment: 'map',
          ),
        );
        await controller.addCircleLayer(
          _selfPuckSourceId,
          _selfCoreLayerId,
          const CircleLayerProperties(
            circleColor: '#2563EB',
            circleRadius: 8.0,
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 3.0,
            circlePitchAlignment: 'map',
          ),
        );
        _selfPuckLayerReady = true;
      } else {
        await controller.setGeoJsonSource(_selfPuckSourceId, geo);
      }
    } catch (_) {}
  }

  Future<void> _syncSelfAvatarMarker(Position pos, double speedKmh) async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    await _markerService.updateSelfMarker(
      controller,
      lat: pos.latitude,
      lng: pos.longitude,
      profile: _myProfile,
      fallbackId: _config.myId,
      speedKmh: speedKmh,
    );
  }

  void _updateMovingPulse(double speedKmh) {
    final isMoving = speedKmh >= 4.0;
    if (!isMoving) {
      if (_selfPulseTimer != null) {
        _selfPulseTimer?.cancel();
        _selfPulseTimer = null;
        _selfPulseExpanded = false;
        final controller = _mapController;
        if (controller != null && _styleLoaded && _selfPuckLayerReady) {
          unawaited(controller.setLayerProperties(
            _selfHaloLayerId,
            const CircleLayerProperties(
              circleColor: '#38BDF8',
              circleRadius: 21.0,
              circleOpacity: 0.22,
              circleStrokeColor: '#38BDF8',
              circleStrokeOpacity: 0.48,
            ),
          ));
        }
      }
      return;
    }
    _selfPulseTimer ??= Timer.periodic(
      const Duration(milliseconds: 900),
      (_) {
        final controller = _mapController;
        if (!mounted ||
            controller == null ||
            !_styleLoaded ||
            !_selfPuckLayerReady) {
          return;
        }
        _selfPulseExpanded = !_selfPulseExpanded;
        unawaited(controller.setLayerProperties(
          _selfHaloLayerId,
          CircleLayerProperties(
            circleColor: '#10B981',
            circleRadius: _selfPulseExpanded ? 31.0 : 21.0,
            circleOpacity: _selfPulseExpanded ? 0.38 : 0.16,
            circleStrokeColor: '#10B981',
            circleStrokeOpacity: _selfPulseExpanded ? 0.65 : 0.35,
          ),
        ));
      },
    );
  }

  Future<void> _checkAutoStopCapture(Position pos) async {
    final speedKmh = Formatters.toKmh(pos.speed);
    final det = _hangoutService.evaluateAutoStop(
      lat: pos.latitude,
      lng: pos.longitude,
      speedKmh: speedKmh,
    );
    if (det == null || _capturingAutoStop) return;
    _capturingAutoStop = true;
    try {
      String spotName =
          'Điểm dừng ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}';
      String category = 'spot';
      final token = _sessionToken;
      if (token != null && !det.isDurationUpdate) {
        final pois = await _hangoutService.fetchNearbyPois(
          token: token,
          lat: det.lat,
          lng: det.lng,
        );
        if (pois.isNotEmpty) {
          spotName = pois.first.name;
          category = pois.first.category;
        }
      }
      final saved = await _hangoutService.saveCheckin(
        placeName: spotName,
        category: category,
        lat: det.lat,
        lng: det.lng,
        withFriendName: _activeHangout?.friendName,
        durationMinutes: det.durationMinutes,
        isAutoCaptured: true,
      );
      if (!mounted) return;
      setState(() {});
      unawaited(_syncVisitedPinsLayer());
      if (token != null) {
        unawaited(_hangoutService.pushCloudSync(
          token: token,
          scratchCells: _scratchService.exportEncodedCells(),
        ));
      }
      if (!det.isDurationUpdate && !_isInBackground) {
        ToastService.show(
          context,
          message: 'Đã lưu nơi vừa ghé: ${saved.placeName}',
          icon: Icons.place_rounded,
        );
      }
    } finally {
      _capturingAutoStop = false;
    }
  }

  Future<void> _syncVisitedPinsLayer() async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    final geo = HangoutCheckinService.buildVisitedPinsGeoJson(
      _hangoutService.savedCheckins,
    );
    try {
      if (!_visitedPinsLayerReady) {
        await controller.addGeoJsonSource(_visitedPinsSourceId, geo);
        await controller.addCircleLayer(
          _visitedPinsSourceId,
          _visitedPinsCircleLayerId,
          CircleLayerProperties(
            circleColor: [Expressions.get, 'color'],
            circleRadius: 7.5,
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 2.5,
            circlePitchAlignment: 'map',
          ),
        );
        await controller.addSymbolLayer(
          _visitedPinsSourceId,
          _visitedPinsLabelLayerId,
          SymbolLayerProperties(
            textField: [Expressions.get, 'label'],
            textFont: const ['Noto Sans Regular'],
            textSize: 11.0,
            textColor: _isHybridMap ? '#F8FAFC' : '#0F172A',
            textHaloColor: _isHybridMap ? '#0F172A' : '#FFFFFF',
            textHaloWidth: 2.0,
            textOffset: const [0.0, 1.5],
          ),
          minzoom: 12.0,
        );
        _visitedPinsLayerReady = true;
      } else {
        await controller.setGeoJsonSource(_visitedPinsSourceId, geo);
      }
    } catch (_) {}
  }

  void _evaluateHangout() {
    final myPos = _myCurrentPosition;
    if (myPos == null) return;
    final next = _hangoutService.evaluateProximity(
      myLat: myPos.latitude,
      myLng: myPos.longitude,
      friendsTelemetry: _friendsTelemetry,
    );
    if (mounted && next?.friendId != _activeHangout?.friendId) {
      setState(() => _activeHangout = next);
    }
  }

  Future<void> _syncHeadingConeLayer(Position pos) async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    if (!pos.heading.isFinite || pos.heading < 0 || pos.heading > 360) return;
    final geo = ScratchMapService.buildHeadingConeGeoJson(
      center: LatLng(pos.latitude, pos.longitude),
      headingDeg: pos.heading,
      zoom: _currentZoom,
    );
    try {
      if (!_headingLayerReady) {
        await controller.addGeoJsonSource(_headingSourceId, geo);
        await controller.addFillLayer(
          _headingSourceId,
          _headingLayerId,
          const FillLayerProperties(
            fillColor: '#38BDF8',
            fillOpacity: 0.24,
            fillAntialias: true,
          ),
        );
        _headingLayerReady = true;
      } else {
        await controller.setGeoJsonSource(_headingSourceId, geo);
      }
    } catch (_) {}
  }

  Future<void> _syncScratchFogLayer() async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    if (!_scratchModeActive) {
      if (_scratchLayerReady) {
        try {
          await controller.removeLayer(_scratchLayerId);
        } catch (_) {}
        try {
          await controller.removeSource(_scratchSourceId);
        } catch (_) {}
        _scratchLayerReady = false;
      }
      return;
    }
    final geo = _scratchService.buildFogGeoJson();
    try {
      if (!_scratchLayerReady) {
        await controller.addGeoJsonSource(_scratchSourceId, geo);
        await controller.addFillLayer(
          _scratchSourceId,
          _scratchLayerId,
          const FillLayerProperties(
            fillColor: '#1D4ED8',
            fillOpacity: 0.42,
            fillAntialias: true,
          ),
        );
        _scratchLayerReady = true;
      } else {
        await controller.setGeoJsonSource(_scratchSourceId, geo);
      }
    } catch (_) {}
  }

  Future<Offset?> _latLngToLogicalOffset(LatLng target) async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return null;
    final dpr = (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        ? MediaQuery.devicePixelRatioOf(context)
        : 1.0;
    try {
      final point = await controller.toScreenLocation(target);
      return Offset(point.x / dpr, point.y / dpr);
    } catch (_) {
      return null;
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
        final isEco = _locationService.ecoMode.value;
        final minInterval = safeSpeed >= 3.0
            ? const Duration(seconds: 1)
            : (isEco ? const Duration(seconds: 20) : const Duration(seconds: 6));
        final now = DateTime.now();
        if (_lastTelemetrySentAt == null ||
            now.difference(_lastTelemetrySentAt!) >= minInterval) {
          _lastTelemetrySentAt = now;
          final explicitTarget = _mutualFriendIds.isEmpty ? _config.friendId : null;
          if (_isConnected && !_isInBackground) {
            _socketService.sendLocation(telemetry, targetId: explicitTarget);
          } else if (_sessionToken != null) {
            unawaited(_locationService.sendBackgroundPing(
              token: _sessionToken!,
              data: telemetry,
              targetId: explicitTarget,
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
        _friendExpiryTimers[data.userId]?.cancel();
        _friendExpiryTimers[data.userId] = Timer(const Duration(seconds: 45), () {
          if (!mounted) return;
          setState(() => _friendsTelemetry.remove(data.userId));
          if (_mapController != null) {
            _markerService.clearFriendMarker(_mapController!, data.userId);
          }
        });
        setState(() {
          _friendsTelemetry[data.userId] = data;
          if (_config.friendId == AppConstants.defaultFriendId) {
            _config.friendId = data.userId;
          }
        });
        _evaluateHangout();
        _maybeFocusFriendFallback();
        if (_mapController != null) {
          _markerService.updateFriendMarker(
            _mapController!,
            data,
            avatarPhoto: _friendProfiles[data.userId]?.avatarPhoto,
          );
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
        final senderLabel =
            _friendProfiles[msg.fromUserId]?.displayNameOr(msg.fromName) ??
                msg.fromName;
        unawaited(ChatHistoryService.instance.recordIncoming(
          peerId: msg.fromUserId,
          text: msg.text,
          isQuickAction: msg.isQuickAction,
          timestamp: msg.timestamp,
        ));
        unawaited(LocalNotificationService.instance.pushEvent(
          type: AppNotificationType.chat,
          title: 'Tin nhắn từ $senderLabel',
          body: msg.text,
          senderId: msg.fromUserId,
          showSystemBanner: _isInBackground,
        ));
        if (!_isInBackground) {
          unawaited(HapticMotionService.instance.tapMedium());
          ToastService.show(
            context,
            message: '$senderLabel: ${msg.text}',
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
        if (event.accepted) {
          unawaited(_syncMutualFriends());
        }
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
          final friendTele = _friendsTelemetry[event.fromUserId];
          _triggerVisualNudge(
            color: AppColors.skyGlow,
            originLatLng: friendTele != null
                ? LatLng(friendTele.lat, friendTele.lng)
                : null,
          );
          ToastService.show(
            context,
            message: '${event.displayName} vừa huých rung máy bạn!',
            icon: Icons.vibration_rounded,
          );
        }
      },
      onFriendProfile: (update) {
        if (!mounted || update.userId.isEmpty) return;
        setState(() {
          final existing = _friendProfiles[update.userId];
          _friendProfiles[update.userId] = UserProfile(
            nickname: update.nickname,
            avatarColor: update.avatarColor,
            avatarPhoto: update.hasPhotoField
                ? update.avatarPhoto
                : existing?.avatarPhoto,
            statusText: update.statusText,
          );
          final prev = _friendsTelemetry[update.userId];
          if (prev != null) {
            _friendsTelemetry[update.userId] = prev.copyWithProfile(
              nickname: update.nickname,
              avatarColor: update.avatarColor,
              statusText: update.statusText,
            );
          }
        });
        final updatedTelemetry = _friendsTelemetry[update.userId];
        if (_mapController != null && updatedTelemetry != null) {
          unawaited(_markerService.updateFriendMarker(
            _mapController!,
            updatedTelemetry,
            avatarPhoto: _friendProfiles[update.userId]?.avatarPhoto,
          ));
        }
      },
      onSharedCheckin: (shared) {
        if (!mounted) return;
        unawaited(_hangoutService.mergeRemoteCheckins([shared.checkin.toJson()]));
        if (!_isInBackground) {
          unawaited(HapticMotionService.instance.vibratePing());
          ToastService.show(
            context,
            message:
                '${shared.checkin.withFriendName ?? "Bạn bè"} vừa gắn địa điểm: ${shared.checkin.placeName}',
            icon: Icons.add_location_alt_rounded,
          );
        }
      },
    );
  }

  void _triggerVisualNudge({
    Color color = AppColors.skyGlow,
    LatLng? originLatLng,
  }) {
    _hudShakeController.shake(amplitude: 16);
    if (originLatLng == null) {
      _shockwaveController.pulse(color: color);
    } else {
      unawaited(() async {
        final offset = await _latLngToLogicalOffset(originLatLng);
        if (mounted) {
          _shockwaveController.pulse(color: color, origin: offset);
        }
      }());
    }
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
    if ((position.zoom - _currentZoom).abs() >= 0.35) {
      _currentZoom = position.zoom;
      final pos = _myCurrentPosition;
      if (pos != null) unawaited(_syncHeadingConeLayer(pos));
    } else {
      _currentZoom = position.zoom;
    }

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

  Future<void> _hideIosMapOrnaments() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      await _ornamentsChannel.invokeMethod<bool>('hideAttribution');
    } catch (_) {}
  }

  void _focusFriendOnMap(String friendId) {
    final tele = _friendsTelemetry[friendId];
    if (tele == null) return;
    unawaited(HapticMotionService.instance.selection());
    setState(() => _focusedFriendId = friendId);
    unawaited(_mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(tele.lat, tele.lng), 16.8),
    ));
  }

  void _exitFriendFocus() {
    if (_focusedFriendId == null) return;
    setState(() => _focusedFriendId = null);
  }

  void _onMapSymbolTapped(Symbol symbol) {
    final friendId = _markerService.friendIdForSymbol(symbol);
    if (friendId != null) {
      _focusFriendOnMap(friendId);
    }
  }

  void _sendNudge(String targetId) {
    final myDisplay = _myProfile.displayNameOr(_config.myId);
    final sent = _socketService.sendNudge(
      myId: _config.myId,
      targetId: targetId,
      displayName: myDisplay,
    );
    final targetDisplay = _friendProfiles[targetId]?.displayNameOr(targetId) ??
        targetId;
    if (sent) {
      final friendTele = _friendsTelemetry[targetId];
      if (friendTele != null) {
        unawaited(() async {
          final origin = await _latLngToLogicalOffset(
              LatLng(friendTele.lat, friendTele.lng));
          if (mounted) {
            _shockwaveController.pulse(
                color: AppColors.accentBlue, origin: origin);
          }
        }());
      } else {
        _shockwaveController.pulse(color: AppColors.accentBlue);
      }
      unawaited(HapticMotionService.instance.vibratePing());
    } else {
      _hudShakeController.shake(amplitude: 9);
      unawaited(HapticMotionService.instance.vibrateError());
    }
    ToastService.show(
      context,
      message: sent
          ? 'Đã gửi rung huých tới $targetDisplay!'
          : 'Chưa kết nối server để gửi huých.',
      icon: Icons.vibration_rounded,
    );
  }

  Future<void> _recenterOnUser() async {
    unawaited(HapticMotionService.instance.selection());

    var permission = await _locationService.permissionStatus();
    if (permission == LocationPermission.denied) {
      await _locationService.requestPermissionOnce();
      permission = await _locationService.permissionStatus();
    }
    if (permission == LocationPermission.deniedForever) {
      unawaited(_refreshLocationReadiness());
      if (!mounted) return;
      ToastService.show(
        context,
        message: 'Hãy bật quyền Vị trí trong Cài đặt để định vị',
        icon: Icons.gps_fixed_outlined,
      );
      unawaited(_locationService.openPermissionSettings());
      return;
    }

    final granted = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
    if (!granted) {
      unawaited(_refreshLocationReadiness());
      if (mounted) {
        ToastService.show(
          context,
          message: 'Cần cấp quyền Vị trí để khóa tọa độ của bạn',
          icon: Icons.gps_fixed_outlined,
        );
      }
      return;
    }

    final svcEnabled = await _locationService.serviceEnabled();
    if (!svcEnabled) {
      unawaited(_refreshLocationReadiness());
      if (!mounted) return;
      ToastService.show(
        context,
        message: 'Hãy bật Dịch vụ định vị (GPS) trên thiết bị',
        icon: Icons.gps_fixed_outlined,
      );
      unawaited(_locationService.openLocationSettings());
      return;
    }

    unawaited(_refreshLocationReadiness());

    final nextBackground = permission == LocationPermission.always;
    if (!_locationService.isTracking || nextBackground != _backgroundEnabled) {
      _backgroundEnabled = nextBackground;
      _startTrackingStream();
    }

    if (_myCurrentPosition != null && _mapController != null) {
      final pos = _myCurrentPosition!;
      final target = LatLng(pos.latitude, pos.longitude);
      _applyUserPosition(pos, center: false);
      unawaited(_mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(target, AppConstants.defaultZoom)));
      if (mounted) {
        ToastService.show(context,
            message: 'Đã định vị vị trí của bạn',
            icon: Icons.my_location_outlined);
      }
      final age = DateTime.now().difference(pos.timestamp).abs();
      if (age > const Duration(seconds: 15)) {
        unawaited(() async {
          final fresh = await _locationService.getCurrentLocation();
          if (!mounted || fresh == null) return;
          _myCurrentPosition = fresh;
          _applyUserPosition(fresh, center: false);
          final moved = Geolocator.distanceBetween(
            pos.latitude,
            pos.longitude,
            fresh.latitude,
            fresh.longitude,
          );
          if (moved > 15 && _mapController != null) {
            unawaited(_mapController!.animateCamera(CameraUpdate.newLatLngZoom(
              LatLng(fresh.latitude, fresh.longitude),
              AppConstants.defaultZoom,
            )));
          }
        }());
      }
      return;
    }

    if (mounted) {
      setState(() => _isLocating = true);
      _armLocatingTimeout();
    }
    final pos = await _locationService.getCurrentLocation();
    _locatingTimeoutTimer?.cancel();
    if (!mounted) return;
    setState(() => _isLocating = false);

    if (pos != null && _mapController != null) {
      _myCurrentPosition = pos;
      _userInitialLatLng ??= LatLng(pos.latitude, pos.longitude);
      _hasCenteredOnUser = false;
      _applyUserPosition(pos, center: true);
      ToastService.show(context,
          message: 'Đã khóa vị trí thực tế',
          icon: Icons.gps_fixed_outlined);
    } else {
      ToastService.show(
        context,
        message: 'Chưa bắt được tín hiệu GPS, hãy thử lại ở nơi thoáng hơn',
        icon: Icons.gps_fixed_outlined,
      );
    }
  }

  void _openChat({String? initialFriendId}) {
    final preferredId = initialFriendId ??
        (_friendsTelemetry.containsKey(_config.friendId) ||
                _mutualFriendIds.contains(_config.friendId)
            ? _config.friendId
            : null);
    showSpatialSheet<void>(
      context: context,
      builder: (_) => ChatSheet(
        friendIds: _mutualFriendIds,
        initialFriendId: preferredId,
        friendsTelemetry: Map<String, TelemetryData>.from(_friendsTelemetry),
        friendProfiles: Map<String, UserProfile>.from(_friendProfiles),
        onNudgeFriend: _sendNudge,
        onOpenFriends: _openFriends,
        onSendMessage: (targetId, text, {bool isQuickAction = false}) {
          final sent = _socketService.sendChat(
            myId: _config.myId,
            text: text,
            targetId: targetId,
            isQuickAction: isQuickAction,
          );
          if (!sent) {
            ToastService.show(
              context,
              message: 'Chưa kết nối server để gửi tin.',
              icon: Icons.cloud_off_rounded,
            );
          }
          return sent;
        },
      ),
    );
  }

  void _openNotifications() {
    LocalNotificationService.instance.markAllRead();
    showSpatialSheet<void>(
      context: context,
      builder: (_) => NotificationSheet(
        onSelectSender: (senderId) {
          setState(() => _config.friendId = senderId);
          final label =
              _friendProfiles[senderId]?.displayNameOr(senderId) ?? senderId;
          ToastService.show(
            context,
            message: 'Đang theo dõi: $label',
            icon: Icons.person_pin_circle_rounded,
          );
        },
        onQuickConnect: _openFriends,
      ),
    );
  }

  void _openFriends() {
    showSpatialSheet<void>(
      context: context,
      builder: (_) => FriendsSheet(
        myId: _config.myId,
        myProfile: _myProfile,
        currentFriendId: _config.friendId,
        sessionToken: _sessionToken,
        mutualFriendIds: _mutualFriendIds,
        friendsTelemetry: Map<String, TelemetryData>.from(_friendsTelemetry),
        friendProfiles: Map<String, UserProfile>.from(_friendProfiles),
        onSelectFriendId: (friendId) {
          setState(() => _config.friendId = friendId);
          if (_sessionToken != null) {
            unawaited(_profileService.recordProfileView(
              token: _sessionToken!,
              targetId: friendId,
            ));
          }
          final target = _friendsTelemetry[friendId];
          if (target != null) {
            _mapController?.animateCamera(
              CameraUpdate.newLatLngZoom(
                  LatLng(target.lat, target.lng), AppConstants.defaultZoom),
            );
          }
        },
        onNudgeFriend: _sendNudge,
        onOpenProfile: _openSettings,
        onAcceptInviteCode: _acceptInviteAndNotify,
        onRemoveFriend: (friendId) async {
          final token = _sessionToken;
          if (token == null) return;
          final next = await _inviteService.removeFriend(
            token: token,
            friendId: friendId,
          );
          if (!mounted) return;
          setState(() {
            _mutualFriendIds = next;
            _friendsTelemetry.remove(friendId);
          });
          if (_mapController != null) {
            unawaited(_markerService.clearFriendMarker(_mapController!, friendId));
          }
        },
      ),
    );
  }

  Future<void> _openPlaceCheckin() async {
    Position? pos = _myCurrentPosition;
    if (pos == null) {
      ToastService.show(
        context,
        message: 'Đang chốt tọa độ GPS hiện tại...',
        icon: Icons.gps_fixed_rounded,
      );
      pos = await _locationService.getFreshPreciseLocation();
      if (!mounted) return;
      if (pos == null) {
        ToastService.show(
          context,
          message: 'Chưa bắt được GPS hiện tại. Hãy bật định vị và thử lại.',
          icon: Icons.location_off_rounded,
        );
        return;
      }
      _myCurrentPosition = pos;
      _applyUserPosition(pos, center: true);
    }

    final initialPos = pos;
    final token = _sessionToken;
    showSpatialSheet<void>(
      context: context,
      builder: (_) => PlaceCheckinSheet(
        sessionToken: token,
        activeHangout: _activeHangout,
        lat: initialPos.latitude,
        lng: initialPos.longitude,
        initialAccuracyMeters:
            initialPos.accuracy.isFinite && initialPos.accuracy > 0
                ? initialPos.accuracy
                : null,
        savedCheckins: _hangoutService.savedCheckins,
        onRefreshLocation: () async {
          final fresh = await _locationService.getFreshPreciseLocation();
          if (fresh != null && mounted) {
            _myCurrentPosition = fresh;
            _applyUserPosition(fresh, center: false);
          }
          return fresh;
        },
        onLoadNearbyPoisAt: token == null
            ? null
            : (qLat, qLng) => _hangoutService.fetchNearbyPois(
                  token: token,
                  lat: qLat,
                  lng: qLng,
                ),
        onSavePlace: (spotName, category, saveLat, saveLng) async {
          final hangout = _activeHangout;
          final saved = await _hangoutService.saveCheckin(
            placeName: spotName,
            category: category,
            lat: saveLat,
            lng: saveLng,
            withFriendName: hangout?.friendName,
            durationMinutes: hangout?.duration.inMinutes ?? 0,
          );
          if (token != null) {
            if (hangout != null) {
              unawaited(_hangoutService.shareCheckinWithFriend(
                token: token,
                withFriendId: hangout.friendId,
                checkin: saved,
              ));
            }
            unawaited(_hangoutService.pushCloudSync(
              token: token,
              scratchCells: _scratchService.exportEncodedCells(),
            ));
          }
          if (mounted) {
            setState(() {});
            unawaited(_syncVisitedPinsLayer());
            ToastService.show(
              context,
              message: 'Đã gắn địa điểm "$spotName" vào bản đồ!',
              icon: Icons.add_location_alt_rounded,
            );
          }
        },
      ),
    );
  }

  void _openVisitedPlaces() {
    unawaited(HapticMotionService.instance.vibrateSheetSnap());
    unawaited(_syncVisitedPinsLayer());
    showSpatialSheet<void>(
      context: context,
      builder: (_) => VisitedPlacesSheet(
        places: _hangoutService.savedCheckins,
        darkMode: _isHybridMap,
        onAddPlace: _openPlaceCheckin,
        onSelectPlace: (place) {
          _mapController?.animateCamera(
            CameraUpdate.newLatLngZoom(
              LatLng(place.lat, place.lng),
              17.2,
            ),
          );
        },
        onRenamePlace: (id, nextName) async {
          final ok = await _hangoutService.renamePlace(id, nextName);
          if (mounted && ok) {
            setState(() {});
            unawaited(_syncVisitedPinsLayer());
            final token = _sessionToken;
            if (token != null) {
              unawaited(_hangoutService.pushCloudSync(
                token: token,
                scratchCells: _scratchService.exportEncodedCells(),
              ));
            }
          }
          return ok;
        },
        onDeletePlace: (id) async {
          final ok = await _hangoutService.deletePlace(id);
          if (mounted && ok) {
            setState(() {});
            unawaited(_syncVisitedPinsLayer());
            final token = _sessionToken;
            if (token != null) {
              unawaited(_hangoutService.pushCloudSync(
                token: token,
                scratchCells: _scratchService.exportEncodedCells(),
              ));
            }
          }
          return ok;
        },
        onClearAll: () async {
          await _hangoutService.clearAll();
          if (mounted) {
            setState(() {});
            unawaited(_syncVisitedPinsLayer());
            final token = _sessionToken;
            if (token != null) {
              unawaited(_hangoutService.pushCloudSync(
                token: token,
                scratchCells: _scratchService.exportEncodedCells(),
              ));
            }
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
      _headingLayerReady = false;
      _selfPuckLayerReady = false;
      _visitedPinsLayerReady = false;
      _scratchLayerReady = false;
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
    showSpatialSheet<void>(
      context: context,
      builder: (_) => SettingsDialog(
        config: _config,
        profile: _myProfile,
        inviteCode: _myInviteCode,
        darkMode: _isHybridMap,
        onSaveProfile: _saveMyProfile,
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

  bool get _hasVisibleUpdateBanner =>
      _updateSnapshot != null &&
      _updateSnapshot!.hasAnyUpdate &&
      !_updateBannerDismissed;

  bool get _shouldShowRecoveryBanner =>
      !_scratchModeActive &&
      !_recoveryBannerDismissed &&
      _locationReadiness != null &&
      _locationReadiness!.issue != LocationIssueKind.ready;

  Future<void> _handleLocationRecoveryTap() async {
    final issue = _locationReadiness?.issue ?? LocationIssueKind.permissionDenied;
    switch (issue) {
      case LocationIssueKind.permissionDenied:
        await _recenterOnUser();
        break;
      case LocationIssueKind.permissionDeniedForever:
      case LocationIssueKind.reducedAccuracy:
        await _locationService.openPermissionSettings();
        break;
      case LocationIssueKind.serviceDisabled:
        await _locationService.openLocationSettings();
        break;
      case LocationIssueKind.ready:
        break;
    }
  }

  Widget _buildLocationRecoveryBanner() {
    final issue = _locationReadiness?.issue ?? LocationIssueKind.permissionDenied;
    final (Color accent, String label, String actionLabel) = switch (issue) {
      LocationIssueKind.permissionDenied => (
          AppColors.accentBlue,
          'Chưa cấp quyền Vị trí để định vị bản đồ',
          'Bật quyền',
        ),
      LocationIssueKind.permissionDeniedForever => (
          AppColors.roseAlert,
          'Quyền Vị trí đang bị tắt trong Cài đặt',
          'Mở Cài đặt',
        ),
      LocationIssueKind.serviceDisabled => (
          AppColors.roseAlert,
          'Dịch vụ định vị (GPS) trên máy đang tắt',
          'Bật GPS',
        ),
      LocationIssueKind.reducedAccuracy => (
          const Color(0xFFF59E0B),
          'Định vị gần đúng • Bật Vị trí chính xác để chuẩn từng mét',
          'Chỉnh lại',
        ),
      LocationIssueKind.ready => (AppColors.emeraldPulse, '', ''),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.glassSurfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              issue == LocationIssueKind.permissionDenied
                  ? Icons.gps_fixed_outlined
                  : Icons.error_outline_rounded,
              color: accent,
              size: 16,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textDark,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: _handleLocationRecoveryTap,
            style: TextButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => setState(() => _recoveryBannerDismissed = true),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.close_rounded,
                  size: 16, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildActiveTopBanner() {
    if (_shouldShowRecoveryBanner) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: _buildLocationRecoveryBanner(),
        ),
      );
    }
    if (_hasVisibleUpdateBanner) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: UpdateBanner(
            snapshot: _updateSnapshot!,
            onApplyOta: _applyOtaUpdate,
            onOpenBinary: _updateService.openUpdate,
            onDismiss: () => setState(() => _updateBannerDismissed = true),
          ),
        ),
      );
    }
    if (_activeHangout != null && !_scratchModeActive) {
      return Center(
        child: SpringPressButton(
          onTap: _openPlaceCheckin,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xE60284C7), Color(0xE62563EB)],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x380284C7),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.place_rounded, color: Colors.white, size: 16),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    'Đang gần ${_activeHangout!.friendName} • Gắn địa điểm',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_isLocating && !_scratchModeActive) {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                  color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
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
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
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
      );
    }
    return null;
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

    final activeFriend = _activeFriendData;
    final focusedFriend =
        _focusedFriendId != null ? _friendsTelemetry[_focusedFriendId] : null;
    String? statusChipText;
    IconData? statusChipIcon;
    Color? statusChipColor;
    if (_batteryLevel <= 15) {
      statusChipText = 'Pin yếu $_batteryLevel%';
      statusChipIcon = Icons.battery_alert_rounded;
      statusChipColor = AppColors.roseAlert;
    } else if (_locationService.ecoMode.value) {
      statusChipText = 'GPS Tiết kiệm pin';
      statusChipIcon = Icons.eco_rounded;
      statusChipColor = AppColors.emeraldPulse;
    }
    final profileStatusText = _myProfile.cleanStatusText;
    final hasSubRow = statusChipText != null ||
        (profileStatusText != null && profileStatusText.isNotEmpty);
    final activeTopBanner = _buildActiveTopBanner();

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
              attributionButtonMargins: const math.Point<num>(-1000, -1000),
              attributionButtonColor: Colors.transparent,
              logoViewMargins: const math.Point<num>(-1000, -1000),
              onCameraMove: _updateBearingFromCamera,
              locationSource: const ManualLocationSource(),
              myLocationEnabled: true,
              // GPS mode is unsupported on iOS; the normal puck still renders
              // the live accuracy radar on every supported platform.
              myLocationRenderMode: MyLocationRenderMode.normal,
              onMapCreated: (c) {
                _mapController = c;
                c.onSymbolTapped.add(_onMapSymbolTapped);
                unawaited(_hideIosMapOrnaments());
              },
              onMapClick: (_, __) {
                if (_focusedFriendId != null) {
                  _exitFriendFocus();
                }
              },
              onStyleLoadedCallback: () {
                _styleLoaded = true;
                _headingLayerReady = false;
                _selfPuckLayerReady = false;
                _visitedPinsLayerReady = false;
                _scratchLayerReady = false;
                unawaited(_hideIosMapOrnaments());
                unawaited(_syncVisitedPinsLayer());
                final position = _myCurrentPosition;
                if (position != null) {
                  _applyUserPosition(position, center: true);
                } else {
                  _maybeFocusFriendFallback();
                }
                if (_scratchModeActive) {
                  unawaited(_syncScratchFogLayer());
                }
                final controller = _mapController;
                if (controller != null) {
                  for (final data in _friendsTelemetry.values) {
                    unawaited(_markerService.updateFriendMarker(
                      controller,
                      data,
                      avatarPhoto: _friendProfiles[data.userId]?.avatarPhoto,
                    ));
                  }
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
                // Top Bar
                if (focusedFriend == null)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<List<AppNotificationItem>>(
                      valueListenable: LocalNotificationService.instance.history,
                      builder: (context, items, _) {
                        final unread =
                            items.where((item) => !item.isRead).length;
                        return JiroTopBar(
                          userId: _config.myId,
                          profile: _myProfile,
                          isOnline: _isConnected,
                          darkMode: darkHud,
                          statusChipText: statusChipText,
                          statusChipIcon: statusChipIcon,
                          statusChipColor: statusChipColor,
                          profileStatusText: profileStatusText,
                          onBrandTap: _recenterOnUser,
                          onStatusTap: _openSettings,
                          unreadNotifications: unread,
                          onNotifications: _openNotifications,
                          onProfile: _openSettings,
                        );
                      },
                    ),
                  ),

                if (activeTopBanner != null && focusedFriend == null)
                  Positioned(
                    top: safeAreaTop + (hasSubRow ? 102 : 70),
                    left: 16,
                    right: 16,
                    child: activeTopBanner,
                  ),

                // Live self speed pill (km/h)
                if (_myCurrentPosition != null &&
                    !_scratchModeActive &&
                    focusedFriend == null)
                  Positioned(
                    top: safeAreaTop +
                        (hasSubRow ? 104 : 72) +
                        (activeTopBanner != null ? 58 : 0),
                    left: 16,
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: darkHud
                              ? const Color(0xCC0F172A)
                              : const Color(0xEBF8FAFC),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _mySpeedKmh >= 4.0
                                ? AppColors.emeraldPulse.withValues(alpha: 0.55)
                                : (darkHud
                                    ? const Color(0x33FFFFFF)
                                    : const Color(0x330F172A)),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1E0F172A),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: _mySpeedKmh >= 4.0
                                    ? AppColors.emeraldPulse
                                    : AppColors.accentBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${_mySpeedKmh.toInt()} km/h',
                              style: TextStyle(
                                color: darkHud
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Right Vertical Tool Rail + Compass Reset
                if (!_scratchModeActive && focusedFriend == null)
                  Positioned(
                    right: 14,
                    bottom: dockBottom + 104,
                    child: JiroFloatingActions(
                      onSearch: _openPlaceCheckin,
                      isHybrid: _isHybridMap,
                      isLocating: _isLocating,
                      isLocationLocked: _myCurrentPosition != null,
                      onToggleLayer: _toggleMapLayer,
                      onRecenter: _recenterOnUser,
                      cameraBearingDeg: _cameraBearingDeg,
                      onResetNorth: _resetMapNorth,
                    ),
                  ),

                // Friend Telemetry Card (clear of right rail and bottom dock)
                if (activeFriend != null &&
                    !_scratchModeActive &&
                    focusedFriend == null)
                  Positioned(
                    left: 16,
                    right: 78,
                    bottom: dockBottom + 104,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FriendStatusCard(
                        data: activeFriend,
                        avatarPhoto:
                            _friendProfiles[activeFriend.userId]?.avatarPhoto,
                        darkMode: darkHud,
                        onTap: () => _focusFriendOnMap(activeFriend.userId),
                        onNudge: () => _sendNudge(activeFriend.userId),
                      ),
                    ),
                  ),

                // Unified Bottom Frosted Pill Dock
                if (!_scratchModeActive && focusedFriend == null)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: dockBottom,
                    child: Center(
                      child: ValueListenableBuilder<int>(
                        valueListenable: ChatHistoryService.instance.version,
                        builder: (context, _, __) {
                          return JiroBottomActions(
                            darkMode: darkHud,
                            unreadChats: ChatHistoryService.instance.totalUnread,
                            onPlaces: _openVisitedPlaces,
                            onChat: () => _openChat(),
                            onFriends: _openFriends,
                          );
                        },
                      ),
                    ),
                  ),

                // Friend Focus HUD (Phase 1 & 2)
                if (focusedFriend != null)
                  Positioned.fill(
                    child: FriendFocusHud(
                      data: focusedFriend,
                      avatarPhoto:
                          _friendProfiles[focusedFriend.userId]?.avatarPhoto,
                      myLat: _myCurrentPosition?.latitude,
                      myLng: _myCurrentPosition?.longitude,
                      darkMode: darkHud,
                      onClose: _exitFriendFocus,
                      onNudge: () => _sendNudge(focusedFriend.userId),
                      onOpenChat: () =>
                          _openChat(initialFriendId: focusedFriend.userId),
                      onFocusCamera: () =>
                          _focusFriendOnMap(focusedFriend.userId),
                      onSendQuickMessage: (text) async {
                        final sent = _socketService.sendChat(
                          myId: _config.myId,
                          targetId: focusedFriend.userId,
                          text: text,
                        );
                        if (sent) {
                          unawaited(ChatHistoryService.instance.recordOutgoing(
                            peerId: focusedFriend.userId,
                            text: text,
                          ));
                          if (mounted) {
                            ToastService.show(
                              context,
                              message:
                                  'Đã gửi tới ${focusedFriend.displayLabel}',
                              icon: Icons.send_rounded,
                            );
                          }
                        } else if (mounted) {
                          ToastService.show(
                            context,
                            message: 'Chưa kết nối server để gửi tin.',
                            icon: Icons.wifi_off_rounded,
                          );
                        }
                        return sent;
                      },
                      onSendReaction: (emoji, label) {
                        unawaited(HapticMotionService.instance.vibratePing());
                        final text = '$emoji $label';
                        final sent = _socketService.sendChat(
                          myId: _config.myId,
                          targetId: focusedFriend.userId,
                          text: text,
                          isQuickAction: true,
                        );
                        if (sent) {
                          unawaited(ChatHistoryService.instance.recordOutgoing(
                            peerId: focusedFriend.userId,
                            text: text,
                          ));
                        }
                        unawaited(() async {
                          final origin = await _latLngToLogicalOffset(
                            LatLng(focusedFriend.lat, focusedFriend.lng),
                          );
                          if (mounted) {
                            _shockwaveController.pulse(
                              color: AppColors.accentBlue,
                              origin: origin,
                            );
                          }
                        }());
                      },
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
