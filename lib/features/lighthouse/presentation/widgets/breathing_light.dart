import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A lighthouse-style breathing glow with rotating beams and soft pulsing light.
class BreathingLight extends StatefulWidget {
  final Color color;
  final Color glowColor;
  final double size;

  const BreathingLight({
    super.key,
    required this.color,
    required this.glowColor,
    this.size = 140,
  });

  @override
  State<BreathingLight> createState() => _BreathingLightState();
}

class _BreathingLightState extends State<BreathingLight>
    with TickerProviderStateMixin {
  late final AnimationController _breatheController;
  late final AnimationController _rotateController;

  @override
  void initState() {
    super.initState();
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat(reverse: true);
    _rotateController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _breatheController.dispose();
    _rotateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_breatheController, _rotateController]),
        builder: (context, _) {
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _GlowPainter(
                color: widget.color,
                glowColor: widget.glowColor,
                breathe: _breatheController.value,
                beamAngle: _rotateController.value * 2 * math.pi,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final Color color;
  final Color glowColor;
  final double breathe; // 0..1..0
  final double beamAngle; // 0..2π, rotating

  _GlowPainter({
    required this.color,
    required this.glowColor,
    required this.breathe,
    required this.beamAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final baseRadius = size.width * 0.22;
    final center = Offset(cx, cy);

    // ── Outer soft glow (breathing) ──
    final glowRadius = baseRadius * 3.5 + breathe * baseRadius * 1.2;
    final glowAlpha = 0.25 + breathe * 0.35;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          glowColor.withValues(alpha: glowAlpha),
          glowColor.withValues(alpha: 0),
        ],
        stops: const [0.0, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: glowRadius));
    canvas.drawCircle(center, glowRadius, glowPaint);

    // ── Rotating beams (4 beams, 90° apart, like a lighthouse) ──
    for (int i = 0; i < 4; i++) {
      _drawBeam(
        canvas,
        center,
        beamAngle + i * math.pi * 0.5,
        glowColor.withValues(alpha: 0.25 + breathe * 0.15),
        baseRadius * 3.0,
      );
    }

    // ── Middle glow ring ──
    final midRadius = baseRadius * 1.5 + breathe * baseRadius * 0.3;
    final midPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.2 + breathe * 0.12),
          color.withValues(alpha: 0),
        ],
        stops: const [0.0, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: midRadius));
    canvas.drawCircle(center, midRadius, midPaint);

    // ── Core light ──
    final coreRadius = baseRadius * (0.75 + breathe * 0.25);
    final corePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFFFFF).withValues(alpha: 0.85 - breathe * 0.15),
          color.withValues(alpha: 0.55),
          color.withValues(alpha: 0),
        ],
        stops: const [0.0, 0.25, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: coreRadius));
    canvas.drawCircle(center, coreRadius, corePaint);
  }

  void _drawBeam(
    Canvas canvas,
    Offset center,
    double angle,
    Color beamColor,
    double beamLength,
  ) {
    final beamPaint = Paint()
      ..shader = RadialGradient(
        colors: [beamColor, beamColor.withValues(alpha: 0)],
        stops: const [0.0, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: beamLength));

    final beamPath = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(
        center.dx + math.cos(angle - 0.12) * beamLength,
        center.dy + math.sin(angle - 0.12) * beamLength,
      )
      ..lineTo(
        center.dx + math.cos(angle) * beamLength * 1.2,
        center.dy + math.sin(angle) * beamLength * 1.2,
      )
      ..lineTo(
        center.dx + math.cos(angle + 0.12) * beamLength,
        center.dy + math.sin(angle + 0.12) * beamLength,
      )
      ..close();
    canvas.drawPath(beamPath, beamPaint);
  }

  @override
  bool shouldRepaint(covariant _GlowPainter old) =>
      old.breathe != breathe ||
      old.beamAngle != beamAngle ||
      old.color != color ||
      old.glowColor != glowColor;
}
