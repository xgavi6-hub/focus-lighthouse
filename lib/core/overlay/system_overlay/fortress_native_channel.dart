import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin wrapper around the existing native Fortress overlay MethodChannel.
///
/// The native side (`FortressPlugin.kt` + `FortressOverlayService.kt`)
/// already handles:
/// - SYSTEM_ALERT_WINDOW permission
/// - WindowManager.addView full-screen overlay
/// - ForegroundService with notification
/// - CountDownTimer
///
/// This class just exposes those capabilities to Flutter.
class FortressNativeChannel {
  static const _channel = MethodChannel('com.example.focus_lighthouse/fortress');

  /// Check SYSTEM_ALERT_WINDOW permission.
  static Future<bool> isPermissionGranted() async {
    try {
      final result = await _channel.invokeMethod<bool>('isOverlayPermissionGranted');
      return result ?? false;
    } catch (e) {
      debugPrint('[fortress] NATIVE isPermissionGranted failed: $e');
      return false;
    }
  }

  /// Open system settings for overlay permission.
  static Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      debugPrint('[fortress] NATIVE requestPermission failed: $e');
    }
  }

  /// Start the native overlay service with foreground notification and countdown.
  static Future<void> startFortress({
    required int durationMinutes,
    List<String> whitelist = const [],
    String? locale,
  }) async {
    try {
      await _channel.invokeMethod('startFortress', {
        'durationMinutes': durationMinutes,
        'whitelist': whitelist,
        if (locale != null) 'locale': locale,
      });
      debugPrint('[fortress] NATIVE startFortress OK');
    } catch (e) {
      debugPrint('[fortress] NATIVE startFortress FAILED: $e');
    }
  }

  /// Start a background countdown that survives app suspension.
  /// Emits events via EventChannel fortressTimerTick.
  static Future<void> startBackgroundTimer({
    required int durationMinutes,
    String? locale,
  }) async {
    try {
      await _channel.invokeMethod('startBackgroundTimer', {
        'durationMinutes': durationMinutes,
        if (locale != null) 'locale': locale,
      });
      debugPrint('[fortress] NATIVE startBackgroundTimer OK ($durationMinutes min)');
    } catch (e) {
      debugPrint('[fortress] NATIVE startBackgroundTimer FAILED: $e');
    }
  }

  /// Stop the background countdown.
  static Future<void> stopBackgroundTimer() async {
    try {
      await _channel.invokeMethod('stopBackgroundTimer');
    } catch (e) {
      debugPrint('[fortress] NATIVE stopBackgroundTimer FAILED: $e');
    }
  }

  /// Open system auto-start / battery optimization settings.
  static Future<void> requestAutoStartPermission() async {
    try {
      await _channel.invokeMethod('requestAutoStartPermission');
    } catch (e) {
      debugPrint('[fortress] NATIVE requestAutoStartPermission failed: $e');
    }
  }

  /// Stop the native overlay service and remove the overlay view.
  static Future<void> stopFortress() async {
    try {
      await _channel.invokeMethod('stopFortress');
      debugPrint('[fortress] NATIVE stopFortress OK');
    } catch (e) {
      debugPrint('[fortress] NATIVE stopFortress FAILED: $e');
    }
  }

  /// Set the fortress exit password (4 digits).
  static Future<void> setExitPassword(String password) async {
    try {
      await _channel.invokeMethod('setExitPassword', {'password': password});
    } catch (e) {
      debugPrint('[fortress] NATIVE setExitPassword FAILED: $e');
    }
  }

  /// Get the current fortress exit password.
  static Future<String> getExitPassword() async {
    try {
      final result = await _channel.invokeMethod<String>('getExitPassword');
      return result ?? '0000';
    } catch (e) {
      debugPrint('[fortress] NATIVE getExitPassword FAILED: $e');
      return '0000';
    }
  }
}
