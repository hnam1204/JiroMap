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
          constraints: const BoxConstraints(maxWidth: 600), // Chống kéo giãn trên màn hình máy tính
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dòng trên: Logo BUMP 3D và Avatar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Logo BUMP 3D
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x4D2563EB),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        )
                      ],
                      border: Border.all(color: const Color(0x4DFFFFFF), width: 1.5),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.near_me_rounded, color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'BUMP',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Avatar Profile với viền phát sáng
                  InkWell(
                    onTap: onOpenSettings,
                    borderRadius: BorderRadius.circular(25),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFF60A5FA), Color(0xFF1D4ED8)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x332563EB),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              )
                            ],
                            border: Border.all(color: Colors.white, width: 2.5),
                          ),
                          child: Center(
                            child: Text(
                              avatarLetters,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: Container(
                            width: 13,
                            height: 13,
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

              // Dòng dưới: Pill "Lượt xem hôm nay" + Nút chuông thông báo
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xF2FFFFFF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0x4DFFFFFF), width: 1),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        )
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_rounded, size: 14, color: AppColors.textMuted),
                        SizedBox(width: 6),
                        Text(
                          'Lượt xem hôm nay',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  InkWell(
                    onTap: onOpenNotifications,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xF2FFFFFF),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0x4DFFFFFF), width: 1),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          )
                        ],
                      ),
                      child: const Icon(Icons.notifications_rounded, size: 20, color: AppColors.primary),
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
