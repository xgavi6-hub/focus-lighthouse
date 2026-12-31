import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/core/services/ai/ai_streaming_response.dart';

/// Abstract interface for the Lighthouse AI service.
///
/// Implementations may be mock (rule-based), OpenAI-compatible,
/// or any other provider. The feature layer depends only on this
/// interface, never on a concrete implementation.
abstract class AiService {
  /// Plan tasks given the current task list and focus history.
  ///
  /// Returns a list of suggested task sequences with estimated
  /// durations and rationale.
  Future<List<AiPlanningOutput>> planTasks(AiPlanningInput input);

  /// Analyze focus session patterns and productivity metrics.
  ///
  /// Returns a structured analysis including efficiency, peak hours,
  /// distraction indicators, and behavior signals.
  Future<AiAnalysisResult> analyzeFocus(AiAnalysisInput input);

  /// Generate behavioral insights and recommendations.
  ///
  /// Uses historical data to surface patterns, suggest improvements,
  /// and provide motivation.
  Future<List<AiInsight>> generateInsights(AiInsightsInput input);

  /// Whether this service requires an API key to function.
  bool get requiresApiKey;

  /// Whether the service is currently configured and ready.
  bool get isConfigured;

  // ── Streaming methods (optional, default throws UnsupportedError) ──

  /// Stream a task planning response.
  AiStreamingResponse<AiPlanningOutput> planTasksStream(AiPlanningInput input) {
    throw UnsupportedError('Streaming not supported by this provider');
  }

  /// Stream a focus analysis response.
  AiStreamingResponse<AiAnalysisResult> analyzeFocusStream(
    AiAnalysisInput input,
  ) {
    throw UnsupportedError('Streaming not supported by this provider');
  }

  /// Stream an insights generation response.
  AiStreamingResponse<AiInsight> generateInsightsStream(AiInsightsInput input) {
    throw UnsupportedError('Streaming not supported by this provider');
  }
}

/// Input for focus analysis.
class AiAnalysisInput {
  final List<FocusSessionSummary> recentSessions;
  final DateTime rangeStart;
  final DateTime rangeEnd;

  /// Language hint for AI responses (e.g. 'en', 'zh').
  final String? language;

  /// Voluntary partial sample on this device only; null is unknown.
  final FocusInterruptionSummary? interruptionSummary;

  const AiAnalysisInput({
    required this.recentSessions,
    required this.rangeStart,
    required this.rangeEnd,
    this.language,
    this.interruptionSummary,
  });

  /// Derive signals from the user's observed data, never from model estimates.
  /// Completed sessions and voluntary interruption records are independent.
  BehaviorSignals? get observedBehaviorSignals {
    final count = interruptionSummary?.recordedCount;
    if (completedCount == 0 && count == null) return null;
    return BehaviorSignals(
      interruptionCount: count,
      focusEnduranceMinutes: averageMinutes,
    );
  }

  // Cancelled attempts are removed from local history. Completed sessions
  // provide a count, total and average but no denominator for a success rate.
  int get completedCount => recentSessions.where((s) => s.completed).length;
  int get totalMinutes => recentSessions
      .where((s) => s.completed)
      .fold<int>(0, (sum, s) => sum + s.durationMinutes);
  double get averageMinutes =>
      completedCount == 0 ? 0 : totalMinutes / completedCount;
}

/// Lightweight focus session summary for AI analysis.
class FocusSessionSummary {
  final int durationMinutes;
  final int? actualDurationMinutes;
  final bool completed;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String? taskId;

  const FocusSessionSummary({
    required this.durationMinutes,
    this.actualDurationMinutes,
    required this.completed,
    required this.startedAt,
    this.completedAt,
    this.taskId,
  });
}

/// Aggregate-only context for an explicitly requested week review. No task
/// titles, session identifiers, reasons, or raw history need to leave the device.
class AiWeeklyReviewContext {
  final DateTime previousWeekStart;
  final DateTime previousAsOf;
  final int currentMinutes;
  final int previousMinutes;
  final int currentSessions;
  final int previousSessions;
  final int currentActiveDays;
  final int previousActiveDays;
  final int? dailyTargetMinutes;

  const AiWeeklyReviewContext({
    required this.previousWeekStart,
    required this.previousAsOf,
    required this.currentMinutes,
    required this.previousMinutes,
    required this.currentSessions,
    required this.previousSessions,
    required this.currentActiveDays,
    required this.previousActiveDays,
    this.dailyTargetMinutes,
  });
}

/// Input for generating behavioral insights.
class AiInsightsInput {
  final List<FocusSessionSummary> recentSessions;
  final int totalCompletedSessions;
  final int currentStreak;
  final int bestStreak;
  final DateTime rangeStart;
  final DateTime rangeEnd;

  /// Language hint for AI responses (e.g. 'en', 'zh').
  final String? language;

  /// Voluntary partial sample on this device only; null is unknown.
  final FocusInterruptionSummary? interruptionSummary;

  /// Only set for the statistics page's explicit AI week review.
  final AiWeeklyReviewContext? weeklyReview;

  const AiInsightsInput({
    required this.recentSessions,
    required this.totalCompletedSessions,
    required this.currentStreak,
    required this.bestStreak,
    required this.rangeStart,
    required this.rangeEnd,
    this.language,
    this.interruptionSummary,
    this.weeklyReview,
  });
}

/// Detected behavioral patterns from session analysis.
///
/// Computed locally from session data (mock) or extracted from
/// AI response. No new abstraction — just structured
/// observations grounded in real data.
class BehaviorSignals {
  /// "morning", "afternoon", "evening", "night", or null if unclear.
  final String? peakProductivityWindow;

  /// 0–1 score: higher = more procrastination patterns detected.
  final double? procrastinationScore;

  /// 0–1 score: higher = higher burnout risk.
  final double? burnoutRisk;

  /// Observed interruption count, or null when not recorded.
  final int? interruptionCount;

  /// Average minutes of sustained focus (completed sessions only).
  final double focusEnduranceMinutes;

  /// "low", "medium", or "high" based on pending task count.
  final String? taskOverloadSeverity;

  /// Human-readable pattern observations grounded in data.
  final List<String> detectedPatterns;

  const BehaviorSignals({
    this.peakProductivityWindow,
    this.procrastinationScore,
    this.burnoutRisk,
    this.interruptionCount,
    this.focusEnduranceMinutes = 0,
    this.taskOverloadSeverity,
    this.detectedPatterns = const [],
  });

  static const empty = BehaviorSignals();
}

/// Structured analysis result from the AI service.
class AiAnalysisResult {
  /// Overall productivity score (0–100).
  final int? productivityScore;

  /// Hours of the day when the user is most productive (0–23).
  final List<int> peakHours;

  final int completedCount;

  /// Only available when the input also records unsuccessful attempts.
  final double? completionRate;

  /// Total minutes focused in the analysis period.
  final int totalFocusMinutes;

  /// Average session length in minutes.
  final double averageSessionMinutes;

  /// Human-readable analysis summary (natural, coaching tone).
  final String summary;

  /// Suggested focus duration based on patterns.
  final int recommendedDurationMinutes;

  /// Trend direction: "improving", "stable", or "declining".
  final String trendDirection;

  /// Behavioral signals detected from the session data.
  final BehaviorSignals? behaviorSignals;

  const AiAnalysisResult({
    required this.productivityScore,
    required this.peakHours,
    required this.completedCount,
    this.completionRate,
    required this.totalFocusMinutes,
    required this.averageSessionMinutes,
    required this.summary,
    required this.recommendedDurationMinutes,
    required this.trendDirection,
    this.behaviorSignals,
  });
}
