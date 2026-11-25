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
          constraints: const BoxConstraints(maxWidth: 440),
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xF2FFFFFF), // Kính mờ siêu sang
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: const Color(0x4DFFFFFF), width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x24000000),
                blurRadius: 24,
                spreadRadius: 2,
                offset: Offset(0, 8),
              )
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Nút Tìm kiếm
              _buildIconButton(
                icon: Icons.search_rounded,
                tooltip: 'Tìm kiếm',
                onTap: onSearch,
              ),

              // 2. Nút Scratch Map
              _buildFeatureButton(
                label: 'Cào map',
                badge: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(color: Color(0x33F59E0B), blurRadius: 8, offset: Offset(0, 3)),
                    ],
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22),
                ),
                onTap: onScratchMap,
              ),

              // 3. Nút Trò chuyện (Tâm điểm nổi khối 3D)
              _buildFeatureButton(
                label: 'Trò chuyện',
                badge: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFF60A5FA), Color(0xFF2563EB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0x4D2563EB), blurRadius: 12, offset: Offset(0, 4)),
                    ],
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: const Center(
                    child: Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 26),
                  ),
                ),
                onTap: onChat,
              ),

              // 4. Nút Địa điểm (+6 Places)
              _buildFeatureButton(
                label: 'Địa điểm',
                badge: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFFA78BFA), Color(0xFF7C3AED)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(color: Color(0x337C3AED), blurRadius: 8, offset: Offset(0, 3)),
                    ],
                  ),
                  child: const Center(
                    child: Text('+6', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
                  ),
                ),
                onTap: onPlaces,
              ),

              // 5. Nút Định vị
              _buildIconButton(
                icon: Icons.my_location_rounded,
                tooltip: 'Vị trí của tôi',
                color: AppColors.primary,
                onTap: onRecenter,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required String tooltip,
    Color color = const Color(0xFF4B5563),
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildFeatureButton({
    required String label,
    required Widget badge,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          badge,
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
