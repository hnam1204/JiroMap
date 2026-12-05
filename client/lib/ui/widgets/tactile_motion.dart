import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import '../../core/constants/app_colors.dart';
import '../../services/haptic_motion_service.dart';

class GlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BoxConstraints? constraints;
  final bool darkMode;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;
  final double blurSigma;
  final List<BoxShadow>? boxShadow;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.padding,
    this.margin,
    this.constraints,
    this.darkMode = false,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 1.2,
    this.blurSigma = 16.0,
    this.boxShadow = const [
      BoxShadow(
        color: AppColors.ambientShadow,
        blurRadius: 24,
        offset: Offset(0, 8),
      ),
    ],
  });

  @override
  Widget build(BuildContext context) {
    final effectiveTint = tintColor ??
        (darkMode ? const Color(0xCC0F172A) : const Color(0xE0FFFFFF));
    final effectiveBorder = borderColor ??
        (darkMode ? const Color(0x38FFFFFF) : const Color(0x88FFFFFF));

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveTint,
        borderRadius: borderRadius,
        border: Border.all(color: effectiveBorder, width: borderWidth),
      ),
      child: child,
    );

    final clipped = ClipRRect(
      borderRadius: borderRadius,
      child: blurSigma > 0
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: content,
            )
          : content,
    );

    return Container(
      margin: margin,
      constraints: constraints,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: boxShadow,
      ),
      child: clipped,
    );
  }
}

class ShakeController extends ChangeNotifier {
  int _nonce = 0;
  double _amplitude = 14.0;

  int get nonce => _nonce;
  double get amplitude => _amplitude;

  void shake({double amplitude = 14.0}) {
    _amplitude = amplitude;
    _nonce++;
    notifyListeners();
  }
}

class ShakeContainer extends StatefulWidget {
  final ShakeController controller;
  final Widget child;
  final Duration duration;

  const ShakeContainer({
    super.key,
    required this.controller,
    required this.child,
    this.duration = const Duration(milliseconds: 420),
  });

  @override
  State<ShakeContainer> createState() => _ShakeContainerState();
}

class _ShakeContainerState extends State<ShakeContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  int _lastSeenNonce = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: widget.duration);
    _lastSeenNonce = widget.controller.nonce;
    widget.controller.addListener(_onTrigger);
  }

  @override
  void didUpdateWidget(covariant ShakeContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTrigger);
      _lastSeenNonce = widget.controller.nonce;
      widget.controller.addListener(_onTrigger);
    }
  }

  void _onTrigger() {
    if (!mounted || widget.controller.nonce == _lastSeenNonce) return;
    _lastSeenNonce = widget.controller.nonce;
    final disableSystemAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableSystemAnimations ||
        !HapticMotionService.instance.strongMotionEnabled.value) {
      return;
    }
    _anim.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTrigger);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      child: widget.child,
      builder: (context, child) {
        final t = _anim.value;
        if (t == 0 || t == 1) return child!;
        final decay = 1.0 - t;
        final wave = math.sin(t * math.pi * 7.0) * decay;
        final dx = wave * widget.controller.amplitude;
        final angle = wave * 0.012;
        return Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.rotate(
            angle: angle,
            child: child,
          ),
        );
      },
    );
  }
}

class ShockwaveController extends ChangeNotifier {
  int _nonce = 0;
  Color _color = AppColors.huflitGlow;

  int get nonce => _nonce;
  Color get color => _color;

  void pulse({Color color = AppColors.huflitGlow}) {
    _color = color;
    _nonce++;
    notifyListeners();
  }
}

class NudgeShockwaveOverlay extends StatefulWidget {
  final ShockwaveController controller;

  const NudgeShockwaveOverlay({
    super.key,
    required this.controller,
  });

  @override
  State<NudgeShockwaveOverlay> createState() => _NudgeShockwaveOverlayState();
}

class _NudgeShockwaveOverlayState extends State<NudgeShockwaveOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  int _lastNonce = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _lastNonce = widget.controller.nonce;
    widget.controller.addListener(_onPulse);
  }

  @override
  void didUpdateWidget(covariant NudgeShockwaveOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onPulse);
      _lastNonce = widget.controller.nonce;
      widget.controller.addListener(_onPulse);
    }
  }

  void _onPulse() {
    if (!mounted || widget.controller.nonce == _lastNonce) return;
    _lastNonce = widget.controller.nonce;
    if (MediaQuery.disableAnimationsOf(context) ||
        !HapticMotionService.instance.strongMotionEnabled.value) {
      return;
    }
    _anim.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onPulse);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          final t = _anim.value;
          if (t == 0 || t == 1) return const SizedBox.shrink();
          return CustomPaint(
            size: Size.infinite,
            painter: _ShockwavePainter(
              progress: t,
              color: widget.controller.color,
            ),
          );
        },
      ),
    );
  }
}

class _ShockwavePainter extends CustomPainter {
  final double progress;
  final Color color;

  const _ShockwavePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.sqrt(size.width * size.width + size.height * size.height) * 0.55;

    for (int i = 0; i < 2; i++) {
      final localT = ((progress - i * 0.16) / 0.84).clamp(0.0, 1.0);
      if (localT <= 0) continue;
      final eased = Curves.easeOutCubic.transform(localT);
      final alpha = (1.0 - eased) * (i == 0 ? 0.55 : 0.35);
      final ringPaint = Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0 * (1.0 - eased * 0.6);
      canvas.drawCircle(center, 24.0 + maxR * eased, ringPaint);
    }

    final edgeAlpha = (1.0 - progress) * 0.28;
    final borderPaint = Paint()
      ..color = color.withValues(alpha: edgeAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ShockwavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class SpringPressButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptic;

  const SpringPressButton({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.90,
    this.enableHaptic = true,
  });

  @override
  State<SpringPressButton> createState() => _SpringPressButtonState();
}

class _SpringPressButtonState extends State<SpringPressButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _springDesc = SpringDescription(
    mass: 1.0,
    stiffness: 460.0,
    damping: 18.0,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      lowerBound: 0.70,
      upperBound: 1.20,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pressDown() {
    if (widget.onTap == null) return;
    _controller.animateTo(
      widget.pressedScale,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
    );
  }

  void _springBack({required bool triggerTap}) {
    final simulation = SpringSimulation(_springDesc, _controller.value, 1.0, 2.2);
    _controller.animateWith(simulation);
    if (triggerTap && widget.onTap != null) {
      if (widget.enableHaptic) {
        HapticMotionService.instance.selection();
      }
      widget.onTap!();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _pressDown(),
      onTapUp: (_) => _springBack(triggerTap: true),
      onTapCancel: () => _springBack(triggerTap: false),
      child: ScaleTransition(
        scale: _controller,
        child: widget.child,
      ),
    );
  }
}

class RadarPulseRing extends StatefulWidget {
  final Color color;
  final double size;
  final Widget child;
  final bool active;

  const RadarPulseRing({
    super.key,
    required this.color,
    required this.size,
    required this.child,
    this.active = true,
  });

  @override
  State<RadarPulseRing> createState() => _RadarPulseRingState();
}

class _RadarPulseRingState extends State<RadarPulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.active) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant RadarPulseRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (widget.active)
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return CustomPaint(
                  size: Size(widget.size, widget.size),
                  painter: _RadarPainter(
                    progress: _controller.value,
                    color: widget.color,
                  ),
                );
              },
            ),
          widget.child,
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _RadarPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width * 0.72;
    for (int i = 0; i < 2; i++) {
      final phase = (progress + (i * 0.5)) % 1.0;
      final radius = (size.width * 0.34) + (maxRadius - size.width * 0.34) * phase;
      final alpha = (1.0 - phase) * 0.36;
      final paint = Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

Future<T?> showSpringDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color barrierColor = const Color(0x66000000),
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrierColor,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (dialogContext, _, __) => builder(dialogContext),
    transitionBuilder: (dialogContext, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
