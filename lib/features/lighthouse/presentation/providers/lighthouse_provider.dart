import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/entities/achievement_notification_data.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/storage/lighthouse_collection.dart';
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
    final userId = ref.watch(currentUserIdProvider);
    final isar = ref.read(isarServiceProvider);
    await CloudSyncService(isar).pullAll(userId);
    final useCase = ref.watch(lighthouseUseCaseProvider);

    // Ensure a base record exists
    final repository = ref.watch(lighthouseRepositoryProvider);
    final existing = await repository.getLighthouseState(userId: userId);
    await repository.ensureState(userId: userId, state: existing);

    final result = await useCase.loadState(userId: userId);

    // Check for new unlocks and notify
    _notifyNewUnlocks(
      currentAchievements: result.achievements,
      previousUnlockedIds: existing.unlockedAchievementIds,
    );

    // Schedule streak-at-risk warning if the user has an active streak.
    _scheduleStreakWarningIfNeeded(result.currentStreak);

    _syncProgressToCloud(result, userId);
    _pullAndMergeProgress(userId);
    return result;
  }

  Future<void> refresh() async {
    final useCase = ref.read(lighthouseUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);

    final repository = ref.read(lighthouseRepositoryProvider);
    final existing = await repository.getLighthouseState(userId: userId);
    await repository.ensureState(userId: userId, state: existing);

    // Pull from cloud before computing local to get cross-device totals
    await _pullAndMergeProgress(userId);

    final result = await useCase.loadState(userId: userId);

    // Check for new unlocks and notify
    _notifyNewUnlocks(
      currentAchievements: result.achievements,
      previousUnlockedIds: existing.unlockedAchievementIds,
    );

    // Re-evaluate streak warning after refresh.
    _scheduleStreakWarningIfNeeded(result.currentStreak);

    _syncProgressToCloud(result, userId);
    state = AsyncData(result);
  }

  void _syncProgressToCloud(LighthouseState s, String userId) {
    CloudDataService().upsertProgress({
      'user_id': userId,
      'total_focus_seconds': s.totalFocusSeconds,
      'current_streak': s.currentStreak,
      'longest_streak': s.longestStreak,
      'unlocked_achievements': s.unlockedAchievementIds.toString(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _pullAndMergeProgress(String userId) async {
    try {
      final cloudSessions = await CloudDataService().fetchSessions();
      final int cloudTotalSec = _mergeIntervals(cloudSessions);
      final isar = ref.read(isarServiceProvider);
      final local = await isar.isar.lighthouseCollections
          .where()
          .userIdEqualTo(userId)
          .findFirst();
      if (cloudTotalSec > (local?.totalFocusSeconds ?? 0)) {
        await isar.isar.writeTxn(() async {
          if (local != null) {
            local.totalFocusSeconds = cloudTotalSec;
            await isar.isar.lighthouseCollections.put(local);
          } else {
            await isar.isar.lighthouseCollections.put(LighthouseCollection(
              userId: userId,
              totalFocusSeconds: cloudTotalSec,
            ));
          }
        });
      }
    } catch (_) {}
  }

  /// Merge overlapping time intervals from all sessions and return total seconds.
  static int _mergeIntervals(List<Map<String, dynamic>> sessions) {
    final intervals = <_Interval>[];
    for (final s in sessions) {
      final startStr = s['start_time'] as String?;
      final endStr = s['end_time'] as String?;
      final duration = (s['duration_minutes'] as int?) ?? 0;
      if (startStr != null && endStr != null) {
        intervals.add(_Interval(DateTime.parse(startStr), DateTime.parse(endStr)));
      } else {
        final created = s['created_at'] != null
            ? DateTime.parse(s['created_at'] as String)
            : DateTime.now();
        intervals.add(_Interval(
          created.subtract(Duration(minutes: duration)),
          created,
        ));
      }
    }
    if (intervals.isEmpty) return 0;
    intervals.sort((a, b) => a.start.compareTo(b.start));
    final merged = <_Interval>[];
    var cur = intervals.first;
    for (int i = 1; i < intervals.length; i++) {
      final next = intervals[i];
      if (!next.start.isAfter(cur.end)) {
        if (next.end.isAfter(cur.end)) cur = _Interval(cur.start, next.end);
      } else {
        merged.add(cur);
        cur = next;
      }
    }
    merged.add(cur);
    int total = 0;
    for (final m in merged) {
      total += m.end.difference(m.start).inSeconds;
    }
    return total;
  }

  /// Schedules a one-shot streak-at-risk notification if the user
  /// has an active streak of 2+ days.  FocusNotifier cancels it
  /// when a session is completed today.
  void _scheduleStreakWarningIfNeeded(int currentStreak) {
    if (currentStreak < 2) return;
    final loc = ref.read(appLocalizationsProvider);
    final scheduler = ref.read(reminderSchedulerProvider);
    scheduler.scheduleStreakWarning(
      checkHour: _defaultStreakCheckHour,
      title: loc.streakWarningTitle,
      body: loc.streakWarningBody,
    );
  }

  void _notifyNewUnlocks({
    required List<AchievementEntity> currentAchievements,
    required List<String> previousUnlockedIds,
  }) {
    final loc = ref.read(appLocalizationsProvider);
    // Map feature entities to the lightweight core DTO before
    // crossing the feature→core boundary.
    final unlocked = currentAchievements
        .where((a) => a.isUnlocked)
        .map((a) => AchievementNotificationData(
              id: a.id,
              name: loc.achievementName(a.id),
              description: loc.achievementDesc(a.id),
              iconEmoji: a.iconEmoji,
            ))
        .toList();

    final handler = ref.read(achievementNotificationHandlerProvider);
    handler.handleNewUnlocks(
      currentAchievements: unlocked,
      previousUnlockedIds: previousUnlockedIds,
      unlockTitle: loc.achievementUnlockedTitle,
      multiUnlockTitle: loc.achievementsUnlockedTitle(unlocked.length),
    );
  }
}

class _Interval {
  final DateTime start;
  final DateTime end;
  const _Interval(this.start, this.end);
}

final lighthouseProvider = AsyncNotifierProvider<LighthouseNotifier,
    LighthouseState>(LighthouseNotifier.new);
