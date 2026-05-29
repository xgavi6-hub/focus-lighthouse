import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

class WeeklySummary extends StatelessWidget {
  final int completedSessions;
  final int averageFocusSeconds;
  final int streakDays;
  final AppLocalizations loc;

  const WeeklySummary({
    super.key,
    required this.completedSessions,
    required this.averageFocusSeconds,
    required this.streakDays,
    required this.loc,
  });

  String _formatSeconds(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      final remainingMinutes = minutes % 60;
      return '${hours}h ${remainingMinutes}m';
    }
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc.summary,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _SummaryItem(
                    icon: Icons.check_circle_outline,
                    label: loc.completedLabel,
                    value: '$completedSessions',
                    color: theme.colorScheme.primary,
                  ),
                ),
                Expanded(
                  child: _SummaryItem(
                    icon: Icons.timer_outlined,
                    label: loc.avgDuration,
                    value: _formatSeconds(averageFocusSeconds),
                    color: theme.colorScheme.tertiary,
                  ),
                ),
                Expanded(
                  child: _SummaryItem(
                    icon: Icons.local_fire_department,
                    label: loc.dayStreak,
                    value: '$streakDays',
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _SummaryItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 32),
        const SizedBox(height: 8),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
