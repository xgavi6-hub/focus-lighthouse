import 'package:focus_lighthouse/core/domain/entities/fortress_lock_status.dart';

/// The lock identity stays fixed when a timer is paused or resumed.
typedef FortressTimerSample = ({
  DateTime sampledAt,
  int remainingSeconds,
  bool paused,
});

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
  final FortressTimerSample? timerSample;

  const FortressSessionEntity({
    this.isActive = false,
    this.startedByDeviceId,
    this.startedAt,
    this.taskId,
    this.durationMinutes,
    this.lockStatus = FortressLockStatus.idle,
    this.isSynced = false,
    this.lastSyncAt,
    this.timerSample,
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
    FortressTimerSample? timerSample,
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
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      taskId: clearTaskId ? null : (taskId ?? this.taskId),
      durationMinutes: clearDurationMinutes
          ? null
          : (durationMinutes ?? this.durationMinutes),
      lockStatus: lockStatus ?? this.lockStatus,
      isSynced: isSynced ?? this.isSynced,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      timerSample: timerSample ?? this.timerSample,
    );
  }

  /// Uniquely identifies a single lock, including a restart of the same task.
  String? get lockId {
    final device = startedByDeviceId;
    final start = startedAt;
    if (device == null || device.isEmpty || start == null) return null;
    return '$device:${start.microsecondsSinceEpoch}';
  }

  int remainingAt(DateTime now) {
    final minutes = durationMinutes;
    final start = startedAt;
    if (!isActive ||
        start == null ||
        minutes == null ||
        minutes < 1 ||
        minutes > 180) {
      return 0;
    }
    final total = minutes * 60;
    final sample = timerSample;
    if (sample == null) {
      return (total - now.difference(start).inSeconds).clamp(0, total);
    }
    final remaining = sample.remainingSeconds;
    if (remaining < 1 || remaining > total) return 0;
    if (sample.paused) return remaining;
    return (remaining - now.difference(sample.sampledAt).inSeconds).clamp(
      0,
      remaining,
    );
  }

  bool get isLocked => lockStatus == FortressLockStatus.locked;

  bool get isEmergencyUnlocked =>
      lockStatus == FortressLockStatus.emergencyUnlocked;
}
