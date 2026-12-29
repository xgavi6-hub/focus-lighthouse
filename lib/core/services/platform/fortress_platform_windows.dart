import 'dart:async';
import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/services/countdown_clock.dart';

import 'package:flutter/foundation.dart';
import 'package:focus_lighthouse/core/services/fortress/windows_exit_pin_store.dart';
import 'package:window_manager/window_manager.dart';

import 'fortress_platform_interface.dart';

/// A local overlay watches the active focus provider. A remote overlay
/// counts down to the originating device's deadline.
class WindowsLock {
  const WindowsLock({this.remoteDeadline, this.sessionId, this.frozenSeconds});
  final int? frozenSeconds;
  final String? sessionId;
  final DateTime? remoteDeadline;
}

final windowsOverlay = ValueNotifier<WindowsLock?>(null);

/// Windows implementation using Dart Timer + window_manager.
class FortressPlatformWindows implements IFortressPlatform {
  int _overlayVersion = 0;
  late final _breakTimer = CountdownClock(_breakController.add);
  final _breakController = StreamController<int>.broadcast();

  @override
  Future<bool> get isOverlayPermissionGranted async => true;

  @override
  Future<void> requestOverlayPermission() async {}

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
    final version = ++_overlayVersion;
    final deadline = remote
        ? clock.now().add(
            Duration(seconds: remainingSeconds ?? durationMinutes * 60),
          )
        : null;
    await windowManager.setFullScreen(true);
    if (version != _overlayVersion) return;
    await windowManager.setAlwaysOnTop(true);
    if (version != _overlayVersion) return;
    await windowManager.setPreventClose(true);
    if (version != _overlayVersion) return;
    windowsOverlay.value = WindowsLock(
      remoteDeadline: deadline,
      frozenSeconds: remote && paused
          ? remainingSeconds ?? durationMinutes * 60
          : null,
      sessionId: sessionId,
    );
  }

  @override
  Future<void> startGroupFortress({
    required int remainingSeconds,
    required bool paused,
    String? sessionId,
  }) => startFortress(
    durationMinutes: (remainingSeconds / 60).ceil(),
    remainingSeconds: remainingSeconds,
    paused: paused,
    sessionId: sessionId,
  );

  @override
  Future<void> setGroupTimerPaused({
    required bool paused,
    required bool isBreak,
  }) async {
    if (!isBreak) return;
    if (paused) {
      _breakTimer.pause();
    } else {
      _breakTimer.resume();
    }
  }

  @override
  Future<void> stopFortress() async {
    final version = ++_overlayVersion;
    windowsOverlay.value = null;
    await windowManager.setFullScreen(false);
    if (version != _overlayVersion) return;
    await windowManager.setAlwaysOnTop(false);
    if (version != _overlayVersion) return;
    await windowManager.setPreventClose(false);
  }

  @override
  Future<List<Map<String, dynamic>>> getInstalledApps() async => [];

  @override
  Future<void> requestAutoStartPermission() async {}

  @override
  Future<void> startBreakTimer({
    required int durationMinutes,
    int? remainingSeconds,
    String? locale,
  }) async {
    _breakTimer.start(
      Duration(seconds: remainingSeconds ?? durationMinutes * 60),
    );
  }

  @override
  Future<void> stopBreakTimer() async {
    _breakTimer.reset();
  }

  @override
  Stream<int> get breakTimerTick => _breakController.stream;

  static const _pins = WindowsExitPinStore();

  @override
  Future<bool> verifyExitPassword(String input) => _pins.verify(input);

  @override
  Future<bool> changeExitPassword(String current, String replacement) =>
      _pins.change(current, replacement);
}
