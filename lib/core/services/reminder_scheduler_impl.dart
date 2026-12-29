import 'package:clock/clock.dart';
import 'dart:async';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/services/notification_id.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';
import 'package:focus_lighthouse/core/services/reminder_scheduler.dart';

class ReminderSchedulerImpl implements ReminderScheduler {
  final NotificationService _notificationService;

  final StreamController<StreakStatus> _streakWarningController =
      StreamController<StreakStatus>.broadcast();

  ReminderSchedulerImpl({required NotificationService notificationService})
    : _notificationService = notificationService;

  @override
  Stream<StreakStatus> get streakWarningStream =>
      _streakWarningController.stream;

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    String? title,
    String? body,
  }) async {
    await cancelDailyReminder();

    final now = clock.now();
    var scheduledAt = DateTime(now.year, now.month, now.day, hour, minute);
    if (scheduledAt.isBefore(now)) {
      scheduledAt = DateTime(now.year, now.month, now.day + 1, hour, minute);
    }

    try {
      await _notificationService.schedule(
        id: NotificationId.dailyReminder,
        title: title ?? 'Time to Focus',
        body:
            body ??
            'Your daily focus session is waiting. Keep your streak alive!',
        scheduledAt: scheduledAt,
        payload: const NotificationPayload(screen: 'focus'),
        recurring: true,
      );
    } catch (error) {
      reportFailure('Schedule daily reminder', error);
    }
  }

  @override
  Future<void> scheduleStreakWarning({
    required int checkHour,
    bool tomorrow = false,
    String? title,
    String? body,
  }) async {
    await cancelStreakWarning();

    // Schedule a one-shot check notification for the given hour.
    // If the user completes a session before the check time,
    // FocusNotifier cancels this notification.
    final now = clock.now();
    final scheduledAt = DateTime(
      now.year,
      now.month,
      now.day + (tomorrow ? 1 : 0),
      checkHour,
    );
    // If today's warning time already passed, the streak could be broken by
    // tomorrow. Do not send a stale warning for yesterday's streak.
    if (!scheduledAt.isAfter(now)) return;

    await _notificationService.schedule(
      id: NotificationId.streakWarning,
      title: title ?? 'Streak at Risk',
      body:
          body ??
          'You haven\'t completed a focus session today. Don\'t break your streak!',
      scheduledAt: scheduledAt,
      payload: const NotificationPayload(screen: 'focus'),
      recurring: false,
    );
  }

  @override
  Future<void> cancelDailyReminder() async {
    await _notificationService.cancel(NotificationId.dailyReminder);
  }

  @override
  Future<void> cancelStreakWarning() async {
    await _notificationService.cancel(NotificationId.streakWarning);
  }

  /// Emit streak status through the controller for external consumers.
  void emitStreakStatus(StreakStatus status) {
    _streakWarningController.add(status);
  }

  @override
  void dispose() {
    _streakWarningController.close();
  }
}
