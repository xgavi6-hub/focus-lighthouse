import 'dart:async';

/// Platform abstraction for fortress overlay, timers, and permissions.
///
/// Android: uses native MethodChannel (WindowManager, ForegroundService).
/// Windows: uses Dart Timer + window_manager (fullscreen, alwaysOnTop).
abstract class IFortressPlatform {
  /// Whether the overlay/system-level permission is granted.
  /// Android: SYSTEM_ALERT_WINDOW. Windows: always true.
  Future<bool> get isOverlayPermissionGranted;

  /// Request overlay permission (Android: open system settings).
  Future<void> requestOverlayPermission();

  /// Start the fortress lock overlay.
  Future<void> startFortress({
    required int durationMinutes,
    List<String> whitelist = const [],
    String? locale,
  });

  /// Stop the fortress lock overlay.
  Future<void> stopFortress();

  /// Get list of installed apps (Android only — Windows returns []).
  Future<List<Map<String, dynamic>>> getInstalledApps();

  /// Request auto-start / battery optimization permission.
  Future<void> requestAutoStartPermission();

  /// --------------- Break timer ---------------

  /// Start a background break countdown.
  Future<void> startBreakTimer({required int durationMinutes, String? locale});

  /// Stop the break countdown.
  Future<void> stopBreakTimer();

  /// Stream that emits the remaining seconds (Android: EventChannel).
  Stream<int> get breakTimerTick;

  /// --------------- Exit password ---------------

  Future<String> getExitPassword();
  Future<void> setExitPassword(String password);
}
