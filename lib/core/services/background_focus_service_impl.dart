import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/services/background_focus_service.dart';

class BackgroundFocusServiceImpl implements BackgroundFocusService {
  BackgroundTimerSnapshot? _snapshot;

  @override
  void snapshotOnBackground({
    required int remainingSeconds,
    required int totalSeconds,
  }) {
    _snapshot = BackgroundTimerSnapshot(
      remainingSeconds: remainingSeconds,
      totalSeconds: totalSeconds,
      pausedAt: clock.now(),
    );
  }

  @override
  BackgroundTimerSnapshot? get lastSnapshot => _snapshot;

  @override
  void clearSnapshot() {
    _snapshot = null;
  }

  @override
  bool get hasSnapshot => _snapshot != null;

  @override
  bool wouldHaveCompleted() {
    final snapshot = _snapshot;
    if (snapshot == null) return false;
    final elapsed = clock.now().difference(snapshot.pausedAt).inSeconds;
    return elapsed >= snapshot.remainingSeconds;
  }

  @override
  int calculateAdjustedRemaining({required int fallbackRemaining}) {
    final snapshot = _snapshot;
    if (snapshot == null) return fallbackRemaining;
    final elapsed = clock.now().difference(snapshot.pausedAt).inSeconds;
    final adjusted = snapshot.remainingSeconds - elapsed;
    return adjusted.clamp(0, snapshot.remainingSeconds);
  }
}
