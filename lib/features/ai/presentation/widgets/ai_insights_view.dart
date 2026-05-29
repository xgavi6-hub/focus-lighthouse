import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/features/ai/presentation/providers/ai_provider.dart';
import 'package:focus_lighthouse/shared/widgets/app_empty_widget.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';

/// Displays AI-generated behavioral insights as a list of cards.
class AiInsightsView extends ConsumerWidget {
  const AiInsightsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    final asyncInsights = ref.watch(aiInsightsProvider);
    final theme = Theme.of(context);

    return asyncInsights.when(
      loading: () => const _InsightsLoading(),
      error: (error, _) => AppErrorWidget(
        error: error,
        onRetry: () => ref.invalidate(aiInsightsProvider),
        loc: loc,
      ),
      data: (insights) {
        if (insights.isEmpty) {
          return AppEmptyWidget(
            icon: Icons.psychology_outlined,
            title: loc.noInsightsYet,
            subtitle: loc.noInsightsYetSubtitle,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.psychology, color: theme.colorScheme.primary, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    loc.behavioralInsights,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: insights.length,
                itemBuilder: (context, index) {
                  return _InsightCard(insight: insights[index], loc: loc);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InsightsLoading extends ConsumerWidget {
  const _InsightsLoading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(loc.generatingInsights),
        ],
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  final AiInsight insight;
  final AppLocalizations loc;

  const _InsightCard({required this.insight, required this.loc});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Color by category
    final categoryColor = switch (insight.category) {
      'productivity' => Colors.green,
      'timing' => Colors.blue,
      'consistency' => Colors.orange,
      'suggestion' => Colors.purple,
      _ => theme.colorScheme.primary,
    };

    // Icon by priority
    final priorityIcon = switch (insight.priority) {
      AiInsightPriority.high => Icons.priority_high,
      AiInsightPriority.medium => Icons.tips_and_updates,
      AiInsightPriority.low => Icons.lightbulb_outline,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: categoryColor.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left accent bar
            Container(
              width: 4,
              color: categoryColor.withValues(alpha: 0.6),
            ),
            // Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(priorityIcon, color: categoryColor, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                insight.headline,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Text(
                                    insight.category.toUpperCase(),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: categoryColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Data-backed indicator
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.analytics_outlined,
                                            size: 10, color: Colors.green.shade700),
                                        const SizedBox(width: 3),
                                        Text(
                                          loc.dataBacked,
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.green.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      insight.body,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.82),
                        height: 1.5,
                      ),
                    ),
                    // Priority tag at bottom for high priority
                    if (insight.priority == AiInsightPriority.high) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          loc.actOnThis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.red.shade700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
