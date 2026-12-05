import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class JiroTopBar extends StatelessWidget {
  final String userId;
  final bool isOnline;
  final bool isHuflit;
  final int unreadNotifications;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final VoidCallback? onHuflitLogin;

  const JiroTopBar({
    super.key,
    required this.userId,
    required this.isOnline,
    this.isHuflit = false,
    this.unreadNotifications = 0,
    required this.onNotifications,
    required this.onProfile,
    this.onHuflitLogin,
  });

  @override
  Widget build(BuildContext context) {
    final initials =
        userId.length >= 2 ? userId.substring(0, 2).toUpperCase() : 'ME';

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BrandPill(),
            const Spacer(),
            if (onHuflitLogin != null) ...[
              Semantics(
                button: true,
                label: isHuflit ? 'Đã xác thực HUFLIT' : 'Đăng nhập sinh viên HUFLIT',
                child: Material(
                  color: isHuflit ? const Color(0xFFE0F2FE) : AppColors.glassSurfaceLight,
                  shape: const CircleBorder(),
                  elevation: 2,
                  shadowColor: AppColors.ambientShadow,
                  child: InkWell(
                    onTap: onHuflitLogin,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        isHuflit ? Icons.school_rounded : Icons.school_outlined,
                        color: isHuflit ? const Color(0xFF0284C7) : AppTokens.textPrimary,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Stack(
              clipBehavior: Clip.none,
              children: [
                _RoundAction(
                  icon: Icons.notifications_outlined,
                  label: 'Thông báo',
                  onTap: onNotifications,
                ),
                if (unreadNotifications > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      constraints:
                          const BoxConstraints(minWidth: 16, minHeight: 16),
                      decoration: BoxDecoration(
                        color: AppColors.roseAlert,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          unreadNotifications > 9
                              ? '9+'
                              : '$unreadNotifications',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: 'Mở cài đặt tài khoản $userId',
              child: InkWell(
                onTap: onProfile,
                borderRadius: BorderRadius.circular(28),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFF0EA5E9), Color(0xFF1D4ED8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x330256D8),
                            blurRadius: 14,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -1,
                      top: -1,
                      child: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: isOnline
                              ? AppColors.emeraldPulse
                              : AppColors.offline,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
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

class _BrandPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.glassSurfaceLight,
        borderRadius: BorderRadius.circular(AppTokens.pillRadius),
        border: Border.all(color: AppColors.glassBorderLight),
        boxShadow: const [
          BoxShadow(
              color: AppColors.ambientShadow,
              blurRadius: 14,
              offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/branding/app_icon.png', width: 24, height: 24),
          const SizedBox(width: 8),
          const Text(
            'JIRO MAP',
            style: TextStyle(
              color: AppTokens.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _RoundAction(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColors.glassSurfaceLight,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: AppColors.ambientShadow,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: AppTokens.minTouchTarget,
            height: AppTokens.minTouchTarget,
            child: Icon(icon, color: AppTokens.textPrimary, size: 21),
          ),
        ),
      ),
    );
  }
}
