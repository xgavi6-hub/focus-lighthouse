import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// Why the session ended.
enum SessionEndReason { completed, userStopped, passwordExit, groupFlowEnd, heartbeatLost, remote }

/// Unified Fortress session lifecycle.
///
/// Rule: session state (Supabase) ALWAYS changes before overlay UI.
/// All end reasons flow through [endSession].
final fortressSessionManagerProvider = Provider<FortressSessionManager>((ref) {
  final m = FortressSessionManager._(ref).._init();
  ref.onDispose(m.dispose);
  return m;
});

class FortressSessionManager {
  final Ref _ref;
  Timer? _heartbeat;
  bool _active = false;

  FortressSessionManager._(this._ref);

  void _init() {
    // Remote unlock → stop local overlay
    _ref.listen(fortressProvider, (prev, next) {
      final p = prev?.valueOrNull;
      final n = next.valueOrNull;
      if (p != null && n != null && p.isLocked && !n.isLocked) {
        _ref.read(fortressPlatformProvider).stopFortress();
      }
    });
  }

  bool get isActive => _active;

  // ═══════════════════════ START ═══════════════════════

  /// Call when focus starts on THIS device.
  Future<void> startSession({
    required String taskId,
    required int durationMinutes,
    required String deviceId,
  }) async {
    final useCase = _ref.read(fortressUseCaseProvider);
    final userId = _ref.read(currentUserIdProvider);
    await useCase.startSession(
      userId: userId,
      session: FortressSessionEntity(
        isActive: true,
        startedByDeviceId: deviceId,
        startedAt: DateTime.now(),
        taskId: taskId,
        durationMinutes: durationMinutes,
      ),
    );
    _active = true;
    _startHeartbeat();
    // ignore: avoid_print
    print('[SESSION MGR] startSession OK');
  }

  // ═══════════════════════ END (all reasons) ═══════════════════════

  Future<void> endSession(SessionEndReason reason) async {
    // ignore: avoid_print
    print('[SESSION MGR] endSession called reason=$reason active=$_active');
    if (!_active) {
      // Active session originated on ANOTHER device (e.g. phone started,
      // Windows exits via password). Still must update Supabase so the
      // originating device sees active=false and stops its overlay.
      final userId = _ref.read(currentUserIdProvider);
      await _ref.read(fortressUseCaseProvider).endSession(userId: userId);
      await _ref.read(fortressPlatformProvider).stopFortress();
      return;
    }
    _stopHeartbeat();

    // 1. Supabase → all devices see active=false
    final useCase = _ref.read(fortressUseCaseProvider);
    final userId = _ref.read(currentUserIdProvider);
    await useCase.endSession(userId: userId);
    _active = false;

    // 2. Stop local overlay
    await _ref.read(fortressPlatformProvider).stopFortress();

    // ignore: avoid_print
    print('[FORTRESS] Session ended: $reason');
  }

  // ═══════════════════════ Heartbeat ═══════════════════════

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(seconds: 15), (_) => _poke());
  }

  void _stopHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = null;
  }

  Future<void> _poke() async {
    if (!_active) return; // Session already ended, skip queued heartbeat
    try {
      final userId = _ref.read(currentUserIdProvider);
      // Touch the row so updated_at stays fresh — prevents stale-session residue.
      await Supabase.instance.client
          .from('fortress_sessions')
          .update({'heartbeat_at': DateTime.now().toUtc().toIso8601String()})
          .eq('user_id', userId);
    } catch (_) {}
  }

  void dispose() => _stopHeartbeat();
}
