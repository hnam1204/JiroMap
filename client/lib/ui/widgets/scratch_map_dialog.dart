import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class ScratchMapDialog extends StatelessWidget {
  const ScratchMapDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: AppColors.scratchGold, size: 26),
          SizedBox(width: 8),
          Text('Scratch Map', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bản đồ sương mù (Fog of War)',
            style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark),
          ),
          const SizedBox(height: 6),
          const Text(
            'Bạn di chuyển xe tới đâu, bản đồ khu vực đó sẽ tự động được cào sáng.',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ĐÃ KHÁM PHÁ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                SizedBox(height: 4),
                Text('14.8% TP. Hồ Chí Minh', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF78350F))),
              ],
            ),
          ),
        ],
      ),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('Tiếp tục khám phá'),
        ),
      ],
    );
  }
}
