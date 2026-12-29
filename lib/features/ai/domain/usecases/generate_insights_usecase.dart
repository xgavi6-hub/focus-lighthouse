import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/features/ai/domain/repository/ai_repository.dart';

/// Use case: Generate behavioral insights.
///
/// Gathers data from the repository and produces a list of
/// actionable insights for the user.
class GenerateInsightsUseCase {
  final AiRepository _repository;

  GenerateInsightsUseCase(this._repository);

  Future<List<AiInsight>> call({
    required String userId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    String? language,
    FocusInterruptionSummary? interruptionSummary,
  }) async {
    final sessions = await _repository.getSessionSummaries(
      userId: userId,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
    );

    final totalCompleted =
        await _repository.getTotalCompletedSessions(userId: userId);
    final streaks = await _repository.getStreaks(userId: userId);

    final input = AiInsightsInput(
      recentSessions: sessions,
      totalCompletedSessions: totalCompleted,
      currentStreak: streaks.currentStreak,
      bestStreak: streaks.bestStreak,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      language: language,
      interruptionSummary: interruptionSummary,
    );

    return _repository.generateInsights(input);
  }
}
