import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class JiroFloatingActions extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onRecenter;
  final bool isHybrid;
  final VoidCallback? onToggleLayer;

  const JiroFloatingActions({
    super.key,
    required this.onSearch,
    required this.onRecenter,
    this.isHybrid = false,
    this.onToggleLayer,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _FloatingAction(
            icon: Icons.search_outlined, label: 'Tìm kiếm', onTap: onSearch),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onToggleLayer != null) ...[
              _FloatingAction(
                icon: isHybrid
                    ? Icons.map_outlined
                    : Icons.satellite_alt_rounded,
                label: isHybrid ? 'Bản đồ đường phố' : 'Bản đồ vệ tinh',
                onTap: onToggleLayer!,
              ),
              const SizedBox(width: 10),
            ],
            _FloatingAction(
                icon: Icons.my_location_outlined,
                label: 'Định vị tôi',
                onTap: onRecenter),
          ],
        ),
      ],
    );
  }
}

class _FloatingAction extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _FloatingAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<_FloatingAction> createState() => _FloatingActionState();
}

class _FloatingActionState extends State<_FloatingAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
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
          scale: _pressed ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: Material(
            color: AppColors.glassSurfaceLight,
            shape: const CircleBorder(),
            elevation: 3,
            shadowColor: AppColors.ambientShadow,
            child: SizedBox(
              width: AppTokens.minTouchTarget + 8,
              height: AppTokens.minTouchTarget + 8,
              child: Icon(widget.icon, color: AppColors.accentBlue, size: 25),
            ),
          ),
        ),
      ),
    );
  }
}
