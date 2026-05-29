import 'dart:math';

import 'package:flutter/material.dart';

/// A lighthouse icon with a breathing glow animation.
///
/// Uses [RepaintBoundary] to isolate repaints from parent rebuilds.
/// The animation runs at 60fps via an [AnimationController] driving a
/// sin-based opacity curve for the outer glow rings.
class AiBreathingLighthouse extends StatefulWidget {
  /// Size of the lighthouse icon area (including glow).
  final double size;

  /// Base color for the lighthouse and glow.
  final Color color;

  /// Whether the animation is actively breathing.
  final bool active;

  const AiBreathingLighthouse({
    super.key,
    this.size = 120,
    this.color = const Color(0xFFFFB74D),
    this.active = true,
  });

  @override
  State<AiBreathingLighthouse> createState() => _AiBreathingLighthouseState();
}

class _AiBreathingLighthouseState extends State<AiBreathingLighthouse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.active) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AiBreathingLighthouse oldWidget) {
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
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          // Sin curve: starts dim, peaks at 0.5, returns dim
          // Multiply by 0.55 + 0.45*sin to keep between 0.1 and 1.0
          final glowOpacity = 0.1 + 0.45 * (1 + sin(t * 2 * pi)) / 2;
          final ringScale = 0.85 + 0.15 * (1 + sin(t * 2 * pi)) / 2;

          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer glow ring
                Transform.scale(
                  scale: ringScale,
                  child: Container(
                    width: widget.size * 0.85,
                    height: widget.size * 0.85,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: glowOpacity * 0.15),
                    ),
                  ),
                ),
                // Middle glow ring
                Transform.scale(
                  scale: ringScale * 0.8,
                  child: Container(
                    width: widget.size * 0.6,
                    height: widget.size * 0.6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: glowOpacity * 0.25),
                    ),
                  ),
                ),
                // Lighthouse icon
                Icon(
                  Icons.lightbulb,
                  size: widget.size * 0.45,
                  color: widget.color.withValues(alpha: 0.55 + glowOpacity * 0.45),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
