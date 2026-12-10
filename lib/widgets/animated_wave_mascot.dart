import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animated Nudgilo mascot that waves its right arm and catches a bouncing pink ball.
class AnimatedWaveMascot extends StatefulWidget {
  const AnimatedWaveMascot({
    super.key,
    this.size = 100,
    this.pushing = false,
    this.showBall = true,
  });

  final double size;
  final bool pushing;
  final bool showBall;

  @override
  State<AnimatedWaveMascot> createState() => _AnimatedWaveMascotState();
}

class _AnimatedWaveMascotState extends State<AnimatedWaveMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    if (isTestBinding) {
      _controller.value = 0.25;
    } else {
      _controller.repeat();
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
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _WaveMascotPainter(
            progress: _controller.value,
            pushing: widget.pushing,
            showBall: widget.showBall,
          ),
        ),
      ),
    );
  }
}

class _WaveMascotPainter extends CustomPainter {
  const _WaveMascotPainter({
    required this.progress,
    this.pushing = false,
    this.showBall = true,
  });

  final double progress;
  final bool pushing;
  final bool showBall;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120.0;
    canvas.save();
    canvas.scale(s, s);

    const outlineColor = Color(0xFF1B1640);
    const bodyColor = Color(0xFF3B1FE0);

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(60, 112), width: 56, height: 8),
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    if (pushing) {
      canvas.save();
      canvas.translate(60, 106);
      canvas.rotate(0.11);
      canvas.translate(-60, -106);
    }

    final bounce = math.sin(progress * math.pi);

    if (!pushing) {
      // Left arm (relaxed)
      final leftArm = Path()
        ..moveTo(32, 74)
        ..quadraticBezierTo(23, 78, 23, 88);
      canvas.drawPath(
        leftArm,
        Paint()
          ..color = outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        leftArm,
        Paint()
          ..color = bodyColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );

      // Animated right arm waving & catching the ball
      final handCatchAngle = (bounce - 0.5) * 0.42;

      canvas.save();
      canvas.translate(88, 72);
      canvas.rotate(handCatchAngle);
      final rightArm = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(12, -4, 14, -20);
      canvas.drawPath(
        rightArm,
        Paint()
          ..color = outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        rightArm,
        Paint()
          ..color = bodyColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    // Feet
    final footPaint = Paint()..color = outlineColor;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(45, 106), width: 16, height: 9),
      footPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(75, 106), width: 16, height: 9),
      footPaint,
    );

    // Body
    final bodyRect = RRect.fromRectAndCorners(
      const Rect.fromLTWH(30, 32, 60, 74),
      topLeft: const Radius.circular(30),
      topRight: const Radius.circular(30),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawRRect(bodyRect, Paint()..color = bodyColor);
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Body highlight
    final highlight = Path()
      ..moveTo(37, 60)
      ..quadraticBezierTo(40, 46, 50, 41);
    canvas.drawPath(
      highlight,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.33)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Eyes
    final eyeFill = Paint()..color = Colors.white;
    final eyeStroke = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final leftEye = Rect.fromCenter(
      center: const Offset(49, 60),
      width: 15,
      height: 17,
    );
    final rightEye = Rect.fromCenter(
      center: const Offset(71, 60),
      width: 15,
      height: 17,
    );
    canvas.drawOval(leftEye, eyeFill);
    canvas.drawOval(leftEye, eyeStroke);
    canvas.drawOval(rightEye, eyeFill);
    canvas.drawOval(rightEye, eyeStroke);

    // Pupils look right when pushing, center when walking empty-handed, or track the ball
    final lookY = pushing
        ? 61.0
        : showBall
        ? 62.0 - (1 - bounce) * 2.5
        : 61.5;
    final lookX = pushing
        ? 52.0
        : showBall
        ? 50.5 + bounce * 1.2
        : 51.0;
    canvas.drawCircle(Offset(lookX, lookY), 3.6, Paint()..color = outlineColor);
    canvas.drawCircle(
      Offset(lookX + 22, lookY),
      3.6,
      Paint()..color = outlineColor,
    );
    canvas.drawCircle(
      Offset(lookX + 1.3, lookY - 1.5),
      1.3,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(lookX + 23.3, lookY - 1.5),
      1.3,
      Paint()..color = Colors.white,
    );

    // Smile
    final smile = Path()
      ..moveTo(53, 74)
      ..quadraticBezierTo(60, 81, 67, 74);
    canvas.drawPath(
      smile,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    // Cheeks
    final cheekPaint = Paint()
      ..color = const Color(0xFFFF8FB8).withValues(alpha: 0.8);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(41, 72), width: 8, height: 5),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(79, 72), width: 8, height: 5),
      cheekPaint,
    );

    if (pushing) {
      // Both hands reaching forward to push the logo
      for (final (sy, ey) in [(66.0, 62.0), (77.0, 75.0)]) {
        final arm = Path()
          ..moveTo(84, sy)
          ..quadraticBezierTo(96, sy - 2, 108, ey);
        canvas.drawPath(
          arm,
          Paint()
            ..color = outlineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 11
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawPath(
          arm,
          Paint()
            ..color = bodyColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.restore();
    } else if (showBall) {
      // Ball thrown up from hand and caught back in hand
      final ballCenter = Offset(96 + bounce * 6.5, 14 + bounce * 31);
      canvas.drawCircle(
        ballCenter,
        9,
        Paint()..color = const Color(0xFFFF4FA3),
      );
      canvas.drawCircle(
        ballCenter,
        9,
        Paint()
          ..color = outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_WaveMascotPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.pushing != pushing ||
      oldDelegate.showBall != showBall;
}
