import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/user_profile.dart';
import 'tactile_motion.dart';

class JiroTopBar extends StatelessWidget {
  final String userId;
  final UserProfile profile;
  final bool isOnline;
  final bool darkMode;
  final int unreadNotifications;
  final String? statusChipText;
  final IconData? statusChipIcon;
  final Color? statusChipColor;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  const JiroTopBar({
    super.key,
    required this.userId,
    this.profile = const UserProfile(),
    required this.isOnline,
    this.darkMode = false,
    this.unreadNotifications = 0,
    this.statusChipText,
    this.statusChipIcon,
    this.statusChipColor,
    required this.onNotifications,
    required this.onProfile,
  });

  @override
  Widget build(BuildContext context) {
    final initials = UserProfile.initialsFrom(profile.nickname);
    final gradColors = AvatarPalette.colorsFor(profile.avatarColor);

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
                _BrandPill(darkMode: darkMode),
                const Spacer(),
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
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: gradColors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.85),
                              width: 1.6,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: gradColors.first.withValues(alpha: 0.32),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Center(
                            child: initials != null
                                ? Text(
                                    initials,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
  final bool darkMode;

  const _BrandPill({required this.darkMode});

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      borderRadius: BorderRadius.circular(AppTokens.pillRadius),
      blurSigma: 14,
      darkMode: darkMode,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/branding/app_icon.png', width: 22, height: 22),
          const SizedBox(width: 8),
          Text(
            'JIRO MAP',
            style: TextStyle(
              color: darkMode ? AppTokens.textWhite : AppTokens.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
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
