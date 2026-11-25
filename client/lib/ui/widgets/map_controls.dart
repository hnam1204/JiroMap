import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class MapControls extends StatelessWidget {
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onToggleStyle;
  final VoidCallback onResetBearing;

  const MapControls({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onToggleStyle,
    required this.onResetBearing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.glassSurfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.glassBorderLight, width: 1),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ambientShadow,
            blurRadius: 16,
            offset: Offset(0, 4),
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildBtn(icon: Icons.add_rounded, tooltip: 'Phóng to', onTap: onZoomIn),
          Container(width: 22, height: 1, color: const Color(0xFFE2E8F0)),
          _buildBtn(icon: Icons.remove_rounded, tooltip: 'Thu nhỏ', onTap: onZoomOut),
          Container(width: 22, height: 1, color: const Color(0xFFE2E8F0)),
          _buildBtn(icon: Icons.layers_outlined, tooltip: 'Đổi kiểu bản đồ', onTap: onToggleStyle),
          Container(width: 22, height: 1, color: const Color(0xFFE2E8F0)),
          _buildBtn(icon: Icons.navigation_outlined, tooltip: 'Bắc', onTap: onResetBearing),
        ],
      ),
    );
  }

  Widget _buildBtn({required IconData icon, required String tooltip, required VoidCallback onTap}) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, size: 20, color: AppColors.textDark),
        ),
      ),
    );
  }
}
