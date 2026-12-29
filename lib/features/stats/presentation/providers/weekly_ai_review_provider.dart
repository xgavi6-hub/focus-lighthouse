import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/weekly_focus_report.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

typedef WeeklyReviewRequest = ({
  WeeklyFocusReport report,
  int? dailyTargetMinutes,
  String language,
});

/// AI is invoked only by [generate], never when viewing or refreshing stats.
/// Each request is scoped to its account, snapshot, goal, language and AI
/// configuration; a late response cannot reveal an earlier account's data.
class WeeklyAiReviewNotifier
    extends StateNotifier<AsyncValue<List<AiInsight>?>> {
  final WeeklyReviewRequest _request;
  final AccountSession _account;
  final bool _configured;
  final AiService Function() _service;

  WeeklyAiReviewNotifier({
    required WeeklyReviewRequest request,
    required AccountSession account,
    required bool configured,
    required AiService Function() service,
  }) : _request = request,
       _account = account,
       _configured = configured,
       _service = service,
       super(const AsyncData(null));

  Future<void> generate() async {
    final report = _request.report;
    if (!mounted ||
        !_account.active ||
        _account.userId != report.ownerId ||
        !_configured ||
        state.isLoading ||
        report.thisWeekSessions == 0) {
      return;
    }

    state = const AsyncLoading();
    try {
      final input = AiInsightsInput(
        // Aggregate-only: do not send source sessions or their task IDs.
        recentSessions: const [],
        totalCompletedSessions: report.thisWeekSessions,
        currentStreak: 0,
        bestStreak: 0,
        rangeStart: report.weekStart,
        rangeEnd: report.asOf,
        language: _request.language,
        weeklyReview: AiWeeklyReviewContext(
          previousWeekStart: report.previousWeekStart,
          previousAsOf: report.previousAsOf,
          currentMinutes: report.thisWeekMinutes,
          previousMinutes: report.previousWeekMinutes,
          currentSessions: report.thisWeekSessions,
          previousSessions: report.previousWeekSessions,
          currentActiveDays: report.thisWeekActiveDays,
          previousActiveDays: report.previousWeekActiveDays,
          dailyTargetMinutes: _request.dailyTargetMinutes,
        ),
      );
      final insights = (await _service().generateInsights(input))
          .where(
            (entry) =>
                entry.headline.trim().isNotEmpty &&
                entry.body.trim().isNotEmpty,
          )
          .take(5)
          .toList(growable: false);
      if (insights.isEmpty) throw StateError('Empty weekly AI review');
      if (mounted && _account.active) state = AsyncData(insights);
    } catch (_) {
      // Avoid displaying server exceptions or any credentials/user data.
      if (mounted && _account.active) {
        state = AsyncError(
          StateError('Weekly AI review unavailable'),
          StackTrace.empty,
        );
      }
    }
  }
}

final weeklyAiReviewProvider = StateNotifierProvider.autoDispose
    .family<
      WeeklyAiReviewNotifier,
      AsyncValue<List<AiInsight>?>,
      WeeklyReviewRequest
    >((ref, request) {
      final account = ref.watch(accountSessionProvider);
      final config = ref.watch(aiProviderConfigProvider).asData?.value;
      return WeeklyAiReviewNotifier(
        request: request,
        account: account,
        configured: config?.isConfigured == true,
        service: () => ref.read(aiServiceProvider),
      );
    });
