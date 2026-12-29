import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/weekly_focus_report.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/daily_focus_goal_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/focus_report_strings.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

class DailyFocusGoalCard extends ConsumerWidget {
  final WeeklyFocusReport report;
  final AppLocalizations loc;

  const DailyFocusGoalCard({
    super.key,
    required this.report,
    required this.loc,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountSessionProvider);
    if (!account.active || account.userId != report.ownerId) {
      return const SizedBox.shrink();
    }
    final target = ref.watch(dailyFocusGoalProvider);
    final current = report.todayMinutes;
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    loc.dailyFocusGoal,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _edit(context, ref, target),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(
                    target == null ? loc.setDailyFocusGoal : loc.edit,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (target == null) ...[
              Text(loc.noDailyFocusGoal),
              const SizedBox(height: 6),
              Text('${loc.today}: $current ${loc.minAbbr}'),
            ] else ...[
              Text(
                '$current / $target ${loc.minAbbr}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: (current / target).clamp(0.0, 1.0).toDouble(),
                semanticsLabel: loc.dailyFocusGoal,
                semanticsValue: '$current / $target ${loc.minAbbr}',
              ),
              const SizedBox(height: 8),
              Text(
                current >= target
                    ? loc.dailyFocusGoalReached
                    : loc.dailyFocusRemaining(target - current),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: current >= target ? theme.colorScheme.primary : null,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(loc.dailyFocusGoalScope, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, int? target) async {
    // Keep the original account/notifier across the dialog. In particular,
    // a sign-out and a new sign-in must never write to the new account.
    final account = ref.read(accountSessionProvider);
    final notifier = ref.read(dailyFocusGoalProvider.notifier);
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _GoalDialog(loc: loc, target: target, owner: account),
    );
    if (result == null || !context.mounted || !account.active) return;
    try {
      await notifier.setTarget(result == 0 ? null : result);
    } catch (_) {
      if (context.mounted && account.active) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(loc.goalSaveFailed)));
      }
    }
  }
}

class _GoalDialog extends ConsumerStatefulWidget {
  final AppLocalizations loc;
  final int? target;

  final AccountSession owner;

  const _GoalDialog({required this.loc, this.target, required this.owner});

  @override
  ConsumerState<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends ConsumerState<_GoalDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.target?.toString() ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_formKey.currentState?.validate() != true) return;
    Navigator.of(context).pop(int.parse(_controller.text.trim(), radix: 10));
  }

  @override
  Widget build(BuildContext context) {
    // The sheet belongs to its opening sign-in, not whoever is signed in
    // next. Hide the previous account’s value immediately, even when this
    // dialog route remains mounted after the page underneath is replaced.
    if (!identical(ref.watch(accountSessionProvider), widget.owner) ||
        !widget.owner.active) {
      final route = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && route != null && route.isActive) {
          route.navigator?.removeRoute(route);
        }
      });
      return const SizedBox.shrink();
    }
    final loc = widget.loc;
    return AlertDialog(
      title: Text(loc.dailyFocusGoal),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(labelText: loc.dailyFocusGoalHint),
          validator: (value) =>
              DailyFocusGoalNotifier.validMinutes(
                int.tryParse(value?.trim() ?? '', radix: 10),
              )
              ? null
              : loc.dailyFocusGoalHint,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        if (widget.target != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(0),
            child: Text(loc.disableDailyFocusGoal),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(loc.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(loc.save)),
      ],
    );
  }
}
