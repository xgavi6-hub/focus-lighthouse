import 'package:flutter/services.dart';

import 'package:focus_lighthouse/core/services/diagnostics.dart';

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
      reportFailure('Check overlay permission', e);
      return false;
    }
  }

  /// Open system settings for overlay permission.
  static Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      reportFailure('Request overlay permission', e);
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
        'locale': ?locale,
      });
    } catch (e) {
      reportFailure('Start native lock', e);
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
        'locale': ?locale,
      });
    } catch (e) {
      reportFailure('Start background timer', e);
    }
  }

  /// Stop the background countdown.
  static Future<void> stopBackgroundTimer() async {
    try {
      await _channel.invokeMethod('stopBackgroundTimer');
    } catch (e) {
      reportFailure('Stop background timer', e);
    }
  }

  /// Open system auto-start / battery optimization settings.
  static Future<void> requestAutoStartPermission() async {
    try {
      await _channel.invokeMethod('requestAutoStartPermission');
    } catch (e) {
      reportFailure('Open battery settings', e);
    }
  }

  /// Stop the native overlay service and remove the overlay view.
  static Future<void> stopFortress() async {
    try {
      await _channel.invokeMethod('stopFortress');
    } catch (e) {
      reportFailure('Stop native lock', e);
    }
  }
}
