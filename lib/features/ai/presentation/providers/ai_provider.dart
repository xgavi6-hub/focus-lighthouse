import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/ai_plan_codec.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/core/services/ai/ai_streaming_response.dart';
import 'package:focus_lighthouse/core/services/ai/providers/openai_compatible_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/core/storage/focus_interruption_history.dart';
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

final generateInsightsUseCaseProvider = Provider<GenerateInsightsUseCase>((
  ref,
) {
  final repository = ref.watch(aiRepositoryProvider);
  return GenerateInsightsUseCase(repository);
});

// ── State providers (non-streaming, kept for Analyze/Insights tabs) ──

/// Planning state — drives the Plan tab UI.
final aiPlanStateProvider = StateNotifierProvider<AiPlanNotifier, AiPlanState>((
  ref,
) {
  ref.watch(aiProviderConfigProvider);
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
      final settings = _ref.read(settingsProvider).valueOrNull;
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
        errorMessage: _ref.read(appLocalizationsProvider).aiHttpError,
      );
    }
  }

  void reset() {
    state = AiPlanState.initial();
  }
}

/// Analysis result — drives the Analyze tab UI.
final aiAnalysisProvider = FutureProvider.autoDispose<AiAnalysisResult>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final useCase = ref.watch(analyzeFocusUseCaseProvider);
  final now = DateTime.now();
  final start = now.subtract(const Duration(days: 14));
  final interruptionSummary = ref.read(focusInterruptionHistoryProvider)
      .aiSummary(from: start, until: now);
  final appLang = ref.read(appLocalizationsProvider);
  final lang = appLang.language == AppLanguage.chinese ? 'zh' : 'en';
  return useCase(
    userId: userId,
    rangeStart: start,
    rangeEnd: now,
    language: lang,
    interruptionSummary: interruptionSummary,
  );
});

/// Insights list — drives the Insights tab UI.
final aiInsightsProvider = FutureProvider.autoDispose<List<AiInsight>>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final useCase = ref.watch(generateInsightsUseCaseProvider);
  final now = DateTime.now();
  final start = now.subtract(const Duration(days: 14));
  final interruptionSummary = ref.read(focusInterruptionHistoryProvider)
      .aiSummary(from: start, until: now);
  final appLang = ref.read(appLocalizationsProvider);
  final lang = appLang.language == AppLanguage.chinese ? 'zh' : 'en';
  return useCase(
    userId: userId,
    rangeStart: start,
    rangeEnd: now,
    language: lang,
    interruptionSummary: interruptionSummary,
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
  final String? userInput;
  final String? currentPlanRaw;
  final PlanMode mode;

  const AiPlanStreamState({
    this.status = AiStreamStatus.idle,
    this.accumulatedText = '',
    this.result,
    this.errorMessage,
    this.userInput,
    this.currentPlanRaw,
    this.mode = PlanMode.generate,
  });

  AiPlanStreamState copyWith({
    AiStreamStatus? status,
    String? accumulatedText,
    AiPlanningOutput? result,
    String? errorMessage,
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
      ref.watch(aiProviderConfigProvider);
      return AiPlanStreamNotifier(ref);
    });

class AiPlanStreamNotifier extends StateNotifier<AiPlanStreamState> {
  final Ref _ref;
  StreamSubscription<AiStreamingChunk>? _chunkSubscription;
  AiStreamingResponse<AiPlanningOutput>? _currentResponse;

  int _generation = 0;

  AiPlanStreamNotifier(this._ref) : super(AiPlanStreamState.initial);

  /// Start a streaming plan generation.
  ///
  /// [userInput] is the free-text the user typed into the input field,
  /// describing what they want to accomplish today. The AI will parse this
  /// into concrete tasks and prioritize them above existing pending tasks.
  ///
  /// Manages the full lifecycle: thinking → streaming → completed/error.
  /// Retry is explicit to avoid duplicate billable requests.
  Future<void> generate({String? userInput}) async {
    if (state.status == AiStreamStatus.thinking ||
        state.status == AiStreamStatus.streaming) {
      return; // Already in progress
    }

    final effectiveInput = userInput ?? state.userInput;
    final isRefine = state.currentPlanRaw != null && state.result != null;
    final planMode = isRefine ? PlanMode.refine : PlanMode.generate;

    _cancelCurrent();
    final generation = _generation;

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

      if (!mounted || generation != _generation) return;
      final response = aiService.planTasksStream(input);
      _currentResponse = response;
      _chunkSubscription = response.chunks.listen(
        (chunk) {
          if (!mounted || generation != _generation) return;
          state = state.copyWith(
            status: AiStreamStatus.streaming,
            accumulatedText: chunk.accumulatedText,
          );
        },
        onError: (Object _) {
          // The same error is delivered through response.done below.
        },
      );

      await response.done;
      if (!mounted || generation != _generation || response.isCancelled) return;
      final result = input.mode == PlanMode.refine && state.result != null
          ? AiPlanCodec.refine(
              state.result!,
              state.accumulatedText,
              targetMinutes: input.targetMinutes,
            )
          : AiPlanCodec.parse(
              state.accumulatedText,
              targetMinutes: input.targetMinutes,
            );
      if (result.blocks.isEmpty) throw const FormatException();
      state = state.copyWith(
        status: AiStreamStatus.completed,
        result: result,
        currentPlanRaw: AiPlanCodec.encode(result),
      );
    } catch (error) {
      if (!mounted || generation != _generation) return;
      state = state.copyWith(
        status: AiStreamStatus.error,
        errorMessage: _formatError(error),
      );
    }
  }

  void cancel() {
    _cancelCurrent();
    state = AiPlanStreamState.initial;
  }

  /// Clear the user's text input (e.g., after successful generation).
  void clearInput() {
    state = state.copyWith(clearUserInput: true);
  }

  void _cancelCurrent() {
    _generation++;
    final subscription = _chunkSubscription;
    if (subscription != null) {
      unawaited(bestEffort('Cancel AI stream', subscription.cancel));
    }
    _chunkSubscription = null;
    final response = _currentResponse;
    if (response != null) {
      unawaited(bestEffort('Cancel AI response', response.cancel));
    }
    _currentResponse = null;
  }

  Future<AiPlanningInput> _buildPlanningInput(
    String? userInput, {
    PlanMode mode = PlanMode.generate,
  }) async {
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

    final targetMinutes = userInput == null
        ? null
        : AiPlanCodec.parseTargetMinutes(
            userInput,
            explicitTotalOnly: mode == PlanMode.refine,
          );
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
    return input;
  }

  String _formatError(Object error) {
    final loc = _ref.read(appLocalizationsProvider);
    if (error is FormatException) return loc.aiBadResponse;
    if (error is TimeoutException) return loc.aiNetworkError;
    if (error is AiRequestException) {
      return switch (error.status) {
        401 || 403 => loc.aiBadKey,
        null => loc.aiNetworkError,
        final code => '${loc.aiHttpError} (HTTP $code)',
      };
    }
    return loc.somethingWentWrong;
  }

  @override
  void dispose() {
    _cancelCurrent();
    super.dispose();
  }
}
