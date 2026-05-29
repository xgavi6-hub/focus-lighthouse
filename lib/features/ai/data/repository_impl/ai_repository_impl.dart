import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/features/ai/data/datasource/ai_data_access.dart';
import 'package:focus_lighthouse/features/ai/domain/repository/ai_repository.dart';

/// Implementation of [AiRepository].
///
/// Delegates AI calls to [AiService] and data queries to [AiDataAccess].
class AiRepositoryImpl implements AiRepository {
  final AiService _aiService;
  final AiDataAccess _dataAccess;

  AiRepositoryImpl({
    required AiService aiService,
    required AiDataAccess dataAccess,
  })  : _aiService = aiService,
        _dataAccess = dataAccess;

  @override
  Future<List<AiPlanningOutput>> planTasks(AiPlanningInput input) {
    return _aiService.planTasks(input);
  }

  @override
  Future<AiAnalysisResult> analyzeFocus(AiAnalysisInput input) {
    return _aiService.analyzeFocus(input);
  }

  @override
  Future<List<AiInsight>> generateInsights(AiInsightsInput input) {
    return _aiService.generateInsights(input);
  }

  @override
  Future<List<FocusSessionSummary>> getSessionSummaries({
    required String userId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) {
    return _dataAccess.getFocusSessionSummaries(
      userId: userId,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
    );
  }

  @override
  Future<List<PlanningTask>> getPendingTasks({required String userId}) {
    return _dataAccess.getPendingTasks(userId: userId);
  }

  @override
  Future<int> getTotalCompletedSessions({required String userId}) {
    return _dataAccess.getTotalCompletedSessions(userId: userId);
  }

  @override
  Future<({int currentStreak, int bestStreak})> getStreaks({
    required String userId,
  }) {
    return _dataAccess.getStreaks(userId: userId);
  }
}
