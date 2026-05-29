class BackgroundTimerSnapshot {
  final int remainingSeconds;
  final int totalSeconds;
  final DateTime pausedAt;

  const BackgroundTimerSnapshot({
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.pausedAt,
  });
}

abstract class BackgroundFocusService {
  /// Snapshots the current timer state when the app backgrounds.
  void snapshotOnBackground({
    required int remainingSeconds,
    required int totalSeconds,
  });

  /// Returns the snapshot recorded at background entry, if any.
  BackgroundTimerSnapshot? get lastSnapshot;

  /// Clears the last snapshot (call after recovery or reset).
  void clearSnapshot();

  /// Returns true if there is an unrecovered snapshot.
  bool get hasSnapshot;

  /// Whether the timer would have completed while in background.
  bool wouldHaveCompleted();

  /// Calculates the adjusted remaining seconds after background time.
  ///
  /// [fallbackRemaining] is returned when no snapshot exists (e.g. the app
  /// was killed and the in-memory snapshot was lost).  This is the caller's
  /// best-known remaining at the time of persistence.
  int calculateAdjustedRemaining({required int fallbackRemaining});
}
