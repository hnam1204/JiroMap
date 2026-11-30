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
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _BottomAction(
            icon: Icons.map_outlined, label: 'Khám phá', onTap: onPlaces),
        _BottomAction(
          icon: Icons.chat_bubble_outline_rounded,
          label: 'Trò chuyện',
          emphasized: true,
          onTap: () {
            HapticFeedback.mediumImpact();
            onChat();
          },
        ),
        _BottomAction(
            icon: Icons.groups_outlined, label: 'Bạn bè', onTap: onFriends),
      ],
    );
  }
}

class _BottomAction extends StatefulWidget {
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
  State<_BottomAction> createState() => _BottomActionState();
}

class _BottomActionState extends State<_BottomAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.emphasized ? 72.0 : 58.0;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.88 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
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
                    color: widget.emphasized ? AppColors.accentBlue : Colors.white,
                    gradient: widget.emphasized
                        ? const LinearGradient(
                            colors: [Color(0xFF38BDF8), Color(0xFF2563EB)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: widget.emphasized
                            ? const Color(0x552563EB)
                            : AppColors.ambientShadow,
                        blurRadius: widget.emphasized ? 20 : 12,
                        spreadRadius: widget.emphasized ? 2 : 0,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    widget.icon,
                    color: widget.emphasized ? Colors.white : AppColors.accentBlue,
                    size: widget.emphasized ? 28 : 25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTokens.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    shadows: [
                      Shadow(
                        color: Colors.white,
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
