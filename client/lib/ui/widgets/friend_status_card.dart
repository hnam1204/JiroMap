import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../models/telemetry_data.dart';
import '../../models/user_profile.dart';
import 'tactile_motion.dart';

class FriendStatusCard extends StatelessWidget {
  final TelemetryData data;
  final VoidCallback onTap;
  final VoidCallback? onNudge;
  final bool darkMode;

  const FriendStatusCard({
    super.key,
    required this.data,
    required this.onTap,
    this.onNudge,
    this.darkMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMoving = data.speed >= 10.0;
    final initials = UserProfile.initialsFrom(data.nickname);
    final gradColors = AvatarPalette.colorsFor(data.avatarColor);

    return GlassSurface(
      borderRadius: const BorderRadius.all(Radius.circular(22)),
      blurSigma: 14,
      darkMode: darkMode,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadarPulseRing(
                    size: 38,
                    color:
                        isMoving ? AppColors.accentBlue : AppColors.emeraldPulse,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: gradColors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: initials != null
                            ? Text(
                                initials,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11),
                              )
                            : const Icon(
                                Icons.person_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                data.displayLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: darkMode
                                        ? AppTokens.textWhite
                                        : AppColors.textDark),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Icon(Icons.speed_outlined,
                                size: 13, color: AppColors.emeraldPulse),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              Formatters.formatSpeed(data.speed),
                              style: TextStyle(
                                color: isMoving
                                    ? (darkMode
                                        ? AppColors.skyGlow
                                        : AppColors.accentBlue)
                                    : (darkMode
                                        ? AppTokens.textWhiteMuted
                                        : AppColors.textMuted),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              ' • ${data.battery}%',
                              style: TextStyle(
                                color: darkMode
                                    ? AppTokens.textWhiteMuted
                                    : AppColors.textMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onNudge != null) ...[
            const SizedBox(width: 10),
            SpringPressButton(
              pressedScale: 0.85,
              onTap: onNudge,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: darkMode
                      ? AppColors.skyGlow.withValues(alpha: 0.18)
                      : AppColors.accentBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: darkMode
                        ? AppColors.skyGlow.withValues(alpha: 0.4)
                        : AppColors.accentBlue.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.vibration_rounded,
                        size: 14,
                        color: darkMode
                            ? AppColors.skyGlow
                            : AppColors.accentBlue),
                    const SizedBox(width: 4),
                    Text(
                      'Huých',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: darkMode
                            ? AppColors.skyGlow
                            : AppColors.accentBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
