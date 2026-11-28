import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';

/// Single Right-Rail Map Layer Toggle Button (44x44 minimum touch target)
class MapLayerControl extends StatelessWidget {
  final VoidCallback onToggleStyle;
  final bool isHybrid;

  const MapLayerControl({
    super.key,
    required this.onToggleStyle,
    this.isHybrid = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppTokens.minTouchTarget,
      height: AppTokens.minTouchTarget,
      decoration: BoxDecoration(
        color: AppColors.glassSurfaceLight,
        borderRadius: BorderRadius.circular(AppTokens.buttonRadius),
        border: Border.all(color: AppColors.glassBorderLight, width: 1),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ambientShadow,
            blurRadius: 14,
            offset: Offset(0, 3),
          )
        ],
      ),
      child: Tooltip(
        message: isHybrid ? 'Chuyển về Bản đồ Đường phố' : 'Chuyển sang Bản đồ Vệ tinh',
        child: InkWell(
          onTap: onToggleStyle,
          borderRadius: BorderRadius.circular(AppTokens.buttonRadius),
          child: Center(
            child: Icon(
              isHybrid ? Icons.map_outlined : Icons.satellite_alt_rounded,
              size: 20,
              color: AppTokens.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating Recenter Button positioned in Thumb Zone (Right-Bottom)
class RecenterFloatingButton extends StatelessWidget {
  final VoidCallback onRecenter;
  final bool isTracking;

  const RecenterFloatingButton({
    super.key,
    required this.onRecenter,
    this.isTracking = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.glassSurfaceLight,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.glassBorderLight, width: 1),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ambientShadow,
            blurRadius: 16,
            offset: Offset(0, 4),
          )
        ],
      ),
      child: Tooltip(
        message: 'Định vị lại vị trí của bạn',
        child: InkWell(
          onTap: onRecenter,
          borderRadius: BorderRadius.circular(24),
          child: Center(
            child: Icon(
              isTracking ? Icons.my_location_rounded : Icons.location_searching_rounded,
              size: 22,
              color: isTracking ? AppColors.accentBlue : AppTokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
