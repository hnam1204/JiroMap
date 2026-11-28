import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class SpeedometerHud extends StatelessWidget {
  final double speedKmh;

  const SpeedometerHud({super.key, required this.speedKmh});

  @override
  Widget build(BuildContext context) {
    final isMoving = speedKmh >= 3.0;
    final isDriving = speedKmh >= 15.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.symmetric(
        horizontal: isMoving ? 14 : 10,
        vertical: isMoving ? 8 : 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.glassSurfaceDark,
        borderRadius: BorderRadius.circular(isMoving ? AppTokens.cardRadius : AppTokens.pillRadius),
        border: Border.all(color: AppColors.glassBorderDark, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          )
        ],
      ),
      child: isMoving
          // Moving state: Full HUD Card
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDriving ? AppColors.roseAlert : AppColors.iceCyan,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isDriving ? 'LÁI XE' : 'DI CHUYỂN',
                      style: TextStyle(
                        color: isDriving ? AppColors.roseAlert : AppColors.iceCyan,
                        fontSize: AppTokens.fontCaption,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${speedKmh.toInt()}',
                      style: const TextStyle(
                        color: AppTokens.textWhite,
                        fontSize: AppTokens.fontSpeed,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'km/h',
                      style: TextStyle(
                        color: AppColors.iceCyan,
                        fontSize: AppTokens.fontBodySm,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            )
          // Stationary state: Slim Chip (Minimal Map Obscuration)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTokens.statusOffline,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'ĐỨNG YÊN',
                  style: TextStyle(
                    color: AppTokens.textWhite85, // 88% White (WCAG AA compliant on dark)
                    fontSize: AppTokens.fontCaption,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
    );
  }
}
