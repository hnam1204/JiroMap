import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/app_role.dart';
import 'tactile_motion.dart';

class JiroTopBar extends StatelessWidget {
  final String userId;
  final String? fullName;
  final bool isOnline;
  final bool isHuflit;
  final AppRole role;
  final bool darkMode;
  final int unreadNotifications;
  final String? statusChipText;
  final IconData? statusChipIcon;
  final Color? statusChipColor;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final VoidCallback? onHuflitLogin;

  const JiroTopBar({
    super.key,
    required this.userId,
    this.fullName,
    required this.isOnline,
    this.isHuflit = false,
    AppRole? role,
    this.darkMode = false,
    this.unreadNotifications = 0,
    this.statusChipText,
    this.statusChipIcon,
    this.statusChipColor,
    required this.onNotifications,
    required this.onProfile,
    this.onHuflitLogin,
  }) : role = role ?? (isHuflit ? AppRole.huflit : AppRole.guest);

  static String? resolveHuflitInitials(String? fullName, String fallbackId) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      final parts = trimmed
          .split(RegExp(r'\s+'))
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.length >= 2) {
        return '${parts[parts.length - 2][0]}${parts.last[0]}'.toUpperCase();
      }
      if (parts.isNotEmpty) {
        return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
      }
    }
    final clean = fallbackId
        .replaceFirst(RegExp(r'^sv_', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (clean.length >= 2) {
      return clean.substring(clean.length - 2).toUpperCase();
    }
    return clean.isNotEmpty ? clean.toUpperCase() : 'SV';
  }

  @override
  Widget build(BuildContext context) {
    final verified = role.isHuflit || isHuflit;
    final avatarInitials = verified ? resolveHuflitInitials(fullName, userId) : null;
    final iconColor = darkMode ? AppTokens.textWhite : AppTokens.textPrimary;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _BrandPill(
                  role: role,
                  darkMode: darkMode,
                  onTap: onHuflitLogin,
                ),
                const Spacer(),
                if (onHuflitLogin != null) ...[
                  Semantics(
                    button: true,
                    label: verified
                        ? 'Đã xác thực HUFLIT'
                        : 'Đăng nhập sinh viên HUFLIT',
                    child: SpringPressButton(
                      pressedScale: 0.88,
                      onTap: onHuflitLogin,
                      child: GlassSurface(
                        borderRadius: const BorderRadius.all(Radius.circular(22)),
                        blurSigma: 12,
                        darkMode: darkMode,
                        tintColor: verified
                            ? (darkMode
                                ? const Color(0xCC0C4A6E)
                                : const Color(0xE6E0F2FE))
                            : null,
                        borderColor: verified
                            ? AppColors.huflitGlow.withValues(alpha: 0.8)
                            : null,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            verified ? Icons.school_rounded : Icons.school_outlined,
                            color: verified
                                ? (darkMode
                                    ? AppColors.huflitGlow
                                    : AppColors.huflitBlue)
                                : iconColor,
                            size: 21,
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
                      darkMode: darkMode,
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
                  child: SpringPressButton(
                    pressedScale: 0.88,
                    onTap: onProfile,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          padding: EdgeInsets.all(verified ? 2.5 : 0),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: verified
                                  ? const [
                                      Color(0xFF38BDF8),
                                      Color(0xFF005AAB),
                                    ]
                                  : const [
                                      Color(0xFF334155),
                                      Color(0xFF0F172A),
                                    ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: verified
                                ? Border.all(
                                    color: const Color(0xFF38BDF8),
                                    width: 1.5,
                                  )
                                : Border.all(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    width: 1.4,
                                  ),
                            boxShadow: [
                              BoxShadow(
                                color: verified
                                    ? const Color(0x44005AAB)
                                    : const Color(0x330F172A),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Center(
                            child: avatarInitials != null
                                ? Text(
                                    avatarInitials,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  )
                                : const Icon(
                                    Icons.person_rounded,
                                    color: Colors.white,
                                    size: 24,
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
            if (statusChipText != null && statusChipText!.isNotEmpty) ...[
              const SizedBox(height: 8),
              GlassSurface(
                borderRadius: BorderRadius.circular(14),
                blurSigma: 10,
                darkMode: darkMode,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      statusChipIcon ?? Icons.bolt_rounded,
                      size: 13,
                      color: statusChipColor ?? AppColors.accentBlue,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusChipText!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: darkMode
                            ? AppTokens.textWhite
                            : AppTokens.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BrandPill extends StatelessWidget {
  final AppRole role;
  final bool darkMode;
  final VoidCallback? onTap;

  const _BrandPill({
    required this.role,
    required this.darkMode,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isHuflit = role.isHuflit;
    return SpringPressButton(
      pressedScale: 0.94,
      onTap: onTap,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(AppTokens.pillRadius),
        blurSigma: 14,
        darkMode: darkMode,
        borderColor: isHuflit
            ? AppColors.huflitGlow.withValues(alpha: 0.7)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/branding/app_icon.png', width: 22, height: 22),
            const SizedBox(width: 7),
            Text(
              'JIRO MAP',
              style: TextStyle(
                color: darkMode ? AppTokens.textWhite : AppTokens.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isHuflit
                    ? (darkMode
                        ? AppColors.huflitGlow.withValues(alpha: 0.22)
                        : AppColors.huflitBlue.withValues(alpha: 0.14))
                    : (darkMode
                        ? Colors.white.withValues(alpha: 0.14)
                        : AppColors.primary.withValues(alpha: 0.08)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                role.shortBadge,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                  color: isHuflit
                      ? (darkMode ? AppColors.huflitGlow : AppColors.huflitBlue)
                      : (darkMode
                          ? AppTokens.textWhite85
                          : AppTokens.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool darkMode;
  final VoidCallback onTap;

  const _RoundAction({
    required this.icon,
    required this.label,
    required this.darkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: SpringPressButton(
        pressedScale: 0.88,
        onTap: onTap,
        child: GlassSurface(
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          blurSigma: 12,
          darkMode: darkMode,
          child: SizedBox(
            width: AppTokens.minTouchTarget,
            height: AppTokens.minTouchTarget,
            child: Icon(
              icon,
              color: darkMode ? AppTokens.textWhite : AppTokens.textPrimary,
              size: 21,
            ),
          ),
        ),
      ),
    );
  }
}
