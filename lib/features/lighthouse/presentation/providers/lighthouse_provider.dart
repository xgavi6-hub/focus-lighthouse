import 'package:focus_lighthouse/core/providers/local_day_provider.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/achievement_notification_data.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/features/lighthouse/data/repository_impl/lighthouse_repository_impl.dart';
import 'package:focus_lighthouse/features/lighthouse/domain/entities/achievement_entity.dart';
import 'package:focus_lighthouse/features/lighthouse/domain/usecases/lighthouse_use_case.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// Default hour (24h) for the streak-at-risk warning.
/// Fires in the evening to remind users who haven't completed
/// a session yet today.  Can be overridden per-user when the
/// daily-reminder-time bridge is available.
const _defaultStreakCheckHour = 18;

final lighthouseRepositoryProvider = Provider<LighthouseRepositoryImpl>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  return LighthouseRepositoryImpl(isarService);
});

final lighthouseUseCaseProvider = Provider<LighthouseUseCase>((ref) {
  final repository = ref.watch(lighthouseRepositoryProvider);
  return LighthouseUseCase(repository);
});

class LighthouseNotifier extends AsyncNotifier<LighthouseState> {
  @override
  Future<LighthouseState> build() async {
    final account = ref.watch(accountSessionProvider);
    ref.watch(sessionRevisionProvider);
    const empty = LighthouseState(
      totalFocusSeconds: 0,
      currentStreak: 0,
      longestStreak: 0,
      unlockedAchievementIds: [],
      achievements: [],
    );
    if (!account.active) return empty;
    ref.watch(localDayProvider);
    final userId = account.userId;
    final useCase = ref.watch(lighthouseUseCaseProvider);
    final enabled = ref.watch(notificationsEnabledProvider);
    var disposed = false;
    ref.onDispose(() => disposed = true);
    await ref.watch(initialPullProvider.future);
    if (disposed || !account.active) return empty;
    final result = await useCase.loadState(userId: userId);

    if (disposed || !account.active) return empty;
    if (enabled && ref.read(notificationsEnabledProvider)) {
      if (result.newUnlocks.isNotEmpty) {
        _notifyNewUnlocks(
          currentAchievements: result.achievements
              .where((a) => result.newUnlocks.contains(a.id))
              .toList(),
        );
      }
      _scheduleStreakWarningIfNeeded(result);
    }

    _syncProgressToCloud(result, userId);
    return result;
  }

  Future<void> refresh() async {
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    await ref.read(cloudSyncServiceProvider).pullAll(account.userId);
    if (!account.active) return;
    ref.invalidateSelf();
    await future;
  }

  void _syncProgressToCloud(LighthouseState s, String userId) {
    ref
        .read(cloudDataServiceProvider)
        .upsertProgress({
          'user_id': userId,
          'total_focus_seconds': s.totalFocusSeconds,
          'current_streak': s.currentStreak,
          'longest_streak': s.longestStreak,
          'unlocked_achievements': s.unlockedAchievementIds.toString(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .catchError((Object error) => reportFailure('Sync progress', error));
  }

  /// Schedules a one-shot streak-at-risk notification if the user
  /// has an active streak of 2+ days.  FocusNotifier cancels it
  /// when a session is completed today.
  void _scheduleStreakWarningIfNeeded(LighthouseState result) {
    if (result.currentStreak < 2) return;
    final loc = ref.read(appLocalizationsProvider);
    final scheduler = ref.read(reminderSchedulerProvider);
    bestEffort(
      'Schedule streak warning',
      () => scheduler.scheduleStreakWarning(
        checkHour: _defaultStreakCheckHour,
        tomorrow: result.hasFocusedToday,
        title: loc.streakWarningTitle,
        body: loc.streakWarningBody,
      ),
    );
  }

  void _notifyNewUnlocks({
    required List<AchievementEntity> currentAchievements,
  }) {
    final loc = ref.read(appLocalizationsProvider);
    // Map feature entities to the lightweight core DTO before
    // crossing the feature→core boundary.
    final unlocked = currentAchievements
        .where((a) => a.isUnlocked)
        .map(
          (a) => AchievementNotificationData(
            id: a.id,
            name: loc.achievementName(a.id),
            description: loc.achievementDesc(a.id),
            iconEmoji: a.iconEmoji,
          ),
        )
        .toList();

    final handler = ref.read(achievementNotificationHandlerProvider);
    bestEffort('Notify achievements', () async {
      await handler.handleNewUnlocks(
        currentAchievements: unlocked,
        previousUnlockedIds: const [],
        unlockTitle: loc.achievementUnlockedTitle,
        multiUnlockTitle: loc.achievementsUnlockedTitle(unlocked.length),
      );
    });
  }
}

final lighthouseProvider =
    AsyncNotifierProvider<LighthouseNotifier, LighthouseState>(
      LighthouseNotifier.new,
    );
