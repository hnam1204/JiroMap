import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class SpeedometerHud extends StatelessWidget {
  final double speedKmh;

  const SpeedometerHud({super.key, required this.speedKmh});

  @override
  Widget build(BuildContext context) {
    final isDriving = speedKmh >= 15.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xF0111827), // Kính mờ siêu tối cao cấp
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x26FFFFFF), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 16,
            offset: Offset(0, 6),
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
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDriving ? AppColors.speedHighlight : Colors.white38,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                isDriving ? 'ĐANG LÁI XE' : 'ĐỨNG YÊN',
                style: TextStyle(
                  color: isDriving ? AppColors.speedHighlight : Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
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
                  color: AppColors.textWhite,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                'km/h',
                style: TextStyle(
                  color: AppColors.speedAccent,
                  fontSize: 13,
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
