import 'dart:convert';

import 'package:uuid/uuid.dart';

/// A task deadline is a calendar date, not an instant. Persist the canonical
/// YYYY-MM-DD string so travelling and syncing don't shift it across midnight.
String taskDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime? parseTaskDate(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return null;
  }
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  if (parsed == null || parsed.year < 1 || taskDate(parsed) != value) {
    return null;
  }
  return parsed;
}

String? validTaskDate(Object? value) =>
    parseTaskDate(value) == null ? null : value as String;

int validRepeatInterval(Object? value, String? dueDate) =>
    dueDate != null && value is int && (value == 1 || value == 7) ? value : 0;

String? nextRepeatDate(
  String? dueDate,
  int intervalDays, {
  String? completedOn,
}) {
  final date = parseTaskDate(dueDate);
  if (date == null || validRepeatInterval(intervalDays, dueDate) == 0) {
    return null;
  }
  // If an occurrence was completed late, skip any missed intervals. Its
  // stored completion calendar day doesn't change when a device travels.
  final completion = parseTaskDate(completedOn);
  final daysLate = completion?.difference(date).inDays ?? 0;
  final steps = daysLate < 0 ? 1 : (daysLate ~/ intervalDays) + 1;
  final next = taskDate(date.add(Duration(days: steps * intervalDays)));
  return validTaskDate(next);
}

bool isTaskOverdue(String? dueDate, DateTime today) =>
    validTaskDate(dueDate) != null && dueDate!.compareTo(taskDate(today)) < 0;

/// Each completed occurrence may have at most one successor, even when
/// multiple devices are offline or edit the schedule concurrently. The key
/// deliberately doesn't include the due date; editing an old occurrence after
/// its successor exists does not create another successor.
String recurringSuccessorId(String userId, String parentId) => const Uuid().v5(
  Namespace.url.value,
  'focus-lighthouse/task-repeat/${jsonEncode([userId, parentId])}',
);
