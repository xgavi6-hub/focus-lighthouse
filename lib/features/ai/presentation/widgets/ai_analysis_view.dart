import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/features/ai/presentation/providers/ai_provider.dart';
import 'package:focus_lighthouse/shared/widgets/app_empty_widget.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';

/// Productized focus analysis view.
///
/// Shows:
/// - Productivity score with a circular gauge and burnout check
/// - Key metrics: completion rate, total time, average session
/// - Peak productivity hours with visual bars
/// - Fatigue and burnout risk indicators
/// - Actionable, coach-style suggestions
class AiAnalysisView extends ConsumerWidget {
  const AiAnalysisView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncAnalysis = ref.watch(aiAnalysisProvider);
    final theme = Theme.of(context);

    final loc = ref.watch(appLocalizationsProvider);
    return asyncAnalysis.when(
      loading: () => const _AnalysisLoading(),
      error: (error, _) => AppErrorWidget(
        error: error,
        onRetry: () => ref.invalidate(aiAnalysisProvider),
        loc: loc,
      ),
      data: (analysis) {
        if (analysis.totalFocusMinutes == 0) {
          return AppEmptyWidget(
            icon: Icons.analytics_outlined,
            title: loc.noAnalysisYet,
            subtitle: loc.noAnalysisYetSubtitle,
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Icon(Icons.analytics,
                      color: theme.colorScheme.primary, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    loc.focusAnalysisTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Score + burnout row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: _ScoreGauge(
                      score: analysis.productivityScore,
                      trend: analysis.trendDirection,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: _BurnoutCard(
                      completionRate: analysis.completionRate,
                      trend: analysis.trendDirection,
                      totalMinutes: analysis.totalFocusMinutes,
                      burnoutRisk: analysis.behaviorSignals?.burnoutRisk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Metrics cards
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.check_circle_outline,
                      label: 'Completion',
                      value:
                          '${(analysis.completionRate * 100).toStringAsFixed(0)}%',
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.timer_outlined,
                      label: 'Total Time',
                      value: '${analysis.totalFocusMinutes}m',
                      color: theme.colorScheme.tertiary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.speed,
                      label: 'Avg Session',
                      value:
                          '${analysis.averageSessionMinutes.toStringAsFixed(0)}m',
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Peak hours visualization
              _PeakHoursCard(peakHours: analysis.peakHours),
              const SizedBox(height: 12),

              // Behavior signals card
              if (analysis.behaviorSignals != null)
                _BehaviorSignalsCard(signals: analysis.behaviorSignals!),
              if (analysis.behaviorSignals != null) const SizedBox(height: 12),

              // Actionable suggestions card
              _SuggestionsCard(
                analysis: analysis,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Circular score gauge with trend indicator.
class _ScoreGauge extends StatelessWidget {
  final int score;
  final String trend;

  const _ScoreGauge({required this.score, required this.trend});

  String get _label {
    if (score >= 80) return 'Excellent';
    if (score >= 60) return 'Good';
    if (score >= 40) return 'Fair';
    return 'Needs Focus';
  }

  Color get _color {
    if (score >= 80) return Colors.green;
    if (score >= 60) return Colors.lightGreen;
    if (score >= 40) return Colors.orange;
    return Colors.red.shade300;
  }

  IconData get _trendIcon {
    switch (trend) {
      case 'improving':
        return Icons.trending_up;
      case 'declining':
        return Icons.trending_down;
      default:
        return Icons.trending_flat;
    }
  }

  Color get _trendColor {
    switch (trend) {
      case 'improving':
        return Colors.green;
      case 'declining':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        child: Column(
          children: [
            // Circular gauge
            SizedBox(
              width: 90,
              height: 90,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 90,
                    height: 90,
                    child: CircularProgressIndicator(
                      value: score / 100,
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                      backgroundColor: _color.withValues(alpha: 0.1),
                      valueColor: AlwaysStoppedAnimation(_color),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$score',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: _color,
                        ),
                      ),
                      Text(
                        _label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: _color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Trend indicator
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_trendIcon, size: 16, color: _trendColor),
                const SizedBox(width: 4),
                Text(
                  trend == 'improving'
                      ? 'On the rise'
                      : trend == 'declining'
                          ? 'Needs attention'
                          : 'Holding steady',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: _trendColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Burnout risk card based on completion rate and trend.
class _BurnoutCard extends StatelessWidget {
  final double completionRate;
  final String trend;
  final int totalMinutes;
  final double? burnoutRisk;

  const _BurnoutCard({
    required this.completionRate,
    required this.trend,
    required this.totalMinutes,
    this.burnoutRisk,
  });

  String get _riskLabel {
    // Use the computed burnout risk from behavior signals if available
    if (burnoutRisk != null) {
      if (burnoutRisk! >= 0.7) return 'High';
      if (burnoutRisk! >= 0.4) return 'Moderate';
      if (burnoutRisk! >= 0.2) return 'Watch';
      return 'Low';
    }
    // Fallback to heuristic
    if (totalMinutes > 600 && completionRate < 0.5) return 'High';
    if (totalMinutes > 400 && completionRate < 0.6) return 'Moderate';
    if (trend == 'declining') return 'Watch';
    return 'Low';
  }

  Color get _riskColor {
    switch (_riskLabel) {
      case 'High':
        return Colors.red;
      case 'Moderate':
        return Colors.orange;
      case 'Watch':
        return Colors.amber;
      default:
        return Colors.green;
    }
  }

  IconData get _riskIcon {
    switch (_riskLabel) {
      case 'High':
        return Icons.warning_rounded;
      case 'Moderate':
        return Icons.info_outline;
      case 'Watch':
        return Icons.remove_red_eye_outlined;
      default:
        return Icons.shield_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Burnout Risk',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Icon(_riskIcon, size: 36, color: _riskColor),
            ),
            const SizedBox(height: 8),
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: _riskColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _riskLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: _riskColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _riskAdvice(),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _riskAdvice() {
    switch (_riskLabel) {
      case 'High':
        return 'You\'re pushing hard. Consider shorter sessions and more breaks.';
      case 'Moderate':
        return 'Pace yourself. Quality over quantity.';
      default:
        return 'You\'re in a sustainable rhythm. Keep it up.';
    }
  }
}

/// A compact metric tile with icon, value, and label.
class _MetricTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Peak hours visualization with simple bars.
class _PeakHoursCard extends StatelessWidget {
  final List<int> peakHours;

  const _PeakHoursCard({required this.peakHours});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.wb_sunny_outlined,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Text(
                  'Peak Productivity Hours',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (peakHours.isEmpty)
              Text(
                'Complete more sessions at different times to discover your peak hours.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: peakHours.map((hour) {
                  final isMorning = hour >= 5 && hour < 12;
                  final isAfternoon = hour >= 12 && hour < 17;
                  final label = hour == 0
                      ? '12 AM'
                      : hour < 12
                          ? '$hour AM'
                          : hour == 12
                              ? '12 PM'
                              : '${hour - 12} PM';
                  final icon = isMorning
                      ? Icons.wb_sunny
                      : isAfternoon
                          ? Icons.wb_cloudy
                          : Icons.nights_stay;

                  return Column(
                    children: [
                      Icon(icon,
                          size: 22,
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.7)),
                      const SizedBox(height: 4),
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            if (peakHours.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Schedule your most important tasks during these windows.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Actionable suggestions based on the analysis.
class _SuggestionsCard extends StatelessWidget {
  final AiAnalysisResult analysis;

  const _SuggestionsCard({required this.analysis});

  List<_Suggestion> _buildSuggestions(BuildContext context) {
    final suggestions = <_Suggestion>[];

    // Session duration suggestion
    if (analysis.averageSessionMinutes < 20 && analysis.totalFocusMinutes > 0) {
      suggestions.add(_Suggestion(
        icon: Icons.timer,
        title: 'Try ${analysis.recommendedDurationMinutes}-minute sessions',
        body:
            'Your average session is ${analysis.averageSessionMinutes.toStringAsFixed(0)} min. '
            'Slightly longer sessions could deepen your focus without causing fatigue.',
        color: Colors.blue,
      ));
    }

    // Completion rate suggestion
    if (analysis.completionRate < 0.6 && analysis.totalFocusMinutes > 0) {
      suggestions.add(_Suggestion(
        icon: Icons.task_alt,
        title: 'Focus on finishing, not duration',
        body:
            'Your completion rate is ${(analysis.completionRate * 100).toStringAsFixed(0)}%. '
            'Try shorter, fully-completed sessions — they build momentum better than long abandoned ones.',
        color: Colors.orange,
      ));
    }

    // Peak hours suggestion
    if (analysis.peakHours.isNotEmpty) {
      final peakHour = analysis.peakHours.first;
      final label = peakHour == 0
          ? '12 AM'
          : peakHour < 12
              ? '$peakHour AM'
              : peakHour == 12
                  ? '12 PM'
                  : '${peakHour - 12} PM';
      suggestions.add(_Suggestion(
        icon: Icons.schedule,
        title: 'Guard your $label slot',
        body:
            'This is your most productive hour. Block it off for deep work and protect it from meetings.',
        color: Colors.green,
      ));
    }

    // Trend suggestion
    if (analysis.trendDirection == 'declining') {
      suggestions.add(_Suggestion(
        icon: Icons.self_improvement,
        title: 'Take a reset day',
        body:
            'Your focus trend is declining. Consider a lighter day with shorter sessions to reset your rhythm.',
        color: Colors.purple,
      ));
    }

    // Fallback
    if (analysis.totalFocusMinutes > 0) {
      suggestions.add(_Suggestion(
        icon: Icons.auto_awesome,
        title: 'Use AI Planning',
        body:
            'Let Lighthouse AI plan your next session. It factors in your energy patterns to sequence tasks optimally.',
        color: themeColor(context),
      ));
    }

    return suggestions;
  }

  Color themeColor(BuildContext context) {
    return Theme.of(context).colorScheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggestions = _buildSuggestions(context);

    if (suggestions.isEmpty) return const SizedBox.shrink();

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lightbulb_outline,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Text(
                  'Personalized Suggestions',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...suggestions.map((s) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _SuggestionTile(suggestion: s),
                )),
          ],
        ),
      ),
    );
  }
}

class _Suggestion {
  final IconData icon;
  final String title;
  final String body;
  final Color color;

  const _Suggestion({
    required this.icon,
    required this.title,
    required this.body,
    required this.color,
  });
}

class _SuggestionTile extends StatelessWidget {
  final _Suggestion suggestion;

  const _SuggestionTile({required this.suggestion});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: suggestion.color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(suggestion.icon, size: 18, color: suggestion.color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                suggestion.title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                suggestion.body,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Behavior signals card showing detected patterns.
///
/// Displays procrastination, endurance, overload, and detected
/// patterns — all grounded in the session data.
class _BehaviorSignalsCard extends StatelessWidget {
  final BehaviorSignals signals;

  const _BehaviorSignalsCard({required this.signals});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.insights,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Text(
                  'Behavior Patterns',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Signal chips row
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                if (signals.peakProductivityWindow != null)
                  _SignalChip(
                    icon: Icons.wb_sunny_outlined,
                    label: 'Peak: ${_capitalize(signals.peakProductivityWindow!)}',
                    color: Colors.orange,
                  ),
                _SignalChip(
                  icon: _procrastinationIcon(signals.procrastinationScore),
                  label: _procrastinationLabel(signals.procrastinationScore),
                  color: _procrastinationColor(signals.procrastinationScore),
                ),
                _SignalChip(
                  icon: Icons.timer_outlined,
                  label:
                      'Endurance: ${signals.focusEnduranceMinutes.toStringAsFixed(0)} min',
                  color: theme.colorScheme.primary,
                ),
                if (signals.interruptionCount > 0)
                  _SignalChip(
                    icon: Icons.warning_amber_rounded,
                    label: '${signals.interruptionCount} interruptions',
                    color: signals.interruptionCount > 3
                        ? Colors.red
                        : Colors.orange,
                  ),
                _SignalChip(
                  icon: Icons.inbox_outlined,
                  label: 'Load: ${signals.taskOverloadSeverity}',
                  color: signals.taskOverloadSeverity == 'high'
                      ? Colors.red
                      : signals.taskOverloadSeverity == 'medium'
                          ? Colors.orange
                          : Colors.green,
                ),
              ],
            ),

            // Detected patterns as natural language observations
            if (signals.detectedPatterns.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 10),
              ...signals.detectedPatterns.map((pattern) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 3),
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            pattern,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.7),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  IconData _procrastinationIcon(double score) {
    if (score > 0.5) return Icons.hourglass_bottom;
    if (score > 0.3) return Icons.schedule;
    return Icons.check_circle_outline;
  }

  String _procrastinationLabel(double score) {
    if (score > 0.5) return 'High avoidance';
    if (score > 0.3) return 'Some avoidance';
    return 'Low avoidance';
  }

  Color _procrastinationColor(double score) {
    if (score > 0.5) return Colors.red;
    if (score > 0.3) return Colors.orange;
    return Colors.green;
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _SignalChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SignalChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisLoading extends ConsumerWidget {
  const _AnalysisLoading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(loc.analyzingPatterns),
        ],
      ),
    );
  }
}
