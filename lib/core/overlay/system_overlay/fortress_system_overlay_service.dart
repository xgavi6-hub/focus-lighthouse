import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:focus_lighthouse/core/overlay/system_overlay/fortress_overlay_bridge.dart';
import 'package:focus_lighthouse/core/overlay/system_overlay/fortress_overlay_permission.dart';

/// Single listener on [FlutterOverlayWindow.overlayListener].
/// Broadcasts incoming messages to all consumers via [messages].
///
/// Stores the subscription so [dispose] can cancel it — critical for
/// login/logout cycles where the service is recreated.
class FortressSystemOverlayService {
  final FortressOverlayBridge _bridge = FortressOverlayBridge();

  final StreamController<String> _msgController =
      StreamController<String>.broadcast();

  StreamSubscription<dynamic>? _overlaySub;

  /// Broadcast stream of all overlay messages.
  Stream<String> get messages => _msgController.stream;

  void init() {
    _overlaySub?.cancel();
    // ignore: avoid_print
    print('[STREAM CREATE] FortressSystemOverlayService — FlutterOverlayWindow.overlayListener');
    final overlayStream = FlutterOverlayWindow.overlayListener.asBroadcastStream();
    try {
      _overlaySub = overlayStream.listen((message) {
        final msg = message.toString();
        debugPrint('[fortress] OVERLAY MSG received: "$msg"');
        if (!_msgController.isClosed) {
          _msgController.add(msg);
        }
        if (msg.contains('return_to_app')) {
          debugPrint('[fortress] OVERLAY -> return_to_app -> stopping bridge');
          _bridge.stop();
        }
      });
      // ignore: avoid_print
      print('[STREAM OK] FlutterOverlayWindow.overlayListener');
    } catch (e, st) {
      // ignore: avoid_print
      print('[STREAM FAIL] FlutterOverlayWindow.overlayListener');
      // ignore: avoid_print
      print(e);
      // ignore: avoid_print
      print(st);
    }
    debugPrint('[fortress] SERVICE init — listener registered');
  }

  Future<bool> showIfNeeded({
    required DateTime endTimestamp,
    required String taskTitle,
  }) async {
    debugPrint('[fortress] SERVICE showIfNeeded START'
        ' endTs=$endTimestamp task="$taskTitle"');

    final granted = await FortressOverlayPermission.isGranted();
    debugPrint('[fortress] SERVICE showIfNeeded - permission=$granted');
    if (!granted) {
      debugPrint('[fortress] SERVICE showIfNeeded - NOT GRANTED, aborting');
      return false;
    }

    final ok = await _bridge.start(
      endTimestamp: endTimestamp,
      taskTitle: taskTitle,
    );
    debugPrint('[fortress] SERVICE showIfNeeded - bridge.start() returned $ok');
    return ok;
  }

  Future<void> hide() async {
    debugPrint('[fortress] SERVICE hide');
    await _bridge.stop();
  }

  bool get isActive => _bridge.isActive;

  void dispose() {
    // ignore: avoid_print
    print('[STREAM DISPOSE] FortressSystemOverlayService — cancelling overlayListener sub');
    _overlaySub?.cancel();
    _overlaySub = null;
    _msgController.close();
    _bridge.stop();
  }
}
