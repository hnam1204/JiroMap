import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class JiroBottomActions extends StatelessWidget {
  final VoidCallback onPlaces;
  final VoidCallback onChat;
  final VoidCallback onFriends;

  const JiroBottomActions({
    super.key,
    required this.onPlaces,
    required this.onChat,
    required this.onFriends,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.glassSurfaceLight,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.glassBorderLight),
        boxShadow: const [
          BoxShadow(
              color: AppColors.ambientShadow,
              blurRadius: 20,
              offset: Offset(0, 6)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _BottomAction(
              icon: Icons.explore_outlined, label: 'Khám phá', onTap: onPlaces),
          _BottomAction(
            icon: Icons.chat_bubble_rounded,
            label: 'Trò chuyện',
            emphasized: true,
            onTap: () {
              HapticFeedback.mediumImpact();
              onChat();
            },
          ),
          _BottomAction(
              icon: Icons.people_alt_rounded,
              label: 'Bạn bè',
              onTap: onFriends),
        ],
      ),
    );
  }
}

class _BottomAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool emphasized;
  final VoidCallback onTap;

  const _BottomAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = emphasized ? 72.0 : 58.0;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(38),
        child: SizedBox(
          width: 92,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: emphasized ? AppColors.accentBlue : Colors.white,
                  gradient: emphasized
                      ? const LinearGradient(
                          colors: [Color(0xFF38BDF8), Color(0xFF2563EB)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: emphasized
                          ? const Color(0x442563EB)
                          : AppColors.ambientShadow,
                      blurRadius: emphasized ? 16 : 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(icon,
                    color: emphasized ? Colors.white : AppColors.accentBlue,
                    size: emphasized ? 27 : 25),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTokens.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
