import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

/// Shared add/edit controls keep schedule validation identical.
class TaskScheduleFields extends StatelessWidget {
  final String? dueDate;
  final int repeatIntervalDays;
  final AppLocalizations loc;
  final void Function(String? dueDate, int repeatIntervalDays) onChanged;

  const TaskScheduleFields({
    super.key,
    required this.dueDate,
    required this.repeatIntervalDays,
    required this.loc,
    required this.onChanged,
  });

  Future<void> _chooseDate(BuildContext context) async {
    final parsed = parseTaskDate(dueDate);
    final now = DateTime.now();
    final active = parsed == null
        ? DateTime(now.year, now.month, now.day)
        : DateTime(parsed.year, parsed.month, parsed.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: active,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      helpText: loc.taskDeadline,
      cancelText: loc.cancel,
      confirmText: loc.save,
    );
    if (selected != null && context.mounted) {
      onChanged(taskDate(selected), repeatIntervalDays);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _chooseDate(context),
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  dueDate == null
                      ? loc.taskDeadline
                      : '${loc.taskDeadline}: $dueDate',
                ),
              ),
            ),
            if (dueDate != null)
              IconButton(
                tooltip: loc.clearTaskDeadline,
                icon: const Icon(Icons.close),
                onPressed: () => onChanged(null, 0),
              ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('task_repeat_interval_$repeatIntervalDays'),
          initialValue: validRepeatInterval(repeatIntervalDays, dueDate),
          decoration: InputDecoration(labelText: loc.taskRepeat),
          items: [
            DropdownMenuItem(value: 0, child: Text(loc.taskNoRepeat)),
            DropdownMenuItem(value: 1, child: Text(loc.taskDaily)),
            DropdownMenuItem(value: 7, child: Text(loc.taskWeekly)),
          ],
          onChanged: (value) {
            if (value == null) return;
            onChanged(
              value == 0 ? dueDate : dueDate ?? taskDate(DateTime.now()),
              value,
            );
          },
        ),
        if (repeatIntervalDays != 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              loc.taskRepeatHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
