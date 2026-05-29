import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'fortress_platform_interface.dart';

final windowsOverlayActive = ValueNotifier<bool>(false);
int windowsLastDuration = 25;

/// Windows implementation using Dart Timer + window_manager.
class FortressPlatformWindows implements IFortressPlatform {
  Timer? _breakTimer;
  final _breakController = StreamController<int>.broadcast();

  @override
  Future<bool> get isOverlayPermissionGranted async => true;

  @override
  Future<void> requestOverlayPermission() async {}

  @override
  Future<void> startFortress({
    required int durationMinutes,
    List<String> whitelist = const [],
    String? locale,
  }) async {
    await windowManager.setFullScreen(true);
    await windowManager.setAlwaysOnTop(true);
    await windowManager.setPreventClose(true);
    windowsLastDuration = durationMinutes;
    windowsOverlayActive.value = true;
  }

  @override
  Future<void> stopFortress() async {
    // Set synchronously FIRST so _onOverlayChanged fires before the
    // caller sets _windowsDialogShown = false. This prevents the dialog
    // from being re-shown during the async gap between stopFortress and
    // endSession completing.
    windowsOverlayActive.value = false;
    await windowManager.setFullScreen(false);
    await windowManager.setAlwaysOnTop(false);
    await windowManager.setPreventClose(false);
  }

  @override
  Future<List<Map<String, dynamic>>> getInstalledApps() async => [];

  @override
  Future<void> requestAutoStartPermission() async {}

  @override
  Future<void> startBreakTimer({
    required int durationMinutes,
    String? locale,
  }) async {
    _breakTimer?.cancel();
    final totalSeconds = max(1, durationMinutes * 60);
    var remaining = totalSeconds;
    _breakTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (--remaining <= 0) { timer.cancel(); _breakController.add(0); }
      else { _breakController.add(remaining); }
    });
  }

  @override
  Future<void> stopBreakTimer() async {
    _breakTimer?.cancel();
    _breakTimer = null;
  }

  @override
  Stream<int> get breakTimerTick => _breakController.stream;

  @override
  Future<String> getExitPassword() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('fortress_exit_password') ?? '0000';
  }

  @override
  Future<void> setExitPassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('fortress_exit_password', password);
  }
}
