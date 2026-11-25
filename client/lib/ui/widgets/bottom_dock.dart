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
      left: 16,
      right: 16,
      bottom: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 1. Nút tìm kiếm (Tròn, trắng)
          _buildCircleButton(
            icon: Icons.search_rounded,
            color: AppColors.primary,
            onTap: onSearch,
          ),

          // 2. Cụm trung tâm (Scratch Map - Chat - Địa điểm)
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Nút "scratch map"
              _buildFeatureItem(
                label: 'scratch map',
                badgeWidget: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(color: Color(0x33F59E0B), blurRadius: 8, offset: Offset(0, 3)),
                    ],
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 26),
                ),
                onTap: onScratchMap,
              ),

              const SizedBox(width: 14),

              // Nút "Trò chuyện" (Nổi bật nhất ở giữa)
              _buildFeatureItem(
                label: 'Trò chuyện',
                badgeWidget: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(color: Color(0x24000000), blurRadius: 12, offset: Offset(0, 4)),
                    ],
                  ),
                  child: const Center(
                    child: Icon(Icons.chat_bubble_rounded, color: AppColors.chatBubbleBlue, size: 30),
                  ),
                ),
                onTap: onChat,
              ),

              const SizedBox(width: 14),

              // Nút "Địa điểm" (+6 Places)
              _buildFeatureItem(
                label: 'Địa điểm',
                badgeWidget: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFA78BFA), Color(0xFF6D28D9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(color: Color(0x337C3AED), blurRadius: 8, offset: Offset(0, 3)),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      '+6',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                  ),
                ),
                onTap: onPlaces,
              ),
            ],
          ),

          // 3. Nút định vị căn giữa (Tròn, trắng)
          _buildCircleButton(
            icon: Icons.my_location_rounded,
            color: AppColors.primary,
            onTap: onRecenter,
          ),
        ],
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(25),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(color: AppColors.glassShadow, blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }

  Widget _buildFeatureItem({
    required String label,
    required Widget badgeWidget,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          badgeWidget,
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
