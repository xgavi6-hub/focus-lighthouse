import 'dart:async';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/features/fortress/domain/repository/fortress_repository.dart';

class FortressRepositoryImpl implements FortressRepository {
  final FortressSyncService _syncService;

  FortressRepositoryImpl(this._syncService);

  @override
  Stream<FortressSessionEntity?> watchActiveSession(String userId) {
    return _syncService.watchActiveSession(userId);
  }

  @override
  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId) {
    return _syncService.watchBoundDevices(userId);
  }

  @override
  Future<void> bindDevice({
    required String userId,
    required DeviceBindingEntity device,
  }) {
    return _syncService.bindDevice(userId: userId, device: device);
  }

  @override
  Future<void> unbindDevice({
    required String userId,
    required String deviceId,
  }) {
    return _syncService.unbindDevice(userId: userId, deviceId: deviceId);
  }

  @override
  Future<FortressSessionEntity?> getActiveSession(String userId) {
    return _syncService.getActiveSession(userId);
  }

  @override
  Future<void> startSession({
    required String userId,
    required FortressSessionEntity session,
  }) {
    return _syncService.startSession(userId: userId, session: session);
  }

  @override
  Future<void> endSession({
    required String userId,
    required FortressSessionEntity session,
  }) {
    return _syncService.endSession(userId: userId, session: session);
  }

  @override
  Future<void> heartbeat({
    required String userId,
    required FortressSessionEntity session,
  }) {
    return _syncService.heartbeat(userId: userId, session: session);
  }

  @override
  Future<void> requestEmergencyUnlock({
    required String userId,
    required String deviceId,
    required String reason,
  }) {
    return _syncService.requestEmergencyUnlock(
      userId: userId,
      deviceId: deviceId,
      reason: reason,
    );
  }

  @override
  Stream<bool> get connectionStatus => _syncService.connectionStatus;
}
