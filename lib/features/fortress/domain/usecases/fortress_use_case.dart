import '../entities/device_binding_entity.dart';
import '../entities/fortress_session_entity.dart';
import '../repository/fortress_repository.dart';

class FortressUseCase {
  final FortressRepository _repository;

  const FortressUseCase(this._repository);

  // ── Session monitoring ──

  Stream<FortressSessionEntity?> watchActiveSession(String userId) {
    return _repository.watchActiveSession(userId);
  }

  // ── Device management ──

  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId) {
    return _repository.watchBoundDevices(userId);
  }

  Future<void> bindDevice({
    required String userId,
    required DeviceBindingEntity device,
  }) {
    return _repository.bindDevice(userId: userId, device: device);
  }

  Future<void> unbindDevice({
    required String userId,
    required String deviceId,
  }) {
    return _repository.unbindDevice(userId: userId, deviceId: deviceId);
  }

  // ── Session control (called by the device that starts/stops focus) ──

  Future<FortressSessionEntity?> getActiveSession({required String userId}) {
    return _repository.getActiveSession(userId);
  }

  Future<void> startSession({
    required String userId,
    required FortressSessionEntity session,
  }) {
    return _repository.startSession(userId: userId, session: session);
  }

  Future<void> endSession({
    required String userId,
    required FortressSessionEntity session,
  }) {
    return _repository.endSession(userId: userId, session: session);
  }

  Future<void> heartbeat({
    required String userId,
    required FortressSessionEntity session,
  }) {
    return _repository.heartbeat(userId: userId, session: session);
  }

  // ── Emergency unlock ──

  Future<void> requestEmergencyUnlock({
    required String userId,
    required String deviceId,
    required String reason,
  }) {
    return _repository.requestEmergencyUnlock(
      userId: userId,
      deviceId: deviceId,
      reason: reason,
    );
  }

  // ── Connection ──

  Stream<bool> get connectionStatus => _repository.connectionStatus;

  // ── Pure logic ──

  /// Determines if the lock should activate on this device.
  /// A device is locked when:
  /// - There is an active session
  /// - It was NOT started by this device
  /// - The session hasn't been emergency-unlocked
  static FortressLockStatus computeLockStatus({
    required FortressSessionEntity? session,
    required String currentDeviceId,
    required FortressLockStatus currentStatus,
  }) {
    if (session == null || !session.isActive) {
      return FortressLockStatus.idle;
    }

    // If this device started the session, don't lock it
    if (session.startedByDeviceId == currentDeviceId) {
      return FortressLockStatus.idle;
    }

    // If already emergency unlocked, maintain that state
    if (currentStatus == FortressLockStatus.emergencyUnlocked) {
      return FortressLockStatus.emergencyUnlocked;
    }

    return FortressLockStatus.locked;
  }

  /// Whether a device should be in the whitelist.
  /// By default, all bound and active devices are whitelisted.
  static bool isDeviceWhitelisted(
    String deviceId,
    List<DeviceBindingEntity> boundDevices,
  ) {
    return boundDevices.any(
      (d) => d.deviceId == deviceId && d.isActive,
    );
  }
}
