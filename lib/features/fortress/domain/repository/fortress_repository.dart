import 'dart:async';
import '../entities/device_binding_entity.dart';
import '../entities/fortress_session_entity.dart';

abstract class FortressRepository {
  /// Stream of the active fortress session. Emits null when no session.
  Stream<FortressSessionEntity?> watchActiveSession(String userId);

  /// Stream of all bound devices for the user.
  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId);

  /// Binds the current device to the user.
  Future<void> bindDevice({
    required String userId,
    required DeviceBindingEntity device,
  });

  /// Removes a device binding.
  Future<void> unbindDevice({
    required String userId,
    required String deviceId,
  });

  /// Returns the current fortress session (or null if none).
  Future<FortressSessionEntity?> getActiveSession(String userId);

  /// Starts a fortress session — propagated to all devices.
  Future<void> startSession({
    required String userId,
    required FortressSessionEntity session,
  });

  /// Updates only the same lock, even when a newer one has the same task.
  Future<void> endSession({
    required String userId,
    required FortressSessionEntity session,
  });

  Future<void> heartbeat({
    required String userId,
    required FortressSessionEntity session,
  });

  /// Requests an emergency unlock from the locking device.
  Future<void> requestEmergencyUnlock({
    required String userId,
    required String deviceId,
    required String reason,
  });

  /// Stream of connection status.
  Stream<bool> get connectionStatus;
}
