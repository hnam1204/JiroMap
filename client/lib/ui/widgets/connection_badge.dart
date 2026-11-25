import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class ConnectionBadge extends StatelessWidget {
  final bool isConnected;
  final String userId;

  const ConnectionBadge({
    super.key,
    required this.isConnected,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          )
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isConnected ? AppColors.online : AppColors.offline,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isConnected ? 'Online ($userId)' : 'Mất kết nối',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
