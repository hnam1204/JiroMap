import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../services/contacts_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/location_service.dart';
import '../../services/notification_permission_service.dart';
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

  @override
  void initState() {
    super.initState();
    _loadStartupState();
  }

  Future<void> _loadStartupState() async {
    final stopwatch = Stopwatch()..start();
    final preferences = await SharedPreferences.getInstance();
    final asked = preferences.getBool(_permissionAskedKey) ?? false;
    final permission = await LocationService().permissionStatus();
    final locationEnabled = await LocationService().serviceEnabled();
    final locationGranted = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;

    final elapsedMs = stopwatch.elapsedMilliseconds;
    const minSplashMs = 1550;
    if (elapsedMs < minSplashMs) {
      await Future<void>.delayed(Duration(milliseconds: minSplashMs - elapsedMs));
    }
    if (!mounted) return;

    if (asked || (locationGranted && locationEnabled)) {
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
    return _PermissionIntro(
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

class _PermissionIntro extends StatefulWidget {
  final VoidCallback onFinished;
  final String permissionAskedKey;
  final String notificationAskedKey;

  const _PermissionIntro({
    required this.onFinished,
    required this.permissionAskedKey,
    required this.notificationAskedKey,
  });

  @override
  State<_PermissionIntro> createState() => _PermissionIntroState();
}

class _PermissionIntroState extends State<_PermissionIntro>
    with SingleTickerProviderStateMixin {
  final LocationService _locationService = LocationService();
  final NotificationPermissionService _notifService = NotificationPermissionService();
  final ContactsDiscoveryService _contactsService = ContactsDiscoveryService();

  LocationPermission _locationPermission = LocationPermission.denied;
  bool _locationServiceEnabled = true;
  NotificationPermissionState _notifPermission = NotificationPermissionState.denied;
  bool _contactsGranted = false;
  bool _alwaysLocationGranted = false;

  int _currentStep = 0; // 0: Location, 1: Notification, 2: Contacts, 3: Background
  bool _isAutoAsking = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));

    _animController.forward();
    _initAndStartSequence();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _refreshState() async {
    final locStatus = await _locationService.permissionStatus();
    final svcEnabled = await _locationService.serviceEnabled();
    final notifStatus = await _notifService.status();
    final contactsGranted = await _contactsService.hasPermission();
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

  Future<void> _initAndStartSequence() async {
    await _refreshState();
    // Bắt đầu chuỗi tự động hỏi lần lượt từ trên xuống dưới
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _runSequentialStep(0);
    });
  }

  Future<void> _runSequentialStep(int step) async {
    if (_isAutoAsking || !mounted) return;
    setState(() {
      _currentStep = step;
      _isAutoAsking = true;
    });

    final prefs = await SharedPreferences.getInstance();

    if (step == 0) {
      // BƯỚC 1: VỊ TRÍ
      final alreadyAsked = prefs.getBool(widget.permissionAskedKey) ?? false;
      if (!_isLocationGranted &&
          !alreadyAsked &&
          _locationPermission != LocationPermission.deniedForever) {
        await Future.delayed(const Duration(milliseconds: 400));
        if (!mounted) return;
        await _locationService.requestPermissionOnce();
        await prefs.setBool(widget.permissionAskedKey, true);
        if (!mounted) return;
        await _refreshState();
      }
      // Chuyển sang bước 2
      if (mounted) {
        setState(() => _isAutoAsking = false);
        _runSequentialStep(1);
      }
    } else if (step == 1) {
      // BƯỚC 2: THÔNG BÁO
      final alreadyAskedNotif =
          prefs.getBool(widget.notificationAskedKey) ?? false;
      if (!_isNotifGranted &&
          !alreadyAskedNotif &&
          _notifPermission != NotificationPermissionState.permanentlyDenied) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;
        await _notifService.request();
        await prefs.setBool(widget.notificationAskedKey, true);
        if (!mounted) return;
        await _refreshState();
      }
      // Chuyển sang bước 3 (Danh bạ - Tự động ghi nhận thông tin)
      if (mounted) {
        setState(() => _isAutoAsking = false);
        _runSequentialStep(2);
      }
    } else if (step == 2) {
      // BƯỚC 3: DANH BẠ (Nhắc nhở nhẹ)
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        setState(() => _isAutoAsking = false);
        _runSequentialStep(3);
      }
    } else if (step == 3) {
      // BƯỚC 4: VỊ TRÍ NỀN (Hoàn tất chu trình)
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        setState(() {
          _isAutoAsking = false;
          _currentStep = 4; // Hoàn thành
        });
      }
    }
  }

  Future<void> _handleLocationAction() async {
    if (_locationPermission == LocationPermission.deniedForever) {
      await _locationService.openPermissionSettings();
      await _refreshState();
    } else if (!_locationServiceEnabled) {
      await _locationService.openLocationSettings();
      await _refreshState();
    } else {
      await _runSequentialStep(0);
    }
  }

  Future<void> _onProceed() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setBool(widget.permissionAskedKey, true),
      prefs.setBool(widget.notificationAskedKey, true),
    ]);
    if (mounted) widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header logo
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const _BrandIcon(size: 34),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'JIRO MAP',
                            style: TextStyle(
                              color: AppTokens.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const Spacer(),
                          if (_isAutoAsking)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0284C7)),
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Đang cấp quyền...',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0284C7)),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Title & Subtitle
                      const Text(
                        'Jiro Map cần một số quyền',
                        style: TextStyle(
                          color: AppTokens.textPrimary,
                          fontSize: 25,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Bạn luôn kiểm soát quyền truy cập. Jiro Map chỉ xin quyền khi tính năng thực sự cần.',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 1. VỊ TRÍ
                      _AnimatedPermissionCard(
                        icon: Icons.near_me_rounded,
                        title: 'Vị trí',
                        detail: _isLocationGranted
                            ? 'Đã bật thành công để hiển thị trên bản đồ.'
                            : !_locationServiceEnabled
                                ? 'GPS đang tắt. Nhấn để bật dịch vụ vị trí.'
                                : 'Để hiển thị vị trí của bạn trên bản đồ.',
                        state: _isLocationGranted
                            ? 'Đã bật'
                            : !_locationServiceEnabled
                                ? 'GPS tắt'
                                : _currentStep == 0
                                    ? 'Đang hỏi...'
                                    : 'Cần bật',
                        active: _isLocationGranted,
                        isCurrentStep: _currentStep == 0,
                        onTap: _handleLocationAction,
                      ),
                      const SizedBox(height: 10),

                      // 2. THÔNG BÁO
                      _AnimatedPermissionCard(
                        icon: Icons.notifications_none_rounded,
                        title: 'Thông báo',
                        detail: _isNotifGranted
                            ? 'Đã sẵn sàng nhận tin nhắn và cập nhật vị trí bạn bè.'
                            : 'Cho phép Jiro Map gửi lời mời và cập nhật quan trọng.',
                        state: _isNotifGranted
                            ? 'Đã bật'
                            : _currentStep == 1
                                ? 'Đang hỏi...'
                                : 'Sẽ hỏi ngay',
                        active: _isNotifGranted,
                        isCurrentStep: _currentStep == 1,
                        onTap: () async {
                          await _runSequentialStep(1);
                        },
                      ),
                      const SizedBox(height: 10),

                      // 3. DANH BẠ
                      _AnimatedPermissionCard(
                        icon: Icons.contacts_outlined,
                        title: 'Danh bạ',
                        detail: _contactsGranted
                            ? 'Đã cấp quyền tìm bạn bè qua danh bạ.'
                            : 'Chỉ hỏi khi bạn chủ động chọn mời bạn bè.',
                        state: _contactsGranted ? 'Đã bật' : 'Chưa cần',
                        active: _contactsGranted,
                        isCurrentStep: _currentStep == 2,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Mở tab Bạn bè trên bản đồ để tìm bạn qua danh bạ.'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),

                      // 4. VỊ TRÍ NỀN
                      _AnimatedPermissionCard(
                        icon: Icons.public_rounded,
                        title: 'Vị trí nền',
                        detail: _alwaysLocationGranted
                            ? 'Đang bật theo dõi nền khi khóa màn hình.'
                            : 'Chỉ dùng khi bạn bật Chia sẻ nền trong mục Bạn bè.',
                        state: _alwaysLocationGranted ? 'Đã bật' : 'Chưa cần',
                        active: _alwaysLocationGranted,
                        isCurrentStep: _currentStep == 3,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Có thể bật Chia sẻ nền bất cứ lúc nào trong mục Bạn bè.'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Privacy note
                      const _PrivacyNote(),
                      const SizedBox(height: 16),

                      // Action button
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: (_isLocationGranted ? const Color(0xFF0284C7) : AppColors.primary)
                                  .withValues(alpha: 0.35),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _isLocationGranted ? _onProceed : _handleLocationAction,
                          icon: Icon(
                            _isLocationGranted ? Icons.explore_rounded : Icons.my_location_rounded,
                            size: 20,
                          ),
                          label: Text(
                            _isLocationGranted ? 'Vào bản đồ ngay' : 'Bật vị trí để bắt đầu',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isLocationGranted ? const Color(0xFF0284C7) : AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            elevation: 0,
                          ),
                        ),
                      ),
                      if (!_isLocationGranted) ...[
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: _onProceed,
                          child: const Text(
                            'Tiếp tục không bật vị trí',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedPermissionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final String state;
  final bool active;
  final bool isCurrentStep;
  final VoidCallback onTap;

  const _AnimatedPermissionCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.state,
    required this.active,
    required this.isCurrentStep,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCurrentStep
              ? const Color(0xFF38BDF8)
              : active
                  ? const Color(0xFFBAE6FD)
                  : const Color(0xFFE2E8F0),
          width: isCurrentStep ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isCurrentStep
                ? const Color(0xFF38BDF8).withValues(alpha: 0.18)
                : active
                    ? const Color(0xFF0284C7).withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.03),
            blurRadius: isCurrentStep ? 16 : 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFFE0F2FE)
                        : isCurrentStep
                            ? const Color(0xFFF0F9FF)
                            : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: active
                        ? const Color(0xFF0284C7)
                        : isCurrentStep
                            ? const Color(0xFF0284C7)
                            : AppColors.textMuted,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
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
                                color: AppTokens.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 250),
                            style: TextStyle(
                              color: active
                                  ? const Color(0xFF0284C7)
                                  : isCurrentStep
                                      ? const Color(0xFF0369A1)
                                      : AppColors.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                            child: Text(state),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  active
                      ? Icons.check_circle_rounded
                      : isCurrentStep
                          ? Icons.arrow_forward_ios_rounded
                          : Icons.chevron_right_rounded,
                  color: active
                      ? const Color(0xFF0284C7)
                      : isCurrentStep
                          ? const Color(0xFF0369A1)
                          : const Color(0xFFCBD5E1),
                  size: active ? 22 : 18,
                ),
              ],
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Row(
        children: [
          Icon(Icons.verified_user_outlined, color: AppColors.accentBlue, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Jiro Map chỉ dùng vị trí để hiển thị và chia sẻ theo lựa chọn của bạn. Bạn luôn có thể chỉnh lại trong Cài đặt.',
              style: TextStyle(fontSize: 12, height: 1.35, color: AppColors.textMuted),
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
