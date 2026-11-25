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
    final avatarText = userId.length >= 2 ? userId.substring(0, 2).toUpperCase() : 'ME';

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 540),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.glassSurfaceLight,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.glassBorderLight, width: 1),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.ambientShadow,
                  blurRadius: 20,
                  offset: Offset(0, 4),
                )
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 1. Logo Brand & Pulsing Dot
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isOnline ? AppColors.emeraldPulse : AppColors.offline,
                        shape: BoxShape.circle,
                        boxShadow: isOnline
                            ? [const BoxShadow(color: Color(0x6610B981), blurRadius: 6, spreadRadius: 1)]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'JIROMAP',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: AppColors.textDark,
                      ),
                    ),
                  ],
                ),

                // 2. Center Pill (Status Telemetry)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isOnline ? Icons.bolt_rounded : Icons.cloud_off_rounded,
                        size: 13,
                        color: isOnline ? AppColors.accentBlue : AppColors.offline,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isOnline ? 'LIVE • 47ms' : 'OFFLINE',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. Actions: Notifications & Profile
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: onOpenNotifications,
                      borderRadius: BorderRadius.circular(16),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(Icons.notifications_none_rounded, size: 20, color: AppColors.textDark),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: onOpenSettings,
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Center(
                          child: Text(
                            avatarText,
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
