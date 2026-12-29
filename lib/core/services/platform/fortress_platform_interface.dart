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
    int? remainingSeconds,
    bool paused = false,
    bool remote = false,
    String? sessionId,
    List<String> whitelist = const [],
    String? locale,
  });

  /// Start a local group lock without restarting the session after a pause.
  Future<void> startGroupFortress({
    required int remainingSeconds,
    required bool paused,
    String? sessionId,
  });

  /// Freeze or continue the existing platform timer, keeping the lock intact.
  Future<void> setGroupTimerPaused({
    required bool paused,
    required bool isBreak,
  });

  /// Stop the fortress lock overlay.
  Future<void> stopFortress();

  /// Get list of installed apps (Android only — Windows returns []).
  Future<List<Map<String, dynamic>>> getInstalledApps();

  /// Request auto-start / battery optimization permission.
  Future<void> requestAutoStartPermission();

  /// --------------- Break timer ---------------

  /// Start a background break countdown.
  Future<void> startBreakTimer({
    required int durationMinutes,
    int? remainingSeconds,
    String? locale,
  });

  /// Stop the break countdown.
  Future<void> stopBreakTimer();

  /// Stream that emits the remaining seconds (Android: EventChannel).
  Stream<int> get breakTimerTick;

  /// --------------- Exit password ---------------

  Future<bool> verifyExitPassword(String input);
  Future<bool> changeExitPassword(String current, String replacement);
}
