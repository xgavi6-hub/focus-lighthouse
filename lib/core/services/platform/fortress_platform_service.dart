import 'dart:async';
import 'package:flutter/services.dart';

/// Platform channel for controlling the system-level Fortress overlay
/// on Android. The overlay is a full-screen window that cannot be
/// dismissed via system gestures — only the timer expiry or an
/// emergency unlock can remove it.
class FortressPlatformService {
  static const _channel = MethodChannel('com.example.focus_lighthouse/fortress');
  static const _timerEvents =
      EventChannel('com.example.focus_lighthouse/fortressTimerTick');
  static const _fortressEnded =
      EventChannel('com.example.focus_lighthouse/fortressEnded');

  /// Whether the SYSTEM_ALERT_WINDOW permission has been granted
  /// by the user in system settings.
  Future<bool> isOverlayPermissionGranted() async {
    final result = await _channel.invokeMethod<bool>('isOverlayPermissionGranted');
    return result ?? false;
  }

  /// Opens the system settings page for overlay permission.
  Future<void> requestOverlayPermission() async {
    await _channel.invokeMethod('requestOverlayPermission');
  }

  /// Returns a list of installed app package names suitable for
  /// whitelist selection. Each entry is a map with:
  ///   - packageName: String
  ///   - appName: String
  Future<List<Map<String, String>>> getInstalledApps() async {
    final result = await _channel.invokeMethod('getInstalledApps');
    if (result == null) return [];
    return List<Map<String, String>>.from(
      (result as List).map((e) => Map<String, String>.from(e as Map)),
    );
  }

  /// Starts the system-level fortress overlay.
  ///
  /// [durationMinutes] controls the countdown; when it reaches zero
  /// the overlay auto-dismisses.
  /// [whitelist] is a list of package names the user can launch from
  /// within the overlay.
  Future<void> startFortress({
    required int durationMinutes,
    required List<String> whitelist,
    String? locale,
  }) async {
    await _channel.invokeMethod('startFortress', {
      'durationMinutes': durationMinutes,
      'whitelist': whitelist,
      if (locale != null) 'locale': locale,
    });
  }

  /// Stops the fortress overlay immediately.
  Future<void> stopFortress() async {
    await _channel.invokeMethod('stopFortress');
  }

  /// Stream of remaining seconds during an active fortress session.
  /// Emits null when the fortress ends naturally.
  Stream<int?> get remainingSeconds {
    return _timerEvents
        .receiveBroadcastStream()
        .map((e) => e as int?);
  }

  /// Stream that fires when the fortress session ends (timer expired
  /// or emergency stop).
  Stream<void> get onFortressEnded {
    return _fortressEnded
        .receiveBroadcastStream()
        .map((_) {});
  }
}

/// Singleton provider for the platform service.
final fortressPlatformService = FortressPlatformService();
