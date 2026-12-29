enum PlanMode { generate, refine }

/// Input data structure for the AI task planning pipeline.
class AiPlanningInput {
  final List<PlanningTask> pendingTasks;
  final List<PlanningSession> recentSessions;
  final int currentHour;
  final int? targetMinutes;
  final int preferredDurationMinutes;
  final String? userInput;
  final PlanMode mode;
  /// Current plan JSON text (required in refine mode).
  final String? currentPlan;
  /// Language hint for AI responses (e.g. 'en', 'zh').
  final String? language;

  const AiPlanningInput({
    required this.pendingTasks,
    required this.recentSessions,
    required this.currentHour,
    this.targetMinutes,
    required this.preferredDurationMinutes,
    this.userInput,
    this.mode = PlanMode.generate,
    this.currentPlan,
    this.language,
  });
}

/// Lightweight task representation for the planning pipeline.
class PlanningTask {
  final String id;
  final String title;
  final String description;
  final int priority; // 0=low, 1=medium, 2=high
  final int? estimatedDurationMinutes;
  final String? dueDate;
  final DateTime createdAt;

  const PlanningTask({
    required this.id,
    required this.title,
    this.description = '',
    required this.priority,
    this.estimatedDurationMinutes,
    this.dueDate,
    required this.createdAt,
  });
}

/// Lightweight focus session representation for the planning pipeline.
class PlanningSession {
  final int durationMinutes;
  final bool completed;
  final DateTime startedAt;
  final int hourOfDay;

  const PlanningSession({
    required this.durationMinutes,
    required this.completed,
    required this.startedAt,
    required this.hourOfDay,
  });
}
