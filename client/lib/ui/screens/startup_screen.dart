import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/session_credential.dart';
import '../../services/contacts_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/location_service.dart';
import '../../services/notification_permission_service.dart';
import '../../services/session_service.dart';
import '../widgets/huflit_login_dialog.dart';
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
  final SessionService _sessionService = SessionService();
  bool _busy = true;
  bool _showRoleChoice = false;

  @override
  void initState() {
    super.initState();
    _loadStartupState();
  }

  Future<void> _loadStartupState() async {
    final preferences = await SharedPreferences.getInstance();
    final asked = preferences.getBool(_permissionAskedKey) ?? false;
    final permission = await LocationService().permissionStatus();
    final locationEnabled = await LocationService().serviceEnabled();
    final locationGranted = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
    final cachedCredential = await _sessionService.loadCached();

    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    if (asked || (locationGranted && locationEnabled)) {
      if (cachedCredential != null) {
        _openMap(cachedCredential);
        return;
      }
      setState(() {
        _busy = false;
        _showRoleChoice = true;
      });
      return;
    }

    setState(() {
      _busy = false;
      _showRoleChoice = false;
    });
  }

  void _openMap([SessionCredential? credential]) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, animation, secondaryAnimation) =>
            MapScreen(initialCredential: credential),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          final curve =
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curve,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curve),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Future<void> _onPermissionsFinished() async {
    final cachedCredential = await _sessionService.loadCached();
    if (!mounted) return;
    if (cachedCredential != null) {
      _openMap(cachedCredential);
      return;
    }
    setState(() => _showRoleChoice = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) return const _BrandSplash();
    if (_showRoleChoice) {
      return _RoleChoiceView(
        onSessionReady: _openMap,
      );
    }
    return _PermissionIntro(
      onFinished: _onPermissionsFinished,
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
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _pulseGlow;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.92, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    _pulseGlow = Tween<double>(begin: 0.3, end: 0.85).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF07152E), Color(0xFF0F2D57)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            const Positioned(top: -100, right: -70, child: _GlowOrb(size: 280)),
            const Positioned(bottom: -150, left: -120, child: _GlowOrb(size: 340)),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _scaleAnimation.value,
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF38BDF8).withValues(alpha: _pulseGlow.value * 0.4),
                                  blurRadius: 35,
                                  spreadRadius: 8,
                                ),
                              ],
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const _BrandIcon(size: 110),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 26),
                    const Text(
                      'JIRO MAP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Đi cùng nhau, an tâm hơn.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: 100,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: const LinearProgressIndicator(
                          minHeight: 3.5,
                          backgroundColor: Colors.white12,
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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

class _GlowOrb extends StatelessWidget {
  final double size;

  const _GlowOrb({required this.size});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0x2238BDF8),
          boxShadow: const [
            BoxShadow(color: Color(0x4438BDF8), blurRadius: 90, spreadRadius: 20),
          ],
        ),
      );
}

class _BrandIcon extends StatelessWidget {
  final double size;

  const _BrandIcon({required this.size});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/branding/app_icon.png', width: size, height: size);
}

class _RoleChoiceView extends StatefulWidget {
  final ValueChanged<SessionCredential?> onSessionReady;

  const _RoleChoiceView({required this.onSessionReady});

  @override
  State<_RoleChoiceView> createState() => _RoleChoiceViewState();
}

class _RoleChoiceViewState extends State<_RoleChoiceView>
    with SingleTickerProviderStateMixin {
  final SessionService _sessionService = SessionService();
  late final AnimationController _entryController;
  bool _creatingGuest = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  Future<void> _enterAsGuest() async {
    if (_creatingGuest) return;
    setState(() => _creatingGuest = true);
    await HapticMotionService.instance.tapMedium();
    SessionCredential? cred;
    try {
      cred = await _sessionService.create(endpoint: AppConstants.sessionEndpoint);
    } catch (_) {
      // Fallback gracefully: MapScreen retries session bootstrap cleanly.
    }
    if (!mounted) return;
    setState(() => _creatingGuest = false);
    widget.onSessionReady(cred);
  }

  void _openHuflitLogin() {
    HapticMotionService.instance.selection();
    showSpringDialog<void>(
      context: context,
      builder: (_) => HuflitLoginDialog(
        currentCredential: null,
        onLoginSuccess: (cred) {
          widget.onSessionReady(cred);
        },
        onLogout: () {},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _entryController, curve: Curves.easeOut);
    final slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    ));

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF07152E), Color(0xFF0F2D57), Color(0xFF0A2244)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            const Positioned(top: -110, right: -80, child: _GlowOrb(size: 300)),
            const Positioned(bottom: -140, left: -100, child: _GlowOrb(size: 340)),
            SafeArea(
              child: FadeTransition(
                opacity: fade,
                child: SlideTransition(
                  position: slide,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 22, vertical: 24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: RadarPulseRing(
                                size: 92,
                                color: AppColors.huflitGlow,
                                child: const _BrandIcon(size: 58),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Chọn chế độ Jiro Map',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Vào thẳng bản đồ trong 1 chạm hoặc đăng nhập HUFLIT để mở khóa đầy đủ tính năng sinh viên.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 26),

                            // Role 2 (Featured): HUFLIT Student
                            SpringPressButton(
                              pressedScale: 0.95,
                              onTap: _openHuflitLogin,
                              child: GlassSurface(
                                borderRadius: BorderRadius.circular(24),
                                blurSigma: 14,
                                tintColor: const Color(0xECFFFFFF),
                                borderColor: AppColors.huflitGlow,
                                borderWidth: 1.6,
                                padding: const EdgeInsets.all(18),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            AppColors.huflitGlow,
                                            AppColors.huflitBlue,
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      child: const Icon(
                                        Icons.school_rounded,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                'Sinh viên HUFLIT',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w900,
                                                  color: AppColors.textDark,
                                                ),
                                              ),
                                              SizedBox(width: 6),
                                              Icon(
                                                Icons.verified_rounded,
                                                size: 16,
                                                color: AppColors.huflitBlue,
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            'Định danh MSSV thật, lưu tài khoản đa thiết bị & mở khóa danh bạ Campus HUFLIT.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.35,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.arrow_forward_ios_rounded,
                                        size: 16, color: AppColors.huflitBlue),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Role 1: Guest (Direct Entry)
                            SpringPressButton(
                              pressedScale: 0.95,
                              onTap: _creatingGuest ? null : _enterAsGuest,
                              child: GlassSurface(
                                borderRadius: BorderRadius.circular(24),
                                blurSigma: 12,
                                tintColor: const Color(0x22FFFFFF),
                                borderColor: Colors.white.withValues(alpha: 0.3),
                                padding: const EdgeInsets.all(18),
                                boxShadow: const [],
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      child: _creatingGuest
                                          ? const Padding(
                                              padding: EdgeInsets.all(13),
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.flash_on_rounded,
                                              color: AppColors.huflitGlow,
                                              size: 25,
                                            ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Vào thẳng không cần tài khoản',
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Bản đồ GPS, chat & kết bạn bằng mã ngay lập tức. Có thể nâng cấp HUFLIT sau.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.35,
                                              color: Colors.white
                                                  .withValues(alpha: 0.72),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_ios_rounded,
                                        size: 16,
                                        color:
                                            Colors.white.withValues(alpha: 0.8)),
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
            ),
          ],
        ),
      ),
    );
  }
}
