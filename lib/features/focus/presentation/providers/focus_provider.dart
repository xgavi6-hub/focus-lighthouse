import 'package:clock/clock.dart';
import 'dart:math' show min;
import 'dart:async';
import 'package:uuid/uuid.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/providers/user_progress_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_run_checkpoint.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/core/storage/focus_interruption_history.dart';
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
  ref.watch(currentUserIdProvider);
  final service = FocusTimerServiceImpl();
  ref.onDispose(() => service.dispose());
  return service;
});

final focusDatasourceProvider = Provider<FocusDatasource>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  return FocusIsarDatasource(isarService, ref.watch(currentUserIdProvider));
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
  late AccountSession _account;
  int _version = 0;
  DateTime? _deadline;
  GroupRunCheckpoint? _groupRun;
  Future<void> _writes = Future.value();
  ({AccountSession account, FocusUseCase store, String id})? _checkpoint;

  FocusSessionEntity _idle() {
    final minutes = ref.read(focusPresetMinutesProvider);
    return FocusSessionEntity(
      id: const Uuid().v4(),
      userId: _account.userId,
      durationMinutes: minutes,
      remainingSeconds: minutes * 60,
    );
  }

  bool _current(int version) => version == _version && _account.active;

  @override
  Future<FocusSessionEntity> build() async {
    final version = ++_version;
    final account = ref.watch(accountSessionProvider);
    _account = account;
    _deadline = null;
    final idle = _idle();
    final previous = _checkpoint;
    if (previous != null && !identical(previous.account, account)) {
      // Explicit account changes abandon a local timer. Closing the provider
      // container on process shutdown must leave its checkpoint intact.
      _checkpoint = null;
      _enqueue(() => previous.store.deleteSession(id: previous.id));
    }
    final oldRun = _groupRun;
    if (oldRun != null && oldRun.owner != account.userId) {
      unawaited(bestEffort('Clear signed-out group', oldRun.clear));
      _groupRun = null;
    }
    if (!account.active) return idle;
    final groupRun = _groupRun = GroupRunCheckpoint(
      AccountPreferences(ref.watch(sharedPreferencesProvider), account.userId),
    );
    final useCase = ref.watch(focusUseCaseProvider);
    final coordinator = ref.watch(focusBackgroundProvider);
    StreamSubscription<FocusTimerState>? subscription;
    ref.onDispose(() {
      ++_version;
      subscription?.cancel();
      useCase.stopTimer();
      coordinator.detach();
    });

    ref.listen(groupFlowProvider, (previous, next) {
      if (!_current(version) || previous == null) return;
      if (previous.isActive && !next.isActive) {
        unawaited(bestEffort('Clear finished group', groupRun.clear));
      } else if (next.phase == FlowState.break_ &&
          next.flowState != previous.flowState) {
        unawaited(bestEffort('Save group break', () => groupRun.save(next)));
      }
      final task = next.currentTask;
      if (task == null || next.phase != FlowState.focus) return;
      if (previous.flowState == FlowState.break_ &&
          next.flowState == FlowState.focus &&
          next.currentIndex == previous.currentIndex + 1) {
        unawaited(
          startSession(taskId: task.id, durationMinutes: task.timerMinutes),
        );
      } else if (state.asData?.value.taskId == task.id &&
          previous.phase == FlowState.focus &&
          previous.isPaused != next.isPaused) {
        if (next.isPaused) {
          _pauseTimer();
        } else {
          _resumeTimer();
        }
      }
    });

    await _writes;
    if (!_current(version)) return idle;
    final savedGroup = await groupRun.load(() => ref.read(taskUseCaseProvider));
    if (!_current(version)) return idle;
    final saved = await useCase.getActiveSession(userId: account.userId);
    if (!_current(version)) return idle;
    coordinator.attach(
      onBackgroundEntered: () {
        if (_current(version)) _onBackgroundEntered();
      },
      onForegroundEntered: () {
        if (_current(version)) _onForegroundEntered();
      },
    );
    subscription = useCase.timerStateStream.listen((tick) {
      if (!_current(version)) return;
      final current = state.asData?.value;
      if (current == null || current.timerStatus != TimerStatus.running) return;
      if (tick.status == TimerStatus.completed) {
        unawaited(_complete(current));
      } else if (tick.status == TimerStatus.running &&
          tick.remainingSeconds != current.remainingSeconds) {
        state = AsyncData(
          current.copyWith(remainingSeconds: tick.remainingSeconds),
        );
      }
    });
    if (saved != null && saved.userId != account.userId) return idle;
    if (saved?.timerStatus == TimerStatus.completed &&
        saved?.completedAt != null) {
      await useCase.saveSession(session: saved!);
      if (!_current(version)) return idle;
      _credit(saved);
    }
    final group = savedGroup?.restore(saved);
    if (group != null) ref.read(groupFlowProvider.notifier).restore(group);
    if (saved == null) return idle;
    if (!saved.isActive || saved.remainingSeconds <= 0) return idle;
    _checkpoint = (account: account, store: useCase, id: saved.id);
    if (saved.timerStatus == TimerStatus.running) {
      _deadline = clock.now().add(Duration(seconds: saved.remainingSeconds));
      useCase.startTimer(totalSeconds: saved.remainingSeconds);
    }
    if (saved.isFocusSession) {
      unawaited(
        bestEffort(
          'Restore focus lock',
          () => ref.read(fortressSessionManagerProvider).restoreSession(saved),
        ),
      );
      Timer.run(() {
        if (_current(version) && state.asData?.value.id == saved.id) {
          unawaited(_openOverlay(saved.id, grouped: group != null));
        }
      });
    }
    return saved;
  }

  // The writer is shared across builds. A delayed pause cannot resurrect a
  // just-reset timer or overwrite a newer completion.
  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _writes.then((_) => operation());
    _writes = result.catchError((Object error) {
      reportFailure('Persist timer', error);
    });
    return result;
  }

  Future<void> _persist(FocusSessionEntity session) async {
    final version = _version;
    final useCase = ref.read(focusUseCaseProvider);
    final captured = clock.now();
    _checkpoint = (account: _account, store: useCase, id: session.id);
    try {
      await _enqueue(() {
        final elapsed = clock.now().difference(captured).inSeconds;
        final running = session.timerStatus == TimerStatus.running;
        final remaining = session.remainingSeconds;
        return useCase.saveSession(
          session: running && elapsed > 0
              ? session.copyWith(
                  remainingSeconds: (remaining - elapsed).clamp(0, remaining),
                )
              : session,
        );
      });
    } catch (error, trace) {
      if (!_current(version) || state.asData?.value.id != session.id) return;
      _deadline = null;
      useCase.resetTimer();
      ref.read(focusBackgroundProvider).clearSnapshot();
      final flow = ref.read(groupFlowProvider);
      if (flow.phase == FlowState.focus &&
          flow.currentTask?.id == session.taskId) {
        ref.read(groupFlowProvider.notifier).cancel();
      }
      _stopLock(session, SessionEndReason.userStopped);
      state = AsyncError(error, trace);
    }
  }

  void _onBackgroundEntered() {
    final current = state.asData?.value;
    if (current == null || current.timerStatus != TimerStatus.running) return;
    final background = ref.read(focusBackgroundProvider);
    if (background.hasSnapshot) return;
    background.snapshotTimer(
      remainingSeconds: current.remainingSeconds,
      totalSeconds: current.durationMinutes * 60,
    );
    // Keep counting while Flutter can still run. On resume a suspended
    // platform is reconciled against the original, single snapshot.
  }

  void _onForegroundEntered() {
    final background = ref.read(focusBackgroundProvider);
    if (!background.hasSnapshot) return;
    final current = state.asData?.value;
    final remaining = background.adjustedRemainingWithFallback(0);
    background.clearSnapshot();
    if (current == null || current.timerStatus != TimerStatus.running) return;
    if (remaining <= 0) {
      unawaited(_complete(current));
    } else if (remaining < current.remainingSeconds) {
      ref.read(focusUseCaseProvider).startTimer(totalSeconds: remaining);
    }
  }

  Future<void> _complete(FocusSessionEntity current) async {
    if (!_account.active ||
        !current.isActive ||
        state.asData?.value.id != current.id) {
      return;
    }
    final version = _version;
    final due = _deadline;
    final now = clock.now();
    final completed = current.copyWith(
      timerStatus: TimerStatus.completed,
      completedAt: due != null && due.isBefore(now) ? due : now,
      remainingSeconds: 0,
      clearPausedAt: true,
    );
    state = AsyncData(completed);
    ref.read(focusUseCaseProvider).stopTimer();
    ref.read(focusBackgroundProvider).clearSnapshot();
    await _persist(completed);
    if (!_current(version) || state.asData?.value.id != completed.id) return;
    _checkpoint = null;
    _credit(completed);
    if (completed.isFocusSession) {
      if (ref.read(notificationsEnabledProvider)) _sendCompletionNotification();
      if (ref.read(hapticEnabledProvider)) HapticService.heavyImpact();
      final flow = ref.read(groupFlowProvider);
      if (flow.flowState == FlowState.focus &&
          flow.currentTask?.id == completed.taskId) {
        ref
            .read(groupFlowProvider.notifier)
            .onFocusCompleted(completed.durationMinutes);
      }
    }
    if (_current(version) && state.asData?.value.id == completed.id) {
      resetSession();
    }
  }

  void _credit(FocusSessionEntity completed) {
    if (completed.isFocusSession) {
      ref
          .read(userProgressProvider.notifier)
          .addFocusSession(
            completedMinutes: completed.durationMinutes,
            isFocusSession: true,
          );
      if (ref.read(notificationsEnabledProvider)) {
        final scheduler = ref.read(reminderSchedulerProvider);
        unawaited(
          bestEffort('Cancel streak warning', scheduler.cancelStreakWarning),
        );
      }
    }
    if (completed.taskId != null) {
      ref.read(taskRevisionProvider.notifier).state++;
    }
    ref.read(sessionRevisionProvider.notifier).state++;
    unawaited(ref.read(cloudSyncServiceProvider).pushPending(completed.userId));
  }

  void _sendCompletionNotification() {
    final loc = ref.read(appLocalizationsProvider);
    final service = ref.read(notificationServiceProvider);
    unawaited(
      bestEffort(
        'Notify focus completion',
        () => service.show(
          id: NotificationId.focusCompletion,
          title: loc.focusCompletedTitle,
          body: loc.focusCompletedBody,
          payload: const NotificationPayload(screen: 'stats'),
        ),
      ),
    );
    unawaited(
      WindowsNotificationService.instance.show(
        title: loc.focusCompletedTitle,
        body: loc.focusCompletedBody,
      ),
    );
  }

  Future<void> startSession({
    String? taskId,
    int? durationMinutes,
    bool isFocusSession = true,
    bool keepTaskOpen = false,
  }) async {
    final version = _version;
    if (!_current(version)) return;
    final requested = ref.read(groupFlowProvider);
    if (requested.isActive &&
        (requested.flowState != FlowState.focus ||
            requested.currentTask?.id != taskId)) {
      return;
    }
    if (state.isLoading) {
      try {
        await future;
      } catch (_) {
        // The provider's load error is already visible with a retry action.
        return;
      }
    }
    if (!_current(version) ||
        state.asData?.value.timerStatus != TimerStatus.idle) {
      return;
    }
    final flow = ref.read(groupFlowProvider);
    if (requested.isActive != flow.isActive ||
        (flow.isActive &&
            (!identical(requested.tasks, flow.tasks) ||
                flow.phase != FlowState.focus ||
                flow.currentTask?.id != taskId))) {
      return;
    }

    final int minutes = durationMinutes ?? ref.read(focusPresetMinutesProvider);
    if (minutes < 1 || minutes > 180) return;
    final manager = isFocusSession
        ? ref.read(fortressSessionManagerProvider)
        : null;
    final now = manager?.nextStart ?? clock.now();
    final started = FocusSessionEntity(
      id: const Uuid().v4(),
      userId: _account.userId,
      taskId: taskId,
      durationMinutes: minutes,
      remainingSeconds: minutes * 60,
      timerStatus: TimerStatus.running,
      startedAt: now,
      isFocusSession: isFocusSession,
      // Group Flow is still single-round per entry; plain timers are unchanged.
      keepTaskOpen:
          keepTaskOpen && taskId != null && isFocusSession && !flow.isActive,
    );
    _deadline = now.add(Duration(minutes: minutes));
    state = AsyncData(started);
    HapticService.mediumIf(ref.read(hapticEnabledProvider));
    ref
        .read(focusUseCaseProvider)
        .startTimer(totalSeconds: started.remainingSeconds);
    final write = _persist(started);
    final groupRun = _groupRun;
    final groupWrite = flow.isActive && groupRun != null
        ? bestEffort(
            'Save active group',
            () => groupRun.save(flow, sessionId: started.id),
          )
        : null;
    if (flow.isPaused) _pauseTimer();
    // The display, platform lock and network timestamp share the same start.
    // Saving a checkpoint can wait on another local transaction. On failure,
    // _persist releases this lock and cancels the matching group.
    if (manager != null) {
      final device = ref.read(currentDeviceIdProvider);
      unawaited(
        bestEffort(
          'Sync focus start',
          () => manager.startSession(
            taskId: taskId ?? '',
            durationMinutes: minutes,
            deviceId: device,
            startedAt: now,
          ),
        ),
      );
      if (_current(version)) {
        await _openOverlay(started.id, grouped: flow.isActive);
      }
    }
    await write;
    if (groupWrite != null) await groupWrite;
  }

  Future<void> _openOverlay(String id, {required bool grouped}) async {
    final current = state.asData?.value;
    if (current == null || current.id != id || !current.isActive) return;
    final platform = ref.read(fortressPlatformProvider);
    final paused = current.timerStatus == TimerStatus.paused;
    if (grouped) {
      final flow = ref.read(groupFlowProvider);
      if (flow.phase != FlowState.focus ||
          flow.currentTask?.id != current.taskId) {
        return;
      }
      await bestEffort(
        'Start group overlay',
        () => platform.startGroupFortress(
          remainingSeconds: current.remainingSeconds,
          paused: paused,
          sessionId: id,
        ),
      );
    } else {
      await bestEffort(
        'Start focus overlay',
        () => platform.startFortress(
          durationMinutes: current.durationMinutes,
          remainingSeconds: current.remainingSeconds,
          paused: paused,
          sessionId: id,
        ),
      );
    }
  }

  /// A native finish can arrive before Flutter's next tick after suspension.
  /// Only accept the current running lock, at its actual deadline.
  void finishFromOverlay(String sessionId) {
    final current = state.asData?.value;
    final due = _deadline;
    if (current == null ||
        !current.isFocusSession ||
        current.id != sessionId ||
        current.timerStatus != TimerStatus.running ||
        due == null) {
      return;
    }
    if (clock.now().isBefore(due) && current.remainingSeconds > 1) return;
    unawaited(_complete(current));
  }

  Future<void> pauseSession() async {
    if (!_account.active) return;
    if (ref.read(groupFlowProvider).isActive) {
      ref.read(groupFlowProvider.notifier).pause();
    } else {
      _pauseTimer();
    }
    await _writes;
  }

  Future<void> resumeSession() async {
    if (!_account.active) return;
    if (ref.read(groupFlowProvider).isActive) {
      ref.read(groupFlowProvider.notifier).resume();
    } else {
      _resumeTimer();
    }
    await _writes;
  }

  void _pauseTimer() {
    final current = state.asData?.value;
    if (current == null || current.timerStatus != TimerStatus.running) return;
    final background = ref.read(focusBackgroundProvider);
    final adjusted = background.adjustedRemainingWithFallback(
      current.remainingSeconds,
    );
    background.clearSnapshot();
    final useCase = ref.read(focusUseCaseProvider);
    useCase.pauseTimer();
    if (state.asData?.value.timerStatus != TimerStatus.running) return;
    final remaining = min(adjusted, useCase.remainingSeconds);
    if (remaining <= 0) {
      unawaited(_complete(current));
      return;
    }
    _deadline = null;
    final paused = current.copyWith(
      remainingSeconds: remaining,
      timerStatus: TimerStatus.paused,
      pausedAt: clock.now(),
    );
    state = AsyncData(paused);
    _syncPause(paused);
    unawaited(_persist(paused));
  }

  void _resumeTimer() {
    final current = state.asData?.value;
    if (current == null || current.timerStatus != TimerStatus.paused) return;
    final useCase = ref.read(focusUseCaseProvider);
    _deadline = clock.now().add(Duration(seconds: current.remainingSeconds));
    final running = current.copyWith(
      timerStatus: TimerStatus.running,
      clearPausedAt: true,
    );
    state = AsyncData(running);
    if (useCase.timerStatus == TimerStatus.paused &&
        useCase.remainingSeconds == current.remainingSeconds) {
      useCase.resumeTimer();
    } else {
      useCase.startTimer(totalSeconds: current.remainingSeconds);
    }
    _syncPause(running);
    unawaited(_persist(running));
  }

  void _syncPause(FocusSessionEntity session) {
    if (!session.isFocusSession) return;
    unawaited(
      bestEffort(
        'Sync focus pause',
        () => ref
            .read(fortressSessionManagerProvider)
            .updateTimer(
              paused: session.timerStatus == TimerStatus.paused,
              remainingSeconds: session.remainingSeconds,
            ),
      ),
    );
    if (ref.read(groupFlowProvider).isActive) return;
    final platform = ref.read(fortressPlatformProvider);
    unawaited(
      bestEffort(
        'Update focus overlay',
        () => platform.setGroupTimerPaused(
          paused: session.timerStatus == TimerStatus.paused,
          isBreak: false,
        ),
      ),
    );
  }

  void terminateSession({required bool forceAbort}) {
    final current = state.asData?.value;
    if (!_account.active || current == null || !current.isActive) return;
    if (forceAbort) {
      resetSession();
    } else {
      unawaited(_complete(current));
    }
  }

  void _stopLock(FocusSessionEntity current, SessionEndReason reason) {
    if (!current.isFocusSession) return;
    final manager = ref.read(fortressSessionManagerProvider);
    unawaited(bestEffort('End focus lock', () => manager.endSession(reason)));
  }

  FocusInterruption? _captureInterruption(
    FocusSessionEntity current,
    SessionEndReason? reason,
  ) {
    if (!current.isFocusSession || !current.isActive ||
        (reason != null && reason != SessionEndReason.userStopped &&
            reason != SessionEndReason.passwordExit &&
            reason != SessionEndReason.remote)) {
      return null;
    }
    final planned = current.durationMinutes * 60;
    final endedAt = clock.now();
    var remaining = current.remainingSeconds.clamp(0, planned);
    if (current.timerStatus == TimerStatus.running) {
      // A UI tick can be stale after backgrounding or a slow callback. The
      // current running deadline excludes pauses; paused sessions must not
      // accumulate wall time while not focused.
      final deadline = _deadline;
      if (deadline != null) {
        final micros = deadline.difference(endedAt).inMicroseconds;
        final seconds = ((micros + Duration.microsecondsPerSecond - 1) ~/
            Duration.microsecondsPerSecond).clamp(0, planned);
        remaining = min(remaining, seconds);
      }
    }
    // An already expired timer is not evidence of an early interruption.
    if (remaining <= 0) return null;
    return FocusInterruption(sessionId: current.id, endedAt: endedAt,
      plannedSeconds: planned, activeSeconds: planned - remaining);
  }

  Future<void> resetSession({SessionEndReason? reason}) async {
    final current = state.asData?.value;
    if (!_account.active ||
        current == null ||
        current.userId != _account.userId ||
        current.timerStatus == TimerStatus.idle) {
      return;
    }
    // Sample before reset clears the deadline and before cancelling the group.
    final interruption = _captureInterruption(current, reason);
    final flow = ref.read(groupFlowProvider);
    if (flow.phase == FlowState.focus &&
        flow.currentTask?.id == current.taskId) {
      ref.read(groupFlowProvider.notifier).cancel();
    }
    ref.read(focusBackgroundProvider).clearSnapshot();
    final useCase = ref.read(focusUseCaseProvider);
    useCase.resetTimer();
    _deadline = null;
    _checkpoint = null;
    state = AsyncData(_idle());

    if (ref.read(groupFlowProvider).phase == FlowState.break_) {
      _stopLock(current, SessionEndReason.groupFlowEnd);
    } else {
      _stopLock(
        current,
        reason ??
            (current.timerStatus == TimerStatus.completed
                ? SessionEndReason.completed
                : SessionEndReason.userStopped),
      );
    }
    // Recording is optional and local. Never make a password exit, stop or
    // lock release wait for a reflection reason or history storage.
    if (interruption != null) {
      unawaited(bestEffort('Record optional focus interruption', () async {
        await ref.read(focusInterruptionHistoryProvider.notifier)
            .record(interruption);
      }));
    }
    if (current.isActive) {
      final version = _version;
      final idleId = state.requireValue.id;
      try {
        await _enqueue(() => useCase.deleteSession(id: current.id));
      } catch (error, trace) {
        if (_current(version) && state.asData?.value.id == idleId) {
          state = AsyncError(error, trace);
        }
      }
    }
  }
}

final focusProvider = AsyncNotifierProvider<FocusNotifier, FocusSessionEntity>(
  FocusNotifier.new,
);
