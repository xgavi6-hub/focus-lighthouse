import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/windows_notification_service.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';

/// Controls fortress overlay show/hide and break timer start/stop.
///
/// Kept alive by watching in AppShell. Delegates platform-specific
/// actions to [fortressPlatformProvider] (Android → native, Windows → Dart).
final fortressOverlayControllerProvider = Provider<FortressOverlayController>(
  (ref) => FortressOverlayController._(ref).._init(),
);

class FortressOverlayController {
  final Ref _ref;
  StreamSubscription? _breakSub;
  Timer? _debounce;

  FortressOverlayController._(this._ref) {
    _ref.onDispose(dispose);
  }

  void _init() {
    _watchLockStatus();
    _watchBreakFlow();
  }

  // --------------- Fortress overlay ---------------

  void _watchLockStatus() {
    _ref.listen(fortressProvider, (prev, next) {
      // ── Originating device: immediate check (no debounce) ──
      // This must fire synchronously on the first detection, before the
      // debounce timer eats the prevActive→nowInactive transition.
      final prevSession = prev?.valueOrNull?.remoteSession;
      final nextSession = next.valueOrNull?.remoteSession;
      final deviceId = _ref.read(currentDeviceIdProvider);

      final prevActive = prevSession?.isActive ?? false;
      final nowInactive = nextSession == null || !nextSession.isActive;
      final mySession = prevSession?.startedByDeviceId == deviceId;

      if (prevActive && nowInactive && mySession) {
        final platform = _ref.read(fortressPlatformProvider);
        platform.stopFortress();
        _ref.read(focusProvider.notifier).resetSession();
        final flow = _ref.read(groupFlowProvider);
        if (flow.isActive) {
          _ref.read(groupFlowProvider.notifier).cancel();
        }
        WindowsNotificationService.instance.show(
          title: 'Focus Lighthouse',
          body: '专注同步已结束',
        );
      }

      // ── Remote device: debounced overlay show/hide ──
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), () {
        final state = next.valueOrNull;
        if (state == null) return;
        final prevState = prev?.valueOrNull;
        final platform = _ref.read(fortressPlatformProvider);
        final session = state.remoteSession;
        final prevSession = prevState?.remoteSession;
        final prevLocked = prevState?.isLocked ?? false;

        // Start only on transition: unlocked → locked
        if (!prevLocked && state.isLocked &&
            session?.startedByDeviceId != deviceId) {
          platform.startFortress(
            durationMinutes: session?.durationMinutes ?? 25,
          );
          WindowsNotificationService.instance.show(
            title: 'Focus Lighthouse',
            body: '专注同步开始 — ${session?.durationMinutes ?? 25} 分钟',
          );
        // Stop only on transition: locked → unlocked
        } else if (prevLocked && !state.isLocked) {
          platform.stopFortress();
          WindowsNotificationService.instance.show(
            title: 'Focus Lighthouse',
            body: '专注同步已结束',
          );
        // Session still locked but task changed (group flow next task).
        // Restart the overlay with the new duration so the remote device
        // shows the correct timer for the current task.
        } else if (prevLocked && state.isLocked &&
            session?.taskId != prevSession?.taskId &&
            session?.startedByDeviceId != deviceId) {
          platform.stopFortress();
          platform.startFortress(
            durationMinutes: session?.durationMinutes ?? 25,
          );
        }
      });
    });
  }

  // --------------- Break timer ---------------

  void _watchBreakFlow() {
    _ref.listen(groupFlowProvider, (prev, next) async {
      if (prev == null) return;
      final platform = _ref.read(fortressPlatformProvider);
      final p = prev;
      final n = next;

      if (p.flowState != FlowState.break_ && n.flowState == FlowState.break_) {
        // Create listener FIRST so onListen fires before native service starts
        _breakSub ??= platform.breakTimerTick.listen((remaining) {
          // ignore: avoid_print
          print('[BREAK TICK] remaining=$remaining');
          if (remaining == 0) {
            final flow = _ref.read(groupFlowProvider);
            // ignore: avoid_print
            print('[BREAK END] flowState=${flow.flowState}');
            if (flow.flowState == FlowState.break_) {
              _ref.read(groupFlowProvider.notifier).onBreakCompleted();
            }
          }
        });
        platform.stopFortress(); // close focus overlay
        // Brief delay so native stopFortress finishes before startBackgroundTimer
        await Future.delayed(const Duration(milliseconds: 100));
        platform.startBreakTimer(durationMinutes: n.breakDurationMinutes);
        WindowsNotificationService.instance.show(
          title: 'Focus Lighthouse',
          body: '休息时间 — ${n.breakDurationMinutes} 分钟',
        );
      } else if (p.flowState == FlowState.break_ && n.flowState != FlowState.break_) {
        platform.stopBreakTimer();
        _breakSub?.cancel();
        _breakSub = null; // reset so next break re-creates the subscription
        WindowsNotificationService.instance.show(
          title: 'Focus Lighthouse',
          body: '休息结束',
        );
      }
    });
  }

  void dispose() {
    _debounce?.cancel();
    _breakSub?.cancel();
  }
}
