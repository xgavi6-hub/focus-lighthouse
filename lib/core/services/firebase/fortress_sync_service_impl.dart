import 'dart:async';
import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:focus_lighthouse/core/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service.dart';

class FortressSyncServiceImpl implements FortressSyncService {
  final SupabaseClient _client;
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  static const _tableDevices = 'device_bindings';
  bool _supportsTimerState = true;
  static const _tableSessions = 'fortress_sessions';
  static const _tableUnlocks = 'emergency_unlocks';

  FortressSyncServiceImpl({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  @override
  Future<void> initialize() async {
    _connectionController.add(true);
  }

  @override
  Stream<bool> get connectionStatus => _connectionController.stream;

  // A failed request is not an empty device list or an unlock. Report the
  // error separately and keep listening for a successful refresh.
  Stream<T> _watch<T>({
    required String userId,
    required String table,
    required String name,
    required Future<T> Function(String) fetch,
    bool poll = false,
  }) {
    final controller = StreamController<T>.broadcast();
    var revision = 0;

    Future<void> refresh() async {
      if (!controller.hasListener) return;
      final request = ++revision;
      try {
        final value = await fetch(userId).timeout(const Duration(seconds: 12));
        if (controller.hasListener && request == revision) {
          controller.add(value);
        }
      } catch (error, stack) {
        if (controller.hasListener && request == revision) {
          controller.addError(error, stack);
        }
      }
    }

    Timer? timer;
    RealtimeChannel? channel;
    controller.onListen = () {
      unawaited(refresh());
      if (poll) {
        timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
      }
      try {
        channel = _client
            .channel('$name-$userId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: table,
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'user_id',
                value: userId,
              ),
              callback: (_) => refresh(),
            )
            .subscribe();
      } catch (error) {
        reportFailure('Subscribe to fortress changes', error);
      }
    };
    controller.onCancel = () {
      ++revision;
      timer?.cancel();
      final active = channel;
      if (active != null) {
        unawaited(
          bestEffort('Unsubscribe from fortress changes', () async {
            await _client.removeChannel(active);
          }),
        );
      }
    };
    return controller.stream;
  }

  @override
  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId) => _watch(
    userId: userId,
    table: _tableDevices,
    name: 'devices',
    fetch: _fetchDevices,
  );

  Future<List<DeviceBindingEntity>> _fetchDevices(String userId) async {
    final data = await _client
        .from(_tableDevices)
        .select()
        .eq('user_id', userId);
    return data.map((row) {
      return DeviceBindingEntity(
        deviceId: row['device_id']?.toString() ?? '',
        deviceName: row['device_name']?.toString() ?? 'Unknown',
        platform: row['platform']?.toString() ?? 'unknown',
        addedAt:
            DateTime.tryParse(row['added_at']?.toString() ?? '') ??
            DateTime.now(),
        isActive: row['is_active'] as bool? ?? true,
      );
    }).toList();
  }

  @override
  Future<void> bindDevice({
    required String userId,
    required DeviceBindingEntity device,
  }) async {
    await _client.from(_tableDevices).upsert({
      'user_id': userId,
      'device_id': device.deviceId,
      'device_name': device.deviceName,
      'platform': device.platform,
      'added_at': device.addedAt.toIso8601String(),
      'is_active': device.isActive,
    });
  }

  @override
  Future<void> unbindDevice({
    required String userId,
    required String deviceId,
  }) async {
    await _client
        .from(_tableDevices)
        .delete()
        .eq('user_id', userId)
        .eq('device_id', deviceId);
  }

  @override
  Future<void> startSession({
    required String userId,
    required FortressSessionEntity session,
  }) async {
    await _client.from(_tableSessions).upsert({
      'user_id': userId,
      'is_active': true,
      'started_by_device_id': session.startedByDeviceId,
      'started_at': session.startedAt?.toUtc().toIso8601String(),
      'task_id': session.taskId,
      'duration_minutes': session.durationMinutes,
      'heartbeat_at': clock.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  @override
  Future<FortressSessionEntity?> getActiveSession(String userId) async {
    return _fetchSession(userId);
  }

  Future<void> _updateLock(
    String userId,
    FortressSessionEntity session,
    Map<String, dynamic> patch,
  ) async {
    final device = session.startedByDeviceId;
    final start = session.startedAt;
    if (userId.isEmpty || device == null || device.isEmpty || start == null) {
      throw StateError('Incomplete fortress session identity');
    }
    await _client
        .from(_tableSessions)
        .update(patch)
        .eq('user_id', userId)
        .eq('is_active', true)
        .eq('started_by_device_id', device)
        .eq('started_at', start.toUtc().toIso8601String());
  }

  @override
  Future<void> endSession({
    required String userId,
    required FortressSessionEntity session,
  }) => _updateLock(userId, session, {
    'is_active': false,
    'started_by_device_id': null,
    'started_at': null,
    'task_id': null,
    'duration_minutes': null,
    'heartbeat_at': null,
  });

  @override
  Future<void> heartbeat({
    required String userId,
    required FortressSessionEntity session,
  }) async {
    final sample = session.timerSample;
    final patch = <String, dynamic>{
      'heartbeat_at': clock.now().toUtc().toIso8601String(),
      if (sample != null && _supportsTimerState)
        'timer_state': {
          'lock_id': session.lockId,
          'sampled_at': sample.sampledAt.toUtc().toIso8601String(),
          'remaining_seconds': sample.remainingSeconds,
          'paused': sample.paused,
        },
    };
    try {
      await _updateLock(userId, session, patch);
    } on PostgrestException catch (error) {
      // Older deployments can still receive normal heartbeats until migrated.
      if (!patch.containsKey('timer_state') ||
          (error.code != 'PGRST204' && error.code != '42703') ||
          !error.message.contains('timer_state')) {
        rethrow;
      }
      _supportsTimerState = false;
      reportFailure('Fortress timer migration pending', error);
      patch.remove('timer_state');
      await _updateLock(userId, session, patch);
    }
  }

  @override
  Stream<FortressSessionEntity?> watchActiveSession(String userId) => _watch(
    userId: userId,
    table: _tableSessions,
    name: 'sessions',
    fetch: _fetchSession,
    poll: true,
  );

  Future<FortressSessionEntity?> _fetchSession(String userId) async {
    final data = await _client
        .from(_tableSessions)
        .select()
        .eq('user_id', userId)
        .maybeSingle();

    if (data == null) return null;

    var session = FortressSessionEntity(
      isActive: data['is_active'] as bool? ?? false,
      startedByDeviceId: data['started_by_device_id']?.toString(),
      startedAt: DateTime.tryParse(data['started_at']?.toString() ?? ''),
      taskId: data['task_id']?.toString(),
      durationMinutes: data['duration_minutes'] as int?,
    );
    if (!session.isActive) return session;
    final now = clock.now();
    if (session.lockId == null) return null;
    final heartbeat = DateTime.tryParse(data['heartbeat_at']?.toString() ?? '');
    if (heartbeat != null && now.difference(heartbeat).inSeconds >= 30) {
      return null;
    }
    // A legacy writer can reuse the row without clearing its predecessor's
    // snapshot. Only accept a sample tagged with this lock's exact identity.
    final snapshot = data['timer_state'];
    if (snapshot is Map && snapshot['lock_id'] == session.lockId) {
      final at = DateTime.tryParse(snapshot['sampled_at']?.toString() ?? '');
      final seconds = snapshot['remaining_seconds'];
      final paused = snapshot['paused'];
      if (at == null ||
          heartbeat == null ||
          seconds is! int ||
          paused is! bool ||
          at.isBefore(session.startedAt!) ||
          at.isAfter(heartbeat)) {
        return null;
      }
      session = session.copyWith(
        timerSample: (sampledAt: at, remainingSeconds: seconds, paused: paused),
      );
    }
    if (session.remainingAt(now) == 0) return null;
    return session.copyWith(lastSyncAt: heartbeat);
  }

  @override
  Future<void> requestEmergencyUnlock({
    required String userId,
    required String deviceId,
    required String reason,
  }) async {
    await _client.from(_tableUnlocks).insert({
      'user_id': userId,
      'device_id': deviceId,
      'from_device_id': deviceId,
      'reason': reason,
      'requested_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Stream<EmergencyUnlockRequest> watchEmergencyUnlocks(String userId) {
    final controller = StreamController<EmergencyUnlockRequest>.broadcast();

    final channel = _client
        .channel('unlocks-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: _tableUnlocks,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (!controller.isClosed) {
              controller.add(
                EmergencyUnlockRequest(
                  fromDeviceId:
                      record['from_device_id']?.toString() ?? 'unknown',
                  reason: record['reason']?.toString() ?? '',
                  requestedAt:
                      DateTime.tryParse(
                        record['requested_at']?.toString() ?? '',
                      ) ??
                      DateTime.now(),
                ),
              );
            }
          },
        )
        .subscribe();

    controller.onCancel = () => _client.removeChannel(channel);

    return controller.stream;
  }

  @override
  Future<void> clearEmergencyUnlock({
    required String userId,
    required String deviceId,
  }) async {
    await _client
        .from(_tableUnlocks)
        .delete()
        .eq('user_id', userId)
        .eq('device_id', deviceId);
  }

  @override
  void dispose() {
    _connectionController.close();
  }
}
