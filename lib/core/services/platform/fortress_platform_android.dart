import 'dart:async';

import 'package:focus_lighthouse/core/services/diagnostics.dart';

import 'package:flutter/services.dart';

import 'fortress_platform_interface.dart';

/// Android implementation using native MethodChannel / EventChannel.
class FortressPlatformAndroid implements IFortressPlatform {
  FortressPlatformAndroid({this.allowedApps, this.appLocale});

  // Read these settings at the start of each lock, including Group Flow and
  // a remote lock on this device. Do not mutate a live session's whitelist.
  final List<String> Function()? allowedApps;
  final String Function()? appLocale;

  static const _channel = MethodChannel(
    'com.example.focus_lighthouse/fortress',
  );
  static const _timerEvents = EventChannel(
    'com.example.focus_lighthouse/fortressTimerTick',
  );

  // One native subscription, with distinct typed streams for focus and break.
  static final _events = _timerEvents
      .receiveBroadcastStream()
      .where((event) => event is Map)
      .cast<Map>();

  Stream<({int value, String? sessionId, bool remote})> get focusEvents =>
      _events
          .where((event) => event['focus'] is int && event['focus'] <= 0)
          .map(
            (event) => (
              value: event['focus'] as int,
              sessionId: event['sessionId'] as String?,
              remote: event['remote'] == true,
            ),
          );

  // --------------- Overlay permission ---------------

  @override
  Future<bool> get isOverlayPermissionGranted async {
    final result = await _channel.invokeMethod<bool>(
      'isOverlayPermissionGranted',
    );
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
    int? remainingSeconds,
    bool paused = false,
    bool remote = false,
    String? sessionId,
    List<String> whitelist = const [],
    String? locale,
  }) async {
    final language = locale ?? appLocale?.call();
    await _channel.invokeMethod('startFortress', {
      'durationMinutes': durationMinutes,
      'whitelist': allowedApps?.call() ?? whitelist,
      'remainingSeconds': ?remainingSeconds,
      'remote': remote,
      'sessionId': ?sessionId,
      'paused': paused,
      'locale': ?language,
    });
  }

  @override
  Future<void> startGroupFortress({
    required int remainingSeconds,
    required bool paused,
    String? sessionId,
  }) async {
    await _channel.invokeMethod('startFortress', {
      'durationMinutes': (remainingSeconds / 60).ceil(),
      'groupSeconds': remainingSeconds,
      'paused': paused,
      'whitelist': allowedApps?.call() ?? const <String>[],
      'locale': ?appLocale?.call(),
      'sessionId': ?sessionId,
    });
  }

  @override
  Future<void> setGroupTimerPaused({
    required bool paused,
    required bool isBreak,
  }) async {
    await _channel.invokeMethod('setGroupTimerPaused', {
      'paused': paused,
      'isBreak': isBreak,
    });
  }

  @override
  Future<void> stopFortress() async {
    await _channel.invokeMethod('stopFortress');
  }

  // --------------- Installed apps ---------------

  @override
  Future<List<Map<String, dynamic>>> getInstalledApps() async {
    final result = await _channel.invokeListMethod<dynamic>('getInstalledApps');
    if (result == null) return [];
    return result
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<bool> isUsageAccessGranted() async =>
      await _channel.invokeMethod<bool>('isUsageAccessGranted') ?? false;

  Future<void> requestUsageAccess() =>
      _channel.invokeMethod<void>('requestUsageAccess');

  // --------------- Auto-start ---------------

  @override
  Future<void> requestAutoStartPermission() async {
    await _channel.invokeMethod('requestAutoStartPermission');
  }

  // --------------- Break timer ---------------

  @override
  Future<void> startBreakTimer({
    required int durationMinutes,
    int? remainingSeconds,
    String? locale,
  }) async {
    await _channel.invokeMethod('startBackgroundTimer', {
      'durationMinutes': durationMinutes,
      'remainingSeconds': ?remainingSeconds,
      'locale': ?locale,
    });
  }

  @override
  Future<void> stopBreakTimer() async {
    try {
      await _channel.invokeMethod('stopBackgroundTimer');
    } catch (error) {
      reportFailure('Stop Android background timer', error);
    }
  }

  @override
  Stream<int> get breakTimerTick => _events
      .where((event) => event['breakSeconds'] is int)
      .map((event) => event['breakSeconds'] as int);

  // --------------- Exit password ---------------

  @override
  Future<bool> verifyExitPassword(String input) =>
      _checkPin('verifyExitPassword', {'current': input});

  @override
  Future<bool> changeExitPassword(String current, String replacement) =>
      _checkPin('changeExitPassword', {
        'current': current,
        'replacement': replacement,
      });

  Future<bool> _checkPin(String method, Map<String, String> arguments) async {
    final result = await _channel.invokeMethod<bool>(method, arguments);
    if (result == null) throw StateError('No PIN verification result');
    return result;
  }
}
