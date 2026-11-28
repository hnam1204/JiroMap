import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class BottomDock extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onScratchMap;
  final VoidCallback onBump;
  final VoidCallback onFriends;
  final VoidCallback onSettings;

  const BottomDock({
    super.key,
    required this.onSearch,
    required this.onScratchMap,
    required this.onBump,
    required this.onFriends,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        height: AppTokens.dockHeight,
        constraints: const BoxConstraints(maxWidth: 390),
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.glassSurfaceLight,
          borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          border: Border.all(color: AppColors.glassBorderLight, width: 1),
          boxShadow: const [
            BoxShadow(
              color: AppColors.ambientShadow,
              blurRadius: 24,
              spreadRadius: 1,
              offset: Offset(0, 6),
            )
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // 1. Khám phá
            _buildItem(icon: Icons.explore_outlined, label: 'Khám phá', onTap: onSearch),

            // 2. Radar sương mù
            _buildItem(icon: Icons.radar_rounded, label: 'Radar', onTap: onScratchMap),

            // 3. Hero Action Button: BUMP Instant Ping (Sensors Wave + Haptic)
            _buildBumpHero(onTap: () {
              HapticFeedback.mediumImpact();
              onBump();
            }),

            // 4. Bạn bè
            _buildItem(icon: Icons.people_outline_rounded, label: 'Bạn bè', onTap: onFriends),

            // 5. Cài đặt hệ thống
            _buildItem(icon: Icons.tune_rounded, label: 'Cài đặt', onTap: onSettings),
          ],
        ),
      ),
    );
  }

  Widget _buildItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: AppTokens.minTouchTarget, minHeight: AppTokens.minTouchTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: AppTokens.textSecondary),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: AppTokens.fontCaption,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.textMuted, // WCAG AA compliant ratio > 4.5:1
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBumpHero({required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Transform.translate(
        offset: const Offset(0, -6),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x550284C7),
                blurRadius: 14,
                spreadRadius: 2,
                offset: Offset(0, 4),
              )
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.sensors_rounded, color: Colors.white, size: 22),
              SizedBox(height: 1),
              Text(
                'BUMP',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
