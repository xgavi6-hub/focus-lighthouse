import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/focus_calendar.dart';
import 'package:focus_lighthouse/core/providers/local_day_provider.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/notification_id.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';
import 'package:focus_lighthouse/core/services/reminder_scheduler_impl.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/features/settings/presentation/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Notifications extends Fake implements NotificationService {
  final scheduled = <int, DateTime>{};
  final cancelled = <int>[];

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    NotificationPayload? payload,
    bool recurring = false,
  }) async {
    scheduled[id] = scheduledAt;
  }

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
    cancelled.add(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('streaks include leap days, skip duplicates and exceed a year', () {
    final today = DateTime(2025, 3, 10);
    final history = [
      for (int i = 1; i <= 400; i++) localDay(today, -i),
      localDay(today, -1),
      localDay(today, 1),
    ];
    expect(focusStreaks(history, today: today), (
      currentStreak: 400,
      bestStreak: 400,
    ));
    expect(focusStreaks(history, today: localDay(today, 3)), (
      currentStreak: 0,
      bestStreak: 400,
    ));
  });

  testWidgets('local date changes at midnight without a new session', (
    tester,
  ) async {
    final now = clock.now();
    final tomorrow = localDay(now, 1);
    final c = ProviderContainer();
    c.listen(localDayProvider, (_, _) {});
    expect(c.read(localDayProvider), localDay(now));
    await tester.pump(tomorrow.difference(now));
    expect(c.read(localDayProvider), tomorrow);
    c.dispose();
  });

  test(
    'warn at 18:00 today or tomorrow according to completion status',
    () async {
      final notifications = _Notifications();
      final scheduler = ReminderSchedulerImpl(
        notificationService: notifications,
      );
      addTearDown(scheduler.dispose);
      await withClock(Clock.fixed(DateTime(2026, 12, 31, 10)), () async {
        await scheduler.scheduleStreakWarning(checkHour: 18);
        expect(
          notifications.scheduled[NotificationId.streakWarning],
          DateTime(2026, 12, 31, 18),
        );
        await scheduler.scheduleStreakWarning(checkHour: 18, tomorrow: true);
        expect(
          notifications.scheduled[NotificationId.streakWarning],
          DateTime(2027, 1, 1, 18),
        );
      });
      await withClock(Clock.fixed(DateTime(2026, 12, 31, 19)), () async {
        await scheduler.scheduleStreakWarning(checkHour: 18);
        expect(notifications.scheduled, isEmpty);
      });
    },
  );

  test('disabling notifications cancels pending reminders', () async {
    final notifications = _Notifications();
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(notifications),
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
    );
    addTearDown(c.dispose);
    await c.read(settingsProvider.future);
    await c.read(settingsProvider.notifier).setNotificationsEnabled(false);
    await c.read(settingsProvider.notifier).setSoundEnabled(false);
    expect(
      notifications.cancelled,
      unorderedEquals([
        NotificationId.streakWarning,
        NotificationId.dailyReminder,
      ]),
    );
    expect(c.read(notificationsEnabledProvider), isFalse);
    expect(c.read(settingsBridgeProvider).soundEnabled, isFalse);
  });
}
