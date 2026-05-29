import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/lighthouse/domain/usecases/lighthouse_use_case.dart';

class LighthouseProgress extends StatelessWidget {
  final LighthouseState state;
  final AppLocalizations loc;

  const LighthouseProgress({super.key, required this.state, required this.loc});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1st level: Level badge + name + total ──
            Row(
              children: [
                _LevelBadge(level: state.level, brightness: state.brightness),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${loc.levelLabel} ${state.level}',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: onSurface.withValues(alpha: 0.95),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${state.xpFormatted} / ${state.xpToNextFormatted} XP',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      state.totalFormatted,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      loc.totalFocusLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: onSurface.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            // ── XP progress bar ──
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: state.progress,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _progressColor(state.level, theme),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // ── 3rd level: streak / best / unlocked ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatChip(
                  icon: Icons.local_fire_department,
                  label: loc.streakLabel,
                  value: '${state.currentStreak} ${loc.daysLabel}',
                  color: theme.colorScheme.error,
                ),
                _StatChip(
                  icon: Icons.emoji_events,
                  label: loc.bestLabel,
                  value: '${state.longestStreak} ${loc.daysLabel}',
                  color: theme.colorScheme.tertiary,
                ),
                _StatChip(
                  icon: Icons.military_tech,
                  label: loc.unlockedLabel,
                  value: '${state.unlockedAchievementIds.length} / ${state.achievements.length}',
                  color: theme.colorScheme.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _progressColor(int level, ThemeData theme) {
    if (level < 3) return theme.colorScheme.primary;
    if (level < 7) return theme.colorScheme.tertiary;
    if (level < 12) return Colors.amber;
    return Colors.deepOrange;
  }
}

class _LevelBadge extends StatelessWidget {
  final int level;
  final double brightness;

  const _LevelBadge({required this.level, required this.brightness});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = Color.lerp(
      theme.colorScheme.primary,
      const Color(0xFFFFD700),
      brightness,
    )!;

    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        '$level',
        style: theme.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatChip({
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
        Icon(icon, size: 18, color: color.withValues(alpha: 0.6)),
        const SizedBox(height: 6),
        Text(
          value,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: color.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
