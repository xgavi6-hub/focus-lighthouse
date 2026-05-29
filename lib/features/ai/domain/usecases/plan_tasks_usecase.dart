import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/features/ai/domain/repository/ai_repository.dart';

/// Use case: Generate a task plan.
///
/// Gathers pending tasks and recent sessions from the repository,
/// constructs the planning input, and delegates to the AI service
/// through the repository.
class PlanTasksUseCase {
  final AiRepository _repository;

  PlanTasksUseCase(this._repository);

  Future<List<AiPlanningOutput>> call({
    required String userId,
    required int currentHour,
    required int? targetMinutes,
    required int preferredDurationMinutes,
  }) async {
    final pendingTasks = await _repository.getPendingTasks(userId: userId);

    final now = DateTime.now();
    final summaries = await _repository.getSessionSummaries(
      userId: userId,
      rangeStart: now.subtract(const Duration(days: 14)),
      rangeEnd: now,
    );

    final planningSessions = summaries.map((s) {
      return PlanningSession(
        durationMinutes: s.durationMinutes,
        completed: s.completed,
        startedAt: s.startedAt,
        hourOfDay: s.startedAt.hour,
      );
    }).toList();

    final input = AiPlanningInput(
      pendingTasks: pendingTasks,
      recentSessions: planningSessions,
      currentHour: currentHour,
      targetMinutes: targetMinutes,
      preferredDurationMinutes: preferredDurationMinutes,
    );

    return _repository.planTasks(input);
  }
}
