import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/core/services/ai/ai_streaming_response.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/features/ai/data/datasource/ai_data_access.dart';
import 'package:focus_lighthouse/features/ai/data/repository_impl/ai_repository_impl.dart';
import 'package:focus_lighthouse/features/ai/domain/entities/ai_plan_state.dart';
import 'package:focus_lighthouse/features/ai/domain/repository/ai_repository.dart';
import 'package:focus_lighthouse/features/ai/domain/usecases/analyze_focus_usecase.dart';
import 'package:focus_lighthouse/features/ai/domain/usecases/generate_insights_usecase.dart';
import 'package:focus_lighthouse/features/ai/domain/usecases/plan_tasks_usecase.dart';
import 'package:focus_lighthouse/features/settings/presentation/providers/settings_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

// ── Data layer providers ──

final aiDataAccessProvider = Provider<AiDataAccess>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  return AiDataAccess(isarService);
});

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  final aiService = ref.watch(aiServiceProvider);
  final dataAccess = ref.watch(aiDataAccessProvider);
  return AiRepositoryImpl(aiService: aiService, dataAccess: dataAccess);
});

// ── Use case providers ──

final planTasksUseCaseProvider = Provider<PlanTasksUseCase>((ref) {
  final repository = ref.watch(aiRepositoryProvider);
  return PlanTasksUseCase(repository);
});

final analyzeFocusUseCaseProvider = Provider<AnalyzeFocusUseCase>((ref) {
  final repository = ref.watch(aiRepositoryProvider);
  return AnalyzeFocusUseCase(repository);
});

final generateInsightsUseCaseProvider = Provider<GenerateInsightsUseCase>((ref) {
  final repository = ref.watch(aiRepositoryProvider);
  return GenerateInsightsUseCase(repository);
});

// ── State providers (non-streaming, kept for Analyze/Insights tabs) ──

/// Planning state — drives the Plan tab UI.
final aiPlanStateProvider =
    StateNotifierProvider<AiPlanNotifier, AiPlanState>((ref) {
  return AiPlanNotifier(ref);
});

class AiPlanNotifier extends StateNotifier<AiPlanState> {
  final Ref _ref;

  AiPlanNotifier(this._ref) : super(AiPlanState.initial());

  Future<void> generatePlan() async {
    if (state.status == AiPlanStatus.loading) return;

    state = state.copyWith(status: AiPlanStatus.loading, clearError: true);

    try {
      final userId = _ref.read(currentUserIdProvider);
      final useCase = _ref.read(planTasksUseCaseProvider);
      final settings =
          _ref.read(settingsProvider).valueOrNull;
      final preferredDuration = settings?.focusPresetMinutes ?? 25;

      final now = DateTime.now();
      final currentHour = now.hour;
      final plans = await useCase(
        userId: userId,
        currentHour: currentHour,
        targetMinutes: null, // no user input on this path
        preferredDurationMinutes: preferredDuration,
      );

      if (!mounted) return;
      state = state.copyWith(
        status: AiPlanStatus.loaded,
        currentPlan: plans.isNotEmpty ? plans.first : null,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: AiPlanStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  void reset() {
    state = AiPlanState.initial();
  }
}

/// Analysis result — drives the Analyze tab UI.
final aiAnalysisProvider =
    FutureProvider.autoDispose<AiAnalysisResult>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final useCase = ref.read(analyzeFocusUseCaseProvider);
  final now = DateTime.now();
  final appLang = ref.read(appLocalizationsProvider);
  final lang = appLang.language == AppLanguage.chinese ? 'zh' : 'en';
  return useCase(
    userId: userId,
    rangeStart: now.subtract(const Duration(days: 14)),
    rangeEnd: now,
    language: lang,
  );
});

/// Insights list — drives the Insights tab UI.
final aiInsightsProvider =
    FutureProvider.autoDispose<List<AiInsight>>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final useCase = ref.read(generateInsightsUseCaseProvider);
  final now = DateTime.now();
  final appLang = ref.read(appLocalizationsProvider);
  final lang = appLang.language == AppLanguage.chinese ? 'zh' : 'en';
  return useCase(
    userId: userId,
    rangeStart: now.subtract(const Duration(days: 14)),
    rangeEnd: now,
    language: lang,
  );
});

// ═══════════════════════════════════════════════════════════════
// Streaming plan state
// ═══════════════════════════════════════════════════════════════

/// The lifecycle of a streaming AI plan request.
enum AiStreamStatus { idle, thinking, streaming, completed, error }

/// State for the streaming AI plan flow.
///
/// Tracks accumulated text, parsed result, and error state.
/// The UI subscribes selectively via `select` to avoid full rebuilds.
class AiPlanStreamState {
  final AiStreamStatus status;
  final String accumulatedText;
  final AiPlanningOutput? result;
  final String? errorMessage;
  final int retryCount;
  final String? userInput;
  final String? currentPlanRaw;
  final PlanMode mode;

  const AiPlanStreamState({
    this.status = AiStreamStatus.idle,
    this.accumulatedText = '',
    this.result,
    this.errorMessage,
    this.retryCount = 0,
    this.userInput,
    this.currentPlanRaw,
    this.mode = PlanMode.generate,
  });

  AiPlanStreamState copyWith({
    AiStreamStatus? status,
    String? accumulatedText,
    AiPlanningOutput? result,
    String? errorMessage,
    int? retryCount,
    String? userInput,
    String? currentPlanRaw,
    PlanMode? mode,
    bool clearResult = false,
    bool clearError = false,
    bool clearUserInput = false,
  }) {
    return AiPlanStreamState(
      status: status ?? this.status,
      accumulatedText: accumulatedText ?? this.accumulatedText,
      result: clearResult ? null : (result ?? this.result),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      retryCount: retryCount ?? this.retryCount,
      userInput: clearUserInput ? null : (userInput ?? this.userInput),
      currentPlanRaw: currentPlanRaw ?? this.currentPlanRaw,
      mode: mode ?? this.mode,
    );
  }

  static const initial = AiPlanStreamState();
}

/// Provider for the streaming plan state.
///
/// Use [select] for minimal rebuilds:
/// ```dart
/// final status = ref.watch(aiPlanStreamProvider.select((s) => s.status));
/// final text = ref.watch(aiPlanStreamProvider.select((s) => s.accumulatedText));
/// ```
final aiPlanStreamProvider =
    StateNotifierProvider<AiPlanStreamNotifier, AiPlanStreamState>((ref) {
  return AiPlanStreamNotifier(ref);
});

class AiPlanStreamNotifier extends StateNotifier<AiPlanStreamState> {
  final Ref _ref;
  StreamSubscription<AiStreamingChunk>? _chunkSubscription;
  AiStreamingResponse<AiPlanningOutput>? _currentResponse;

  static const _maxRetries = 2;

  AiPlanStreamNotifier(this._ref) : super(AiPlanStreamState.initial);

  /// Start a streaming plan generation.
  ///
  /// [userInput] is the free-text the user typed into the input field,
  /// describing what they want to accomplish today. The AI will parse this
  /// into concrete tasks and prioritize them above existing pending tasks.
  ///
  /// Manages the full lifecycle: thinking → streaming → completed/error.
  /// On error, auto-retries once before surfacing the error to the UI.
  Future<void> generate({String? userInput}) async {
    if (state.status == AiStreamStatus.thinking ||
        state.status == AiStreamStatus.streaming) {
      return; // Already in progress
    }

    final effectiveInput = userInput ?? state.userInput;
    final isRefine = state.currentPlanRaw != null && state.result != null;
    final planMode = isRefine ? PlanMode.refine : PlanMode.generate;

    _cancelCurrent();

    state = state.copyWith(
      status: AiStreamStatus.thinking,
      accumulatedText: '',
      userInput: effectiveInput,
      mode: planMode,
      clearResult: planMode == PlanMode.generate,
      clearError: true,
    );

    try {
      final aiService = _ref.read(aiServiceProvider);
      final input = await _buildPlanningInput(effectiveInput, mode: planMode);

      _currentResponse = aiService.planTasksStream(input);

      try {
        _chunkSubscription = _currentResponse!.chunks.listen(
          (chunk) {
            if (!mounted) return;

            if (chunk.isFinal) {
              var target = (state.userInput != null)
                  ? _parseMinutesFromInput(state.userInput!)
                  : null;
              // For refine mode, extract original total_time as hard constraint
              if (target == null && state.currentPlanRaw != null) {
                target = _extractTotalTime(state.currentPlanRaw!);
                if ((target == null || target <= 0) && state.result != null) {
                  target = state.result!.totalMinutes;
                }
                // ignore: avoid_print
                print('[CALIBRATE] refine: extracted target=$target');
              }
              final result = _parseResult(state.accumulatedText,
                  targetMinutes: target, mode: state.mode);
              // ignore: avoid_print
              print('[BASELINE OUTPUT] blocks=${result.blocks.length} '
                  'totalMinutes=${result.totalMinutes} target=$target '
                  'empty=${result.blocks.isEmpty}');
              state = state.copyWith(
                status: AiStreamStatus.completed,
                result: result,
                // Only update currentPlanRaw on generate (not refine)
                // to prevent contaminated total_time from spreading
                currentPlanRaw: state.mode == PlanMode.generate
                    ? state.accumulatedText
                    : state.currentPlanRaw,
              );
            } else {
              state = state.copyWith(
                status: AiStreamStatus.streaming,
                accumulatedText: state.accumulatedText + chunk.text,
              );
            }
          },
          onError: (error, stackTrace) {
            _handleError(error);
          },
          onDone: () {
            if (!mounted) return;
            if (state.status == AiStreamStatus.streaming) {
              var target = (state.userInput != null)
                  ? _parseMinutesFromInput(state.userInput!)
                  : null;
              if (target == null && state.currentPlanRaw != null) {
                target = _extractTotalTime(state.currentPlanRaw!);
                if ((target == null || target <= 0) && state.result != null) {
                  target = state.result!.totalMinutes;
                }
                // ignore: avoid_print
                print('[CALIBRATE] refine: extracted target=$target');
              }
              final result = _parseResult(state.accumulatedText,
                  targetMinutes: target, mode: state.mode);
              // ignore: avoid_print
              print('[BASELINE OUTPUT] blocks=${result.blocks.length} '
                  'totalMinutes=${result.totalMinutes} target=$target '
                  'empty=${result.blocks.isEmpty}');
              state = state.copyWith(
                status: AiStreamStatus.completed,
                result: result,
                // Only update currentPlanRaw on generate (not refine)
                // to prevent contaminated total_time from spreading
                currentPlanRaw: state.mode == PlanMode.generate
                    ? state.accumulatedText
                    : state.currentPlanRaw,
              );
            }
          },
          cancelOnError: false,
        );
        // ignore: avoid_print
        print('[STREAM OK] AI chunks stream');
      } catch (e, st) {
        // ignore: avoid_print
        print('[STREAM FAIL] AI chunks stream');
        // ignore: avoid_print
        print(e);
        // ignore: avoid_print
        print(st);
      }

      await _currentResponse!.done;
    } catch (e) {
      _handleError(e);
    }
  }

  void _handleError(Object error) {
    if (!mounted) return;

    if (state.retryCount < _maxRetries) {
      final savedInput = state.userInput;
      state = state.copyWith(
        retryCount: state.retryCount + 1,
        status: AiStreamStatus.thinking,
        accumulatedText: '',
      );
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted && state.status == AiStreamStatus.thinking) {
          generate(userInput: savedInput);
        }
      });
      return;
    }

    state = state.copyWith(
      status: AiStreamStatus.error,
      errorMessage: _formatError(error),
    );
  }

  /// Cancel the current stream and reset to idle.
  void cancel() {
    try { _chunkSubscription?.cancel(); } catch (_) {}
    _chunkSubscription = null;
    try { _currentResponse?.cancel(); } catch (_) {}
    _currentResponse = null;
    state = AiPlanStreamState.initial;
  }

  /// Clear the user's text input (e.g., after successful generation).
  void clearInput() {
    state = state.copyWith(clearUserInput: true);
  }

  void _cancelCurrent() {
    try { _chunkSubscription?.cancel(); } catch (_) {}
    _chunkSubscription = null;
    try { _currentResponse?.cancel(); } catch (_) {}
    _currentResponse = null;
  }

  Future<AiPlanningInput> _buildPlanningInput(String? userInput, {PlanMode mode = PlanMode.generate}) async {
    final dataAccess = _ref.read(aiDataAccessProvider);
    final settings = _ref.read(settingsProvider).valueOrNull;
    final userId = _ref.read(currentUserIdProvider);
    final appLang = _ref.read(appLocalizationsProvider);
    final languageHint = appLang.language == AppLanguage.chinese ? 'zh' : 'en';

    final now = DateTime.now();
    final fourteenDaysAgo = now.subtract(const Duration(days: 14));

    // getPendingTasks already returns List<PlanningTask>
    final pendingTasks = await dataAccess.getPendingTasks(userId: userId);
    final recentSessions = await dataAccess.getFocusSessionSummaries(
      userId: userId,
      rangeStart: fourteenDaysAgo,
      rangeEnd: now,
    );

    final planningSessions = recentSessions.map((s) {
      return PlanningSession(
        durationMinutes: s.durationMinutes,
        completed: s.completed,
        startedAt: s.startedAt,
        hourOfDay: s.startedAt.hour,
      );
    }).toList();

    final targetMinutes = (userInput != null && userInput.trim().isNotEmpty)
        ? _parseMinutesFromInput(userInput)
        : null;
    final input = AiPlanningInput(
      pendingTasks: pendingTasks,
      recentSessions: planningSessions,
      currentHour: now.hour,
      targetMinutes: targetMinutes,
      preferredDurationMinutes: settings?.focusPresetMinutes ?? 25,
      userInput: (userInput != null && userInput.trim().isNotEmpty)
          ? userInput.trim()
          : null,
      mode: mode,
      currentPlan: mode == PlanMode.refine ? state.currentPlanRaw : null,
      language: languageHint,
    );
    // ignore: avoid_print
    print('[BASELINE INPUT] userInput="${input.userInput}" '
        'targetMinutes=$targetMinutes '
        'pendingTasks=${pendingTasks.length} recentSessions=${planningSessions.length} '
        'currentHour=${now.hour}');
    return input;
  }

  AiPlanningOutput _parseResult(String rawJson, {int? targetMinutes, PlanMode mode = PlanMode.generate}) {
    try {
      String jsonStr = rawJson.trim();

      if (jsonStr.startsWith('```')) {
        final firstNewline = jsonStr.indexOf('\n');
        final lastBacktick = jsonStr.lastIndexOf('```');
        if (firstNewline != -1 && lastBacktick > firstNewline) {
          jsonStr = jsonStr.substring(firstNewline + 1, lastBacktick).trim();
        }
      }

      // ── Refine mode: parse actions, apply to existing plan ──
      if (mode == PlanMode.refine && jsonStr.startsWith('[')) {
        return _applyRefineActions(jsonStr, targetMinutes ?? 0);
      }

      // ── Generate mode: parse full plan ──
      if (!jsonStr.startsWith('{')) {
        return AiPlanningOutput.empty();
      }

      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      final scheduleList = decoded['schedule'] as List<dynamic>? ?? [];

      var blocks = scheduleList.map((b) {
        final m = b as Map<String, dynamic>;
        final type = (m['type'] as String?) ?? 'core';
        // Parse both old format (focus_minutes/break_minutes) and new format (duration/break)
        final dur = (m['duration'] as num?)?.toInt() ??
            (m['focus_minutes'] as num?)?.toInt() ?? 30;
        final brk = (m['break'] as num?)?.toInt() ??
            (m['break_minutes'] as num?)?.toInt() ?? 5;
        return PlannedBlock(
          label: (m['goal'] as String?) ?? (m['label'] as String?) ?? '',
          durationMinutes: dur,
          breakMinutes: brk,
          type: type,
          taskId: m['task_id'] as String?,
          rationale: (m['reason'] as String?) ?? (m['rationale'] as String?) ?? '',
        );
      }).toList();

      if (targetMinutes != null && targetMinutes > 0 && blocks.isNotEmpty) {
        blocks = _calibrateBlocks(blocks, targetMinutes);
        blocks = _enforceTypeConstraints(blocks, targetMinutes);
        blocks = _staggerDurations(blocks);
        blocks = _roundAllTo5(blocks);
        blocks = _forceTotalCalibration(blocks, targetMinutes);
        // ignore: avoid_print
        print('[FINAL] blocks=${blocks.length} sum=${blocks.fold<int>(0, (s, b) => s + b.durationMinutes)} '
            'detail=${blocks.map((b) => "${b.label}=${b.durationMinutes}(${b.type})").join(", ")}');
      }

      final totalMinutes = blocks.fold<int>(0, (sum, b) => sum + b.durationMinutes);

      return AiPlanningOutput(
        blocks: blocks,
        totalMinutes: totalMinutes,
        taskSummary: (decoded['task_summary'] as String?) ?? '',
        taskType: (decoded['task_type'] as String?) ?? 'mixed',
        complexity: (decoded['complexity'] as String?) ?? 'medium',
        strategy: (decoded['strategy'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        risks: (decoded['risks'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        confidence: (decoded['confidence'] as num?)?.toDouble() ?? 0.8,
      );
    } catch (_) {
      return AiPlanningOutput.empty();
    }
  }

  /// Apply refine actions to the existing plan, then rebalance.
  AiPlanningOutput _applyRefineActions(String actionsJson, int targetTotal) {
    final existingBlocks = state.result?.blocks ?? [];
    // ignore: avoid_print
    print('[REFINE] existingBlocks=${existingBlocks.length} targetTotal=$targetTotal');
    if (existingBlocks.isEmpty) return AiPlanningOutput.empty();
    if (targetTotal <= 0) targetTotal = existingBlocks.fold<int>(0, (s, b) => s + b.durationMinutes);

    try {
      final actions = (jsonDecode(actionsJson) as List<dynamic>)
          .map((a) => a as Map<String, dynamic>)
          .toList();

      var blocks = List<PlannedBlock>.from(existingBlocks);

      for (final action in actions) {
        final type = action['action'] as String? ?? '';

        switch (type) {
          case 'reduce_blocks':
            final target = (action['target_count'] as num?)?.toInt() ?? blocks.length;
            if (target > 0 && target < blocks.length) {
              blocks = _reduceBlocks(blocks, target);
            }
          case 'increase_blocks':
            final target = (action['target_count'] as num?)?.toInt() ?? blocks.length;
            if (target > blocks.length) {
              blocks = _increaseBlocks(blocks, target);
            }
          case 'set_break':
            final idx = (action['index'] as num?)?.toInt();
            final mins = (action['break_minutes'] as num?)?.toInt();
            if (idx != null && mins != null && idx >= 0 && idx < blocks.length) {
              blocks[idx] = PlannedBlock(
                label: blocks[idx].label,
                durationMinutes: blocks[idx].durationMinutes,
                breakMinutes: mins,
                taskId: blocks[idx].taskId,
                rationale: blocks[idx].rationale,
              );
            }
          case 'redistribute':
            // Handled by _rebalanceTime below
          case 'adjust_block':
            final idx = (action['index'] as num?)?.toInt();
            final goal = action['goal'] as String?;
            if (idx != null && goal != null && idx >= 0 && idx < blocks.length) {
              blocks[idx] = PlannedBlock(
                label: goal,
                durationMinutes: blocks[idx].durationMinutes,
                breakMinutes: blocks[idx].breakMinutes,
                taskId: blocks[idx].taskId,
                rationale: blocks[idx].rationale,
              );
            }
        }
      }

      // Rebalance to maintain target total
      final strategy = (actions.isNotEmpty && actions.first['action'] == 'redistribute')
          ? actions.first['strategy'] as String? ?? 'even'
          : 'preserve';
      blocks = _rebalanceTime(blocks, targetTotal, strategy: strategy);

      // Validate
      blocks = _validateBlocks(blocks, targetTotal);

      final sum = blocks.fold<int>(0, (s, b) => s + b.durationMinutes);
      // ignore: avoid_print
      print('[REFINE] actions=$actions → blocks=${blocks.length} sum=$sum target=$targetTotal');

      return AiPlanningOutput(
        blocks: blocks,
        totalMinutes: sum,
        taskSummary: 'Plan refined based on your feedback',
      );
    } catch (_) {
      return AiPlanningOutput.empty();
    }
  }

  List<PlannedBlock> _reduceBlocks(List<PlannedBlock> blocks, int target) {
    if (target >= blocks.length) return blocks;
    // Merge adjacent blocks to reach target count
    final result = <PlannedBlock>[];
    final mergeEvery = (blocks.length / target).ceil();
    for (var i = 0; i < blocks.length; i += mergeEvery) {
      final chunk = blocks.skip(i).take(mergeEvery).toList();
      final merged = PlannedBlock(
        label: chunk.map((b) => b.label).join(' + '),
        durationMinutes: chunk.fold<int>(0, (s, b) => s + b.durationMinutes),
        breakMinutes: chunk.last.breakMinutes,
        taskId: chunk.first.taskId,
        rationale: 'Merged from ${chunk.length} blocks',
      );
      result.add(merged);
    }
    return result.take(target).toList();
  }

  List<PlannedBlock> _increaseBlocks(List<PlannedBlock> blocks, int target) {
    if (target <= blocks.length) return blocks;
    final result = <PlannedBlock>[];
    for (final b in blocks) {
      if (b.durationMinutes >= 30 && result.length < target) {
        final half = b.durationMinutes ~/ 2;
        result.add(PlannedBlock(label: '${b.label} (part 1)', durationMinutes: half, breakMinutes: 3, rationale: b.rationale));
        result.add(PlannedBlock(label: '${b.label} (part 2)', durationMinutes: b.durationMinutes - half, breakMinutes: b.breakMinutes, rationale: b.rationale));
      } else {
        result.add(b);
      }
    }
    return result;
  }

  static List<PlannedBlock> _rebalanceTime(List<PlannedBlock> blocks, int target, {String strategy = 'preserve'}) {
    if (blocks.isEmpty || target <= 0) return blocks;
    final currentSum = blocks.fold<int>(0, (s, b) => s + b.durationMinutes);
    if (currentSum == target) return blocks;

    if (strategy == 'even') {
      final perBlock = (target / blocks.length).round();
      return blocks.map((b) => PlannedBlock(
        label: b.label, durationMinutes: perBlock.clamp(1, 120),
        breakMinutes: b.breakMinutes, taskId: b.taskId, rationale: b.rationale,
      )).toList();
    }

    // 'preserve' or default: local adjustment via calibrate
    return _calibrateBlocks(blocks, target);
  }

  /// Stagger durations so blocks are visibly different from each other.
  static List<PlannedBlock> _staggerDurations(List<PlannedBlock> blocks) {
    final offsets = [10, -5, 5, -10, 0, -5, 10, 0, -10, 5];
    for (var i = 0; i < blocks.length; i++) {
      if (blocks[i].type == 'break') continue;
      final offset = offsets[i % offsets.length];
      if (offset == 0) continue;
      final newDur = (blocks[i].durationMinutes + offset).clamp(10, 60);
      blocks[i] = PlannedBlock(
        label: blocks[i].label, durationMinutes: newDur,
        breakMinutes: blocks[i].breakMinutes, type: blocks[i].type,
        taskId: blocks[i].taskId, rationale: blocks[i].rationale,
      );
    }
    return blocks;
  }

  /// Round all non-break durations to nearest 5.
  static List<PlannedBlock> _roundAllTo5(List<PlannedBlock> blocks) {
    for (var i = 0; i < blocks.length; i++) {
      if (blocks[i].type == 'break') continue;
      final rounded = ((blocks[i].durationMinutes + 2) ~/ 5) * 5;
      final clamped = rounded.clamp(5, 60);
      blocks[i] = PlannedBlock(
        label: blocks[i].label, durationMinutes: clamped,
        breakMinutes: blocks[i].breakMinutes, type: blocks[i].type,
        taskId: blocks[i].taskId, rationale: blocks[i].rationale,
      );
    }
    return blocks;
  }

  /// FINAL total-time calibration. Uses absolute diff distributed to core blocks
  /// one minute at a time. No proportional scaling. Must be the LAST step.
  static List<PlannedBlock> _forceTotalCalibration(List<PlannedBlock> blocks, int target) {
    final focusBlocks = blocks.where((b) => b.type != 'break').toList();
    var sum = focusBlocks.fold<int>(0, (s, b) => s + b.durationMinutes);
    if (sum == target || focusBlocks.isEmpty) return blocks;

    // If we need MORE time than all blocks at max can hold, add new blocks
    final maxCapacity = focusBlocks.length * 60;
    if (target > maxCapacity) {
      var needed = target - maxCapacity;
      while (needed > 0) {
        final newDur = needed.clamp(5, 60);
        blocks.add(PlannedBlock(
          label: 'Additional focus block',
          durationMinutes: newDur,
          breakMinutes: 5,
          type: 'core',
          rationale: 'Auto-generated to meet total time requirement',
        ));
        needed -= newDur;
      }
      return _forceTotalCalibration(blocks, target); // recalibrate with new blocks
    }

    final adjustable = <int>[];
    for (var i = 0; i < blocks.length; i++) {
      if (blocks[i].type == 'core' || blocks[i].type == 'support') {
        adjustable.add(i);
      }
    }
    if (adjustable.isEmpty) return blocks;

    var sign = target > sum ? 5 : -5;
    var remaining = (target - sum).abs();
    while (remaining >= 5) {
      var absorbed = false;
      for (final idx in adjustable) {
        if (remaining < 5) break;
        final current = blocks[idx].durationMinutes;
        final next = (current + sign).clamp(5, 60);
        if (next == current) continue;
        blocks[idx] = PlannedBlock(
          label: blocks[idx].label, durationMinutes: next,
          breakMinutes: blocks[idx].breakMinutes, type: blocks[idx].type,
          taskId: blocks[idx].taskId, rationale: blocks[idx].rationale,
        );
        remaining -= 5;
        absorbed = true;
      }
      if (!absorbed) break;
    }

    return blocks;
  }

  /// Check if a block is semantically a closing/summary/review task.
  static bool _isClosingBlock(PlannedBlock b) {
    if (b.type == 'closing' || b.type == 'break') return b.type == 'closing';
    final label = b.label.toLowerCase();
    return label.contains('closing') || label.contains('总结') ||
        label.contains('复盘') || label.contains('summary') ||
        label.contains('review') || label.contains('整理') ||
        label.contains('wrap');
  }

  /// Enforce type-based constraints (FINAL pass — no recalibration after this).
  /// Closing blocks TOTAL duration ≤ 20 min. Overflow → core blocks only.
  static List<PlannedBlock> _enforceTypeConstraints(List<PlannedBlock> blocks, int target) {
    // Find all closing blocks and compute total
    final closingIndices = <int>[];
    var totalClosing = 0;
    for (var i = 0; i < blocks.length; i++) {
      if (_isClosingBlock(blocks[i])) {
        closingIndices.add(i);
        totalClosing += blocks[i].durationMinutes;
      }
    }

    if (closingIndices.isEmpty || totalClosing <= 20) return blocks;

    // Scale all closing blocks proportionally to fit within 20 total
    final scale = 20.0 / totalClosing;
    var overflow = 0;
    for (final idx in closingIndices) {
      var scaled = (blocks[idx].durationMinutes * scale).round();
      scaled = ((scaled + 2) ~/ 5) * 5; // round to nearest 5
      scaled = scaled.clamp(5, 20);
      overflow += blocks[idx].durationMinutes - scaled;
      blocks[idx] = PlannedBlock(
        label: blocks[idx].label, durationMinutes: scaled,
        breakMinutes: blocks[idx].breakMinutes, type: 'closing',
        taskId: blocks[idx].taskId, rationale: blocks[idx].rationale,
      );
    }

    // Absorb overflow into core blocks one minute at a time
    while (overflow > 0) {
      var absorbed = false;
      for (var i = 0; i < blocks.length && overflow > 0; i++) {
        if ((blocks[i].type == 'core' || blocks[i].type == 'support') &&
            blocks[i].durationMinutes < 60) {
          blocks[i] = PlannedBlock(
            label: blocks[i].label, durationMinutes: blocks[i].durationMinutes + 1,
            breakMinutes: blocks[i].breakMinutes, type: blocks[i].type,
            taskId: blocks[i].taskId, rationale: blocks[i].rationale,
          );
          overflow--;
          absorbed = true;
        }
      }
      if (!absorbed) break;
    }

    return blocks;
  }

  static List<PlannedBlock> _validateBlocks(List<PlannedBlock> blocks, int target) {
    if (blocks.isEmpty || target <= 0) return blocks;
    // Fix zero/negative durations
    if (blocks.any((b) => b.durationMinutes <= 0)) {
      final perBlock = (target / blocks.length).round().clamp(1, 120);
      return blocks.map((b) => PlannedBlock(
        label: b.label, durationMinutes: perBlock,
        breakMinutes: b.breakMinutes, taskId: b.taskId, rationale: b.rationale,
      )).toList();
    }
    // Fix sum != target
    final sum = blocks.fold<int>(0, (s, b) => s + b.durationMinutes);
    if (sum != target) {
      return _calibrateBlocks(blocks, target);
    }
    return blocks;
  }

  /// Calibrate block durations so sum(focus_minutes) == target.
  /// Uses local adjustment first; falls back to even distribution if any
  /// block has invalid (<=0) duration. Clamps to [1, 120].
  static List<PlannedBlock> _calibrateBlocks(
      List<PlannedBlock> blocks, int target) {
    if (blocks.isEmpty || target <= 0) return blocks;

    final aiSum = blocks.fold<int>(0, (s, b) => s + b.durationMinutes);
    if (aiSum <= 0) {
      // All blocks have zero/negative duration — evenly distribute
      final perBlock = (target / blocks.length).round();
      return blocks.map((b) => PlannedBlock(
        label: b.label,
        durationMinutes: perBlock.clamp(1, 120),
        breakMinutes: b.breakMinutes,
        taskId: b.taskId,
        rationale: b.rationale,
      )).toList();
    }

    final adjusted = List<PlannedBlock>.from(blocks);
    var diff = target - aiSum;

    // Absorb diff locally: adjust blocks one at a time, last to first
    for (var i = adjusted.length - 1; i >= 0 && diff != 0; i--) {
      final current = adjusted[i].durationMinutes;
      final canAdd = diff > 0 ? 120 - current : current - 1;
      if (canAdd <= 0 && diff > 0) continue;
      if (canAdd >= 0 && diff < 0) continue;

      final adjust = diff > 0
          ? diff.clamp(0, canAdd)
          : diff.clamp(canAdd * -1, 0).abs() * -1;

      if (adjust == 0) continue;
      var newDuration = (current + adjust).clamp(1, 120);
      newDuration = ((newDuration + 2) ~/ 5) * 5; // round to nearest 5
      newDuration = newDuration.clamp(5, 120);
      adjusted[i] = PlannedBlock(
        label: adjusted[i].label,
        durationMinutes: newDuration,
        breakMinutes: adjusted[i].breakMinutes,
        taskId: adjusted[i].taskId,
        rationale: adjusted[i].rationale,
      );
      diff -= (newDuration - current);
    }

    // Fallback: if any block still has duration <= 0, even-distribute
    if (adjusted.any((b) => b.durationMinutes <= 0)) {
      final valid = target.clamp(1, 120 * adjusted.length);
      final perBlock = (valid / adjusted.length).round().clamp(1, 120);
      return adjusted.map((b) => PlannedBlock(
        label: b.label,
        durationMinutes: perBlock,
        breakMinutes: b.breakMinutes,
        taskId: b.taskId,
        rationale: b.rationale,
      )).toList();
    }

    return adjusted;
  }

  /// Parse total minutes from user input text.
  /// Extract total_time from a raw plan JSON string.
  int? _extractTotalTime(String rawPlan) {
    try {
      final start = rawPlan.indexOf('"total_time":');
      if (start < 0) return null;
      // Skip "total_time": and any whitespace after the colon
      var pos = start + 13;
      while (pos < rawPlan.length && rawPlan[pos] == ' ') { pos++; }
      final remainder = rawPlan.substring(pos);
      final numStr = remainder.split(RegExp(r'[,\s}]')).first;
      return int.tryParse(numStr);
    } catch (_) {
      return null;
    }
  }

  /// Handles: "3小时", "4个小时", "2.5h", "90分钟", "90min", etc.
  /// Returns null if no time can be extracted.
  /// Preprocess: convert Chinese digits to ASCII. "五个半小时" → "5个半小时".
  static final Map<String, String> _cnMap = {
    '零': '0', '一': '1', '二': '2', '三': '3', '四': '4', '五': '5',
    '六': '6', '七': '7', '八': '8', '九': '9', '十': '10', '两': '2',
  };

  String _cnToDigits(String s) {
    // Replace Chinese digit characters in place
    var result = s;
    // "十五" → "15": check for "十X" patterns
    result = result.replaceAllMapped(RegExp(r'十([一二三四五六七八九])'), (m) {
      return '1${_cnMap[m.group(1)!]!}';
    });
    // "X十" → "X0": check for digit before 十
    result = result.replaceAllMapped(RegExp(r'([一二三四五六七八九])十'), (m) {
      return '${_cnMap[m.group(1)!]!}0';
    });
    // Remaining standalone chars
    for (final entry in _cnMap.entries) {
      result = result.replaceAll(entry.key, entry.value);
    }
    return result;
  }

  int? _parseMinutesFromInput(String input) {
    // Preprocess Chinese digits → Arabic
    final normalized = _cnToDigits(input);

    // "5个半小时" → 5*60 + 30 = 330
    final digitHalfMatch = RegExp(r'(\d+\.?\d*)\s*(?:个)?\s*半\s*(?:小时|时)').firstMatch(normalized);
    if (digitHalfMatch != null) {
      final base = double.tryParse(digitHalfMatch.group(1) ?? '') ?? 0;
      final result = (base * 60 + 30).round();
      // ignore: avoid_print
      print('[PARSE] "$input" → $result min (X个半小时)');
      return result;
    }
    // "2小时30分钟" → 2*60 + 30 = 150
    final hourMinMatch = RegExp(r'(\d+\.?\d*)\s*(?:个)?\s*(?:小时|时)\s*(\d+)\s*(?:分钟|分)').firstMatch(normalized);
    if (hourMinMatch != null) {
      final hours = double.tryParse(hourMinMatch.group(1) ?? '') ?? 0;
      final mins = int.tryParse(hourMinMatch.group(2) ?? '') ?? 0;
      final result = (hours * 60 + mins).round();
      // ignore: avoid_print
      print('[PARSE] "$input" → $result min (X小时Y分钟)');
      return result;
    }
    // "半小时" standalone → 30
    if (RegExp(r'半\s*(?:个)?\s*(?:小时|时)').hasMatch(normalized)) {
      // ignore: avoid_print
      print('[PARSE] "$input" → 30 min (半小时)');
      return 30;
    }
    // "3小时" / "1.5小时" / "4个小时"
    final hourMatch = RegExp(r'(\d+\.?\d*)\s*(?:个)?\s*(?:小时|时)').firstMatch(normalized);
    if (hourMatch != null) {
      final hours = double.tryParse(hourMatch.group(1) ?? '') ?? 0;
      final result = (hours * 60).round();
      // ignore: avoid_print
      print('[PARSE] "$input" → $result min (小时)');
      return result;
    }
    // "3.5h" or "4h"
    final hMatch = RegExp(r'(\d+\.?\d*)\s*h\b', caseSensitive: false).firstMatch(normalized);
    if (hMatch != null) {
      final hours = double.tryParse(hMatch.group(1) ?? '') ?? 0;
      final result = (hours * 60).round();
      // ignore: avoid_print
      print('[PARSE] "$input" → $result min (h)');
      return result;
    }
    // "90分钟" or "90min"
    final minMatch = RegExp(r'(\d+)\s*(?:分钟|min)', caseSensitive: false).firstMatch(normalized);
    if (minMatch != null) {
      final result = int.tryParse(minMatch.group(1) ?? '');
      // ignore: avoid_print
      print('[PARSE] "$input" → $result min (分钟)');
      return result;
    }
    // ignore: avoid_print
    print('[PARSE] "$input" → null (no time)');
    return null;
  }

  String _formatError(Object error) {
    final msg = error.toString();
    if (msg.contains('SocketException') || msg.contains('Connection refused')) {
      return 'Cannot reach the AI service. Check your internet connection.';
    }
    if (msg.contains('401') || msg.contains('403')) {
      return 'Invalid API key. Update your DeepSeek API key in Settings.';
    }
    if (msg.contains('429')) {
      return 'Rate limited. Please wait a moment and try again.';
    }
    if (msg.contains('timeout') || msg.contains('TimeoutException')) {
      return 'The AI took too long to respond. Please try again.';
    }
    return 'Something went wrong. Please try again.';
  }

  @override
  void dispose() {
    _cancelCurrent();
    super.dispose();
  }
}
