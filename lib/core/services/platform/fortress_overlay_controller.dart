import 'dart:async';
import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/countdown_clock.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_android.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/core/services/windows_notification_service.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';

/// Controls fortress overlay show/hide and break timer start/stop.
///
/// Kept alive by watching in AppShell. Delegates platform-specific
/// actions to [fortressPlatformProvider] (Android → native, Windows → Dart).
final fortressOverlayControllerProvider = Provider<FortressOverlayController>(
  (ref) =>
      FortressOverlayController._(ref, ref.watch(accountSessionProvider))
        .._init(),
);

class FortressOverlayController {
  final Ref _ref;
  StreamSubscription<int>? _breakSub;
  StreamSubscription<Object?>? _focusSub;
  Timer? _breakStart;
  CountdownClock? _androidBreak;
  Timer? _debounce;
  String? _shownRemote;
  FortressTimerSample? _shownSample;
  Timer? _pausedLease;

  final AccountSession _account;
  bool _disposed = false;
  bool get _current => !_disposed && _account.active;

  FortressOverlayController._(this._ref, this._account) {
    _ref.onDispose(dispose);
  }

  void _init() {
    if (!_current) return;
    final platform = _ref.read(fortressPlatformProvider);
    if (platform is FortressPlatformAndroid) {
      _focusSub = platform.focusEvents.listen((action) {
        if (!_current) return;
        if (action.remote) {
          if (action.value == -1 && action.sessionId == _shownRemote) {
            unawaited(
              _ref
                  .read(fortressSessionManagerProvider)
                  .endRemoteSession(action.sessionId),
            );
          }
          return;
        }
        final current = _ref.read(focusProvider).asData?.value;
        if (current == null ||
            !current.isActive ||
            !current.isFocusSession ||
            current.id != action.sessionId) {
          return;
        }
        final focus = _ref.read(focusProvider.notifier);
        switch (action.value) {
          case -1:
            unawaited(
              focus.resetSession(reason: SessionEndReason.passwordExit),
            );
          case -2:
            unawaited(focus.pauseSession());
          case -3:
            unawaited(focus.resumeSession());
          case 0:
            focus.finishFromOverlay(current.id);
        }
      }, onError: (Object error) => reportFailure('Native focus event', error));
    }
    _watchLockStatus();
    _watchGroupFlow();
  }

  // --------------- Fortress overlay ---------------

  void _watchLockStatus() {
    ProviderSubscription<bool>? waitingForLocalEnd;
    void refreshRemote() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), () {
        if (!_current) return;
        final state = _ref.read(fortressProvider).asData?.value;
        if (state == null) return;
        final session = state.remoteSession;
        _pausedLease?.cancel();
        final local = _ref.exists(focusProvider)
            ? _ref.read(focusProvider).asData?.value
            : null;
        if (local != null && local.isActive && local.isFocusSession) {
          _shownRemote = null;
          // Another device may have taken over while this timer was offline.
          // Re-read its latest lock when the local overlay closes, even if no
          // further Realtime event arrives.
          if (state.isLocked) {
            waitingForLocalEnd ??= _ref.listen(
              focusProvider.select((value) {
                final timer = value.asData?.value;
                return timer != null && timer.isActive && timer.isFocusSession;
              }),
              (_, active) {
                if (!_current || active) return;
                waitingForLocalEnd?.close();
                waitingForLocalEnd = null;
                refreshRemote();
              },
            );
          }
          return;
        }
        final platform = _ref.read(fortressPlatformProvider);
        final key = session?.lockId;
        final now = clock.now();
        final remaining = session?.remainingAt(now) ?? 0;
        final sample = session?.timerSample;
        final paused = sample?.paused == true;
        final lease = session?.lastSyncAt
            ?.add(const Duration(seconds: 30))
            .difference(now);
        if (!state.isLocked ||
            key == null ||
            remaining == 0 ||
            (paused && lease == null) ||
            (lease != null && lease <= Duration.zero)) {
          if (_shownRemote == null) return;
          _shownRemote = null;
          unawaited(bestEffort('Close remote overlay', platform.stopFortress));
          _notify('专注同步已结束');
          return;
        }
        // A paused lock has no countdown of its own. Never leave it on top
        // indefinitely if the source or receiver loses the network.
        if (paused) {
          _pausedLease = Timer(
            lease! > const Duration(seconds: 30)
                ? const Duration(seconds: 30)
                : lease,
            () {
              if (!_current || _shownRemote != key || _shownSample != sample) {
                return;
              }
              final active = _ref.exists(focusProvider)
                  ? _ref.read(focusProvider).asData?.value
                  : null;
              _shownRemote = null;
              if (active?.isActive == true && active!.isFocusSession) return;
              unawaited(
                bestEffort(
                  'Expire paused remote overlay',
                  platform.stopFortress,
                ),
              );
            },
          );
        }
        final sameLock = _shownRemote == key;
        if (sameLock && _shownSample == sample) return;
        _shownRemote = key;
        _shownSample = sample;
        unawaited(
          bestEffort('Open remote overlay', () async {
            try {
              await platform.startFortress(
                durationMinutes: session!.durationMinutes!,
                remainingSeconds: remaining,
                paused: paused,
                remote: true,
                sessionId: key,
              );
            } catch (_) {
              if (_shownRemote == key && _shownSample == sample) {
                _shownRemote = null;
              }
              rethrow;
            }
          }),
        );
        if (!sameLock) _notify('专注同步开始，剩余 $remaining 秒');
      });
    }

    _ref.listen(fortressProvider, (prev, next) {
      if (!_current || next.asData == null) return;
      final before = prev?.asData?.value.remoteSession;
      final state = next.requireValue;
      final session = state.remoteSession;
      // A missing row can mean a heartbeat timed out. Only an explicit
      // release of the current local lock can cancel a running focus.
      if (before?.isActive == true &&
          session?.isActive == false &&
          before!.startedByDeviceId == state.currentDeviceId &&
          _ref.read(fortressSessionManagerProvider).owns(before)) {
        unawaited(
          _ref
              .read(focusProvider.notifier)
              .resetSession(reason: SessionEndReason.remote),
        );
      }

      refreshRemote();
    }, fireImmediately: true);
  }

  void _notify(String body) {
    if (!_ref.read(notificationsEnabledProvider)) return;
    unawaited(
      WindowsNotificationService.instance.show(
        title: 'Focus Lighthouse',
        body: body,
      ),
    );
  }

  // --------------- Break timer ---------------

  void _onBreakTick(int seconds) {
    // Both sources report absolute seconds left. The group accepts a smaller
    // value only while in an active break, so duplicates cannot advance twice.
    if (_current) _ref.read(groupFlowProvider.notifier).onBreakTick(seconds);
  }

  void _watchGroupFlow() {
    _ref.listen(groupFlowProvider, (before, next) {
      final prev = before ?? const GroupFlowState();
      if (!_current || prev.flowState == next.flowState) return;
      final platform = _ref.read(fortressPlatformProvider);
      final inBreak = next.phase == FlowState.break_;
      if (prev.phase == FlowState.focus &&
          next.flowState == FlowState.completed) {
        unawaited(bestEffort('Close group overlay', platform.stopFortress));
      }
      if (prev.phase == FlowState.break_ && !inBreak) {
        _breakStart?.cancel();
        _breakSub?.cancel();
        _breakSub = null;
        _androidBreak?.cancel();
        _androidBreak = null;
        unawaited(bestEffort('Stop break timer', platform.stopBreakTimer));
        if (next.flowState == FlowState.focus) {
          _notify('休息结束');
        }
      }

      if (inBreak && _breakSub == null) {
        _breakStart?.cancel();
        if (prev.phase != FlowState.break_) {
          unawaited(bestEffort('Close group overlay', platform.stopFortress));
        }
        if (next.isPaused) return;
        // Wait for the previous Android service to release its overlay. A
        // pause/cancel during this delay must not start a second countdown.
        _breakStart = Timer(const Duration(milliseconds: 100), () {
          if (!_current ||
              _ref.read(groupFlowProvider).flowState != FlowState.break_) {
            return;
          }
          _breakSub = platform.breakTimerTick.listen(
            _onBreakTick,
            onError: (Object error) =>
                reportFailure('Break timer event', error),
          );
          if (platform is FortressPlatformAndroid) {
            // Android may deny a foreground service, or stop delivering ticks
            // after startup. Keep the group usable while Flutter is alive.
            _androidBreak = CountdownClock(_onBreakTick)
              ..start(Duration(seconds: next.breakRemainingSeconds));
          }
          unawaited(
            bestEffort(
              'Start break timer',
              () => platform.startBreakTimer(
                durationMinutes: next.breakDurationMinutes,
                remainingSeconds: next.breakRemainingSeconds,
              ),
            ),
          );
          _notify('休息时间，${next.breakDurationMinutes} 分钟');
        });
      } else if (prev.phase == next.phase && prev.isPaused != next.isPaused) {
        if (inBreak) {
          if (next.isPaused) {
            _androidBreak?.pause();
          } else {
            _androidBreak?.resume();
          }
        }
        unawaited(
          bestEffort(
            'Update group timer',
            () => platform.setGroupTimerPaused(
              paused: next.isPaused,
              isBreak: inBreak,
            ),
          ),
        );
      }
    }, fireImmediately: true);
  }

  void dispose() {
    _disposed = true;
    _focusSub?.cancel();
    _debounce?.cancel();
    _pausedLease?.cancel();
    _breakStart?.cancel();
    _androidBreak?.cancel();
    _breakSub?.cancel();
  }
}
