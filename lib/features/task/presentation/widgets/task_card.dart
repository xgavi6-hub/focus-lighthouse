import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/providers/local_day_provider.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_focus_minutes_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

class TaskCard extends ConsumerWidget {
  final TaskEntity task;
  final VoidCallback? onTap;
  final VoidCallback? onToggle;
  final VoidCallback? onDelete;
  final VoidCallback? onMoveToGroup;
  final VoidCallback? onEdit;

  const TaskCard({
    super.key,
    required this.task,
    this.onTap,
    this.onToggle,
    this.onDelete,
    this.onMoveToGroup,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final owner = ref.watch(currentUserIdProvider);
    final totals = owner.isNotEmpty && task.userId == owner
        ? ref.watch(taskFocusMinutesProvider(owner)).asData?.value
        : null;
    final actualMinutes = totals == null ? null : totals[task.id] ?? 0;
    final durationText = actualMinutes != null
        ? loc.taskFocusProgress(actualMinutes, task.timerMinutes)
        : task.timerMinutes != null
        ? '${task.timerMinutes} ${loc.minAbbr}'
        : null;
    final overdue =
        task.dueDate != null &&
        !task.isCompleted &&
        isTaskOverdue(task.dueDate, ref.watch(localDayProvider));

    final priorityColor = switch (task.priority) {
      TaskPriority.high => colorScheme.error,
      TaskPriority.medium => colorScheme.tertiary,
      TaskPriority.low => colorScheme.outline,
    };

    return Card(
      color: task.isCompleted
          ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.45)
          : colorScheme.surface.withValues(alpha: 0.65),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              IconButton(
                onPressed: onToggle,
                icon: Icon(
                  task.isCompleted ? Icons.check_circle : Icons.circle_outlined,
                  color: task.isCompleted
                      ? colorScheme.primary
                      : colorScheme.outline,
                ),
                tooltip: task.isCompleted
                    ? loc.markIncomplete
                    : loc.markComplete,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isCompleted
                            ? colorScheme.onSurface.withValues(alpha: 0.5)
                            : colorScheme.onSurface,
                      ),
                    ),
                    if (task.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        task.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: task.isCompleted
                              ? colorScheme.onSurface.withValues(alpha: 0.4)
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (durationText != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: 14,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              durationText,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (task.dueDate != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            '${overdue ? loc.taskOverdue : loc.taskDeadline}: ${task.dueDate}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: overdue
                                  ? colorScheme.error
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (task.repeatIntervalDays > 0)
                            Text(
                              task.repeatIntervalDays == 1
                                  ? loc.taskDaily
                                  : loc.taskWeekly,
                              style: theme.textTheme.labelSmall,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                width: 4,
                height: 40,
                decoration: BoxDecoration(
                  color: priorityColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert,
                  color: colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                onSelected: (value) {
                  if (value == 'edit') {
                    onEdit?.call();
                  } else if (value == 'move') {
                    onMoveToGroup?.call();
                  } else if (value == 'delete') {
                    onDelete?.call();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'edit', child: Text(loc.edit)),
                  if (onMoveToGroup != null)
                    PopupMenuItem(value: 'move', child: Text(loc.moveToGroup)),
                  PopupMenuItem(value: 'delete', child: Text(loc.delete)),
                  PopupMenuItem(value: 'cancel', child: Text(loc.cancel)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
