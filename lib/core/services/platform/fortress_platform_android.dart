import 'dart:async';

import 'package:flutter/services.dart';

import 'fortress_platform_interface.dart';

/// Android implementation using native MethodChannel / EventChannel.
class FortressPlatformAndroid implements IFortressPlatform {
  static const _channel = MethodChannel('com.example.focus_lighthouse/fortress');
  static const _timerEvents =
      EventChannel('com.example.focus_lighthouse/fortressTimerTick');

  // --------------- Overlay permission ---------------

  @override
  Future<bool> get isOverlayPermissionGranted async {
    final result = await _channel.invokeMethod<bool>('isOverlayPermissionGranted');
    return result ?? false;
  }

  @override
  Future<void> requestOverlayPermission() async {
    await _channel.invokeMethod('requestOverlayPermission');
  }

  // --------------- Fortress overlay ---------------

  @override
  Future<void> startFortress({
    required int durationMinutes,
    List<String> whitelist = const [],
    String? locale,
  }) async {
    await _channel.invokeMethod('startFortress', {
      'durationMinutes': durationMinutes,
      'whitelist': whitelist,
      if (locale != null) 'locale': locale,
    });
  }

  @override
  Future<void> stopFortress() async {
    // ignore: avoid_print
    print('[STOP FORTRESS] called\n${StackTrace.current}');
    await _channel.invokeMethod('stopFortress');
  }

  // --------------- Installed apps ---------------

  @override
  Future<List<Map<String, dynamic>>> getInstalledApps() async {
    try {
      final result = await _channel.invokeMethod('getInstalledApps');
      if (result == null) return [];
      return List<Map<String, dynamic>>.from(
        (result as List).map((e) => Map<String, dynamic>.from(e as Map)),
      );
    } catch (_) {
      return [];
    }
  }

  // --------------- Auto-start ---------------

  @override
  Future<void> requestAutoStartPermission() async {
    try {
      await _channel.invokeMethod('requestAutoStartPermission');
    } catch (_) {}
  }

  // --------------- Break timer ---------------

  @override
  Future<void> startBreakTimer({
    required int durationMinutes,
    String? locale,
  }) async {
    await _channel.invokeMethod('startBackgroundTimer', {
      'durationMinutes': durationMinutes,
      if (locale != null) 'locale': locale,
    });
  }

  @override
  Future<void> stopBreakTimer() async {
    try {
      await _channel.invokeMethod('stopBackgroundTimer');
    } catch (_) {}
  }

  @override
  Stream<int> get breakTimerTick => _timerEvents
      .receiveBroadcastStream()
      .where((e) => e is int)
      .map((e) => e as int);

  // --------------- Exit password ---------------

  @override
  Future<String> getExitPassword() async {
    try {
      final result = await _channel.invokeMethod<String>('getExitPassword');
      return result ?? '0000';
    } catch (_) {
      return '0000';
    }
  }

  @override
  Future<void> setExitPassword(String password) async {
    try {
      await _channel.invokeMethod('setExitPassword', {'password': password});
    } catch (_) {}
  }
}
