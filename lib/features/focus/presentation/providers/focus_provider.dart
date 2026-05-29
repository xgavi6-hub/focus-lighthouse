import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/providers/user_progress_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';
import 'package:focus_lighthouse/core/services/haptic_service.dart';
import 'package:focus_lighthouse/core/services/windows_notification_service.dart';
import 'package:focus_lighthouse/core/services/notification_id.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/features/focus/data/datasource/focus_datasource.dart';
import 'package:focus_lighthouse/features/focus/data/datasource/focus_isar_datasource.dart';
import 'package:focus_lighthouse/features/focus/data/repository_impl/focus_repository_impl.dart';
import 'package:focus_lighthouse/features/focus/data/services/focus_timer_service_impl.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/features/focus/domain/services/focus_timer_service.dart';
import 'package:focus_lighthouse/features/focus/domain/usecases/focus_use_case.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

final focusTimerServiceProvider = Provider<FocusTimerService>((ref) {
  final service = FocusTimerServiceImpl();
  ref.onDispose(() => service.dispose());
  return service;
});

final focusDatasourceProvider = Provider<FocusDatasource>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  return FocusIsarDatasource(isarService);
});

final focusRepositoryProvider = Provider<FocusRepositoryImpl>((ref) {
  final datasource = ref.watch(focusDatasourceProvider);
  return FocusRepositoryImpl(datasource);
});

final focusUseCaseProvider = Provider<FocusUseCase>((ref) {
  final repository = ref.watch(focusRepositoryProvider);
  final timerService = ref.watch(focusTimerServiceProvider);
  return FocusUseCase(repository, timerService);
});

class FocusNotifier extends AsyncNotifier<FocusSessionEntity> {
  StreamSubscription<FocusTimerState>? _timerSubscription;
  bool _isFocusSession = true;

  @override
  Future<FocusSessionEntity> build() async {
    final useCase = ref.read(focusUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);

    // ── Delete any stale persisted sessions — never auto-restart timers.
    final persisted = await useCase.getActiveSession(userId: userId);
    if (persisted != null) {
      useCase.deleteSession(id: persisted.id);
    }

    // ── Normal init: set up fresh ──
    _attachBackgroundCoordinator();

    _timerSubscription?.cancel();
    // ignore: avoid_print
    print('[STREAM] FocusNotifier subscribing to timerStateStream');
    try {
      _timerSubscription = useCase.timerStateStream.listen((timerState) {
        final current = state.value;
        if (current == null) return;
        state = AsyncData(current.copyWith(
          remainingSeconds: timerState.remainingSeconds,
          timerStatus: timerState.status,
        ));
        if (timerState.status == TimerStatus.completed) {
          _onSessionCompleted();
        }
      });
      // ignore: avoid_print
      print('[STREAM OK] timerStateStream');
    } catch (e, st) {
      // ignore: avoid_print
      print('[STREAM FAIL] timerStateStream');
      // ignore: avoid_print
      print(e);
      // ignore: avoid_print
      print(st);
    }

    ref.onDispose(() {
      _timerSubscription?.cancel();
    });

    return FocusSessionEntity(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
    );
  }

  void _attachBackgroundCoordinator() {
    final coordinator = ref.read(focusBackgroundProvider);
    coordinator.attach(
      onBackgroundEntered: _onBackgroundEntered,
      onForegroundEntered: _onForegroundEntered,
    );
  }

  // ── Background recovery ──

  void _onBackgroundEntered() {
    final current = state.value;
    if (current == null) return;
    if (current.timerStatus != TimerStatus.running) return;

    final coordinator = ref.read(focusBackgroundProvider);
    coordinator.snapshotTimer(
      remainingSeconds: current.remainingSeconds,
      totalSeconds: current.durationMinutes * 60,
    );

    final useCase = ref.read(focusUseCaseProvider);
    useCase.pauseTimer();
  }

  void _onForegroundEntered() {
    final coordinator = ref.read(focusBackgroundProvider);
    if (!coordinator.hasSnapshot) return;

    final current = state.value;
    if (current == null) return;
    // Don't restart timer if session was already reset/idle.
    if (current.timerStatus == TimerStatus.idle) {
      coordinator.clearSnapshot();
      return;
    }

    if (coordinator.wouldHaveCompleted) {
      // Timer completed while in background
      state = AsyncData(current.copyWith(
        remainingSeconds: 0,
        timerStatus: TimerStatus.completed,
        completedAt: DateTime.now(),
      ));
      coordinator.clearSnapshot();
      _onSessionCompleted();
    } else {
      // Recover timer with adjusted remaining time.
      // Use the persisted remaining as fallback if snapshot is gone.
      final adjusted = coordinator.adjustedRemainingWithFallback(
        current.remainingSeconds,
      );
      final useCase = ref.read(focusUseCaseProvider);
      // startTimer sets status=running and emits immediately —
      // no need for pause+resume which caused foreground flicker (H5).
      useCase.startTimer(totalSeconds: adjusted);

      state = AsyncData(current.copyWith(
        remainingSeconds: adjusted,
        timerStatus: TimerStatus.running,
        clearPausedAt: true,
      ));
      coordinator.clearSnapshot();
    }
  }

  // ── Session completion ──

  Future<void> _onSessionCompleted() async {
    // Persist all completed sessions (focus + simple)
    final useCase = ref.read(focusUseCaseProvider);
    final current = state.value;
    if (current != null) {
      final completed = current.copyWith(
        timerStatus: TimerStatus.completed,
        completedAt: DateTime.now(),
      );
      await useCase.saveSession(session: completed);
      // Sync to cloud (every completion, including anonymous users)
      try {
        final uid = ref.read(currentUserIdProvider);
        CloudDataService().upsertSession(_sessionToJson(completed, uid));
      } catch (_) {}
      state = AsyncData(completed);
      // Persist isFocusSession flag
      SharedPreferences.getInstance().then((prefs) {
        prefs.setBool('session_type_${completed.id}', _isFocusSession);
      });
      // Auto-complete linked task
      if (completed.taskId != null) {
        ref.read(taskProvider.notifier).toggleComplete(id: completed.taskId!);
      }
      // Award XP
      ref.read(userProgressProvider.notifier).addFocusSession(
            completedMinutes: completed.durationMinutes,
            isFocusSession: _isFocusSession,
          );
      // Reset to idle handled at end of this method
    }

    if (_isFocusSession) {
      _sendCompletionNotification();
      WindowsNotificationService.instance.show(
        title: 'Focus Lighthouse',
        body: '专注完成！',
      );
      HapticService.heavyImpact();
      // ── Group flow: notify completion so break starts immediately ──
      // This is called HERE (inside _onSessionCompleted, NOT via a
      // Riverpod listener) to avoid a race where Future.microtask reset
      // fires before the listener receives the completed state.
      final flow = ref.read(groupFlowProvider);
      // ignore: avoid_print
      print('[FLOW DEBUG] isActive=${flow.isActive} flowState=${flow.flowState} '
          'currentIndex=${flow.currentIndex} isFocusSession=$_isFocusSession '
          'durationMinutes=${current?.durationMinutes}');
      if (flow.isActive && flow.flowState == FlowState.focus) {
        // ignore: avoid_print
        print('[FLOW DEBUG] → calling onFocusCompleted(${current?.durationMinutes ?? 0})');
        ref.read(groupFlowProvider.notifier).onFocusCompleted(
          current?.durationMinutes ?? 0,
        );
      }
      // Skip fortress end if group flow is active — break timer must survive
      if (!flow.isActive) {
        ref.read(fortressSessionManagerProvider).endSession(SessionEndReason.completed);
      }
      final reminderScheduler = ref.read(reminderSchedulerProvider);
      reminderScheduler.cancelStreakWarning();
    }

    // Reset to idle so the UI returns to the initial "ready to focus" state.
    // Must happen AFTER all persistence to ensure the completed session is saved first.
    Future.microtask(() => resetSession());
  }

  void _sendCompletionNotification() {
    final loc = ref.read(appLocalizationsProvider);
    final notificationService = ref.read(notificationServiceProvider);
    notificationService.show(
      id: NotificationId.focusCompletion,
      title: loc.focusCompletedTitle,
      body: loc.focusCompletedBody,
      payload: const NotificationPayload(screen: 'stats'),
    );
  }

  Map<String, dynamic> _sessionToJson(FocusSessionEntity s, String userId) {
    final start = s.startedAt ?? DateTime.now();
    final end = s.completedAt ?? start;
    return {
      'id': s.id,
      'user_id': userId,
      'task_id': s.taskId,
      'duration_minutes': s.durationMinutes,
      'is_focus_session': s.isFocusSession,
      'start_time': start.toUtc().toIso8601String(),
      'end_time': end.toUtc().toIso8601String(),
      'completed_at': s.completedAt?.toUtc().toIso8601String(),
      'created_at': start.toUtc().toIso8601String(),
    };
  }

  Future<void> _persistSession() async {
    final current = state.value;
    if (current == null) return;
    // ignore: avoid_print
    print('[FOCUS DEBUG] persistSession id=${current.id} duration=${current.durationMinutes} timer=${current.timerStatus} isFocus=${current.isFocusSession}');
    final useCase = ref.read(focusUseCaseProvider);
    await useCase.saveSession(session: current);
    // Sync to cloud (best-effort, never break local save)
    try {
      final userId = ref.read(currentUserIdProvider);
      CloudDataService().upsertSession(_sessionToJson(current, userId));
    } catch (_) {}
    // Persist isFocusSession flag via SharedPreferences
    if (current.timerStatus == TimerStatus.completed) {
      SharedPreferences.getInstance().then((prefs) {
        final key = 'session_type_${current.id}';
        prefs.setBool(key, current.isFocusSession);
        // ignore: avoid_print
        print('[FOCUS DEBUG] SP save: $key=${current.isFocusSession}');
      });
    }
  }

  Future<void> startSession({
    String? taskId,
    int? durationMinutes,
    bool isFocusSession = true,
  }) async {
    final useCase = ref.read(focusUseCaseProvider);
    final int d = durationMinutes ?? ref.read(focusPresetMinutesProvider);
    final totalSeconds = d * 60;

    _isFocusSession = isFocusSession;
    // ignore: avoid_print
    print('[FOCUS DEBUG] startSession isFocus=$isFocusSession duration=$d');

    // 1) Update UI state first — user sees "running" immediately
    final current = state.requireValue;
    state = AsyncData(current.copyWith(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      taskId: taskId ?? current.taskId,
      durationMinutes: d,
      remainingSeconds: totalSeconds,
      timerStatus: TimerStatus.running,
      startedAt: DateTime.now(),
      isFocusSession: _isFocusSession,
      clearPausedAt: true,
      clearCompletedAt: true,
    ));

    // Haptic feedback on start
    final haptic = ref.read(hapticEnabledProvider);
    HapticService.mediumIf(haptic);

    // 2) Start timer immediately — UI already shows correct state
    useCase.startTimer(totalSeconds: totalSeconds);

    // 3) Sync fortress to cloud + start local overlay.
    // Await the Supabase write so remote devices receive the update
    // before the local timer ticks far ahead. Without await, the
    // write fires in the background; remote devices only see the
    // update after Realtime pushes it, which can lag several seconds.
    if (isFocusSession) {
      final deviceId = ref.read(currentDeviceIdProvider);
      try {
        await ref.read(fortressSessionManagerProvider).startSession(
          taskId: taskId ?? '',
          durationMinutes: d,
          deviceId: deviceId,
        );
      } catch (_) {
        // Network error — timer already running locally;
        // remote devices will catch up via the 15s poll.
      }
      ref.read(fortressPlatformProvider).startFortress(durationMinutes: d);
    }

    // Windows notification
    WindowsNotificationService.instance.show(
      title: 'Focus Lighthouse',
      body: '专注开始 — $d 分钟',
    );

  }

  void pauseSession() {
    final useCase = ref.read(focusUseCaseProvider);
    useCase.pauseTimer();

    final current = state.requireValue;
    state = AsyncData(current.copyWith(
      timerStatus: TimerStatus.paused,
      pausedAt: DateTime.now(),
    ));

    _persistSession();
  }

  void resumeSession() {
    final useCase = ref.read(focusUseCaseProvider);
    useCase.resumeTimer();

    final current = state.requireValue;
    state = AsyncData(current.copyWith(
      timerStatus: TimerStatus.running,
      clearPausedAt: true,
    ));
  }

  /// SINGLE entry point — terminates the session completely.
  void terminateSession({required bool forceAbort}) {
    final timerSvc = ref.read(focusTimerServiceProvider);
    timerSvc.stop();
    timerSvc.reset();

    final current = state.requireValue;
    if (forceAbort) {
      ref.read(focusUseCaseProvider).deleteSession(id: current.id);
      // Exact same logic as the reset button.
      resetSession();
    } else {
      state = AsyncData(current.copyWith(
        timerStatus: TimerStatus.completed,
        completedAt: DateTime.now(),
      ));
      _persistSession();
      ref.read(userProgressProvider.notifier).addFocusSession(
            completedMinutes: current.durationMinutes,
            isFocusSession: current.isFocusSession,
          );
    }
  }

  void resetSession() {
    final useCase = ref.read(focusUseCaseProvider);
    useCase.resetTimer();
    final current = state.requireValue;
    state = AsyncData(current.copyWith(
      remainingSeconds: current.durationMinutes * 60,
      timerStatus: TimerStatus.idle,
      clearStartedAt: true,
      clearPausedAt: true,
      clearCompletedAt: true,
    ));
    // End fortress session if focus was active (user stopped / reset)
    if (_isFocusSession && !ref.read(groupFlowProvider).isActive) {
      ref.read(fortressSessionManagerProvider).endSession(SessionEndReason.userStopped);
    }
  }
}

final focusProvider =
    AsyncNotifierProvider<FocusNotifier, FocusSessionEntity>(FocusNotifier.new);
