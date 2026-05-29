import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:focus_lighthouse/core/services/notification_id.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';
import 'package:focus_lighthouse/core/services/reminder_scheduler.dart';

class ReminderSchedulerImpl implements ReminderScheduler {
  final NotificationService _notificationService;

  final StreamController<StreakStatus> _streakWarningController =
      StreamController<StreakStatus>.broadcast();

  ReminderSchedulerImpl({
    required NotificationService notificationService,
  }) : _notificationService = notificationService;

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

    final now = DateTime.now();
    var scheduledAt = DateTime(now.year, now.month, now.day, hour, minute);
    if (scheduledAt.isBefore(now)) {
      scheduledAt = scheduledAt.add(const Duration(days: 1));
    }

    debugPrint('[REMIN] Scheduling daily reminder at $scheduledAt (hour=$hour min=$minute)');
    try {
      await _notificationService.schedule(
        id: NotificationId.dailyReminder,
        title: title ?? 'Time to Focus',
        body: body ?? 'Your daily focus session is waiting. Keep your streak alive!',
        scheduledAt: scheduledAt,
        payload: const NotificationPayload(screen: 'focus'),
        recurring: true,
      );
      debugPrint('[REMIN] Daily reminder scheduled OK');
    } catch (e) {
      debugPrint('[REMIN] Daily reminder FAILED: $e');
    }
  }

  @override
  Future<void> scheduleStreakWarning({
    required int checkHour,
    String? title,
    String? body,
  }) async {
    await cancelStreakWarning();

    // Schedule a one-shot check notification for the given hour.
    // If the user completes a session before the check time,
    // FocusNotifier cancels this notification.
    final now = DateTime.now();
    var scheduledAt = DateTime(now.year, now.month, now.day, checkHour, 0);
    if (scheduledAt.isBefore(now)) {
      scheduledAt = scheduledAt.add(const Duration(days: 1));
    }

    await _notificationService.schedule(
      id: NotificationId.streakWarning,
      title: title ?? 'Streak at Risk',
      body: body ?? 'You haven\'t completed a focus session today. Don\'t break your streak!',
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
