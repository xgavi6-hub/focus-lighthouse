import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

/// Renders text with a typewriter effect during AI streaming.
///
/// During streaming: displays raw text with a blinking cursor, adding
/// characters at a configurable speed to simulate typing.
/// After completion: switches to [MarkdownBody] for rich rendering.
///
/// Wrapped in [RepaintBoundary] during streaming to isolate repaints
/// from parent rebuilds.
class AiTypewriterText extends StatefulWidget {
  /// The full accumulated text from the AI stream.
  final String accumulatedText;

  /// Whether the stream is still active (true) or completed (false).
  final bool isStreaming;

  /// Characters to reveal per animation tick. Higher = faster typing.
  final int charsPerTick;

  /// Delay between character reveal ticks.
  final Duration tickInterval;

  const AiTypewriterText({
    super.key,
    required this.accumulatedText,
    required this.isStreaming,
    this.charsPerTick = 2,
    this.tickInterval = const Duration(milliseconds: 30),
  });

  @override
  State<AiTypewriterText> createState() => _AiTypewriterTextState();
}

class _AiTypewriterTextState extends State<AiTypewriterText>
    with SingleTickerProviderStateMixin {
  int _displayedLength = 0;
  Timer? _tickTimer;
  late final AnimationController _cursorController;

  @override
  void initState() {
    super.initState();
    _cursorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _cursorController.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant AiTypewriterText oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If text grew, start or continue the typewriter reveal
    if (widget.accumulatedText.length > _displayedLength && widget.isStreaming) {
      _startReveal();
    }
    // If streaming stopped, show full text immediately
    if (!widget.isStreaming && oldWidget.isStreaming) {
      _tickTimer?.cancel();
      setState(() => _displayedLength = widget.accumulatedText.length);
    }
    // If accumulated text reset (new stream started)
    if (widget.accumulatedText.length < _displayedLength) {
      _tickTimer?.cancel();
      setState(() => _displayedLength = 0);
      if (widget.isStreaming) {
        _startReveal();
      }
    }
  }

  void _startReveal() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(widget.tickInterval, (_) {
      if (!mounted) return;
      if (_displayedLength >= widget.accumulatedText.length) {
        _tickTimer?.cancel();
        return;
      }
      setState(() {
        _displayedLength = (_displayedLength + widget.charsPerTick)
            .clamp(0, widget.accumulatedText.length);
      });
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _cursorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayText = widget.accumulatedText.substring(0, _displayedLength);

    // After streaming completes, render markdown
    if (!widget.isStreaming && _displayedLength >= widget.accumulatedText.length) {
      return MarkdownBody(
        data: widget.accumulatedText.isEmpty ? '(empty response)' : widget.accumulatedText,
        styleSheet: MarkdownStyleSheet(
          p: theme.textTheme.bodyMedium,
          code: theme.textTheme.bodySmall?.copyWith(
            fontFamily: 'monospace',
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
          codeblockDecoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      );
    }

    // During streaming: raw text with cursor
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _cursorController,
        builder: (context, child) {
          final showCursor = _cursorController.value > 0.5;
          return RichText(
            text: TextSpan(
              style: theme.textTheme.bodyMedium,
              children: [
                TextSpan(text: displayText),
                if (widget.isStreaming && showCursor)
                  TextSpan(
                    text: '▌', // Left half block cursor
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
