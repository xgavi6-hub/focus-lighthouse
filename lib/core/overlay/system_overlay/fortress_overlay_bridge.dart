import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import 'package:focus_lighthouse/core/services/diagnostics.dart';

/// Bidirectional bridge between main Flutter engine and fortress
/// system overlay (separate Flutter engine).
class FortressOverlayBridge {
  bool _isActive = false;

  /// Start the system overlay window.
  Future<bool> start({
    required DateTime endTimestamp,
    required String taskTitle,
  }) async {
    if (_isActive) return true;
    try {
      await FlutterOverlayWindow.showOverlay(
        height: 180,
        width: 260,
        alignment: OverlayAlignment.topCenter,
        flag: OverlayFlag.defaultFlag,
        overlayTitle: 'Focus Lighthouse',
        overlayContent: 'Focus session in progress',
      );
      _isActive = true;
      await FlutterOverlayWindow.shareData(
        'type=init&endTimestamp=${endTimestamp.toIso8601String()}&taskTitle=$taskTitle',
      );
      return true;
    } catch (e) {
      reportFailure('Show system overlay', e);
      return false;
    }
  }

  /// Close the system overlay window.
  Future<void> stop() async {
    if (!_isActive) return;
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (error) {
      reportFailure('Close system overlay', error);
    }
    _isActive = false;
  }

  bool get isActive => _isActive;
}
