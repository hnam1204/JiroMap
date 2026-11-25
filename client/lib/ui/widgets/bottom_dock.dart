import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class BottomDock extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onScratchMap;
  final VoidCallback onChat;
  final VoidCallback onPlaces;
  final VoidCallback onRecenter;

  const BottomDock({
    super.key,
    required this.onSearch,
    required this.onScratchMap,
    required this.onChat,
    required this.onPlaces,
    required this.onRecenter,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 24,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: AppColors.borderLight, width: 1),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowColor,
                blurRadius: 20,
                spreadRadius: 2,
                offset: Offset(0, 8),
              )
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1. Tìm kiếm
              _buildDockItem(
                icon: Icons.search_rounded,
                label: 'Tìm kiếm',
                onTap: onSearch,
              ),

              // 2. Khám phá (Radar)
              _buildDockItem(
                icon: Icons.radar_rounded,
                label: 'Khám phá',
                onTap: onScratchMap,
              ),

              // 3. Tin nhắn (Nút trung tâm tối giản thanh lịch)
              _buildCenterAction(
                icon: Icons.maps_ugc_rounded,
                label: 'Tin nhắn',
                onTap: onChat,
              ),

              // 4. Địa điểm
              _buildDockItem(
                icon: Icons.location_on_outlined,
                label: 'Địa điểm',
                onTap: onPlaces,
              ),

              // 5. Định vị GPS
              _buildDockItem(
                icon: Icons.my_location_rounded,
                label: 'Định vị',
                accentColor: AppColors.accentBlue,
                onTap: onRecenter,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDockItem({
    required IconData icon,
    required String label,
    Color? accentColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: accentColor ?? AppColors.textDark),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: accentColor ?? AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x330F172A),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                )
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
