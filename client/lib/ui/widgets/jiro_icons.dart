import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class _VectorCanvas {
  static Paint fill(Color color, [double alpha = 0.24]) => Paint()
    ..color = color.withValues(alpha: alpha)
    ..style = PaintingStyle.fill;

  static Paint solid(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  static Paint stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

class JiroMapFoldIcon extends StatelessWidget {
  final Color color;
  final double size;

  const JiroMapFoldIcon({super.key, required this.color, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MapFoldPainter(color),
    );
  }
}

class _MapFoldPainter extends CustomPainter {
  final Color color;

  const _MapFoldPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final sw = 1.9 * s;
    final fillPaint = _VectorCanvas.fill(color, 0.22);
    final strokePaint = _VectorCanvas.stroke(color, sw);

    final body = Path()
      ..moveTo(3 * s, 6.2 * s)
      ..lineTo(8.8 * s, 4 * s)
      ..lineTo(15.2 * s, 6.5 * s)
      ..lineTo(21 * s, 4.3 * s)
      ..lineTo(21 * s, 17.8 * s)
      ..lineTo(15.2 * s, 20 * s)
      ..lineTo(8.8 * s, 17.5 * s)
      ..lineTo(3 * s, 19.7 * s)
      ..close();

    // Duotone tinted center fold panel
    final centerPanel = Path()
      ..moveTo(8.8 * s, 4 * s)
      ..lineTo(15.2 * s, 6.5 * s)
      ..lineTo(15.2 * s, 20 * s)
      ..lineTo(8.8 * s, 17.5 * s)
      ..close();

    canvas.drawPath(body, _VectorCanvas.fill(color, 0.12));
    canvas.drawPath(centerPanel, fillPaint);
    canvas.drawPath(body, strokePaint);
    canvas.drawLine(
        Offset(8.8 * s, 4 * s), Offset(8.8 * s, 17.5 * s), strokePaint);
    canvas.drawLine(
        Offset(15.2 * s, 6.5 * s), Offset(15.2 * s, 20 * s), strokePaint);

    // Subtle spatial trail beacon dot
    canvas.drawCircle(
      Offset(12 * s, 11.8 * s),
      2.0 * s,
      _VectorCanvas.solid(AppColors.skyGlow),
    );
  }

  @override
  bool shouldRepaint(covariant _MapFoldPainter old) => old.color != color;
}

class JiroChatDuoIcon extends StatelessWidget {
  final Color color;
  final double size;

  const JiroChatDuoIcon({
    super.key,
    this.color = Colors.white,
    this.size = 27,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ChatDuoPainter(color),
    );
  }
}

class _ChatDuoPainter extends CustomPainter {
  final Color color;

  const _ChatDuoPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final sw = 1.9 * s;
    final primaryStroke = _VectorCanvas.stroke(color, sw);

    final mainBubble = Path()
      ..addRRect(RRect.fromRectAndCorners(
        Rect.fromLTWH(3.2 * s, 4.2 * s, 15.2 * s, 11.4 * s),
        topLeft: Radius.circular(5 * s),
        topRight: Radius.circular(5 * s),
        bottomRight: Radius.circular(5 * s),
        bottomLeft: Radius.circular(1.6 * s),
      ));

    canvas.drawPath(mainBubble, _VectorCanvas.fill(color, 0.24));
    canvas.drawPath(mainBubble, primaryStroke);

    // Secondary floating echo bubble
    final backArc = Path()
      ..moveTo(19 * s, 9.2 * s)
      ..quadraticBezierTo(21.4 * s, 9.6 * s, 21.4 * s, 13.8 * s)
      ..quadraticBezierTo(21.4 * s, 17.6 * s, 18.2 * s, 18 * s)
      ..lineTo(19.6 * s, 20.4 * s)
      ..lineTo(15.6 * s, 18.2 * s)
      ..lineTo(11.4 * s, 18.2 * s);
    canvas.drawPath(
      backArc,
      _VectorCanvas.stroke(color.withValues(alpha: 0.72), 1.6 * s),
    );

    // Three signal dots inside bubble
    for (int i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset((7.6 + i * 3.2) * s, 9.9 * s),
        1.05 * s,
        _VectorCanvas.solid(color),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChatDuoPainter old) => old.color != color;
}

class JiroBeaconGroupIcon extends StatelessWidget {
  final Color color;
  final double size;

  const JiroBeaconGroupIcon({super.key, required this.color, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _BeaconGroupPainter(color),
    );
  }
}

class _BeaconGroupPainter extends CustomPainter {
  final Color color;

  const _BeaconGroupPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final strokePaint = _VectorCanvas.stroke(color, 1.85 * s);

    // Converging orbit arc between two people beacons
    final arc = Path()
      ..moveTo(6.2 * s, 8.2 * s)
      ..quadraticBezierTo(12 * s, 3.0 * s, 17.8 * s, 8.2 * s);
    canvas.drawPath(
      arc,
      _VectorCanvas.stroke(color.withValues(alpha: 0.45), 1.5 * s),
    );

    // Primary left beacon
    canvas.drawCircle(
        Offset(8.2 * s, 9.6 * s), 2.7 * s, _VectorCanvas.fill(color, 0.28));
    canvas.drawCircle(Offset(8.2 * s, 9.6 * s), 2.7 * s, strokePaint);
    final leftBody = Path()
      ..moveTo(3.4 * s, 18.8 * s)
      ..quadraticBezierTo(3.4 * s, 14.5 * s, 8.2 * s, 14.5 * s)
      ..quadraticBezierTo(13 * s, 14.5 * s, 13 * s, 18.8 * s);
    canvas.drawPath(leftBody, strokePaint);

    // Companion right beacon
    canvas.drawCircle(
        Offset(16.6 * s, 10.6 * s), 2.2 * s, _VectorCanvas.fill(AppColors.emeraldPulse, 0.35));
    canvas.drawCircle(Offset(16.6 * s, 10.6 * s), 2.2 * s, strokePaint);
    final rightBody = Path()
      ..moveTo(14.8 * s, 18.8 * s)
      ..quadraticBezierTo(15.2 * s, 15.2 * s, 17.6 * s, 15.2 * s)
      ..quadraticBezierTo(20.6 * s, 15.2 * s, 20.6 * s, 18.8 * s);
    canvas.drawPath(rightBody, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _BeaconGroupPainter old) => old.color != color;
}

class JiroLocateRadarIcon extends StatefulWidget {
  final Color color;
  final double size;
  final bool isLocating;
  final bool isLocked;

  const JiroLocateRadarIcon({
    super.key,
    required this.color,
    this.size = 22,
    this.isLocating = false,
    this.isLocked = false,
  });

  @override
  State<JiroLocateRadarIcon> createState() => _JiroLocateRadarIconState();
}

class _JiroLocateRadarIconState extends State<JiroLocateRadarIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.isLocating) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant JiroLocateRadarIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLocating != oldWidget.isLocating) {
      if (widget.isLocating) {
        _controller.repeat();
      } else {
        _controller.stop();
        _controller.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _LocateRadarPainter(
            color: widget.color,
            sweepT: _controller.value,
            isLocating: widget.isLocating,
            isLocked: widget.isLocked,
          ),
        );
      },
    );
  }
}

class _LocateRadarPainter extends CustomPainter {
  final Color color;
  final double sweepT;
  final bool isLocating;
  final bool isLocked;

  const _LocateRadarPainter({
    required this.color,
    required this.sweepT,
    required this.isLocating,
    required this.isLocked,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final c = Offset(12 * s, 12 * s);
    final ringPaint = _VectorCanvas.stroke(color, 1.85 * s);

    canvas.drawCircle(c, 6.8 * s, _VectorCanvas.fill(color, 0.20));
    canvas.drawCircle(c, 6.8 * s, ringPaint);

    for (int i = 0; i < 4; i++) {
      final angle = (i * math.pi / 2) + (isLocating ? sweepT * math.pi * 2 : 0);
      final p1 = Offset(
        c.dx + math.cos(angle) * 6.8 * s,
        c.dy + math.sin(angle) * 6.8 * s,
      );
      final p2 = Offset(
        c.dx + math.cos(angle) * 9.8 * s,
        c.dy + math.sin(angle) * 9.8 * s,
      );
      canvas.drawLine(p1, p2, ringPaint);
    }

    final coreColor = isLocked ? AppColors.emeraldPulse : color;
    canvas.drawCircle(c, 2.8 * s, _VectorCanvas.solid(coreColor));
  }

  @override
  bool shouldRepaint(covariant _LocateRadarPainter old) =>
      old.color != color ||
      old.sweepT != sweepT ||
      old.isLocating != isLocating ||
      old.isLocked != isLocked;
}

class JiroLayersIcon extends StatelessWidget {
  final Color color;
  final bool isHybrid;
  final double size;

  const JiroLayersIcon({
    super.key,
    required this.color,
    this.isHybrid = false,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LayersPainter(color, isHybrid),
    );
  }
}

class _LayersPainter extends CustomPainter {
  final Color color;
  final bool isHybrid;

  const _LayersPainter(this.color, this.isHybrid);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final strokePaint = _VectorCanvas.stroke(color, 1.85 * s);

    final topDiamond = Path()
      ..moveTo(12 * s, 4.2 * s)
      ..lineTo(20.2 * s, 8.6 * s)
      ..lineTo(12 * s, 13 * s)
      ..lineTo(3.8 * s, 8.6 * s)
      ..close();

    canvas.drawPath(
      topDiamond,
      _VectorCanvas.fill(isHybrid ? AppColors.skyGlow : color, 0.28),
    );
    canvas.drawPath(topDiamond, strokePaint);

    final midLayer = Path()
      ..moveTo(4.4 * s, 12.6 * s)
      ..lineTo(12 * s, 16.8 * s)
      ..lineTo(19.6 * s, 12.6 * s);
    canvas.drawPath(midLayer, strokePaint);

    final lowLayer = Path()
      ..moveTo(4.4 * s, 16.4 * s)
      ..lineTo(12 * s, 20.4 * s)
      ..lineTo(19.6 * s, 16.4 * s);
    canvas.drawPath(
      lowLayer,
      _VectorCanvas.stroke(color.withValues(alpha: 0.65), 1.75 * s),
    );
  }

  @override
  bool shouldRepaint(covariant _LayersPainter old) =>
      old.color != color || old.isHybrid != isHybrid;
}

class JiroPinSparkleIcon extends StatelessWidget {
  final Color color;
  final double size;

  const JiroPinSparkleIcon({super.key, required this.color, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PinSparklePainter(color),
    );
  }
}

class _PinSparklePainter extends CustomPainter {
  final Color color;

  const _PinSparklePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final strokePaint = _VectorCanvas.stroke(color, 1.85 * s);
    final pin = Path()
      ..moveTo(12 * s, 20.8 * s)
      ..quadraticBezierTo(5.2 * s, 14.4 * s, 5.2 * s, 9.8 * s)
      ..arcToPoint(
        Offset(18.8 * s, 9.8 * s),
        radius: Radius.circular(6.8 * s),
      )
      ..quadraticBezierTo(18.8 * s, 14.4 * s, 12 * s, 20.8 * s)
      ..close();

    canvas.drawPath(pin, _VectorCanvas.fill(color, 0.22));
    canvas.drawPath(pin, strokePaint);
    canvas.drawCircle(
      Offset(12 * s, 9.8 * s),
      2.3 * s,
      _VectorCanvas.solid(AppColors.skyGlow),
    );
  }

  @override
  bool shouldRepaint(covariant _PinSparklePainter old) => old.color != color;
}

class JiroCompassNeedleIcon extends StatelessWidget {
  final double size;

  const JiroCompassNeedleIcon({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _CompassNeedlePainter(),
    );
  }
}

class _CompassNeedlePainter extends CustomPainter {
  const _CompassNeedlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final north = Path()
      ..moveTo(12 * s, 3.2 * s)
      ..lineTo(15.6 * s, 12 * s)
      ..lineTo(8.4 * s, 12 * s)
      ..close();
    final south = Path()
      ..moveTo(12 * s, 20.8 * s)
      ..lineTo(15.6 * s, 12 * s)
      ..lineTo(8.4 * s, 12 * s)
      ..close();

    canvas.drawPath(north, _VectorCanvas.solid(AppColors.roseAlert));
    canvas.drawPath(south, _VectorCanvas.fill(AppColors.textMuted, 0.42));
    canvas.drawCircle(
        Offset(12 * s, 12 * s), 1.4 * s, _VectorCanvas.solid(Colors.white));
  }

  @override
  bool shouldRepaint(covariant _CompassNeedlePainter oldDelegate) => false;
}

class JiroBellPulseIcon extends StatefulWidget {
  final Color color;
  final double size;
  final bool hasUnread;

  const JiroBellPulseIcon({
    super.key,
    required this.color,
    this.size = 21,
    this.hasUnread = false,
  });

  @override
  State<JiroBellPulseIcon> createState() => _JiroBellPulseIconState();
}

class _JiroBellPulseIconState extends State<JiroBellPulseIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
    if (widget.hasUnread) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant JiroBellPulseIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasUnread != oldWidget.hasUnread) {
      if (widget.hasUnread) {
        _controller.repeat();
      } else {
        _controller.stop();
        _controller.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final swing = widget.hasUnread && t < 0.35
            ? math.sin(t * math.pi * 14) * 0.14
            : 0.0;
        return Transform.rotate(
          angle: swing,
          alignment: Alignment.topCenter,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _BellPulsePainter(widget.color),
          ),
        );
      },
    );
  }
}

class _BellPulsePainter extends CustomPainter {
  final Color color;

  const _BellPulsePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = _VectorCanvas.stroke(color, 1.85 * s);
    final dome = Path()
      ..moveTo(6.5 * s, 14.5 * s)
      ..lineTo(6.5 * s, 10.2 * s)
      ..arcToPoint(Offset(17.5 * s, 10.2 * s), radius: Radius.circular(5.5 * s))
      ..lineTo(17.5 * s, 14.5 * s)
      ..lineTo(19.4 * s, 17.2 * s)
      ..lineTo(4.6 * s, 17.2 * s)
      ..close();

    canvas.drawPath(dome, _VectorCanvas.fill(color, 0.20));
    canvas.drawPath(dome, stroke);
    canvas.drawLine(
      Offset(10 * s, 19.6 * s),
      Offset(14 * s, 19.6 * s),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _BellPulsePainter old) => old.color != color;
}

class JiroShockwaveNudgeIcon extends StatelessWidget {
  final Color color;
  final double size;

  const JiroShockwaveNudgeIcon({
    super.key,
    required this.color,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ShockwaveNudgePainter(color),
    );
  }
}

class _ShockwaveNudgePainter extends CustomPainter {
  final Color color;

  const _ShockwaveNudgePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final wavePaint = _VectorCanvas.stroke(color, 1.9 * s);
    // Concentric side pulse arcs
    canvas.drawArc(
      Rect.fromCircle(center: Offset(12 * s, 12 * s), radius: 8.8 * s),
      -math.pi * 0.28,
      math.pi * 0.56,
      false,
      wavePaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(12 * s, 12 * s), radius: 8.8 * s),
      math.pi * 0.72,
      math.pi * 0.56,
      false,
      wavePaint,
    );

    // Center energy bolt
    final bolt = Path()
      ..moveTo(13.2 * s, 4.6 * s)
      ..lineTo(8.4 * s, 12.6 * s)
      ..lineTo(12.0 * s, 12.6 * s)
      ..lineTo(10.8 * s, 19.4 * s)
      ..lineTo(15.6 * s, 11.4 * s)
      ..lineTo(12.0 * s, 11.4 * s)
      ..close();
    canvas.drawPath(bolt, _VectorCanvas.fill(color, 0.35));
    canvas.drawPath(bolt, _VectorCanvas.stroke(color, 1.5 * s));
  }

  @override
  bool shouldRepaint(covariant _ShockwaveNudgePainter old) => old.color != color;
}

class JiroPermissionGlyph extends StatelessWidget {
  final int step;
  final Color color;
  final double size;

  const JiroPermissionGlyph({
    super.key,
    required this.step,
    required this.color,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    switch (step) {
      case 0:
        return JiroPinSparkleIcon(color: color, size: size);
      case 1:
        return JiroBellPulseIcon(color: color, size: size);
      case 2:
        return JiroBeaconGroupIcon(color: color, size: size);
      default:
        return JiroLocateRadarIcon(
            color: color, size: size, isLocked: color == AppColors.emeraldPulse);
    }
  }
}

class JiroCategoryGlyph extends StatelessWidget {
  final String category;
  final Color color;
  final double size;

  const JiroCategoryGlyph({
    super.key,
    required this.category,
    required this.color,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _CategoryGlyphPainter(category, color),
    );
  }
}

class _CategoryGlyphPainter extends CustomPainter {
  final String category;
  final Color color;

  const _CategoryGlyphPainter(this.category, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final fill = _VectorCanvas.fill(color, 0.25);
    final stroke = _VectorCanvas.stroke(color, 1.85 * s);

    if (category == 'cafe') {
      final cup = RRect.fromRectAndCorners(
        Rect.fromLTWH(5.2 * s, 9.2 * s, 10.6 * s, 8.6 * s),
        bottomLeft: Radius.circular(4 * s),
        bottomRight: Radius.circular(4 * s),
      );
      canvas.drawRRect(cup, fill);
      canvas.drawRRect(cup, stroke);
      canvas.drawArc(
        Rect.fromLTWH(15.6 * s, 10.4 * s, 3.6 * s, 4.8 * s),
        -math.pi / 2,
        math.pi,
        false,
        stroke,
      );
      canvas.drawLine(Offset(8.2 * s, 5 * s), Offset(8.2 * s, 7 * s), stroke);
      canvas.drawLine(Offset(12.2 * s, 4.4 * s), Offset(12.2 * s, 7 * s), stroke);
    } else if (category == 'food') {
      final bowl = Path()
        ..moveTo(4 * s, 12.2 * s)
        ..lineTo(20 * s, 12.2 * s)
        ..arcToPoint(Offset(4 * s, 12.2 * s), radius: Radius.circular(8 * s))
        ..close();
      canvas.drawPath(bowl, fill);
      canvas.drawPath(bowl, stroke);
      canvas.drawLine(Offset(8.5 * s, 6 * s), Offset(8.5 * s, 9.6 * s), stroke);
      canvas.drawLine(Offset(15.5 * s, 6 * s), Offset(15.5 * s, 9.6 * s), stroke);
    } else if (category == 'campus') {
      final cap = Path()
        ..moveTo(12 * s, 5.2 * s)
        ..lineTo(20.5 * s, 9.6 * s)
        ..lineTo(12 * s, 14 * s)
        ..lineTo(3.5 * s, 9.6 * s)
        ..close();
      canvas.drawPath(cap, fill);
      canvas.drawPath(cap, stroke);
      final base = Path()
        ..moveTo(6.6 * s, 11.4 * s)
        ..lineTo(6.6 * s, 16.4 * s)
        ..quadraticBezierTo(12 * s, 19.6 * s, 17.4 * s, 16.4 * s)
        ..lineTo(17.4 * s, 11.4 * s);
      canvas.drawPath(base, stroke);
    } else if (category == 'hangout') {
      final star = Path()
        ..moveTo(12 * s, 3.6 * s)
        ..lineTo(14.3 * s, 9.7 * s)
        ..lineTo(20.4 * s, 12 * s)
        ..lineTo(14.3 * s, 14.3 * s)
        ..lineTo(12 * s, 20.4 * s)
        ..lineTo(9.7 * s, 14.3 * s)
        ..lineTo(3.6 * s, 12 * s)
        ..lineTo(9.7 * s, 9.7 * s)
        ..close();
      canvas.drawPath(star, fill);
      canvas.drawPath(star, stroke);
    } else {
      final pin = Path()
        ..moveTo(12 * s, 20.4 * s)
        ..quadraticBezierTo(5.6 * s, 14.4 * s, 5.6 * s, 10 * s)
        ..arcToPoint(Offset(18.4 * s, 10 * s), radius: Radius.circular(6.4 * s))
        ..quadraticBezierTo(18.4 * s, 14.4 * s, 12 * s, 20.4 * s)
        ..close();
      canvas.drawPath(pin, fill);
      canvas.drawPath(pin, stroke);
      canvas.drawCircle(
          Offset(12 * s, 10 * s), 2.1 * s, _VectorCanvas.solid(color));
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryGlyphPainter old) =>
      old.category != category || old.color != color;
}
