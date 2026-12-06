import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../services/contacts_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/location_service.dart';
import '../../services/notification_permission_service.dart';
import '../widgets/jiro_icons.dart';
import '../widgets/tactile_motion.dart';
import 'map_screen.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  static const _permissionAskedKey = 'location_permission_prompted_v3';
  static const _notificationAskedKey = 'notification_permission_prompted_v3';
  bool _busy = true;
  Timer? _splashTimer;
  bool _splashElapsed = false;
  bool _startupChecked = false;
  bool _readyToOpenMap = false;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(const Duration(milliseconds: 1550), () {
      _splashElapsed = true;
      _maybeLeaveSplash();
    });
    _loadStartupState();
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadStartupState() async {
    final preferences = await SharedPreferences.getInstance();
    final asked = preferences.getBool(_permissionAskedKey) ?? false;
    final permission = await LocationService().permissionStatus();
    final locationEnabled = await LocationService().serviceEnabled();
    final locationGranted = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;

    _startupChecked = true;
    _readyToOpenMap = asked || (locationGranted && locationEnabled);
    _maybeLeaveSplash();
  }

  void _maybeLeaveSplash() {
    if (!mounted || !_splashElapsed || !_startupChecked) return;
    if (_readyToOpenMap) {
      _openMap();
      return;
    }
    setState(() {
      _busy = false;
    });
  }

  void _openMap() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 680),
        pageBuilder: (_, animation, secondaryAnimation) => const MapScreen(),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          final curve =
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curve,
            child: ScaleTransition(
              scale: Tween<double>(begin: 1.07, end: 1.0).animate(curve),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) return const _BrandSplash();
    return PermissionReactorIntro(
      onFinished: _openMap,
      permissionAskedKey: _permissionAskedKey,
      notificationAskedKey: _notificationAskedKey,
    );
  }
}

class _BrandSplash extends StatefulWidget {
  const _BrandSplash();

  @override
  State<_BrandSplash> createState() => _BrandSplashState();
}

class _BrandSplashState extends State<_BrandSplash>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _ambientController;
  bool _lockHapticFired = false;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..addListener(_onIntroTick);
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
    _introController.forward();
  }

  void _onIntroTick() {
    if (!_lockHapticFired && _introController.value >= 0.54) {
      _lockHapticFired = true;
      unawaited(HapticMotionService.instance.tapMedium());
    }
  }

  @override
  void dispose() {
    _introController.removeListener(_onIntroTick);
    _introController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.06),
              radius: 1.15,
              colors: [
                Color(0xFF0E2954),
                Color(0xFF071630),
                Color(0xFF030A18),
              ],
            ),
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([_introController, _ambientController]),
            builder: (context, _) {
              final intro = _introController.value;
              final ambient = _ambientController.value;

              // Staged curves
              final lockBurst =
                  ((intro - 0.52) / 0.42).clamp(0.0, 1.0);
              final logoScaleT =
                  ((intro - 0.16) / 0.56).clamp(0.0, 1.0);
              final logoScale = Curves.easeOutBack.transform(logoScaleT);
              final logoOpacity = (intro / 0.25).clamp(0.0, 1.0);

              final titleT = Curves.easeOutCubic
                  .transform(((intro - 0.42) / 0.36).clamp(0.0, 1.0));
              final subtitleT = Curves.easeOut
                  .transform(((intro - 0.56) / 0.30).clamp(0.0, 1.0));
              final pillT = Curves.easeOutCubic
                  .transform(((intro - 0.66) / 0.28).clamp(0.0, 1.0));

              final shimmerPhase = (ambient * 1.4) % 1.0;

              return Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SpatialRadarPainter(
                        intro: intro,
                        ambient: ambient,
                        lockBurst: lockBurst,
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Opacity(
                            opacity: logoOpacity,
                            child: Transform.scale(
                              scale: 0.52 + 0.48 * logoScale,
                              child: Container(
                                width: 124,
                                height: 124,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF38BDF8)
                                          .withValues(alpha: 0.42 + 0.18 * math.sin(ambient * math.pi * 2)),
                                      blurRadius: 46,
                                      spreadRadius: 6,
                                    ),
                                    BoxShadow(
                                      color: const Color(0xFF2563EB)
                                          .withValues(alpha: 0.35),
                                      blurRadius: 72,
                                      spreadRadius: 12,
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: _BrandIcon(size: 112),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Transform.translate(
                            offset: Offset(0, 18 * (1.0 - titleT)),
                            child: Opacity(
                              opacity: titleT,
                              child: ShaderMask(
                                blendMode: BlendMode.srcIn,
                                shaderCallback: (bounds) {
                                  final start = (shimmerPhase * 2.2) - 0.6;
                                  return LinearGradient(
                                    begin: Alignment(start - 0.4, -0.2),
                                    end: Alignment(start + 0.4, 0.2),
                                    colors: const [
                                      Colors.white,
                                      Color(0xFFBAE6FD),
                                      Colors.white,
                                    ],
                                  ).createShader(bounds);
                                },
                                child: Text(
                                  'JIRO MAP',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 8.5 - (3.5 * titleT),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Transform.translate(
                            offset: Offset(0, 10 * (1.0 - subtitleT)),
                            child: Opacity(
                              opacity: subtitleT,
                              child: Text(
                                'Đi cùng nhau, an tâm hơn.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          Transform.translate(
                            offset: Offset(0, 12 * (1.0 - pillT)),
                            child: Opacity(
                              opacity: pillT,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0x660F172A),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: const Color(0x4038BDF8),
                                    width: 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: lockBurst > 0.4
                                            ? AppColors.emeraldPulse
                                            : AppColors.skyGlow,
                                        boxShadow: [
                                          BoxShadow(
                                            color: (lockBurst > 0.4
                                                    ? AppColors.emeraldPulse
                                                    : AppColors.skyGlow)
                                                .withValues(alpha: 0.8),
                                            blurRadius: 8,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      lockBurst > 0.4
                                          ? 'Tín hiệu đã sẵn sàng'
                                          : 'Đang khóa trạm GPS...',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SpatialRadarPainter extends CustomPainter {
  final double intro;
  final double ambient;
  final double lockBurst;

  const _SpatialRadarPainter({
    required this.intro,
    required this.ambient,
    required this.lockBurst,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 42);
    final maxR = math.max(size.width, size.height) * 0.65;

    // 1. Subtle cartographic perspective rings + crosshairs
    final ringFade = (intro / 0.4).clamp(0.0, 1.0);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (int i = 1; i <= 5; i++) {
      final radius = (i * 58.0) * (0.85 + 0.15 * ringFade);
      final alpha = (0.14 - i * 0.02).clamp(0.02, 0.14) * ringFade;
      ringPaint.color = const Color(0xFF38BDF8).withValues(alpha: alpha);
      canvas.drawCircle(center, radius, ringPaint);
    }

    final gridPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.05 * ringFade)
      ..strokeWidth = 0.8;
    canvas.drawLine(
        Offset(0, center.dy), Offset(size.width, center.dy), gridPaint);
    canvas.drawLine(
        Offset(center.dx, 0), Offset(center.dx, size.height), gridPaint);

    // Subtle stylized street diagonals radiating outward
    final roadPaint = Paint()
      ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.06 * ringFade)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final roadPath = Path()
      ..moveTo(center.dx - 220, center.dy - 140)
      ..quadraticBezierTo(
          center.dx - 40, center.dy - 60, center.dx + 240, center.dy - 210)
      ..moveTo(center.dx - 210, center.dy + 220)
      ..quadraticBezierTo(
          center.dx + 30, center.dy + 90, center.dx + 220, center.dy + 130);
    canvas.drawPath(roadPath, roadPaint);

    // 2. Rotating radar sweep cone
    final sweepAngle = (ambient * math.pi * 2) - math.pi / 2;
    final sweepRect = Rect.fromCircle(center: center, radius: maxR * 0.65);
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: 0.0,
        endAngle: math.pi * 0.45,
        transform: GradientRotation(sweepAngle),
        colors: [
          const Color(0x0038BDF8),
          const Color(0xFF38BDF8).withValues(alpha: 0.16 * ringFade),
        ],
      ).createShader(sweepRect);
    canvas.drawCircle(center, maxR * 0.65, sweepPaint);

    // 3. Converging dual beacons ("Bạn & Tôi") orbiting & locking onto center
    final convergeT = Curves.easeInOutCubic
        .transform((intro / 0.56).clamp(0.0, 1.0));
    final orbitRadius = (150.0 * (1.0 - convergeT)) + 68.0;
    final baseTheta = (convergeT * math.pi * 1.4) + (ambient * math.pi * 2 * 0.35);

    _drawBeaconWithTrail(
      canvas,
      center: center,
      radius: orbitRadius,
      angle: baseTheta,
      color: const Color(0xFF38BDF8),
      alpha: (0.95 - lockBurst * 0.15) * ringFade,
    );
    _drawBeaconWithTrail(
      canvas,
      center: center,
      radius: orbitRadius,
      angle: baseTheta + math.pi,
      color: const Color(0xFF10B981),
      alpha: (0.95 - lockBurst * 0.15) * ringFade,
    );

    // 4. Center shockwave burst on lock
    if (lockBurst > 0 && lockBurst < 1.0) {
      final eased = Curves.easeOutCubic.transform(lockBurst);
      for (int i = 0; i < 2; i++) {
        final phase = ((eased - i * 0.16) / 0.84).clamp(0.0, 1.0);
        if (phase <= 0) continue;
        final burstPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (4.5 - i * 1.5) * (1.0 - phase * 0.6)
          ..color = const Color(0xFF38BDF8)
              .withValues(alpha: (1.0 - phase) * (i == 0 ? 0.65 : 0.4));
        canvas.drawCircle(center, 46.0 + maxR * 0.68 * phase, burstPaint);
      }
    }

    // 5. Continuous subtle ambient sonar ring after lock
    final sonarPhase = ambient;
    final sonarPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFF38BDF8)
          .withValues(alpha: (1.0 - sonarPhase) * 0.30 * ringFade);
    canvas.drawCircle(center, 58.0 + 140.0 * sonarPhase, sonarPaint);
  }

  void _drawBeaconWithTrail(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required double angle,
    required Color color,
    required double alpha,
  }) {
    if (alpha <= 0) return;
    final trailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4
      ..color = color.withValues(alpha: alpha * 0.38);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      angle - 0.55,
      0.55,
      false,
      trailPaint,
    );

    final pos = Offset(
      center.dx + math.cos(angle) * radius,
      center.dy + math.sin(angle) * radius,
    );
    final glowPaint = Paint()
      ..color = color.withValues(alpha: alpha * 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(pos, 7.0, glowPaint);

    final corePaint = Paint()..color = color.withValues(alpha: alpha);
    canvas.drawCircle(pos, 4.2, corePaint);

    final whiteCenter = Paint()..color = Colors.white.withValues(alpha: alpha);
    canvas.drawCircle(pos, 1.8, whiteCenter);
  }

  @override
  bool shouldRepaint(covariant _SpatialRadarPainter oldDelegate) =>
      oldDelegate.intro != intro ||
      oldDelegate.ambient != ambient ||
      oldDelegate.lockBurst != lockBurst;
}

class PermissionReactorIntro extends StatefulWidget {
  final VoidCallback onFinished;
  final String permissionAskedKey;
  final String notificationAskedKey;

  const PermissionReactorIntro({
    super.key,
    required this.onFinished,
    required this.permissionAskedKey,
    required this.notificationAskedKey,
  });

  @override
  State<PermissionReactorIntro> createState() => _PermissionReactorIntroState();
}

class _PermissionReactorIntroState extends State<PermissionReactorIntro>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final LocationService _locationService = LocationService();
  final NotificationPermissionService _notifService =
      NotificationPermissionService();
  final ContactsDiscoveryService _contactsService = ContactsDiscoveryService();

  final ShakeController _screenShake = ShakeController();
  final ShockwaveController _shockwave = ShockwaveController();
  final List<ShakeController> _cardShakes =
      List.generate(4, (_) => ShakeController());
  final List<GlobalKey> _cardKeys = List.generate(4, (_) => GlobalKey());

  LocationPermission _locationPermission = LocationPermission.denied;
  bool _locationServiceEnabled = true;
  NotificationPermissionState _notifPermission =
      NotificationPermissionState.denied;
  bool _contactsGranted = false;
  bool _alwaysLocationGranted = false;

  int _currentStep = 0; // 0: Location, 1: Notif, 2: Contacts, 3: Always, 4: Done
  bool _isAutoAsking = false;
  bool _allCompleted = false;
  bool _navigated = false;
  Completer<void>? _resumeCompleter;

  late final AnimationController _entryController;
  late final AnimationController _reactorOrbitController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _reactorOrbitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _fadeAnimation =
        CurvedAnimation(parent: _entryController, curve: Curves.easeOut);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
        CurvedAnimation(parent: _entryController, curve: Curves.easeOutCubic));

    _entryController.forward();
    _initAndStartSequence();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_resumeCompleter != null && !_resumeCompleter!.isCompleted) {
      _resumeCompleter!.complete();
    }
    _entryController.dispose();
    _reactorOrbitController.dispose();
    _screenShake.dispose();
    _shockwave.dispose();
    for (final c in _cardShakes) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _refreshState() async {
    final results = await Future.wait<dynamic>([
      _locationService.permissionStatus(),
      _locationService.serviceEnabled(),
      _notifService.status(),
      _contactsService.hasPermission(),
    ]);
    final locStatus = results[0] as LocationPermission;
    final svcEnabled = results[1] as bool;
    final notifStatus = results[2] as NotificationPermissionState;
    final contactsGranted = results[3] as bool;
    final alwaysGranted = locStatus == LocationPermission.always;
    if (!mounted) return;
    setState(() {
      _locationPermission = locStatus;
      _locationServiceEnabled = svcEnabled;
      _notifPermission = notifStatus;
      _contactsGranted = contactsGranted;
      _alwaysLocationGranted = alwaysGranted;
    });
  }

  bool get _isLocationGranted =>
      _locationPermission == LocationPermission.whileInUse ||
      _locationPermission == LocationPermission.always;

  bool get _isNotifGranted =>
      _notifPermission == NotificationPermissionState.granted;

  int get _grantedCount =>
      (_isLocationGranted ? 1 : 0) +
      (_isNotifGranted ? 1 : 0) +
      (_contactsGranted ? 1 : 0) +
      (_alwaysLocationGranted ? 1 : 0);

  Offset? _cardCenterOffset(int index) {
    final ctx = _cardKeys[index].currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  void _triggerStepFeedback(int step, bool granted) {
    if (!mounted) return;
    final origin = _cardCenterOffset(step);
    if (granted) {
      unawaited(HapticMotionService.instance.vibrateSuccess());
      _cardShakes[step].shake(amplitude: 11);
      _shockwave.pulse(color: AppColors.emeraldPulse, origin: origin);
    } else {
      unawaited(HapticMotionService.instance.vibrateError());
      _cardShakes[step].shake(amplitude: 15);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final pending = _resumeCompleter;
      if (pending != null && !pending.isCompleted) {
        pending.complete();
      }
      unawaited(_handleAppResumed());
    }
  }

  /// iOS `requestAlwaysAuthorization()` (and some system permission sheets)
  /// resolve their Dart Future before the user taps a button on the OS dialog.
  /// Wait until the app returns to `AppLifecycleState.resumed` before advancing.
  Future<void> _waitForForegroundResumeIfInactive() async {
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) {
      final completer = Completer<void>();
      _resumeCompleter = completer;
      await completer.future;
      if (identical(_resumeCompleter, completer)) {
        _resumeCompleter = null;
      }
      // Give CoreLocation a brief moment to commit the selected authorization.
      await Future<void>.delayed(const Duration(milliseconds: 180));
    }
  }

  Future<void> _handleAppResumed() async {
    if (_isAutoAsking || _navigated || !mounted) return;
    final prev = [
      _isLocationGranted,
      _isNotifGranted,
      _contactsGranted,
      _alwaysLocationGranted,
    ];
    await _refreshState();
    if (!mounted || _navigated) return;
    final next = [
      _isLocationGranted,
      _isNotifGranted,
      _contactsGranted,
      _alwaysLocationGranted,
    ];
    for (int i = 0; i < 4; i++) {
      if (!prev[i] && next[i]) {
        _triggerStepFeedback(i, true);
      }
    }
    if (_grantedCount == 4 && !_allCompleted) {
      await _completeReactor();
    }
  }

  Future<void> _completeReactor() async {
    if (!mounted || _allCompleted || _navigated) return;
    setState(() {
      _currentStep = 4;
      _isAutoAsking = false;
      _allCompleted = true;
    });
    unawaited(HapticMotionService.instance.vibrateNudge());
    _screenShake.shake(amplitude: 16);
    _shockwave.pulse(color: AppColors.skyGlow);

    await Future<void>.delayed(const Duration(milliseconds: 780));
    if (mounted) {
      await _onProceed();
    }
  }

  Future<void> _initAndStartSequence() async {
    await _refreshState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _runSequentialChain();
    });
  }

  Future<void> _runSequentialChain() async {
    if (_isAutoAsking || !mounted) return;
    setState(() {
      _isAutoAsking = true;
      _allCompleted = false;
    });
    final prefs = await SharedPreferences.getInstance();

    // Step 0: Location
    if (!mounted) return;
    setState(() => _currentStep = 0);
    unawaited(HapticMotionService.instance.vibratePing());
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (!mounted) return;
    if (!_isLocationGranted &&
        _locationPermission != LocationPermission.deniedForever) {
      await _locationService.requestPermissionOnce();
      await _waitForForegroundResumeIfInactive();
      await prefs.setBool(widget.permissionAskedKey, true);
      await _refreshState();
    }
    _triggerStepFeedback(0, _isLocationGranted);

    // Step 1: Notifications
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    setState(() => _currentStep = 1);
    unawaited(HapticMotionService.instance.vibratePing());
    await Future<void>.delayed(const Duration(milliseconds: 340));
    if (!mounted) return;
    if (!_isNotifGranted &&
        _notifPermission != NotificationPermissionState.permanentlyDenied) {
      await _notifService.request();
      await _waitForForegroundResumeIfInactive();
      await prefs.setBool(widget.notificationAskedKey, true);
      await _refreshState();
    }
    _triggerStepFeedback(1, _isNotifGranted);

    // Step 2: Contacts
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    setState(() => _currentStep = 2);
    unawaited(HapticMotionService.instance.vibratePing());
    await Future<void>.delayed(const Duration(milliseconds: 340));
    if (!mounted) return;
    if (!_contactsGranted) {
      await _contactsService.requestPermission();
      await _waitForForegroundResumeIfInactive();
      await _refreshState();
    }
    _triggerStepFeedback(2, _contactsGranted);

    // Step 3: Always Background Location
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    setState(() => _currentStep = 3);
    unawaited(HapticMotionService.instance.vibratePing());
    await Future<void>.delayed(const Duration(milliseconds: 340));
    if (!mounted) return;
    if (!_alwaysLocationGranted && _isLocationGranted) {
      await _locationService.requestAlwaysPermission();
      await _waitForForegroundResumeIfInactive();
      await _refreshState();
    }
    _triggerStepFeedback(3, _alwaysLocationGranted);

    if (!mounted) return;
    setState(() => _isAutoAsking = false);

    // Only auto-enter Map when all 4 permissions are granted and OS dialogs
    // have closed; otherwise pause on this screen so the user can finish or tap Proceed.
    if (_grantedCount == 4) {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await _completeReactor();
    }
  }

  Future<void> _retrySingleStep(int step) async {
    if (_isAutoAsking || !mounted) return;
    setState(() => _currentStep = step);
    unawaited(HapticMotionService.instance.vibratePing());
    if (step == 0) {
      if (_locationPermission == LocationPermission.deniedForever) {
        await _locationService.openPermissionSettings();
      } else if (!_locationServiceEnabled) {
        await _locationService.openLocationSettings();
      } else {
        await _locationService.requestPermissionOnce();
      }
      await _refreshState();
      _triggerStepFeedback(0, _isLocationGranted);
    } else if (step == 1) {
      if (_notifPermission == NotificationPermissionState.permanentlyDenied) {
        await _locationService.openPermissionSettings();
      } else {
        await _notifService.request();
      }
      await _refreshState();
      _triggerStepFeedback(1, _isNotifGranted);
    } else if (step == 2) {
      await _contactsService.requestPermission();
      await _refreshState();
      _triggerStepFeedback(2, _contactsGranted);
    } else if (step == 3) {
      if (!_isLocationGranted) {
        await _locationService.requestPermissionOnce();
      } else {
        await _locationService.requestAlwaysPermission();
      }
      await _refreshState();
      if (!_alwaysLocationGranted && _isLocationGranted) {
        await _locationService.openPermissionSettings();
        return;
      }
      _triggerStepFeedback(3, _alwaysLocationGranted);
    }
    if (_grantedCount == 4 && !_allCompleted) {
      await _completeReactor();
    }
  }

  Future<void> _onProceed() async {
    if (_navigated) return;
    _navigated = true;
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setBool(widget.permissionAskedKey, true),
      prefs.setBool(widget.notificationAskedKey, true),
    ]);
    if (mounted) widget.onFinished();
  }

  IconData _reactorIcon() {
    switch (_currentStep) {
      case 0:
        return Icons.near_me_rounded;
      case 1:
        return Icons.notifications_active_rounded;
      case 2:
        return Icons.contacts_outlined;
      case 3:
        return Icons.public_rounded;
      default:
        return Icons.bolt_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final completedSteps =
        _allCompleted ? 4 : (_currentStep + 1).clamp(1, 4);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.35),
              radius: 1.25,
              colors: [
                Color(0xFF0E2954),
                Color(0xFF071630),
                Color(0xFF030A18),
              ],
            ),
          ),
          child: Stack(
            children: [
              ShakeContainer(
                controller: _screenShake,
                child: SafeArea(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Top bar + Skip button
                            Row(
                              children: [
                                const _BrandIcon(size: 32),
                                const SizedBox(width: 9),
                                const Text(
                                  'JIRO MAP',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.8,
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: _onProceed,
                                  child: Text(
                                    'Bỏ qua',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.72),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // 4-Segment Reactor Core
                            Center(
                              child: AnimatedBuilder(
                                animation: _reactorOrbitController,
                                builder: (context, _) {
                                  return SizedBox(
                                    width: 118,
                                    height: 118,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        CustomPaint(
                                          size: const Size(118, 118),
                                          painter: _ReactorCorePainter(
                                            orbit: _reactorOrbitController.value,
                                            activeStep: _currentStep,
                                            allLocked: _allCompleted,
                                            states: [
                                              _isLocationGranted,
                                              _isNotifGranted,
                                              _contactsGranted,
                                              _alwaysLocationGranted,
                                            ],
                                          ),
                                        ),
                                        AnimatedSwitcher(
                                          duration:
                                              const Duration(milliseconds: 260),
                                          child: Icon(
                                            _reactorIcon(),
                                            key: ValueKey<int>(_currentStep),
                                            color: _allCompleted
                                                ? AppColors.emeraldPulse
                                                : AppColors.skyGlow,
                                            size: 36,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 12),

                            Text(
                              _allCompleted
                                  ? 'Hệ thống 4/4 đã sẵn sàng!'
                                  : 'Kích hoạt trạm kết nối ($completedSteps/4)',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _allCompleted
                                  ? 'Đã mở khóa $_grantedCount/4 quyền — đang tự động mở bản đồ...'
                                  : 'Cấp quyền tuần tự để định vị, huých rung và kết bạn tức thì.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 18),

                            // 1. VỊ TRÍ
                            ShakeContainer(
                              key: _cardKeys[0],
                              controller: _cardShakes[0],
                              child: _AnimatedPermissionCard(
                                step: 0,
                                title: '1. Vị trí GPS',
                                detail: _isLocationGranted
                                    ? 'Đã khóa vị trí trực tiếp trên bản đồ.'
                                    : !_locationServiceEnabled
                                        ? 'GPS đang tắt. Chạm để mở cài đặt.'
                                        : 'Hiển thị tọa độ và tốc độ di chuyển.',
                                state: _isLocationGranted
                                    ? 'Đã bật'
                                    : _currentStep == 0
                                        ? 'Đang hỏi...'
                                        : 'Cần bật',
                                active: _isLocationGranted,
                                isCurrentStep: _currentStep == 0,
                                onTap: () => _retrySingleStep(0),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 2. THÔNG BÁO
                            ShakeContainer(
                              key: _cardKeys[1],
                              controller: _cardShakes[1],
                              child: _AnimatedPermissionCard(
                                step: 1,
                                title: '2. Thông báo & Huých',
                                detail: _isNotifGranted
                                    ? 'Sẵn sàng nhận tin nhắn và cảnh báo < 200m.'
                                    : 'Nổ thông báo ngay khi bạn bè huých rung.',
                                state: _isNotifGranted
                                    ? 'Đã bật'
                                    : _currentStep == 1
                                        ? 'Đang hỏi...'
                                        : 'Chờ kích hoạt',
                                active: _isNotifGranted,
                                isCurrentStep: _currentStep == 1,
                                onTap: () => _retrySingleStep(1),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 3. DANH BẠ
                            ShakeContainer(
                              key: _cardKeys[2],
                              controller: _cardShakes[2],
                              child: _AnimatedPermissionCard(
                                step: 2,
                                title: '3. Tìm bạn qua Danh bạ',
                                detail: _contactsGranted
                                    ? 'Đã sẵn sàng tìm người quen đang dùng Jiro Map.'
                                    : 'Chỉ đối chiếu mã băm bảo mật để gợi ý bạn bè.',
                                state: _contactsGranted
                                    ? 'Đã bật'
                                    : _currentStep == 2
                                        ? 'Đang hỏi...'
                                        : 'Chờ kích hoạt',
                                active: _contactsGranted,
                                isCurrentStep: _currentStep == 2,
                                onTap: () => _retrySingleStep(2),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 4. VỊ TRÍ NỀN
                            ShakeContainer(
                              key: _cardKeys[3],
                              controller: _cardShakes[3],
                              child: _AnimatedPermissionCard(
                                step: 3,
                                title: '4. Vị trí nền (Always)',
                                detail: _alwaysLocationGranted
                                    ? 'Đang duy trì vị trí khi khóa màn hình.'
                                    : 'Giữ đồng bộ bản đồ khi tắt màn hình.',
                                state: _alwaysLocationGranted
                                    ? 'Đã bật'
                                    : _currentStep == 3
                                        ? 'Đang hỏi...'
                                        : 'Chờ kích hoạt',
                                active: _alwaysLocationGranted,
                                isCurrentStep: _currentStep == 3,
                                onTap: () => _retrySingleStep(3),
                              ),
                            ),
                            const SizedBox(height: 16),

                            const _PrivacyNote(),
                            const SizedBox(height: 14),

                            SpringPressButton(
                              onTap: _onProceed,
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 15),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: _allCompleted
                                        ? const [
                                            Color(0xFF10B981),
                                            Color(0xFF059669)
                                          ]
                                        : const [
                                            Color(0xFF38BDF8),
                                            Color(0xFF0284C7)
                                          ],
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (_allCompleted
                                              ? AppColors.emeraldPulse
                                              : AppColors.accentBlue)
                                          .withValues(alpha: 0.35),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _allCompleted
                                          ? Icons.bolt_rounded
                                          : Icons.explore_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _allCompleted
                                          ? 'Đang vào bản đồ...'
                                          : 'Vào bản đồ ngay',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: NudgeShockwaveOverlay(controller: _shockwave),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReactorCorePainter extends CustomPainter {
  final double orbit;
  final int activeStep;
  final bool allLocked;
  final List<bool> states;

  const _ReactorCorePainter({
    required this.orbit,
    required this.activeStep,
    required this.allLocked,
    required this.states,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 6;
    final rect = Rect.fromCircle(center: center, radius: outerR);

    // Subtle inner orbital ring
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.25);
    canvas.drawCircle(center, outerR - 12, innerPaint);

    // 4 quadrant arcs
    const gap = 0.22;
    const sweep = (math.pi / 2) - gap;
    for (int i = 0; i < 4; i++) {
      final start = (-math.pi / 2) + i * (math.pi / 2) + (gap / 2);
      final granted = states[i];
      final isCurrent = i == activeStep;
      final passed = i < activeStep || allLocked;

      final Color segColor;
      final double width;
      if (granted || allLocked) {
        segColor = AppColors.emeraldPulse;
        width = 5.5;
      } else if (isCurrent) {
        segColor = AppColors.skyGlow;
        width = 6.0;
      } else if (passed) {
        segColor = const Color(0xFF60A5FA).withValues(alpha: 0.65);
        width = 4.5;
      } else {
        segColor = Colors.white.withValues(alpha: 0.16);
        width = 3.5;
      }

      if (isCurrent || allLocked) {
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width + 5
          ..color = segColor.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
        canvas.drawArc(rect, start, sweep, false, glowPaint);
      }

      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = segColor;
      canvas.drawArc(rect, start, sweep, false, arcPaint);
    }

    // Orbiting energy spark
    final angle = orbit * math.pi * 2 - math.pi / 2;
    final sparkPos = Offset(
      center.dx + math.cos(angle) * (outerR - 12),
      center.dy + math.sin(angle) * (outerR - 12),
    );
    final sparkGlow = Paint()
      ..color = (allLocked ? AppColors.emeraldPulse : AppColors.skyGlow)
          .withValues(alpha: 0.7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawCircle(sparkPos, 4.5, sparkGlow);
    canvas.drawCircle(sparkPos, 2.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ReactorCorePainter oldDelegate) =>
      oldDelegate.orbit != orbit ||
      oldDelegate.activeStep != activeStep ||
      oldDelegate.allLocked != allLocked ||
      oldDelegate.states != states;
}

class _AnimatedPermissionCard extends StatelessWidget {
  final int step;
  final String title;
  final String detail;
  final String state;
  final bool active;
  final bool isCurrentStep;
  final VoidCallback onTap;

  const _AnimatedPermissionCard({
    required this.step,
    required this.title,
    required this.detail,
    required this.state,
    required this.active,
    required this.isCurrentStep,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = active
        ? const Color(0x9910B981)
        : isCurrentStep
            ? const Color(0xCC38BDF8)
            : const Color(0x24FFFFFF);
    final bgColor = active
        ? const Color(0x2610B981)
        : isCurrentStep
            ? const Color(0x2638BDF8)
            : const Color(0x14FFFFFF);

    return AnimatedScale(
      scale: isCurrentStep ? 1.02 : 1.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: borderColor,
            width: isCurrentStep ? 1.8 : 1.1,
          ),
          boxShadow: [
            if (isCurrentStep || active)
              BoxShadow(
                color: (active ? AppColors.emeraldPulse : AppColors.skyGlow)
                    .withValues(alpha: isCurrentStep ? 0.24 : 0.14),
                blurRadius: isCurrentStep ? 18 : 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: active
                          ? const Color(0x3310B981)
                          : isCurrentStep
                              ? const Color(0x3338BDF8)
                              : const Color(0x1AFFFFFF),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Center(
                      child: JiroPermissionGlyph(
                        step: step,
                        color: active
                            ? AppColors.emeraldPulse
                            : isCurrentStep
                                ? AppColors.skyGlow
                                : Colors.white70,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              state,
                              style: TextStyle(
                                color: active
                                    ? AppColors.emeraldPulse
                                    : isCurrentStep
                                        ? AppColors.skyGlow
                                        : Colors.white54,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          detail,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    active
                        ? Icons.check_circle_rounded
                        : Icons.chevron_right_rounded,
                    color: active
                        ? AppColors.emeraldPulse
                        : isCurrentStep
                            ? AppColors.skyGlow
                            : Colors.white30,
                    size: active ? 21 : 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x22FFFFFF)),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_user_outlined,
              color: AppColors.skyGlow, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Jiro Map chỉ dùng vị trí và danh bạ theo lựa chọn của bạn. Có thể bật/tắt lại trong Cài đặt.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: Colors.white.withValues(alpha: 0.72),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandIcon extends StatelessWidget {
  final double size;

  const _BrandIcon({required this.size});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/branding/app_icon.png', width: size, height: size);
}
