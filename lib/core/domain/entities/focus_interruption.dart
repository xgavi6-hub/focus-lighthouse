/// A voluntary reflection category, never a reason inferred by the app.
enum FocusInterruptionReason {
  unspecified,
  distraction,
  urgentTask,
  fatigue,
  planChanged,
  other,
}

/// One deliberately ended, incomplete focus attempt. This is independent of
/// credited focus sessions: it must never grant completion, streaks or XP.
class FocusInterruption {
  const FocusInterruption({
    required this.sessionId,
    required this.endedAt,
    required this.plannedSeconds,
    required this.activeSeconds,
    this.reason = FocusInterruptionReason.unspecified,
  });

  final String sessionId;
  final DateTime endedAt;
  final int plannedSeconds;
  final int activeSeconds;
  final FocusInterruptionReason reason;

  bool get isValid =>
      sessionId.isNotEmpty &&
      plannedSeconds > 0 &&
      plannedSeconds <= 180 * 60 &&
      activeSeconds >= 0 &&
      activeSeconds < plannedSeconds;

  FocusInterruption withReason(FocusInterruptionReason value) =>
      FocusInterruption(
        sessionId: sessionId,
        endedAt: endedAt,
        plannedSeconds: plannedSeconds,
        activeSeconds: activeSeconds,
        reason: value,
      );

  Map<String, Object?> toJson() => {
    'sessionId': sessionId,
    'endedAt': endedAt.toUtc().toIso8601String(),
    'plannedSeconds': plannedSeconds,
    'activeSeconds': activeSeconds,
    'reason': reason.name,
  };

  static FocusInterruption? tryFromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['sessionId'];
    final date = value['endedAt'];
    final planned = value['plannedSeconds'];
    final active = value['activeSeconds'];
    if (id is! String || date is! String || planned is! int || active is! int) {
      return null;
    }
    final endedAt = DateTime.tryParse(date);
    if (endedAt == null) return null;
    final reason = FocusInterruptionReason.values.firstWhere(
      (r) => r.name == value['reason'],
      orElse: () => FocusInterruptionReason.unspecified,
    );
    final record = FocusInterruption(
      sessionId: id,
      endedAt: endedAt.toLocal(),
      plannedSeconds: planned,
      activeSeconds: active,
      reason: reason,
    );
    return record.isValid ? record : null;
  }
}

/// Only recorded, opt-in attempts on this device. Never a denominator for
/// completion rates: historic, unrecorded and other-device attempts are unknown.
class FocusInterruptionSummary {
  const FocusInterruptionSummary({
    required this.recordedCount,
    required this.activeSeconds,
  });
  final int recordedCount;
  final int activeSeconds;
}
