import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class TopHeaderBar extends StatelessWidget {
  final String userId;
  final bool isOnline;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenNotifications;

  const TopHeaderBar({
    super.key,
    required this.userId,
    required this.isOnline,
    required this.onOpenSettings,
    required this.onOpenNotifications,
  });

  @override
  Widget build(BuildContext context) {
    final avatarLetters = userId.length >= 2 ? userId.substring(0, 2).toUpperCase() : 'ME';

    return SafeArea(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 560),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hàng 1: Brand Logo tối giản & Avatar Profile
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Logo JIROMAP phong cách Minimalist Titanium
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x260F172A),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        )
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.near_me_outlined, color: Colors.white, size: 15),
                        SizedBox(width: 6),
                        Text(
                          'JIROMAP',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Avatar Profile tối giản với viền mỏng
                  InkWell(
                    onTap: onOpenSettings,
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF1E293B),
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [
                              BoxShadow(color: AppColors.shadowColor, blurRadius: 8, offset: Offset(0, 2)),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              avatarLetters,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: isOnline ? AppColors.online : AppColors.offline,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Hàng 2: Trạng thái mã hóa & Chuông thông báo tối giản
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderLight, width: 1),
                      boxShadow: const [
                        BoxShadow(color: AppColors.shadowColor, blurRadius: 8, offset: Offset(0, 2)),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.shield_outlined, size: 13, color: AppColors.online),
                        SizedBox(width: 5),
                        Text(
                          'Định vị bảo mật • Đang bật',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  InkWell(
                    onTap: onOpenNotifications,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderLight, width: 1),
                        boxShadow: const [
                          BoxShadow(color: AppColors.shadowColor, blurRadius: 8, offset: Offset(0, 2)),
                        ],
                      ),
                      child: const Icon(Icons.notifications_outlined, size: 18, color: AppColors.textDark),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
