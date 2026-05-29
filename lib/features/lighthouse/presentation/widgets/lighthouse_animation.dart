import 'dart:math' as math;
import 'package:flutter/material.dart';

class LighthouseAnimation extends StatefulWidget {
  final int level;
  final double brightness;

  const LighthouseAnimation({
    super.key,
    required this.level,
    required this.brightness,
  });

  @override
  State<LighthouseAnimation> createState() => _LighthouseAnimationState();
}

class _LighthouseAnimationState extends State<LighthouseAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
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
      builder: (context, child) {
        return CustomPaint(
          painter: _LighthousePainter(
            level: widget.level,
            brightness: widget.brightness,
            beamAngle: _controller.value * 2 * math.pi,
          ),
          size: const Size(double.infinity, 260),
        );
      },
    );
  }
}

class _LighthousePainter extends CustomPainter {
  final int level;
  final double brightness;
  final double beamAngle;

  _LighthousePainter({
    required this.level,
    required this.brightness,
    required this.beamAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final baseY = size.height - 20;
    final towerHeight = 180.0;
    final topY = baseY - towerHeight;

    // ── Colors ──
    final baseColor = _lerpColor(
      const Color(0xFF8B7355),
      const Color(0xFF6B5B4F),
      brightness,
    );
    final towerColor = _lerpColor(
      const Color(0xFFFFF4E0),
      const Color(0xFFFFFBE6),
      brightness,
    );
    final accentColor = _lerpColor(
      const Color(0xFFFF8C00),
      const Color(0xFFFFD700),
      brightness,
    );
    final beamColor = _lerpColor(
      const Color(0x66FFD700),
      const Color(0xAAFFFFFF),
      brightness,
    );
    final glowColor = _lerpColor(
      const Color(0x33FFA500),
      const Color(0x66FFD700),
      brightness,
    );

    // ── Base ──
    final basePaint = Paint()..color = baseColor;
    final basePath = Path()
      ..moveTo(centerX - 45, baseY)
      ..lineTo(centerX + 45, baseY)
      ..lineTo(centerX + 35, baseY - 24)
      ..lineTo(centerX - 35, baseY - 24)
      ..close();
    canvas.drawPath(basePath, basePaint);

    // ── Tower body ──
    final towerPaint = Paint()..color = towerColor;
    final towerStrokePaint = Paint()
      ..color = baseColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final towerPath = Path()
      ..moveTo(centerX - 30, baseY - 24)
      ..lineTo(centerX + 30, baseY - 24)
      ..lineTo(centerX + 18, topY + 30)
      ..lineTo(centerX - 18, topY + 30)
      ..close();
    canvas.drawPath(towerPath, towerPaint);
    canvas.drawPath(towerPath, towerStrokePaint);

    // ── Tower segments (level indicators) ──
    final visibleSegments = (level % 15).clamp(1, 15);
    final segmentPaint = Paint()..color = accentColor.withValues(alpha: 0.3);
    final segmentHeight = (towerHeight - 54) / 15;

    for (int i = 0; i < visibleSegments && i < 15; i++) {
      final segY = baseY - 24 - segmentHeight * (i + 1);
      final halfWidth = 30 - (30 - 18) * (i / 14.0);
      final leftX = centerX - halfWidth;
      final rightX = centerX + halfWidth;

      canvas.drawLine(
        Offset(leftX, segY),
        Offset(rightX, segY),
        segmentPaint,
      );

      // Light up lower segments more brightly
      if (i < level) {
        final lightPaint = Paint()
          ..color = accentColor.withValues(alpha: 0.15 * brightness);
        final lightRect = Rect.fromLTWH(
          leftX + 1,
          segY,
          rightX - leftX - 2,
          segmentHeight * 0.8,
        );
        canvas.drawRect(lightRect, lightPaint);
      }
    }

    // ── Gallery / Beacon room ──
    final galleryPaint = Paint()..color = accentColor.withValues(alpha: 0.5);
    final galleryRect = Rect.fromLTWH(centerX - 16, topY + 10, 32, 20);
    canvas.drawRect(galleryRect, galleryPaint);

    final galleryStrokePaint = Paint()
      ..color = baseColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(galleryRect, galleryStrokePaint);

    // ── Light dome ──
    final domePaint = Paint()..color = accentColor;
    final domeCenter = Offset(centerX, topY + 10);
    canvas.drawCircle(domeCenter, 12, domePaint);

    // ── Glow effect ──
    final glowPaint = Paint()
      ..color = glowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);
    canvas.drawCircle(domeCenter, 18, glowPaint);

    final glowPaint2 = Paint()
      ..color = glowColor.withValues(alpha: 0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40);
    canvas.drawCircle(domeCenter, 30, glowPaint2);

    // ── Light beams ──
    _drawBeam(canvas, domeCenter, beamAngle, beamColor);
    _drawBeam(canvas, domeCenter, beamAngle + math.pi * 0.5, beamColor);
    _drawBeam(canvas, domeCenter, beamAngle + math.pi, beamColor);
    _drawBeam(canvas, domeCenter, beamAngle + math.pi * 1.5, beamColor);

    // ── Center bright point ──
    final brightPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawCircle(domeCenter, 5, brightPaint);

    // ── Ground ──
    final groundPaint = Paint()..color = baseColor.withValues(alpha: 0.4);
    final groundPath = Path()
      ..moveTo(centerX - 60, baseY)
      ..lineTo(centerX + 60, baseY)
      ..lineTo(centerX + 70, baseY + 20)
      ..lineTo(centerX - 70, baseY + 20)
      ..close();
    canvas.drawPath(groundPath, groundPaint);
  }

  void _drawBeam(
    Canvas canvas,
    Offset center,
    double angle,
    Color color,
  ) {
    final beamPaint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
        stops: const [0.0, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: 80));

    final beamPath = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(
        center.dx + math.cos(angle - 0.15) * 80,
        center.dy + math.sin(angle - 0.15) * 80,
      )
      ..lineTo(
        center.dx + math.cos(angle) * 100,
        center.dy + math.sin(angle) * 100,
      )
      ..lineTo(
        center.dx + math.cos(angle + 0.15) * 80,
        center.dy + math.sin(angle + 0.15) * 80,
      )
      ..close();
    canvas.drawPath(beamPath, beamPaint);
  }

  Color _lerpColor(Color a, Color b, double t) {
    return Color.lerp(a, b, t.clamp(0.0, 1.0)) ?? a;
  }

  @override
  bool shouldRepaint(covariant _LighthousePainter oldDelegate) {
    return oldDelegate.level != level ||
        oldDelegate.brightness != brightness ||
        oldDelegate.beamAngle != beamAngle;
  }
}
