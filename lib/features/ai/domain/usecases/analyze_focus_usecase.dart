import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/features/ai/domain/repository/ai_repository.dart';

/// Use case: Analyze focus patterns.
///
/// Fetches session summaries for the analysis period, builds
/// the analysis input, and returns a structured result.
class AnalyzeFocusUseCase {
  final AiRepository _repository;

  AnalyzeFocusUseCase(this._repository);

  Future<AiAnalysisResult> call({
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

    final input = AiAnalysisInput(
      recentSessions: sessions,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      language: language,
      interruptionSummary: interruptionSummary,
    );

    return _repository.analyzeFocus(input);
  }
}
