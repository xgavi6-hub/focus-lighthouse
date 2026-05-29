import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

class TimerDisplay extends StatelessWidget {
  final int remainingSeconds;
  final int totalSeconds;
  final double size;
  final AppLocalizations loc;

  const TimerDisplay({
    super.key,
    required this.remainingSeconds,
    required this.totalSeconds,
    this.size = 220,
    required this.loc,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = totalSeconds > 0
        ? (totalSeconds - remainingSeconds) / totalSeconds
        : 0.0;

    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    final displayText =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 10,
              strokeCap: StrokeCap.round,
              backgroundColor:
                  colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation(
                progress < 0.5
                    ? colorScheme.primary
                    : progress < 0.8
                        ? colorScheme.tertiary
                        : colorScheme.error,
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                displayText,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w300,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _sessionLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String get _sessionLabel {
    final totalMinutes = totalSeconds ~/ 60;
    if (totalMinutes == 25) return loc.focus;
    if (totalMinutes == 5) return loc.breakLabel;
    return '$totalMinutes ${loc.minAbbr}';
  }
}
