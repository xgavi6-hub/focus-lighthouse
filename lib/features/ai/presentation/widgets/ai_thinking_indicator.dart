import 'dart:math';

import 'package:flutter/material.dart';

/// Three dots that animate sequentially to indicate AI is thinking.
///
/// Self-contained animation — does not cause parent rebuilds.
/// Uses [RepaintBoundary] to prevent frame drops during
/// concurrent streaming updates.
class AiThinkingIndicator extends StatefulWidget {
  /// Size of each dot.
  final double dotSize;

  /// Color of the dots.
  final Color color;

  /// Optional label shown below the dots.
  final String? label;

  const AiThinkingIndicator({
    super.key,
    this.dotSize = 8,
    this.color = const Color(0xFFFFB74D),
    this.label,
  });

  @override
  State<AiThinkingIndicator> createState() => _AiThinkingIndicatorState();
}

class _AiThinkingIndicatorState extends State<AiThinkingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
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
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  // Each dot peaks at a staggered interval
                  final offset = i * 0.25;
                  final dotT = (t + offset) % 1.0;
                  // Sine wave: peaks at 0.25, troughs at 0.75
                  final opacity = 0.2 + 0.8 * _easeInOutSine(dotT < 0.5 ? dotT * 2 : 2 - dotT * 2);

                  return Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : widget.dotSize * 0.5),
                    child: Container(
                      width: widget.dotSize,
                      height: widget.dotSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.color.withValues(alpha: opacity),
                      ),
                    ),
                  );
                }),
              ),
              if (widget.label != null) ...[
                SizedBox(height: widget.dotSize),
                Text(
                  widget.label!,
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.color.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  double _easeInOutSine(double x) {
    return -(cos(3.14159 * x) - 1) / 2;
  }
}
