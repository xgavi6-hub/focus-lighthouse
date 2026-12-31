import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';

final _seedVersion = DateTime.utc(1970);

extension RecurringSeed on TaskCollection {
  bool get isPendingSeed =>
      pendingSync &&
      recurrenceParentId != null &&
      deletedAt == null &&
      !isCompleted &&
      updatedAt?.isAtSameMomentAs(_seedVersion) == true;
}

String? successorDate(TaskCollection parent) =>
    parent.deletedAt != null || !parent.isCompleted
    ? null
    : nextRepeatDate(
        parent.dueDate,
        parent.repeatIntervalDays ?? 0,
        completedOn: parent.completedOn,
      );

/// Only discard a provisional, unedited child. Never send a deletion for it:
/// another device may already have committed that ID independently.
Future<bool> discardStaleSeed(Isar db, TaskCollection parent) async {
  final id = recurringSuccessorId(parent.userId, parent.taskId);
  final child = await db.taskCollections.getByTaskId(id);
  if (child == null ||
      child.userId != parent.userId ||
      child.recurrenceParentId != parent.taskId ||
      !child.isPendingSeed ||
      child.dueDate == successorDate(parent)) {
    return false;
  }
  return db.taskCollections.delete(child.id);
}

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
      final next = successorDate(parent);
      if (next == null || next.compareTo(todayKey) > 0) continue;
      final id = recurringSuccessorId(userId, parent.taskId);
      // A tombstoned successor still means this occurrence has already been
      // handled. Never recreate deleted entries or overwrite another owner.
      if (await isar.taskCollections.getByTaskId(id) != null) continue;
      final scheduledDay = parseTaskDate(next)!;
      // The seed version represents creation, not an edit. Every device uses
      // the same version and an edited/completed/deleted copy wins over a
      // later offline generation.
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
          updatedAt: _seedVersion,
          pendingSync: true,
          userId: userId,
        ),
      );
      created.add((id: id, parentId: parent.taskId));
    }
  });
  return created;
}
