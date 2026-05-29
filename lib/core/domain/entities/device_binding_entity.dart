/// Represents a device bound to a user for fortress sync.
///
/// Lives in core/ so both the fortress feature and the Firebase
/// sync service (also in core/) can reference it.
class DeviceBindingEntity {
  final String deviceId;
  final String deviceName;
  final String platform;
  final DateTime addedAt;
  final bool isActive;

  const DeviceBindingEntity({
    required this.deviceId,
    required this.deviceName,
    this.platform = 'unknown',
    required this.addedAt,
    this.isActive = true,
  });

  DeviceBindingEntity copyWith({
    String? deviceId,
    String? deviceName,
    String? platform,
    DateTime? addedAt,
    bool? isActive,
  }) {
    return DeviceBindingEntity(
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      platform: platform ?? this.platform,
      addedAt: addedAt ?? this.addedAt,
      isActive: isActive ?? this.isActive,
    );
  }

  /// Generates a human-readable device ID from platform info.
  static String generateDeviceId() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return 'device_$now';
  }
}
