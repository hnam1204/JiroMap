import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class TopHeaderBar extends StatefulWidget {
  final String userId;
  final bool isOnline;
  final int latencyMs;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenNotifications;

  const TopHeaderBar({
    super.key,
    required this.userId,
    required this.isOnline,
    this.latencyMs = 45,
    required this.onOpenSettings,
    required this.onOpenNotifications,
  });

  @override
  State<TopHeaderBar> createState() => _TopHeaderBarState();
}

class _TopHeaderBarState extends State<TopHeaderBar> {
  int _tapCount = 0;
  DateTime? _lastTap;

  void _handleLogoTap() {
    final now = DateTime.now();
    if (_lastTap == null || now.difference(_lastTap!) > const Duration(seconds: 2)) {
      _tapCount = 1;
    } else {
      _tapCount++;
    }
    _lastTap = now;

    if (_tapCount >= 5) {
      _tapCount = 0;
      _showDebugDialog();
    }
  }

  void _showDebugDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.cardRadius)),
        title: const Text('DEBUG TELEMETRY', style: TextStyle(color: AppTokens.textWhite, fontSize: 14, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _debugRow('Trạng thái kết nối', widget.isOnline ? 'ONLINE (REALTIME)' : 'OFFLINE'),
            _debugRow('Độ trễ Edge Worker', '${widget.latencyMs} ms'),
            _debugRow('Cụm máy chủ', 'Cloudflare Workers (Edge VN)'),
            _debugRow('Hệ quy chiếu', 'WGS84 / EPSG:3857'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ĐÓNG', style: TextStyle(color: AppColors.iceCyan)),
          ),
        ],
      ),
    );
  }

  Widget _debugRow(String title, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(color: AppTokens.textWhite85, fontSize: 12)),
          Text(val, style: const TextStyle(color: AppColors.iceCyan, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatarText = widget.userId.length >= 2 ? widget.userId.substring(0, 2).toUpperCase() : 'ME';

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            height: AppTokens.headerHeight,
            constraints: const BoxConstraints(maxWidth: 540),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.glassSurfaceLight,
              borderRadius: BorderRadius.circular(AppTokens.pillRadius),
              border: Border.all(color: AppColors.glassBorderLight, width: 1),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.ambientShadow,
                  blurRadius: 18,
                  offset: Offset(0, 3),
                )
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 1. Logo Brand + Status Dot (Tap 5 times to reveal debug ms)
                InkWell(
                  onTap: _handleLogoTap,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: widget.isOnline ? AppTokens.statusOnline : AppTokens.statusOffline,
                            shape: BoxShape.circle,
                            boxShadow: widget.isOnline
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
                            letterSpacing: 1.4,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 2. Actions: Notifications & Profile Avatar (Touch Target >= 44x44)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: AppTokens.minTouchTarget,
                      height: AppTokens.minTouchTarget,
                      child: IconButton(
                        onPressed: widget.onOpenNotifications,
                        tooltip: 'Thông báo',
                        icon: const Icon(Icons.notifications_none_rounded, size: 21, color: AppTokens.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: AppTokens.minTouchTarget,
                      height: AppTokens.minTouchTarget,
                      child: Center(
                        child: InkWell(
                          onTap: widget.onOpenSettings,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            width: 34,
                            height: 34,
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
