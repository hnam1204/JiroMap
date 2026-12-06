import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/user_profile.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/scratch_map_service.dart';
import 'avatar_badge.dart';
import 'jiro_icons.dart';
import 'tactile_motion.dart';

class ScratchMapHud extends StatelessWidget {
  final ScratchMapStats stats;
  final UserProfile profile;
  final String userId;
  final VoidCallback onClose;
  final VoidCallback onRecenter;

  const ScratchMapHud({
    super.key,
    required this.stats,
    required this.profile,
    required this.userId,
    required this.onClose,
    required this.onRecenter,
  });

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.of(context).padding.top;
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final progress = (stats.exploredPercent / 100.0).clamp(0.02, 1.0);
    final pctText = stats.exploredPercent < 10
        ? stats.exploredPercent.toStringAsFixed(1)
        : stats.exploredPercent.toStringAsFixed(0);

    return Stack(
      children: [
        // Top left stats badge
        Positioned(
          top: safeTop + 68,
          left: 16,
          child: GlassSurface(
            borderRadius: BorderRadius.circular(20),
            blurSigma: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$pctText% đã khám phá',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppTokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${stats.cellCount} điểm • ${stats.areaKm2.toStringAsFixed(2)} km²',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentBlue,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Left vertical exploration gauge with user avatar thumb
        Positioned(
          left: 16,
          top: safeTop + 150,
          bottom: safeBottom + 108,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final trackH = constraints.maxHeight.clamp(120.0, 320.0);
              final fillH = (trackH * progress).clamp(26.0, trackH);
              return Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 38,
                  height: trackH,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 24,
                        height: trackH,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x240F172A),
                              blurRadius: 14,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            width: 24,
                            height: fillH,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        bottom: (fillH - 18).clamp(0.0, trackH - 36),
                        child: JiroAvatarBadge(
                          nickname: profile.nickname,
                          avatarColor: profile.avatarColor,
                          avatarPhoto: profile.avatarPhoto,
                          size: 36,
                          fontSize: 11,
                          border: Border.all(color: Colors.white, width: 2.2),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x380284C7),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Bottom control strip
        Positioned(
          left: 16,
          right: 16,
          bottom: safeBottom + 20,
          child: Row(
            children: [
              SpringPressButton(
                onTap: () {
                  HapticMotionService.instance.selection();
                  onClose();
                },
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(24),
                  blurSigma: 14,
                  padding: const EdgeInsets.all(14),
                  child: const Icon(Icons.close_rounded,
                      color: AppColors.textDark, size: 22),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(28),
                  blurSigma: 14,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$pctText%',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                            const Text(
                              'bản đồ đã mở khóa',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                          ),
                        ),
                        child: const Center(
                          child: JiroMapFoldIcon(color: Colors.white, size: 19),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SpringPressButton(
                onTap: () {
                  HapticMotionService.instance.tapMedium();
                  onRecenter();
                },
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(24),
                  blurSigma: 14,
                  padding: const EdgeInsets.all(14),
                  child: const JiroLocateRadarIcon(
                    color: AppColors.accentBlue,
                    size: 22,
                    isLocked: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
