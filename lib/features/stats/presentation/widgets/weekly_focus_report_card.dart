import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/weekly_focus_report.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/daily_focus_goal_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/weekly_ai_review_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/focus_report_strings.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

class WeeklyFocusReportCard extends ConsumerStatefulWidget {
  final WeeklyFocusReport report;
  final AppLocalizations loc;

  const WeeklyFocusReportCard({
    super.key,
    required this.report,
    required this.loc,
  });

  @override
  ConsumerState<WeeklyFocusReportCard> createState() =>
      _WeeklyFocusReportCardState();
}

/// Preserve an explicitly generated result when the user scrolls the long
/// statistics list. It is still invalidated by a new snapshot/account/config.
class _WeeklyFocusReportCardState extends ConsumerState<WeeklyFocusReportCard>
    with AutomaticKeepAliveClientMixin<WeeklyFocusReportCard> {
  @override
  bool get wantKeepAlive => true;

  WeeklyFocusReport get report => widget.report;
  AppLocalizations get loc => widget.loc;

  String _date(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _range(DateTime start, DateTime end) =>
      '${_date(start)} – ${_date(end)} '
      '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';

  String _suggestion() {
    if (report.thisWeekSessions == 0) return loc.startSmallSuggestion;
    if (report.previousWeekSessions > 0 && report.minutesChange < 0) {
      return loc.compareLowerSuggestion;
    }
    // Today is still in progress, so do not mark today's lack of activity as
    // a missed day. A week with sparse activity can benefit from consistency.
    if (report.thisWeekActiveDays < report.elapsedDays - 1) {
      return loc.consistencySuggestion;
    }
    return loc.steadySuggestion;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final account = ref.watch(accountSessionProvider);
    if (!account.active || account.userId != report.ownerId) {
      return const SizedBox.shrink();
    }
    final target = ref.watch(dailyFocusGoalProvider);
    final theme = Theme.of(context);
    final config = ref.watch(aiProviderConfigProvider);
    final configured = config.asData?.value?.isConfigured == true;
    final request = (
      report: report,
      dailyTargetMinutes: target,
      language: loc.language == AppLanguage.chinese ? 'zh' : 'en',
    );
    final aiReview = configured
        ? ref.watch(weeklyAiReviewProvider(request))
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc.weeklyFocusReview,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(loc.weekComparisonScope, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            _WeekPeriod(
              label: loc.weekThroughNow,
              range: _range(report.weekStart, report.asOf),
              focusMinutes: report.thisWeekMinutes,
              sessionCount: loc.weeklySessionCount(
                report.thisWeekSessions,
                report.thisWeekActiveDays,
                report.elapsedDays,
              ),
              loc: loc,
            ),
            const SizedBox(height: 14),
            _WeekPeriod(
              label: loc.previousWeekComparable,
              range: _range(report.previousWeekStart, report.previousAsOf),
              focusMinutes: report.previousWeekMinutes,
              sessionCount: loc.weeklySessionCount(
                report.previousWeekSessions,
                report.previousWeekActiveDays,
                report.elapsedDays,
              ),
              loc: loc,
            ),
            const SizedBox(height: 10),
            Text(
              report.previousWeekSessions == 0
                  ? loc.noPreviousWeekFocus
                  : loc.weeklyMinutesChange(report.minutesChange),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const Divider(height: 28),
            Text(loc.nextWeekSuggestion, style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Text(_suggestion()),
            if (target != null) ...[
              const SizedBox(height: 6),
              Text(loc.dailyTargetSuggestion(target)),
            ],
            const Divider(height: 28),
            Text(loc.aiWeeklySuggestions, style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            if (report.thisWeekSessions == 0)
              Text(loc.aiWeeklyNoHistory)
            else if (config.isLoading)
              const LinearProgressIndicator()
            else if (!configured)
              Text(loc.aiWeeklyNotConfigured)
            else ...[
              Text(loc.aiWeeklyPrivacy, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: aiReview?.isLoading == true
                    ? null
                    : () => ref
                          .read(weeklyAiReviewProvider(request).notifier)
                          .generate(),
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Text(
                  aiReview?.isLoading == true
                      ? loc.generatingWeeklyReview
                      : loc.generateAiWeeklyReview,
                ),
              ),
              if (aiReview?.isLoading == true) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
              if (aiReview?.hasError == true) ...[
                const SizedBox(height: 8),
                Text(loc.aiWeeklyFailed),
              ],
              for (final insight
                  in aiReview?.asData?.value ?? const <AiInsight>[]) ...[
                const SizedBox(height: 14),
                Text(
                  insight.headline,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(insight.body),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _WeekPeriod extends StatelessWidget {
  final String label;
  final String range;
  final int focusMinutes;
  final String sessionCount;
  final AppLocalizations loc;

  const _WeekPeriod({
    required this.label,
    required this.range,
    required this.focusMinutes,
    required this.sessionCount,
    required this.loc,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        Text(range, style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        Text(
          '$focusMinutes ${loc.minAbbr}',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(sessionCount),
      ],
    );
  }
}
