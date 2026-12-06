import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/app_notification_item.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/local_notification_service.dart';
import 'tactile_motion.dart';

class NotificationSheet extends StatelessWidget {
  final ValueChanged<String>? onSelectSender;
  final VoidCallback? onQuickConnect;

  const NotificationSheet({
    super.key,
    this.onSelectSender,
    this.onQuickConnect,
  });

  IconData _iconFor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.chat:
        return Icons.chat_bubble_rounded;
      case AppNotificationType.friendRequest:
        return Icons.person_add_alt_1_rounded;
      case AppNotificationType.proximity:
        return Icons.near_me_rounded;
      case AppNotificationType.nudge:
        return Icons.vibration_rounded;
      case AppNotificationType.system:
        return Icons.notifications_active_rounded;
    }
  }

  Color _colorFor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.chat:
        return AppColors.accentBlue;
      case AppNotificationType.friendRequest:
        return AppColors.emeraldPulse;
      case AppNotificationType.proximity:
        return AppColors.roseAlert;
      case AppNotificationType.nudge:
        return AppColors.accentBlue;
      case AppNotificationType.system:
        return AppColors.primary;
    }
  }

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final service = LocalNotificationService.instance;

    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.42,
      maxChildSize: 0.90,
      expand: false,
      snap: true,
      snapSizes: const [0.48, 0.62, 0.90],
      builder: (context, scrollController) {
        return ValueListenableBuilder<List<AppNotificationItem>>(
          valueListenable: service.history,
          builder: (context, items, _) {
            return SpatialSheetFrame(
              scrollController: scrollController,
              footer: items.isEmpty && onQuickConnect != null
                  ? SpringPressButton(
                      pressedScale: 0.96,
                      onTap: () {
                        HapticMotionService.instance.selection();
                        Navigator.pop(context);
                        onQuickConnect!();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.qr_code_scanner_rounded,
                                color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Kết bạn qua QR hoặc Link mời',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : null,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.accentBlue.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.notifications_rounded,
                          color: AppColors.accentBlue,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Thông báo & Hoạt động',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                      ),
                      if (items.isNotEmpty)
                        TextButton(
                          onPressed: service.clearHistory,
                          child: const Text(
                            'Xóa hết',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.textMuted),
                          ),
                        ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded,
                            size: 20, color: AppColors.textMuted),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 34),
                      child: Column(
                        children: [
                          Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFFE0F2FE), Color(0xFFF1F5F9)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x1F0284C7),
                                  blurRadius: 18,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.notifications_active_outlined,
                              size: 36,
                              color: AppColors.accentBlue,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Chưa có thông báo mới',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Tin nhắn nhanh, huých rung, lời mời kết bạn và cảnh báo < 200m sẽ hiện tại đây.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...items.map((item) {
                      final color = _colorFor(item.type);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          onTap: () {
                            if (item.senderId != null &&
                                onSelectSender != null) {
                              onSelectSender!(item.senderId!);
                              Navigator.pop(context);
                            }
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: item.isRead
                                  ? const Color(0xFFF8FAFC)
                                  : color.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: item.isRead
                                    ? const Color(0xFFE2E8F0)
                                    : color.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(_iconFor(item.type),
                                      color: color, size: 18),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: AppTokens.textPrimary,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            _formatTime(item.timestamp),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        item.body,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTokens.textSecondary,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
