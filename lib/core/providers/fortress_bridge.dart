import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bridge so focus feature can notify fortress without importing it.
///
/// Fortress registers its callbacks via [FortressBridgeNotifier.register].
/// Focus reads [fortressBridgeProvider] and calls [FortressBridge.onFocusStarted]
/// or [FortressBridge.onFocusEnded].
class FortressBridge {
  final Future<void> Function({
    required String taskId,
    required int durationMinutes,
  }) onFocusStarted;
  final Future<void> Function() onFocusEnded;

  const FortressBridge({
    required this.onFocusStarted,
    required this.onFocusEnded,
  });
}

class FortressBridgeNotifier extends Notifier<FortressBridge> {
  @override
  FortressBridge build() {
    ref.watch(accountSessionProvider);
    return FortressBridge(
      onFocusStarted: ({required taskId, required durationMinutes}) async {},
      onFocusEnded: () async {},
    );
  }

  void register({
    required Future<void> Function({
      required String taskId,
      required int durationMinutes,
    }) onFocusStarted,
    required Future<void> Function() onFocusEnded,
  }) {
    state = FortressBridge(
      onFocusStarted: onFocusStarted,
      onFocusEnded: onFocusEnded,
    );
  }
}

final fortressBridgeProvider = NotifierProvider<FortressBridgeNotifier, FortressBridge>(
  FortressBridgeNotifier.new,
);
