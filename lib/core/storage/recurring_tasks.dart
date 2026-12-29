import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';

typedef RecurringTaskCreated = ({String id, String parentId});

/// Materializes a successor only when the preceding occurrence is complete
/// and its next scheduled calendar day has arrived. Incomplete occurrences
/// remain overdue instead of generating an ever-growing backlog. At most one
/// successor is created per occurrence, including across devices.
Future<List<RecurringTaskCreated>> materializeRecurringTasks(
  Isar isar, {
  required String userId,
  required DateTime today,
}) async {
  if (userId.isEmpty) return [];
  final todayKey = taskDate(today);
  final created = <RecurringTaskCreated>[];
  await isar.writeTxn(() async {
    final complete = await isar.taskCollections
        .where()
        .userIdEqualTo(userId)
        .filter()
        .repeatIntervalDaysGreaterThan(0)
        .isCompletedEqualTo(true)
        .deletedAtIsNull()
        .findAll();
    for (final parent in complete) {
      final next = nextRepeatDate(
        parent.dueDate,
        parent.repeatIntervalDays ?? 0,
        completedOn: parent.completedOn,
      );
      if (next == null || next.compareTo(todayKey) > 0) continue;
      final id = recurringSuccessorId(userId, parent.taskId);
      // A tombstoned successor still means this occurrence has already been
      // handled. Never recreate deleted entries or overwrite another owner.
      if (await isar.taskCollections.getByTaskId(id) != null) continue;
      final scheduledDay = parseTaskDate(next)!;
      // The seed version represents creation, not an edit. Every device uses
      // the same version and an edited/completed/deleted copy wins over a
      // later offline generation.
      final seedVersion = DateTime.utc(1970, 1, 1);
      await isar.taskCollections.put(
        TaskCollection(
          taskId: id,
          title: parent.title,
          description: parent.description,
          priority: parent.priority,
          estimatedDurationMinutes: parent.estimatedDurationMinutes,
          dueDate: next,
          repeatIntervalDays: parent.repeatIntervalDays,
          recurrenceParentId: parent.taskId,
          createdAt: scheduledDay,
          updatedAt: seedVersion,
          pendingSync: true,
          userId: userId,
        ),
      );
      created.add((id: id, parentId: parent.taskId));
    }
  });
  return created;
}
