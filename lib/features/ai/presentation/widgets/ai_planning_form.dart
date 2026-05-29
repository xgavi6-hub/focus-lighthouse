import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/ai/presentation/providers/ai_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_breathing_lighthouse.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_planning_result.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_thinking_indicator.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_typewriter_text.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// The planning form triggers AI task planning via streaming.
///
/// The flow:
/// - Idle: TextField for user input + breathing lighthouse + generate button
/// - Thinking: thinking dots indicator
/// - Streaming: typewriter text (raw, no markdown)
/// - Completed: productized result cards
/// - Error: error card with retry
class AiPlanningForm extends ConsumerStatefulWidget {
  const AiPlanningForm({super.key});

  @override
  ConsumerState<AiPlanningForm> createState() => _AiPlanningFormState();
}

class _AiPlanningFormState extends ConsumerState<AiPlanningForm> {
  final _inputController = TextEditingController();

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  /// Show the user's original input text in a collapsible banner above results.
  Widget _buildUserInputBanner(ThemeData theme) {
    final userInput =
        ref.watch(aiPlanStreamProvider.select((s) => s.userInput));
    if (userInput == null || userInput.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.2),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.chat_bubble_outline,
                  size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  userInput,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Import the AI plan's task blocks into the home-screen task list.
  /// Creates a group for all imported tasks.
  Future<void> _importPlanToTasks() async {
    final currentState = ref.read(aiPlanStreamProvider);
    final plan = currentState.result;
    if (plan == null || plan.blocks.isEmpty) return;

    final taskNotifier = ref.read(taskProvider.notifier);
    final breakLabels = {'Recovery Break', 'Short Break', 'Stretch & Hydrate'};

    final existing =
        ref.read(taskProvider).valueOrNull ?? [];
    final existingTitles = existing.map((t) => t.title).toSet();

    // ignore: avoid_print
    print('[IMPORT TRACE] AI plan order: ${plan.blocks.where((b) => !breakLabels.contains(b.label)).map((b) => b.label).join(" → ")}');

    int imported = 0;
    final importTitles = <String>[];
    for (final block in plan.blocks) {
      if (breakLabels.contains(block.label)) continue;
      if (existingTitles.contains(block.label)) continue;

      importTitles.add(block.label);
      await taskNotifier.addTask(
        title: block.label,
        description: block.rationale,
        estimatedDurationMinutes: block.durationMinutes,
        priority: TaskPriority.medium,
      );
      imported++;
      // ignore: avoid_print
      print('[IMPORT TRACE] addTask #$imported: "${block.label}"');
    }

    if (!mounted) return;

    if (imported > 0) {
      await Future.delayed(const Duration(milliseconds: 200));
      final allTasks = ref.read(taskProvider).valueOrNull ?? [];
      // ignore: avoid_print
      print('[IMPORT TRACE] provider task order: ${allTasks.map((t) => t.title).join(" → ")}');
      final importedTasks = allTasks
          .where((t) => importTitles.contains(t.title))
          .toList();
      // ignore: avoid_print
      print('[IMPORT TRACE] filtered imported: ${importedTasks.map((t) => t.title).join(" → ")}');

      if (importedTasks.isNotEmpty) {
        final groupName = 'AI Plan ${DateTime.now().toString().substring(0, 16)}';
        ref.read(taskGroupProvider.notifier).assignTaskList(
          importedTasks.map((t) => t.id).toList(),
          groupName,
          userId: ref.read(currentUserIdProvider),
        );
      }

      if (mounted) {
        final loc = ref.read(appLocalizationsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.tasksImported(imported)),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 1),
          ),
        );
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted) Navigator.of(context).pop();
      }
    } else {
      final loc = ref.read(appLocalizationsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loc.allTasksAlreadyInList),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onStartOver() {
    _inputController.clear();
    ref.read(aiPlanStreamProvider.notifier).cancel();
    // Force a complete state reset by invalidating the provider.
    // This ensures old userInput is discarded and watchers start fresh.
    ref.invalidate(aiPlanStreamProvider);
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    // Selective watches — only the fields each section needs
    final status =
        ref.watch(aiPlanStreamProvider.select((s) => s.status));
    final accumulatedText =
        ref.watch(aiPlanStreamProvider.select((s) => s.accumulatedText));
    final result =
        ref.watch(aiPlanStreamProvider.select((s) => s.result));
    final errorMessage =
        ref.watch(aiPlanStreamProvider.select((s) => s.errorMessage));

    // Clear the input field when the plan finishes successfully.
    ref.listen(
      aiPlanStreamProvider.select((s) => s.status),
      (_, next) {
        if (next == AiStreamStatus.completed) {
          _inputController.clear();
        }
      },
    );

    final theme = Theme.of(context);
    final notifier = ref.read(aiPlanStreamProvider.notifier);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        // Header — always visible
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Icon(Icons.auto_awesome, color: theme.colorScheme.primary, size: 24),
              const SizedBox(width: 8),
              Text(
                loc.aiPlanning,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        // ── Idle state: input field + lighthouse + generate button ──
        if (status == AiStreamStatus.idle) ...[
          const SizedBox(height: 4),
          Center(
            child: AiBreathingLighthouse(
              size: 80,
              color: theme.colorScheme.primary,
              active: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              loc.planPrompt,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _inputController,
              maxLines: 5,
              minLines: 3,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                final text = _inputController.text.trim();
                if (text.isNotEmpty) notifier.generate(userInput: text);
              },
              decoration: InputDecoration(
                hintText: loc.planHint,
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
              style: theme.textTheme.bodyMedium,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FilledButton.icon(
              onPressed: () {
                final text = _inputController.text.trim();
                if (text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(loc.pleaseDescribeTask),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                  return;
                }
                notifier.generate(userInput: text);
              },
              icon: const Icon(Icons.auto_awesome, size: 20),
              label: Text(loc.generatePlan),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ),
        ],

        // ── Thinking state: dots animation ──
        if (status == AiStreamStatus.thinking) ...[
          const SizedBox(height: 40),
          AiThinkingIndicator(
            dotSize: 9,
            color: const Color(0xFFFFB74D),
            label: loc.thinkingThroughPlan,
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: OutlinedButton(
              onPressed: () => notifier.cancel(),
              child: Text(loc.cancel),
            ),
          ),
        ],

        // ── Streaming state: typewriter text ──
        if (status == AiStreamStatus.streaming) ...[
          const SizedBox(height: 4),
          Center(
            child: AiBreathingLighthouse(
              size: 80,
              color: theme.colorScheme.primary,
              active: true,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              loc.buildingPlan,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AiTypewriterText(
                accumulatedText: accumulatedText,
                isStreaming: true,
                charsPerTick: 3,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: OutlinedButton(
              onPressed: () => notifier.cancel(),
              child: Text(loc.cancel),
            ),
          ),
        ],

        // ── Completed state: productized result cards ──
        if (status == AiStreamStatus.completed && result != null) ...[
          _buildUserInputBanner(theme),
          const SizedBox(height: 8),
          Expanded(
            child: AiPlanningResult(plan: result),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _onStartOver,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(loc.startOver),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _importPlanToTasks,
                    icon: const Icon(Icons.playlist_add_check, size: 16),
                    label: Text(loc.importToTasks),
                  ),
                ),
              ],
            ),
          ),
          // Refine input section
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              loc.refinePlan,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _inputController,
              maxLines: 2,
              minLines: 1,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                final text = _inputController.text.trim();
                if (text.isNotEmpty) {
                  _inputController.clear();
                  notifier.generate(userInput: text);
                }
              },
              decoration: InputDecoration(
                hintText: loc.refinePlanHint,
                hintStyle: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                isDense: true,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send, size: 18),
                  color: theme.colorScheme.primary,
                  onPressed: () {
                    if (_inputController.text.trim().isNotEmpty) {
                      final refInput = _inputController.text.trim();
                      _inputController.clear();
                      notifier.generate(userInput: refInput);
                    }
                  },
                ),
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],

        // ── Completed but empty result ──
        if (status == AiStreamStatus.completed && result == null)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                Icon(
                  Icons.lightbulb_outline,
                  size: 48,
                  color: theme.colorScheme.primary.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 12),
                Text(
                  loc.couldNotParsePlan,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => notifier.generate(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(loc.regenerate),
                ),
              ],
            ),
          ),

        // ── Error state ──
        if (status == AiStreamStatus.error) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.error_outline, color: theme.colorScheme.error, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            errorMessage ?? 'An error occurred.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => notifier.cancel(),
                          child: Text(loc.dismiss),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: () => notifier.generate(),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: Text(loc.retry),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Still show the breathing lighthouse for comfort
          Center(
            child: AiBreathingLighthouse(
              size: 80,
              color: theme.colorScheme.error.withValues(alpha: 0.5),
              active: true,
            ),
          ),
        ],
      ],
      ),
    );
  }
}
