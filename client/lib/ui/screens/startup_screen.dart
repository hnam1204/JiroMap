import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../services/location_service.dart';
import '../../services/notification_permission_service.dart';
import 'map_screen.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  // v2 intentionally bypasses the old flag, which was stored before the OS
  // dialog opened and could therefore mark a missed prompt as completed.
  static const _permissionAskedKey = 'location_permission_prompted_v2';
  static const _notificationAskedKey = 'notification_permission_prompted';
  bool _busy = true;
  bool _shouldAutoRequest = false;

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
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _shouldAutoRequest = !asked &&
          permission != LocationPermission.deniedForever &&
          !locationGranted;
    });
    if (locationGranted && locationEnabled) {
      _openMap();
    }
  }

  Future<void> _finishIntro({
    required bool requestPermission,
    bool openMap = true,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    if (requestPermission) {
      await LocationService().requestPermissionOnce();
    }
    // Mark the flow after the OS call returns. The old implementation marked
    // it before opening the dialog, which could permanently skip a missed OS
    // prompt after a crash or lifecycle interruption.
    await preferences.setBool(_permissionAskedKey, true);
    await _requestNotificationOnce(preferences);
    if (openMap && mounted) _openMap();
  }

  Future<void> _requestNotificationOnce(SharedPreferences preferences) async {
    if (preferences.getBool(_notificationAskedKey) ?? false) return;
    // Persist before the OS/browser prompt so repeated launches never prompt twice.
    await preferences.setBool(_notificationAskedKey, true);
    await NotificationPermissionService().request();
  }

  void _openMap() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const MapScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) return const _BrandSplash();
    return _PermissionIntro(
      onAllow: () => _finishIntro(requestPermission: true),
      onSkip: () => _finishIntro(requestPermission: false),
      autoRequest: _shouldAutoRequest,
      onAutoRequest: () => _finishIntro(requestPermission: true),
    );
  }
}

class _BrandSplash extends StatelessWidget {
  const _BrandSplash();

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
            const Positioned(
                bottom: -150, left: -120, child: _GlowOrb(size: 340)),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22)),
                      ),
                      child: const _BrandIcon(size: 112),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'JIRO MAP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Đi cùng nhau, an tâm hơn.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 30),
                    SizedBox(
                      width: 92,
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF38BDF8)),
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
  final bool autoRequest;
  final Future<void> Function() onAllow;
  final Future<void> Function() onSkip;
  final Future<void> Function() onAutoRequest;

  const _PermissionIntro({
    required this.autoRequest,
    required this.onAllow,
    required this.onSkip,
    required this.onAutoRequest,
  });

  @override
  State<_PermissionIntro> createState() => _PermissionIntroState();
}

class _PermissionIntroState extends State<_PermissionIntro> {
  final LocationService _locationService = LocationService();
  LocationPermission _permission = LocationPermission.denied;
  bool _locationEnabled = true;
  NotificationPermissionState _notificationPermission =
      NotificationPermissionState.denied;
  bool _permissionFlowRunning = false;

  @override
  void initState() {
    super.initState();
    _loadPermissionState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.autoRequest) _requestPermissionsAutomatically();
    });
  }

  Future<void> _requestPermissionsAutomatically() async {
    if (_permissionFlowRunning) return;
    _permissionFlowRunning = true;
    await widget.onAutoRequest();
    await _loadPermissionState();
    _permissionFlowRunning = false;
  }

  Future<void> _loadPermissionState() async {
    final permission = await _locationService.permissionStatus();
    final enabled = await _locationService.serviceEnabled();
    final notificationPermission =
        await NotificationPermissionService().status();
    if (!mounted) return;
    setState(() {
      _permission = permission;
      _locationEnabled = enabled;
      _notificationPermission = notificationPermission;
    });
  }

  Future<void> _handleLocationTap() async {
    if (_permissionFlowRunning) return;
    if (_permission == LocationPermission.deniedForever) {
      await _locationService.openPermissionSettings();
      return;
    }
    if (!_locationGranted) {
      _permissionFlowRunning = true;
      await widget.onAllow();
      return;
    }
    if (!_locationEnabled) {
      await _locationService.openLocationSettings();
      return;
    }
    _permissionFlowRunning = true;
    await widget.onAllow();
  }

  bool get _locationGranted =>
      _permission == LocationPermission.whileInUse ||
      _permission == LocationPermission.always;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFC),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: ConstrainedBox(
              constraints:
                  BoxConstraints(minHeight: constraints.maxHeight - 42),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    const _BrandIcon(size: 34),
                    const SizedBox(width: 10),
                    const Text('JIRO MAP',
                        style: TextStyle(
                            color: AppTokens.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5)),
                  ]),
                  const SizedBox(height: 34),
                  const Text('Jiro Map cần một số quyền',
                      style: TextStyle(
                          color: AppTokens.textPrimary,
                          fontSize: 27,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5)),
                  const SizedBox(height: 12),
                  const Text(
                      'Bạn luôn kiểm soát quyền truy cập. Jiro Map chỉ xin quyền khi tính năng thực sự cần.',
                      style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 15,
                          height: 1.45)),
                  const SizedBox(height: 26),
                  _PermissionRow(
                    icon: Icons.near_me_rounded,
                    title: 'Vị trí',
                    detail: _locationGranted
                        ? 'Đã sẵn sàng hiển thị vị trí của bạn.'
                        : _permission == LocationPermission.deniedForever
                            ? 'Đã bị từ chối. Mở Cài đặt để bật lại.'
                            : 'Để hiển thị vị trí của bạn trên bản đồ.',
                    state: _locationGranted
                        ? 'Đã bật'
                        : !_locationEnabled
                            ? 'GPS đang tắt'
                            : 'Cần bật',
                    active: _locationGranted,
                    onTap: _handleLocationTap,
                  ),
                  const SizedBox(height: 12),
                  _PermissionRow(
                    icon: Icons.notifications_none_rounded,
                    title: 'Thông báo',
                    detail: _notificationPermission ==
                            NotificationPermissionState.granted
                        ? 'Đã sẵn sàng nhận lời mời và cập nhật.'
                        : 'Cho phép Jiro Map gửi lời mời và cập nhật quan trọng.',
                    state: _notificationPermission ==
                            NotificationPermissionState.granted
                        ? 'Đã bật'
                        : _notificationPermission ==
                                NotificationPermissionState.permanentlyDenied
                            ? 'Bật trong Cài đặt'
                            : 'Sẽ hỏi ngay',
                    active: _notificationPermission ==
                        NotificationPermissionState.granted,
                    onTap: () async {
                      final result =
                          await NotificationPermissionService().request();
                      if (mounted) {
                        setState(() => _notificationPermission = result);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  const _PermissionRow(
                    icon: Icons.contacts_outlined,
                    title: 'Danh bạ',
                    detail: 'Chỉ hỏi khi bạn chủ động chọn mời bạn bè.',
                    state: 'Chưa cần',
                    active: false,
                  ),
                  const SizedBox(height: 12),
                  const _PermissionRow(
                    icon: Icons.public_rounded,
                    title: 'Vị trí nền',
                    detail: 'Chỉ dùng khi Jiro Map có theo dõi nền thực sự.',
                    state: 'Chưa cần',
                    active: false,
                  ),
                  const SizedBox(height: 24),
                  const _PrivacyNote(),
                  const SizedBox(height: 24),
                  SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                          onPressed: _handleLocationTap,
                          icon: const Icon(Icons.my_location_rounded, size: 19),
                          label: const Text('Bật vị trí để bắt đầu',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                              elevation: 0))),
                  const SizedBox(height: 4),
                  TextButton(
                      onPressed: widget.onSkip,
                      child: const Text('Tiếp tục không bật vị trí',
                          style: TextStyle(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final String state;
  final bool active;
  final VoidCallback? onTap;

  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.state,
    required this.active,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color:
                  active ? const Color(0xFFBAE6FD) : const Color(0xFFE2E8F0)),
        ),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: active ? const Color(0xFFE0F2FE) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            color: AppTokens.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800))),
                Text(state,
                    style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 3),
              Text(detail,
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12, height: 1.3)),
            ],
          )),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            Icon(
                active
                    ? Icons.check_circle_rounded
                    : Icons.arrow_forward_ios_rounded,
                color: active ? AppColors.primary : AppColors.textMuted,
                size: 18),
          ],
        ]),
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
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: const Row(children: [
        Icon(Icons.verified_user_outlined,
            color: AppColors.accentBlue, size: 20),
        SizedBox(width: 10),
        Expanded(
            child: Text(
                'Jiro Map chỉ dùng vị trí để hiển thị và chia sẻ theo lựa chọn của bạn. Bạn sẽ chỉ thấy lời hỏi quyền này một lần.',
                style: TextStyle(
                    fontSize: 12, height: 1.35, color: AppColors.textMuted)))
      ]),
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
            BoxShadow(
                color: Color(0x4438BDF8), blurRadius: 90, spreadRadius: 20)
          ]));
}

class _BrandIcon extends StatelessWidget {
  final double size;

  const _BrandIcon({required this.size});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/branding/app_icon.png', width: size, height: size);
}
