import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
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
  Future<List<PlanningTask>> getPendingTasks({
    required String userId,
  }) async {
    final tasks = await _isar.taskCollections
        .filter()
        .userIdEqualTo(userId)
        .findAll();

    final pending = tasks.where((t) => !t.isCompleted).toList();

    return pending.map((t) {
      return PlanningTask(
        id: t.taskId,
        title: t.title,
        description: t.description,
        priority: t.priority.index,
        estimatedDurationMinutes: t.estimatedDurationMinutes,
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
    final sessions = await _isar.focusSessionCollections
        .filter()
        .userIdEqualTo(userId)
        .findAll();

    return sessions
        .where((s) {
          final startedAt = s.startedAt;
          if (startedAt == null) return false;
          return startedAt.isAfter(rangeStart) && startedAt.isBefore(rangeEnd);
        })
        .map((s) {
          return FocusSessionSummary(
            durationMinutes: s.durationMinutes,
            actualDurationMinutes: s.completedAt != null && s.startedAt != null
                ? s.completedAt!.difference(s.startedAt!).inMinutes
                : null,
            completed: s.completedAt != null,
            startedAt: s.startedAt!,
            completedAt: s.completedAt,
            taskId: s.taskId,
          );
        })
        .toList();
  }

  /// Get total number of completed focus sessions for a user.
  Future<int> getTotalCompletedSessions({
    required String userId,
  }) async {
    final sessions = await _isar.focusSessionCollections
        .filter()
        .userIdEqualTo(userId)
        .findAll();
    return sessions.where((s) => s.completedAt != null).length;
  }

  /// Calculate current and best streaks for a user.
  Future<({int currentStreak, int bestStreak})> getStreaks({
    required String userId,
  }) async {
    final sessions = await _isar.focusSessionCollections
        .filter()
        .userIdEqualTo(userId)
        .findAll();

    final completedSessions =
        sessions.where((s) => s.completedAt != null).toList();

    if (completedSessions.isEmpty) {
      return (currentStreak: 0, bestStreak: 0);
    }

    // Collect all unique dates where a session was completed
    final completedDates = <DateTime>{};
    for (final s in completedSessions) {
      final completedAt = s.completedAt;
      if (completedAt != null) {
        completedDates
            .add(DateTime(completedAt.year, completedAt.month, completedAt.day));
      }
    }

    final sortedDates = completedDates.toList()..sort();
    if (sortedDates.isEmpty) {
      return (currentStreak: 0, bestStreak: 0);
    }

    // Compute streaks
    int currentStreak = 1;
    int bestStreak = 1;
    int runningStreak = 1;

    for (int i = 1; i < sortedDates.length; i++) {
      final diff = sortedDates[i].difference(sortedDates[i - 1]).inDays;
      if (diff == 1) {
        runningStreak++;
        if (runningStreak > bestStreak) bestStreak = runningStreak;
      } else if (diff > 1) {
        runningStreak = 1;
      }
    }

    // Current streak: check if the last session was today or yesterday
    final lastDate = sortedDates.last;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final diffDays = todayDate.difference(lastDate).inDays;
    if (diffDays <= 1) {
      currentStreak = runningStreak;
    } else {
      currentStreak = 0;
    }

    return (currentStreak: currentStreak, bestStreak: bestStreak);
  }
}
