import 'package:focus_lighthouse/core/domain/entities/fortress_lock_status.dart';

/// Represents an active fortress session for cross-device locking.
///
/// Lives in core/ so both the fortress feature and the Firebase
/// sync service (also in core/) can reference it.
class FortressSessionEntity {
  final bool isActive;
  final String? startedByDeviceId;
  final DateTime? startedAt;
  final String? taskId;
  final int? durationMinutes;
  final FortressLockStatus lockStatus;
  final bool isSynced;
  final DateTime? lastSyncAt;

  const FortressSessionEntity({
    this.isActive = false,
    this.startedByDeviceId,
    this.startedAt,
    this.taskId,
    this.durationMinutes,
    this.lockStatus = FortressLockStatus.idle,
    this.isSynced = false,
    this.lastSyncAt,
  });

  FortressSessionEntity copyWith({
    bool? isActive,
    String? startedByDeviceId,
    DateTime? startedAt,
    String? taskId,
    int? durationMinutes,
    FortressLockStatus? lockStatus,
    bool? isSynced,
    DateTime? lastSyncAt,
    bool clearStartedByDeviceId = false,
    bool clearStartedAt = false,
    bool clearTaskId = false,
    bool clearDurationMinutes = false,
  }) {
    return FortressSessionEntity(
      isActive: isActive ?? this.isActive,
      startedByDeviceId: clearStartedByDeviceId
          ? null
          : (startedByDeviceId ?? this.startedByDeviceId),
      startedAt:
          clearStartedAt ? null : (startedAt ?? this.startedAt),
      taskId: clearTaskId ? null : (taskId ?? this.taskId),
      durationMinutes: clearDurationMinutes
          ? null
          : (durationMinutes ?? this.durationMinutes),
      lockStatus: lockStatus ?? this.lockStatus,
      isSynced: isSynced ?? this.isSynced,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    );
  }

  bool get isLocked =>
      lockStatus == FortressLockStatus.locked;

  bool get isEmergencyUnlocked =>
      lockStatus == FortressLockStatus.emergencyUnlocked;
}
