import 'package:flutter/foundation.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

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
      FlutterOverlayWindow.shareData(
        'type=init&endTimestamp=${endTimestamp.toIso8601String()}&taskTitle=$taskTitle',
      );
      debugPrint('[fortress] SYSTEM OVERLAY started');
      return true;
    } catch (e) {
      debugPrint('[fortress] showOverlay failed: $e');
      return false;
    }
  }

  /// Close the system overlay window.
  Future<void> stop() async {
    if (!_isActive) return;
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (_) {}
    _isActive = false;
    debugPrint('[fortress] SYSTEM OVERLAY stopped');
  }

  bool get isActive => _isActive;
}
