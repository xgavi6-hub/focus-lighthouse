import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/stats_entity.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/stats_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/daily_focus_heatmap.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/daily_focus_goal_card.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/focus_trend_chart.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/weekly_summary.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/focus_interruption_card.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/weekly_focus_report_card.dart';
import 'package:focus_lighthouse/shared/widgets/app_background.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';
import 'package:focus_lighthouse/shared/widgets/app_loading_widget.dart';

class StatsPage extends ConsumerWidget {
  final VoidCallback? onNavigateToSettings;

  const StatsPage({super.key, this.onNavigateToSettings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    final asyncStats = ref.watch(statsProvider);

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(loc.appName),
          centerTitle: true,
          actions: [
            if (!Platform.isAndroid)
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: loc.refresh,
                onPressed: () => ref.read(statsProvider.notifier).refresh(),
              ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: loc.settings,
              onPressed: onNavigateToSettings,
            ),
          ],
        ),
        body: asyncStats.when(
          loading: () => const AppLoadingWidget(),
          error: (error, _) => AppErrorWidget(
            error: error,
            onRetry: () => ref.invalidate(statsProvider),
            loc: loc,
          ),
          data: (stats) {
            return RefreshIndicator(
              onRefresh: () => ref.read(statsProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (stats.weeklyReport case final report?) ...[
                    DailyFocusGoalCard(report: report, loc: loc),
                    const SizedBox(height: 24),
                  ],
                  _TimeOverviewSection(
                    stats: stats,
                    todayLabel: loc.today,
                    thisWeekLabel: loc.thisWeek,
                    thisMonthLabel: loc.thisMonth,
                  ),
                  const SizedBox(height: 24),
                  FocusTrendChart(stats: stats, loc: loc),
                  const SizedBox(height: 24),
                  WeeklySummary(
                    completedSessions: stats.totalCompletedSessions,
                    averageFocusSeconds: stats.averageFocusSeconds,
                    streakDays: stats.streakDays,
                    loc: loc,
                  ),
                  const SizedBox(height: 24),
                  if (stats.weeklyReport case final report?) ...[
                    WeeklyFocusReportCard(report: report, loc: loc),
                    const SizedBox(height: 24),
                  ],
                  DailyFocusHeatmap(
                    hourlyDistribution: stats.hourlyDistribution,
                    loc: loc,
                  ),
                  const SizedBox(height: 24),
                  const FocusInterruptionCard(),
                  const SizedBox(height: 32),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TimeOverviewSection extends StatelessWidget {
  final StatsEntity stats;
  final String todayLabel;
  final String thisWeekLabel;
  final String thisMonthLabel;

  const _TimeOverviewSection({
    required this.stats,
    required this.todayLabel,
    required this.thisWeekLabel,
    required this.thisMonthLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _TimeCard(
            label: todayLabel,
            value: stats.todayFormatted,
            icon: Icons.today,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _TimeCard(
            label: thisWeekLabel,
            value: stats.weekFormatted,
            icon: Icons.calendar_view_week,
            color: Theme.of(context).colorScheme.tertiary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _TimeCard(
            label: thisMonthLabel,
            value: stats.monthFormatted,
            icon: Icons.calendar_month,
            color: Theme.of(context).colorScheme.secondary,
          ),
        ),
      ],
    );
  }
}

class _TimeCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _TimeCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
