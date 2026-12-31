import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';

/// Result returned when the user picks a timer option from the sheet.
enum TaskTimerAction { focus, multiFocus, simple, cancel }

/// Shows a modal bottom sheet with the timer options and a cancel button.
Future<TaskTimerAction?> showTaskTimerSheet(
  BuildContext context, {
  required TaskEntity task,
  required AppLocalizations loc,
}) {
  final theme = Theme.of(context);
  final duration = task.timerMinutes;

  return showModalBottomSheet<TaskTimerAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Task info
              Text(
                task.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (duration != null) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.timer_outlined,
                        size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 6),
                    Text(
                      '$duration ${loc.minAbbr}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),

              // Focus timer button
              _OptionTile(
                icon: Icons.timer,
                title: loc.focusTimerTitle,
                subtitle: duration != null
                    ? loc.focusTimerSubtitle(duration)
                    : loc.focusTimerSubtitleNoDuration,
                color: theme.colorScheme.primary,
                onTap: () => Navigator.of(ctx).pop(TaskTimerAction.focus),
              ),
              const SizedBox(height: 12),

              // One completed round contributes to the linked task without
              // marking it finished. Users choose this round's duration.
              _OptionTile(
                icon: Icons.timelapse,
                title: loc.multiFocusTimerTitle,
                subtitle: loc.multiFocusTimerSubtitle,
                color: theme.colorScheme.secondary,
                onTap: () => Navigator.of(ctx).pop(TaskTimerAction.multiFocus),
              ),
              const SizedBox(height: 12),

              // Simple timer button
              _OptionTile(
                icon: Icons.hourglass_bottom,
                title: loc.simpleTimerTitle,
                subtitle: duration != null
                    ? loc.simpleTimerSubtitle(duration)
                    : loc.simpleTimerSubtitleNoDuration,
                color: theme.colorScheme.tertiary,
                onTap: () => Navigator.of(ctx).pop(TaskTimerAction.simple),
              ),
              const SizedBox(height: 16),

              // Cancel button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(TaskTimerAction.cancel),
                  child: Text(loc.cancel),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
