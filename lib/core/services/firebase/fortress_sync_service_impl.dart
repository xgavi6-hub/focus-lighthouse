import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:focus_lighthouse/core/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service.dart';

class FortressSyncServiceImpl implements FortressSyncService {
  final SupabaseClient _client;
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  static const _tableDevices = 'device_bindings';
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

  @override
  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId) {
    final controller = StreamController<List<DeviceBindingEntity>>.broadcast();

    // Fetch initial data
    _fetchDevices(userId).then((devices) {
      if (!controller.isClosed) controller.add(devices);
    });

    // Subscribe to realtime changes — only ONE onPostgresChanges call
    final channel = _client
        .channel('devices-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: _tableDevices,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) async {
            final devices = await _fetchDevices(userId);
            if (!controller.isClosed) controller.add(devices);
          },
        )
        .subscribe();

    controller.onCancel = () => channel.unsubscribe();

    return controller.stream;
  }

  Future<List<DeviceBindingEntity>> _fetchDevices(String userId) async {
    try {
      final data = await _client
          .from(_tableDevices)
          .select()
          .eq('user_id', userId);
      return data.map((row) {
        return DeviceBindingEntity(
          deviceId: row['device_id']?.toString() ?? '',
          deviceName: row['device_name']?.toString() ?? 'Unknown',
          platform: row['platform']?.toString() ?? 'unknown',
          addedAt: DateTime.tryParse(row['added_at']?.toString() ?? '') ?? DateTime.now(),
          isActive: row['is_active'] as bool? ?? true,
        );
      }).toList();
    } catch (_) {
      return [];
    }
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
      'started_at': session.startedAt?.toIso8601String(),
      'task_id': session.taskId,
      'duration_minutes': session.durationMinutes,
      'heartbeat_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  @override
  Future<FortressSessionEntity?> getActiveSession(String userId) async {
    return _fetchSession(userId);
  }

  @override
  Future<void> endSession({required String userId}) async {
    await _client.from(_tableSessions).upsert({
      'user_id': userId,
      'is_active': false,
      'started_by_device_id': null,
      'started_at': null,
      'task_id': null,
      'duration_minutes': null,
    }, onConflict: 'user_id');
  }

  @override
  Stream<FortressSessionEntity?> watchActiveSession(String userId) {
    final controller = StreamController<FortressSessionEntity?>.broadcast();

    _fetchSession(userId).then((session) {
      if (!controller.isClosed) controller.add(session);
    });

    final channel = _client
        .channel('sessions-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: _tableSessions,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) async {
            final session = await _fetchSession(userId);
            if (!controller.isClosed) controller.add(session);
          },
        )
        .subscribe();

    // Poll every 15s to detect heartbeat timeout (app killed / no Realtime push)
    final pollTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (controller.isClosed) return;
      final session = await _fetchSession(userId);
      if (!controller.isClosed) controller.add(session);
    });

    controller.onCancel = () {
      pollTimer.cancel();
      channel.unsubscribe();
    };

    return controller.stream;
  }

  Future<FortressSessionEntity?> _fetchSession(String userId) async {
    try {
      final data = await _client
          .from(_tableSessions)
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (data == null) return null;

      final isActive = data['is_active'] as bool? ?? false;
      if (isActive) {
        final hbStr = data['heartbeat_at']?.toString();
        final hbAt = hbStr != null ? DateTime.tryParse(hbStr) : null;
        if (hbAt != null) {
          // Heartbeat stale > 45s → treat as inactive (app killed / crashed)
          if (DateTime.now().toUtc().difference(hbAt).inSeconds > 30) {
            return null;
          }
        } else {
          // No heartbeat yet — fallback: check started_at + duration
          final startedStr = data['started_at']?.toString();
          final startedAt = startedStr != null ? DateTime.tryParse(startedStr) : null;
          final durationMins = data['duration_minutes'] as int? ?? 0;
          if (startedAt != null && durationMins > 0) {
            if (DateTime.now().difference(startedAt).inMinutes > durationMins + 1) {
              return null;
            }
          }
        }
      }

      return FortressSessionEntity(
        isActive: isActive,
        startedByDeviceId: data['started_by_device_id']?.toString(),
        startedAt: DateTime.tryParse(data['started_at']?.toString() ?? ''),
        taskId: data['task_id']?.toString(),
        durationMinutes: data['duration_minutes'] as int?,
      );
    } catch (_) {
      return null;
    }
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
              controller.add(EmergencyUnlockRequest(
                fromDeviceId: record['from_device_id']?.toString() ?? 'unknown',
                reason: record['reason']?.toString() ?? '',
                requestedAt: DateTime.tryParse(
                        record['requested_at']?.toString() ?? '') ??
                    DateTime.now(),
              ));
            }
          },
        )
        .subscribe();

    controller.onCancel = () => channel.unsubscribe();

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
