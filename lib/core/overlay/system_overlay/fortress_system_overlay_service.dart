import 'dart:async';

import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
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
    final overlayStream = FlutterOverlayWindow.overlayListener.asBroadcastStream();
    try {
      _overlaySub = overlayStream.listen((message) {
        final msg = message.toString();
        if (!_msgController.isClosed) {
          _msgController.add(msg);
        }
        if (msg.contains('return_to_app')) {
          _bridge.stop();
        }
      }, onError: (Object error) => reportFailure('Overlay messages', error));
    } catch (error) {
      reportFailure('Subscribe to overlay messages', error);
    }
  }

  Future<bool> showIfNeeded({
    required DateTime endTimestamp,
    required String taskTitle,
  }) async {

    final granted = await FortressOverlayPermission.isGranted();
    if (!granted) {
      return false;
    }

    final ok = await _bridge.start(
      endTimestamp: endTimestamp,
      taskTitle: taskTitle,
    );
    return ok;
  }

  Future<void> hide() async {
    await _bridge.stop();
  }

  bool get isActive => _bridge.isActive;

  void dispose() {
    _overlaySub?.cancel();
    _overlaySub = null;
    _msgController.close();
    _bridge.stop();
  }
}
