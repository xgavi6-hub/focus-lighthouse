import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';

/// Repository interface for the AI feature.
///
/// Abstracts data fetching and AI service calls so the domain
/// layer doesn't depend on specific implementations.
abstract class AiRepository {
  /// Generate a task plan based on the current task list and context.
  Future<List<AiPlanningOutput>> planTasks(AiPlanningInput input);

  /// Analyze focus patterns for the given time range.
  Future<AiAnalysisResult> analyzeFocus(AiAnalysisInput input);

  /// Generate behavioral insights from historical data.
  Future<List<AiInsight>> generateInsights(AiInsightsInput input);

  /// Fetch focus session summaries for a given user and date range.
  ///
  /// This reads from the data layer (Isar) without importing
  /// other feature providers — preserves Clean Architecture boundaries.
  Future<List<FocusSessionSummary>> getSessionSummaries({
    required String userId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  });

  /// Fetch pending (incomplete) tasks for a user.
  Future<List<PlanningTask>> getPendingTasks({required String userId});

  /// Get the total number of completed sessions for a user.
  Future<int> getTotalCompletedSessions({required String userId});

  /// Get the current and best streak values for a user.
  Future<({int currentStreak, int bestStreak})> getStreaks({
    required String userId,
  });
}
