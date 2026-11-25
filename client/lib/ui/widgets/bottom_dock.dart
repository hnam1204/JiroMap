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
          constraints: const BoxConstraints(maxWidth: 390),
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.glassSurfaceLight,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: AppColors.glassBorderLight, width: 1),
            boxShadow: const [
              BoxShadow(
                color: AppColors.ambientShadow,
                blurRadius: 24,
                spreadRadius: 2,
                offset: Offset(0, 8),
              )
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1. Lộ trình
              _buildItem(icon: Icons.explore_outlined, label: 'Khám phá', onTap: onSearch),

              // 2. Radar sương mù
              _buildItem(icon: Icons.radar_rounded, label: 'Radar', onTap: onScratchMap),

              // 3. Hero Action Button: BUMP Instant Ping (Luminous Cobalt Center)
              _buildHeroButton(icon: Icons.near_me_rounded, label: 'BUMP', onTap: onChat),

              // 4. Bạn bè / Đội nhóm
              _buildItem(icon: Icons.people_outline_rounded, label: 'Bạn bè', onTap: onPlaces),

              // 5. Định vị vị trí hiện tại
              _buildItem(icon: Icons.my_location_rounded, label: 'Định vị', accentColor: AppColors.accentBlue, onTap: onRecenter),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItem({
    required IconData icon,
    required String label,
    Color? accentColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: accentColor ?? AppColors.textDark),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: accentColor ?? AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF0284C7), Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x400284C7),
                  blurRadius: 12,
                  spreadRadius: 1,
                  offset: Offset(0, 4),
                )
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
