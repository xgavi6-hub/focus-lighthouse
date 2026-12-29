import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

enum SessionEndReason {
  completed,
  userStopped,
  passwordExit,
  groupFlowEnd,
  heartbeatLost,
  remote,
}

final fortressSessionManagerProvider = Provider<FortressSessionManager>((ref) {
  final manager = FortressSessionManager._(
    ref,
    ref.watch(accountSessionProvider),
  );
  ref.onDispose(manager.dispose);
  return manager;
});

/// Tracks one locally started lock. Network writes run in start order, while
/// local timers and overlays remain usable without a network connection.
class FortressSessionManager {
  final Ref _ref;
  final AccountSession _account;
  Timer? _heartbeat;
  ProviderSubscription<AsyncValue<FortressState>>? _recovery;
  // A local overlay can outlive its server row. Its exit must still close the
  // local window, even when another device now owns the account's row.
  FortressSessionEntity? _local;
  FortressSessionEntity? _published;
  FortressSessionEntity? _sampled;
  Future<void> _sending = Future.value();
  DateTime? _lastStart;
  Future<void> _publishing = Future.value();
  bool _disposed = false;

  FortressSessionManager._(this._ref, this._account);

  bool get _current => !_disposed && _account.active;
  bool get isActive => _current && _local != null;

  bool owns(FortressSessionEntity session) =>
      _current &&
      session.lockId != null &&
      _published?.lockId == session.lockId;

  /// Allocate one timestamp for both the Isar checkpoint and the cloud row.
  /// Two starts in one clock tick must still be distinct lock generations.
  DateTime get nextStart {
    final now = clock.now();
    final previous = _lastStart;
    return previous != null && !now.isAfter(previous)
        ? previous.add(const Duration(microseconds: 1))
        : now;
  }

  Future<void> startSession({
    required String taskId,
    required int durationMinutes,
    required String deviceId,
    DateTime? startedAt,
  }) {
    if (!_current) return Future.value();
    final start = _lastStart = startedAt ?? nextStart;
    _cancelRecovery();
    _heartbeat?.cancel();
    final session = FortressSessionEntity(
      isActive: true,
      startedByDeviceId: deviceId,
      startedAt: start.toUtc(),
      taskId: taskId,
      durationMinutes: durationMinutes,
    );
    _local = session;
    _published = null;
    _sampled = null;
    _publishing = _publishing.then(
      (_) => bestEffort('Publish focus lock', () async {
        if (!_current || !identical(_local, session)) return;
        final useCase = _ref.read(fortressUseCaseProvider);
        await useCase.startSession(userId: _account.userId, session: session);
        if (!_current) return;
        if (!identical(_local, session)) {
          // An end was requested during the write. Only release that exact row.
          await _release(session);
          return;
        }
        _startHeartbeats(session);
      }),
    );
    return _publishing;
  }

  /// Resume only the exact, still-live row created by this installation.
  /// A fresh upsert here could overwrite a newer lock on another device.
  void restoreSession(FocusSessionEntity local) {
    final start = local.startedAt;
    if (!_current ||
        _local != null ||
        local.userId != _account.userId ||
        !local.isFocusSession ||
        !local.isActive ||
        local.remainingSeconds <= 0 ||
        start == null) {
      return;
    }
    final device = _ref.read(currentDeviceIdProvider);
    if (device.isEmpty) return;
    _lastStart = start;
    final expected = FortressSessionEntity(
      isActive: true,
      startedByDeviceId: device,
      startedAt: start.toUtc(),
      taskId: local.taskId ?? '',
      durationMinutes: local.durationMinutes,
    );
    _local = expected;
    // Capture the clock now. Pause/resume can replace this sample while the
    // first successful refresh is pending, without delaying the local timer.
    unawaited(
      updateTimer(
        paused: local.timerStatus == TimerStatus.paused,
        remainingSeconds: local.remainingSeconds,
      ),
    );

    void confirm(AsyncValue<FortressState> value) {
      final state = value.asData?.value;
      if (!_current ||
          !identical(_local, expected) ||
          state == null ||
          !state.isSynced) {
        return;
      }
      _cancelRecovery();
      final remote = state.remoteSession;
      final lastBeat = remote?.lastSyncAt;
      final now = clock.now();
      if (state.currentDeviceId != device ||
          remote == null ||
          remote.lockId != expected.lockId ||
          remote.taskId != expected.taskId ||
          remote.durationMinutes != expected.durationMinutes ||
          lastBeat == null ||
          now.difference(lastBeat) >= const Duration(seconds: 30) ||
          remote.remainingAt(now) == 0) {
        // Local controls still need to close this overlay. Leave the cloud
        // row untouched and never attach to a later lock.
        return;
      }
      _startHeartbeats(expected);
    }

    _recovery = _ref.listen(fortressProvider, (_, next) => confirm(next));
    confirm(_recovery!.read());
  }

  void _cancelRecovery() {
    _recovery?.close();
    _recovery = null;
  }

  void _startHeartbeats(FortressSessionEntity session) {
    _published = session;
    if (_sampled != null) unawaited(_sendHeartbeat(session));
    _heartbeat = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_current || !identical(_local, session)) return;
      unawaited(_sendHeartbeat(session));
    });
  }

  /// Keep a transition that precedes the first network acknowledgement.
  /// Resume and pause share one ordered queue with the periodic heartbeats.
  Future<void> updateTimer({
    required bool paused,
    required int remainingSeconds,
  }) {
    final session = _local;
    if (!_current || session == null || remainingSeconds < 1) {
      return Future.value();
    }
    _sampled = session.copyWith(
      timerSample: (
        sampledAt: clock.now().toUtc(),
        remainingSeconds: remainingSeconds,
        paused: paused,
      ),
    );
    return _published == null ? Future.value() : _sendHeartbeat(session);
  }

  Future<void> _sendHeartbeat(FortressSessionEntity session) {
    final sampled = _sampled;
    return _sending = _sending.then(
      (_) => bestEffort('Update lock heartbeat', () async {
        if (!_current ||
            !identical(_published, session) ||
            !identical(_sampled, sampled)) {
          return;
        }
        await _ref
            .read(fortressUseCaseProvider)
            .heartbeat(userId: _account.userId, session: sampled ?? session)
            .timeout(const Duration(seconds: 10));
      }),
    );
  }

  Future<void> _release(FortressSessionEntity session) => bestEffort(
    'Sync fortress exit',
    () => _ref
        .read(fortressUseCaseProvider)
        .endSession(userId: _account.userId, session: session)
        .timeout(const Duration(seconds: 3)),
  );

  Future<void> endRemoteSession(String? verifiedId) async {
    if (!_current || verifiedId == null) return;
    final state = _ref.read(fortressProvider).asData?.value;
    final remote = state?.remoteSession;
    if (state?.isLocked != true ||
        remote == null ||
        remote.lockId != verifiedId) {
      return;
    }
    final platform = _ref.read(fortressPlatformProvider);
    unawaited(bestEffort('Close remote fortress', platform.stopFortress));
    await _release(remote);
  }

  Future<void> endSession(SessionEndReason reason) async {
    if (!_current) return;
    // A reset can precede the initial refresh. The conditional release only
    // matches this user's active row with this device and exact start time.
    final target = _recovery != null ? _local : _published;
    _cancelRecovery();
    if (_local == null &&
        _ref.exists(fortressProvider) &&
        _ref.read(fortressProvider).asData?.value.isLocked == true) {
      return;
    }
    _heartbeat?.cancel();
    _heartbeat = null;
    _local = null;
    _published = null;
    _sampled = null;

    if (reason != SessionEndReason.groupFlowEnd) {
      final platform = _ref.read(fortressPlatformProvider);
      unawaited(bestEffort('Stop local fortress', platform.stopFortress));
    }
    if (reason == SessionEndReason.remote) return;
    if (target != null) await _release(target);
  }

  void dispose() {
    _disposed = true;
    _cancelRecovery();
    _local = null;
    _published = null;
    _sampled = null;
    _heartbeat?.cancel();
  }
}
