import 'dart:async';
import 'package:focus_lighthouse/core/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';

abstract class FortressSyncService {
  /// Stream of connected devices for a user.
  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId);

  /// Binds a device to the user.
  Future<void> bindDevice({
    required String userId,
    required DeviceBindingEntity device,
  });

  /// Removes a device binding.
  Future<void> unbindDevice({
    required String userId,
    required String deviceId,
  });

  /// Starts a fortress session — all other devices lock.
  Future<void> startSession({
    required String userId,
    required FortressSessionEntity session,
  });

  /// Returns the current fortress session (or null if none).
  Future<FortressSessionEntity?> getActiveSession(String userId);

  /// Updates only the same lock, even when a newer one has the same task.
  Future<void> endSession({
    required String userId,
    required FortressSessionEntity session,
  });

  Future<void> heartbeat({
    required String userId,
    required FortressSessionEntity session,
  });

  /// Stream of the active fortress session.
  Stream<FortressSessionEntity?> watchActiveSession(String userId);

  /// Requests an emergency unlock (notifies the locking device).
  Future<void> requestEmergencyUnlock({
    required String userId,
    required String deviceId,
    required String reason,
  });

  /// Stream of emergency unlock requests targeting this device.
  Stream<EmergencyUnlockRequest> watchEmergencyUnlocks(String userId);

  /// Clears the emergency unlock request.
  Future<void> clearEmergencyUnlock({
    required String userId,
    required String deviceId,
  });

  /// Connection status stream.
  Stream<bool> get connectionStatus;

  /// Initialize Firebase and set up connection monitoring.
  Future<void> initialize();

  /// Clean up resources.
  void dispose();
}

class EmergencyUnlockRequest {
  final String fromDeviceId;
  final String reason;
  final DateTime requestedAt;

  const EmergencyUnlockRequest({
    required this.fromDeviceId,
    required this.reason,
    required this.requestedAt,
  });
}
