import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class SpeedometerHud extends StatelessWidget {
  final double speedKmh;

  const SpeedometerHud({super.key, required this.speedKmh});

  @override
  Widget build(BuildContext context) {
    final isDriving = speedKmh >= 15.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.glassDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x1AFFFFFF), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDriving ? Icons.bolt_rounded : Icons.pause_circle_rounded,
                size: 14,
                color: isDriving ? AppColors.speedHighlight : Colors.white60,
              ),
              const SizedBox(width: 4),
              Text(
                isDriving ? 'ĐANG LÁI XE' : 'ĐỨNG YÊN',
                style: TextStyle(
                  color: isDriving ? AppColors.speedHighlight : Colors.white60,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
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
                  color: AppColors.textWhite,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                'km/h',
                style: TextStyle(
                  color: AppColors.speedAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
