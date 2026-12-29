import 'dart:async';

/// Result of a streak check used to decide whether to warn.
class StreakStatus {
  final int currentStreak;
  final bool hasCompletedToday;

  const StreakStatus({
    required this.currentStreak,
    required this.hasCompletedToday,
  });
}

abstract class ReminderScheduler {
  /// Schedules a daily focus reminder at the given hour/minute.
  /// [title] and [body] allow callers to pass localized strings.
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    String? title,
    String? body,
  });

  /// Schedules a streak-interruption warning.
  /// Checks at the given hour; warns if no session completed today
  /// and the user has an active streak ≥ 2.
  /// [title] and [body] allow callers to pass localized strings.
  Future<void> scheduleStreakWarning({
    required int checkHour,
    bool tomorrow = false,
    String? title,
    String? body,
  });

  /// Cancels the daily reminder.
  Future<void> cancelDailyReminder();

  /// Cancels the streak warning.
  Future<void> cancelStreakWarning();

  /// Returns a stream that emits when a streak is at risk.
  /// Consumed by the notification layer to show a local notification.
  Stream<StreakStatus> get streakWarningStream;

  /// Releases resources held by the scheduler (stream controllers, timers).
  void dispose();
}
