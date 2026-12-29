import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';

/// Productized display of an AI-generated focus plan.
///
/// Shows:
/// - A coach-style summary card with strategy tag and recommendation
/// - A timeline of focus blocks with priority tags and risk warnings
/// - Break blocks styled distinctly with a coffee icon
/// - Duration totals with visual weight
class AiPlanningResult extends ConsumerWidget {
  final AiPlanningOutput plan;

  const AiPlanningResult({super.key, required this.plan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final blocks = plan.blocks;

    if (blocks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            loc.noPlanGenerated,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        // Coach-style summary card
        _CoachSummaryCard(plan: plan, loc: loc),
        const SizedBox(height: 12),

        // Section header
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: [
              Icon(Icons.timeline, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                loc.yourFocusTimeline,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${plan.totalMinutes} ${loc.minTotal}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Timeline blocks
        ...List.generate(blocks.length, (i) {
          final isBreak = blocks[i].type == 'break';
          final isLast = i == blocks.length - 1;
          return _TimelineBlockTile(
            block: blocks[i],
            index: i,
            isBreak: isBreak,
            isLast: isLast,
            totalBlocks: blocks.length,
            loc: loc,
          );
        }),

        const SizedBox(height: 8),
      ],
    );
  }
}

/// Coach-style summary card that appears at the top of the plan.
///
/// Uses warm, coaching language and shows strategy + confidence.
class _CoachSummaryCard extends StatelessWidget {
  final AiPlanningOutput plan;
  final AppLocalizations loc;

  const _CoachSummaryCard({required this.plan, required this.loc});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Determine strategy color and icon
    final isEnergyAware = plan.strategy.any((s) => s.contains('energy'));
    final strategyColor = isEnergyAware ? Colors.orange : theme.colorScheme.primary;
    final strategyIcon = isEnergyAware ? Icons.bolt : Icons.sort;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Strategy + confidence chips row
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Chip(
                  icon: strategyIcon,
                  label: plan.strategy.join(', '),
                  backgroundColor: strategyColor.withValues(alpha: 0.12),
                  foregroundColor: strategyColor,
                ),
                if (plan.confidence > 0)
                  _Chip(
                    icon: _confidenceIcon(plan.confidence),
                    label: '${(plan.confidence * 100).toStringAsFixed(0)}% ${loc.confidence}',
                    backgroundColor: _confidenceColor(plan.confidence).withValues(alpha: 0.12),
                    foregroundColor: _confidenceColor(plan.confidence),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Coach-style recommendation
            Text(
              plan.taskSummary,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.5,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
              ),
            ),

            const SizedBox(height: 12),

            // Risk warning if applicable
            if (plan.totalMinutes > 150)
              _RiskWarning(
                message: loc.longSessionWarning,
              ),
            if (plan.blocks.where((b) => b.taskId != null).length > 5)
              _RiskWarning(
                message: loc.manyTasksWarning,
              ),
          ],
        ),
      ),
    );
  }

  IconData _confidenceIcon(double confidence) {
    if (confidence >= 0.85) return Icons.verified;
    if (confidence >= 0.7) return Icons.check_circle_outline;
    return Icons.info_outline;
  }

  Color _confidenceColor(double confidence) {
    if (confidence >= 0.85) return Colors.green;
    if (confidence >= 0.7) return Colors.orange;
    return Colors.grey;
  }
}

/// A timeline block tile with a connector line, priority tag, and risk badge.
class _TimelineBlockTile extends StatelessWidget {
  final PlannedBlock block;
  final int index;
  final bool isBreak;
  final bool isLast;
  final int totalBlocks;
  final AppLocalizations loc;

  const _TimelineBlockTile({
    required this.block,
    required this.index,
    required this.isBreak,
    required this.isLast,
    required this.totalBlocks,
    required this.loc,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isFirst = index == 0;

    // Determine risk level (simplified heuristic)
    final isRisky = block.durationMinutes <= 10 &&
        block.taskId != null &&
        !isBreak;
    final isLong = block.durationMinutes >= 60 && !isBreak;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline connector
          SizedBox(
            width: 40,
            child: Column(
              children: [
                // Connector line from top (skip for first)
                if (!isFirst)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: isBreak
                          ? theme.colorScheme.outlineVariant.withValues(alpha: 0.3)
                          : theme.colorScheme.primary.withValues(alpha: 0.3),
                    ),
                  ),
                // Dot
                Container(
                  width: isFirst ? 14 : 12,
                  height: isFirst ? 14 : 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isBreak
                        ? theme.colorScheme.tertiary.withValues(alpha: 0.5)
                        : isFirst
                            ? theme.colorScheme.primary
                            : theme.colorScheme.primary.withValues(alpha: 0.6),
                    border: isFirst && !isBreak
                        ? Border.all(
                            color: theme.colorScheme.primary.withValues(alpha: 0.3),
                            width: 3,
                          )
                        : null,
                  ),
                ),
                // Connector line to bottom (skip for last)
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: isBreak
                          ? theme.colorScheme.outlineVariant.withValues(alpha: 0.3)
                          : theme.colorScheme.primary.withValues(alpha: 0.3),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Block card
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
              child: Card(
                elevation: 0,
                color: isBreak
                    ? theme.colorScheme.tertiaryContainer.withValues(alpha: 0.25)
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: isRisky
                      ? BorderSide(color: Colors.orange.withValues(alpha: 0.5))
                      : BorderSide.none,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top row: label + duration badge
                      Row(
                        children: [
                          Icon(
                            isBreak ? Icons.coffee : Icons.check_circle_outline,
                            size: 18,
                            color: isBreak
                                ? theme.colorScheme.tertiary
                                : isFirst
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              block.label,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _DurationBadge(
                            minutes: block.durationMinutes,
                            isBreak: isBreak,
                            isLong: isLong,
                            loc: loc,
                          ),
                          if (isRisky) ...[
                            const SizedBox(width: 4),
                            _RiskBadge(),
                          ],
                        ],
                      ),

                      if (!isBreak && block.breakMinutes > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${loc.breakLabel}: ${block.breakMinutes} ${loc.minAbbr}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.tertiary,
                          ),
                        ),
                      ],

                      // Rationale
                      if (block.rationale.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          isBreak
                              ? block.rationale
                              : _coachify(block.rationale),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                            height: 1.4,
                          ),
                        ),
                      ],

                      // High-priority tag for first 2 non-break blocks
                      if (!isBreak && isFirst && !isRisky) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _PriorityTag(label: loc.startHere, color: Colors.green),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Make the rationale sound more like a coach and less mechanical.
  String _coachify(String rationale) {
    if (rationale.startsWith('high priority') ||
        rationale.startsWith('High priority')) {
      return loc.highPriorityCoach;
    }
    if (rationale.startsWith('medium priority') ||
        rationale.startsWith('Medium priority')) {
      return loc.mediumPriorityCoach;
    }
    if (rationale.startsWith('low priority') ||
        rationale.startsWith('Low priority')) {
      return loc.lowPriorityCoach;
    }
    return rationale;
  }
}

class _DurationBadge extends StatelessWidget {
  final int minutes;
  final bool isBreak;
  final bool isLong;
  final AppLocalizations loc;

  const _DurationBadge({
    required this.minutes,
    required this.isBreak,
    required this.isLong,
    required this.loc,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isBreak
        ? theme.colorScheme.tertiary
        : isLong
            ? Colors.orange
            : theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$minutes ${loc.minAbbr}',
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RiskBadge extends StatelessWidget {
  const _RiskBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.orange),
    );
  }
}

class _PriorityTag extends StatelessWidget {
  final String label;
  final Color color;

  const _PriorityTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _RiskWarning extends StatelessWidget {
  final String message;

  const _RiskWarning({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.tips_and_updates, size: 14, color: Colors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.orange.shade800,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _Chip({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}
