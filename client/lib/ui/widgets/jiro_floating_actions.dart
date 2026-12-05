import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import 'tactile_motion.dart';

class JiroFloatingActions extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onRecenter;
  final bool isHybrid;
  final VoidCallback? onToggleLayer;
  final double cameraBearingDeg;
  final VoidCallback? onResetNorth;

  const JiroFloatingActions({
    super.key,
    required this.onSearch,
    required this.onRecenter,
    this.isHybrid = false,
    this.onToggleLayer,
    this.cameraBearingDeg = 0.0,
    this.onResetNorth,
  });

  @override
  Widget build(BuildContext context) {
    final showCompass = cameraBearingDeg.abs() > 4.0 && onResetNorth != null;
    final darkMode = isHybrid;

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
                  child: Transform.rotate(
                    angle: -cameraBearingDeg * math.pi / 180.0,
                    child: const Icon(
                      Icons.explore_rounded,
                      color: AppColors.roseAlert,
                      size: 24,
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
                icon: Icons.search_rounded,
                label: 'Tìm kiếm',
                darkMode: darkMode,
                onTap: onSearch,
              ),
              if (onToggleLayer != null) ...[
                _RailDivider(darkMode: darkMode),
                _RailButton(
                  icon: isHybrid
                      ? Icons.map_outlined
                      : Icons.satellite_alt_rounded,
                  label: isHybrid ? 'Bản đồ đường phố' : 'Bản đồ vệ tinh',
                  darkMode: darkMode,
                  onTap: onToggleLayer!,
                ),
              ],
              _RailDivider(darkMode: darkMode),
              _RailButton(
                icon: Icons.my_location_rounded,
                label: 'Định vị tôi',
                darkMode: darkMode,
                emphasized: true,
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
  final IconData icon;
  final String label;
  final bool darkMode;
  final bool emphasized;
  final VoidCallback onTap;

  const _RailButton({
    required this.icon,
    required this.label,
    required this.darkMode,
    required this.onTap,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = emphasized
        ? (darkMode ? AppColors.huflitGlow : AppColors.accentBlue)
        : (darkMode ? AppTokens.textWhite : AppTokens.textPrimary);

    return Semantics(
      button: true,
      label: label,
      child: SpringPressButton(
        pressedScale: 0.86,
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: fg, size: 22),
        ),
      ),
    );
  }
}
