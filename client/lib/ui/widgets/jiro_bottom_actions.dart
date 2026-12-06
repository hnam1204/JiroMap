import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';
import '../../services/haptic_motion_service.dart';
import 'jiro_icons.dart';
import 'tactile_motion.dart';

class JiroBottomActions extends StatelessWidget {
  final VoidCallback onPlaces;
  final VoidCallback onChat;
  final VoidCallback onFriends;
  final bool darkMode;
  final int unreadChats;

  const JiroBottomActions({
    super.key,
    required this.onPlaces,
    required this.onChat,
    required this.onFriends,
    this.darkMode = false,
    this.unreadChats = 0,
  });

  @override
  Widget build(BuildContext context) {
    final tabFg = darkMode ? AppTokens.textWhite : AppTokens.textPrimary;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 332),
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          GlassSurface(
            borderRadius: BorderRadius.circular(34),
            blurSigma: 16,
            darkMode: darkMode,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _DockTabAction(
                  icon: JiroMapFoldIcon(color: tabFg, size: 22),
                  label: 'Khám phá',
                  darkMode: darkMode,
                  onTap: onPlaces,
                ),
                const SizedBox(width: 78),
                _DockTabAction(
                  icon: JiroBeaconGroupIcon(color: tabFg, size: 22),
                  label: 'Bạn bè',
                  darkMode: darkMode,
                  onTap: onFriends,
                ),
              ],
            ),
          ),
          Positioned(
            top: -14,
            child: Semantics(
              button: true,
              label: 'Trò chuyện',
              child: SpringPressButton(
                pressedScale: 0.86,
                enableHaptic: false,
                onTap: () {
                  HapticMotionService.instance.tapMedium();
                  onChat();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 62,
                          height: 62,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFF38BDF8), Color(0xFF2563EB)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.72),
                              width: 2.0,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x552563EB),
                                blurRadius: 18,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: JiroChatDuoIcon(
                              color: Colors.white,
                              size: 27,
                            ),
                          ),
                        ),
                        if (unreadChats > 0)
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              constraints: const BoxConstraints(
                                  minWidth: 18, minHeight: 18),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF43F5E),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: Colors.white, width: 1.6),
                              ),
                              child: Center(
                                child: Text(
                                  unreadChats > 9 ? '9+' : '$unreadChats',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Trò chuyện',
                      style: TextStyle(
                        color: darkMode
                            ? AppTokens.textWhite
                            : AppTokens.textPrimary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DockTabAction extends StatelessWidget {
  final Widget icon;
  final String label;
  final bool darkMode;
  final VoidCallback onTap;

  const _DockTabAction({
    required this.icon,
    required this.label,
    required this.darkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = darkMode ? AppTokens.textWhite : AppTokens.textPrimary;
    return Semantics(
      button: true,
      label: label,
      child: SpringPressButton(
        pressedScale: 0.88,
        onTap: onTap,
        child: SizedBox(
          width: 88,
          height: 50,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 11.5,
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
