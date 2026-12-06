import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import 'jiro_icons.dart';
import 'tactile_motion.dart';

class JiroFloatingActions extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onRecenter;
  final bool isHybrid;
  final bool isLocating;
  final bool isLocationLocked;
  final VoidCallback? onToggleLayer;
  final double cameraBearingDeg;
  final VoidCallback? onResetNorth;

  const JiroFloatingActions({
    super.key,
    required this.onSearch,
    required this.onRecenter,
    this.isHybrid = false,
    this.isLocating = false,
    this.isLocationLocked = false,
    this.onToggleLayer,
    this.cameraBearingDeg = 0.0,
    this.onResetNorth,
  });

  @override
  Widget build(BuildContext context) {
    final showCompass = cameraBearingDeg.abs() > 4.0 && onResetNorth != null;
    final darkMode = isHybrid;
    final defaultFg = darkMode ? AppTokens.textWhite : AppTokens.textPrimary;
    final locateFg = darkMode ? AppColors.skyGlow : AppColors.accentBlue;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showCompass) ...[
          Semantics(
            button: true,
            label: 'Xoay bản đồ về hướng Bắc',
            child: SpringPressButton(
              pressedScale: 0.88,
              onTap: onResetNorth,
              child: GlassSurface(
                borderRadius: const BorderRadius.all(Radius.circular(24)),
                blurSigma: 12,
                darkMode: darkMode,
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: Center(
                    child: Transform.rotate(
                      angle: -cameraBearingDeg * math.pi / 180.0,
                      child: const JiroCompassNeedleIcon(size: 24),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        GlassSurface(
          borderRadius: BorderRadius.circular(26),
          blurSigma: 14,
          darkMode: darkMode,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _RailButton(
                icon: JiroPinSparkleIcon(color: defaultFg, size: 22),
                label: 'Tìm kiếm',
                onTap: onSearch,
              ),
              if (onToggleLayer != null) ...[
                _RailDivider(darkMode: darkMode),
                _RailButton(
                  icon: JiroLayersIcon(
                    color: defaultFg,
                    isHybrid: isHybrid,
                    size: 22,
                  ),
                  label: isHybrid ? 'Bản đồ đường phố' : 'Bản đồ vệ tinh',
                  onTap: onToggleLayer!,
                ),
              ],
              _RailDivider(darkMode: darkMode),
              _RailButton(
                icon: JiroLocateRadarIcon(
                  color: locateFg,
                  size: 22,
                  isLocating: isLocating,
                  isLocked: isLocationLocked,
                ),
                label: 'Định vị tôi',
                onTap: onRecenter,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RailDivider extends StatelessWidget {
  final bool darkMode;

  const _RailDivider({required this.darkMode});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: darkMode ? Colors.white12 : const Color(0x180F172A),
    );
  }
}

class _RailButton extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback onTap;

  const _RailButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: SpringPressButton(
        pressedScale: 0.86,
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(child: icon),
        ),
      ),
    );
  }
}
