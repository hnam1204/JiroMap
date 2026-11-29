import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../services/location_service.dart';
import 'map_screen.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  static const _permissionAskedKey = 'location_permission_prompted';
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _loadStartupState();
  }

  Future<void> _loadStartupState() async {
    final preferences = await SharedPreferences.getInstance();
    final asked = preferences.getBool(_permissionAskedKey) ?? false;
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _busy = false;
    });
    if (asked) _openMap();
  }

  Future<void> _finishIntro({required bool requestPermission}) async {
    final preferences = await SharedPreferences.getInstance();
    // Persist before opening the OS dialog so this device is never prompted twice.
    await preferences.setBool(_permissionAskedKey, true);
    if (requestPermission) {
      await LocationService().requestPermissionOnce();
    }
    if (mounted) _openMap();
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
        onSkip: () => _finishIntro(requestPermission: false));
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

class _PermissionIntro extends StatelessWidget {
  final VoidCallback onAllow;
  final VoidCallback onSkip;

  const _PermissionIntro({required this.onAllow, required this.onSkip});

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
                  Row(
                    children: [
                      const _BrandIcon(size: 34),
                      const SizedBox(width: 10),
                      const Text('JIRO MAP',
                          style: TextStyle(
                              color: AppTokens.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5)),
                      const Spacer(),
                      Text('BƯỚC 1 / 1',
                          style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8)),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Container(
                    height: constraints.maxWidth < 360 ? 190 : 220,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: const LinearGradient(
                          colors: [Color(0xFF0B1B38), Color(0xFF164B83)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x220B1B38),
                            blurRadius: 24,
                            offset: Offset(0, 12))
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                            child: CustomPaint(painter: _MapPreviewPainter())),
                        Positioned(
                            top: 18,
                            left: 18,
                            child: _HeroBadge(
                                icon: Icons.radar_rounded,
                                text: 'LIVE LOCATION')),
                        const Positioned(
                            right: 30, bottom: 34, child: _MapPin()),
                        Positioned(
                            left: 22,
                            bottom: 20,
                            child: Text(
                                'Cùng một bản đồ.\nGần nhau hơn mỗi ngày.',
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    fontSize: 16,
                                    height: 1.2,
                                    fontWeight: FontWeight.w800))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text('Biết người thân đang ở đâu.',
                      style: TextStyle(
                          color: AppTokens.textPrimary,
                          fontSize: 28,
                          height: 1.08,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.6)),
                  const SizedBox(height: 10),
                  const Text(
                      'Jiro Map giúp bạn chia sẻ vị trí theo thời gian thực với những người bạn tin cậy — rõ ràng, nhẹ nhàng và chủ động.',
                      style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 15,
                          height: 1.45)),
                  const SizedBox(height: 22),
                  const _FeatureRow(
                      icon: Icons.near_me_rounded,
                      title: 'Định vị chính xác',
                      detail: 'Xem vị trí của bạn ngay trên bản đồ.'),
                  const SizedBox(height: 12),
                  const _FeatureRow(
                      icon: Icons.people_alt_rounded,
                      title: 'Chia sẻ có kiểm soát',
                      detail: 'Chỉ kết nối với người bạn chọn.'),
                  const SizedBox(height: 12),
                  const _FeatureRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'Bạn luôn làm chủ',
                      detail: 'Quyền vị trí thuộc về bạn và thiết bị của bạn.'),
                  const SizedBox(height: 24),
                  const _PrivacyNote(),
                  const SizedBox(height: 24),
                  SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                          onPressed: onAllow,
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
                      onPressed: onSkip,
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

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;

  const _FeatureRow(
      {required this.icon, required this.title, required this.detail});

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(13)),
            child: Icon(icon, color: AppColors.accentBlue, size: 21)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  color: AppTokens.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(detail,
              style: const TextStyle(
                  color: AppColors.textMuted, fontSize: 12, height: 1.25))
        ])),
      ]);
}

class _HeroBadge extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HeroBadge({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: const Color(0xFF7DD3FC), size: 15),
        const SizedBox(width: 6),
        Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1))
      ]));
}

class _MapPin extends StatelessWidget {
  const _MapPin();

  @override
  Widget build(BuildContext context) => Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
          color: const Color(0xFF38BDF8),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
          boxShadow: const [
            BoxShadow(color: Color(0x6638BDF8), blurRadius: 18, spreadRadius: 5)
          ]),
      child:
          const Icon(Icons.navigation_rounded, color: Colors.white, size: 22));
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

class _MapPreviewPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = const Color(0x557DD3FC)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final faint = Paint()
      ..color = const Color(0x2247A9E8)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(-20, size.height * .78)
      ..cubicTo(size.width * .2, size.height * .38, size.width * .38,
          size.height * .9, size.width + 20, size.height * .2);
    canvas.drawPath(path, road);
    canvas.drawLine(Offset(0, size.height * .28),
        Offset(size.width, size.height * .58), faint);
    canvas.drawLine(Offset(size.width * .2, 0),
        Offset(size.width * .62, size.height), faint);
    canvas.drawCircle(Offset(size.width * .72, size.height * .62), 30, faint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BrandIcon extends StatelessWidget {
  final double size;

  const _BrandIcon({required this.size});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/branding/app_icon.png', width: size, height: size);
}
