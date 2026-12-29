import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/domain/focus_calendar.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/storage/completed_sessions.dart';
import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';

/// Data access layer for the AI feature.
///
/// Reads directly from IsarService collections rather than importing
/// other feature providers. This preserves Clean Architecture boundaries
/// — the AI feature depends on core/ and its own data layer, never on
/// task/, focus/, or stats/ providers.
class AiDataAccess {
  final IsarService _isarService;

  AiDataAccess(this._isarService);

  Isar get _isar => _isarService.isar;

  /// Fetch pending (incomplete) tasks for a user.
  Future<List<PlanningTask>> getPendingTasks({required String userId}) async {
    final tasks = await _isar.taskCollections
        .filter()
        .userIdEqualTo(userId)
        .deletedAtIsNull()
        .findAll();

    final pending = tasks.where((t) => !t.isCompleted).toList();

    return pending.map((t) {
      return PlanningTask(
        id: t.taskId,
        title: t.title,
        description: t.description,
        priority: t.priority.index,
        estimatedDurationMinutes: t.estimatedDurationMinutes,
        dueDate: validTaskDate(t.dueDate),
        createdAt: t.createdAt,
      );
    }).toList();
  }

  /// Fetch focus session summaries for a user in a date range.
  Future<List<FocusSessionSummary>> getFocusSessionSummaries({
    required String userId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    final sessions = await completedSessions(
      _isarService,
      userId: userId,
      through: clock.now(),
      from: rangeStart,
      until: rangeEnd,
    );
    return sessions.map((s) {
      // A completed timer earns its configured minutes. Wall time may include
      // long pauses and older synced sessions may have no start timestamp.
      final duration = Duration(minutes: s.durationMinutes);
      return FocusSessionSummary(
        durationMinutes: s.durationMinutes,
        actualDurationMinutes: s.durationMinutes,
        completed: true,
        startedAt: s.startedAt ?? s.completedAt!.subtract(duration),
        completedAt: s.completedAt,
        taskId: s.taskId,
      );
    }).toList();
  }

  Future<int> getTotalCompletedSessions({required String userId}) async =>
      (await completedSessions(
        _isarService,
        userId: userId,
        through: clock.now(),
      )).length;

  Future<({int currentStreak, int bestStreak})> getStreaks({
    required String userId,
  }) async {
    final now = clock.now();
    final sessions = await completedSessions(
      _isarService,
      userId: userId,
      through: now,
    );
    return focusStreaks(sessions.map((s) => s.completedAt!), today: now);
  }
}
