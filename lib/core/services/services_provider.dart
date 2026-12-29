import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/services/achievement_notification_handler.dart';
import 'package:focus_lighthouse/core/services/achievement_notification_handler_impl.dart';
import 'package:focus_lighthouse/core/services/app_lifecycle_handler.dart';
import 'package:focus_lighthouse/core/services/app_lifecycle_handler_impl.dart';
import 'package:focus_lighthouse/core/services/background_focus_service.dart';
import 'package:focus_lighthouse/core/services/background_focus_service_impl.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';
import 'package:focus_lighthouse/core/services/notification_service_impl.dart';
import 'package:focus_lighthouse/core/services/reminder_scheduler.dart';
import 'package:focus_lighthouse/core/services/reminder_scheduler_impl.dart';

// ── Notification ──

NotificationService bindNotifications(
  Ref ref,
  NotificationServiceImpl service,
) {
  ref.listen(settingsBridgeProvider, (_, next) {
    service.preferences = next;
  }, fireImmediately: true);
  ref.onDispose(service.dispose);
  return service;
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => bindNotifications(ref, NotificationServiceImpl()),
);

final notificationInitializedProvider = FutureProvider<void>((ref) async {
  final service = ref.watch(notificationServiceProvider);
  await service.initialize();
});

/// Exposes notification tap events for navigation routing.
/// Emits [NotificationPayload] when the user taps a local notification.
final notificationTapStreamProvider = Provider<Stream<NotificationPayload?>>((
  ref,
) {
  final service = ref.watch(notificationServiceProvider);
  return service.onNotificationTap;
});

// ── Lifecycle ──

final appLifecycleHandlerProvider = Provider<AppLifecycleHandler>((ref) {
  final handler = AppLifecycleHandlerImpl();
  handler.initialize();
  ref.onDispose(() => handler.dispose());
  return handler;
});

final appLifecycleStateProvider = StreamProvider<AppLifecycleState>((ref) {
  final handler = ref.watch(appLifecycleHandlerProvider);
  return handler.stateStream;
});

// ── Background Focus ──

final backgroundFocusServiceProvider = Provider<BackgroundFocusService>((ref) {
  return BackgroundFocusServiceImpl();
});

// ── Reminder Scheduler ──

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  final notificationService = ref.watch(notificationServiceProvider);
  final scheduler = ReminderSchedulerImpl(
    notificationService: notificationService,
  );
  ref.onDispose(() => scheduler.dispose());
  return scheduler;
});

// ── Achievement Notification ──

final achievementNotificationHandlerProvider =
    Provider<AchievementNotificationHandler>((ref) {
      final notificationService = ref.watch(notificationServiceProvider);
      return AchievementNotificationHandlerImpl(notificationService);
    });

// ── Background Focus Coordinator ──

/// Coordinates background/foreground transitions with the focus timer.
/// Watches lifecycle changes and snapshots/recovers timer state.
final focusBackgroundProvider = Provider<FocusBackgroundCoordinator>((ref) {
  final backgroundService = ref.watch(backgroundFocusServiceProvider);
  final lifecycleHandler = ref.watch(appLifecycleHandlerProvider);
  final coordinator = FocusBackgroundCoordinator(
    backgroundService: backgroundService,
    lifecycleHandler: lifecycleHandler,
  );
  ref.onDispose(() => coordinator.dispose());
  return coordinator;
});

class FocusBackgroundCoordinator {
  final BackgroundFocusService _backgroundService;
  final AppLifecycleHandler _lifecycleHandler;
  StreamSubscription<AppLifecycleState>? _subscription;

  FocusBackgroundCoordinator({
    required BackgroundFocusService backgroundService,
    required AppLifecycleHandler lifecycleHandler,
  }) : _backgroundService = backgroundService,
       _lifecycleHandler = lifecycleHandler;

  /// Called by the focus provider to register timer state tracking.
  /// [onBackgroundEntered] — callback when app backgrounds (save timer state).
  /// [onForegroundEntered] — callback when app resumes (recover timer state).
  void attach({
    required void Function() onBackgroundEntered,
    required void Function() onForegroundEntered,
  }) {
    _subscription?.cancel();
    try {
      _subscription = _lifecycleHandler.stateStream.listen((state) {
        if (state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive) {
          onBackgroundEntered();
        } else if (state == AppLifecycleState.resumed) {
          onForegroundEntered();
        }
      }, onError: (Object error) => reportFailure('App lifecycle', error));
    } catch (error) {
      reportFailure('Subscribe to app lifecycle', error);
    }
  }

  /// Snapshots the current timer state for later recovery.
  void snapshotTimer({
    required int remainingSeconds,
    required int totalSeconds,
  }) {
    _backgroundService.snapshotOnBackground(
      remainingSeconds: remainingSeconds,
      totalSeconds: totalSeconds,
    );
  }

  /// Whether a timer was running when the app backgrounded.
  bool get hasSnapshot => _backgroundService.hasSnapshot;

  /// Whether the timer completed while in background.
  bool get wouldHaveCompleted => _backgroundService.wouldHaveCompleted();

  /// Adjusted remaining seconds accounting for background time.
  /// [fallbackRemaining] is used when no in-memory snapshot exists
  /// (e.g. cold start from a persisted session).
  int adjustedRemainingWithFallback(int fallbackRemaining) => _backgroundService
      .calculateAdjustedRemaining(fallbackRemaining: fallbackRemaining);

  /// Clears the background snapshot.
  void clearSnapshot() => _backgroundService.clearSnapshot();

  void detach() {
    _subscription?.cancel();
    _subscription = null;
    clearSnapshot();
  }

  void dispose() => detach();
}
