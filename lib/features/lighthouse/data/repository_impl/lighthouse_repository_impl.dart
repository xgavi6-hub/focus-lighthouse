import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/domain/focus_calendar.dart';
import 'package:focus_lighthouse/core/storage/completed_sessions.dart';
import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/lighthouse_collection.dart';
import 'package:focus_lighthouse/features/lighthouse/domain/entities/achievement_entity.dart';
import 'package:focus_lighthouse/features/lighthouse/domain/entities/lighthouse_entity.dart';
import 'package:focus_lighthouse/features/lighthouse/domain/repository/lighthouse_repository.dart';

class LighthouseRepositoryImpl implements LighthouseRepository {
  final IsarService _isarService;

  const LighthouseRepositoryImpl(this._isarService);

  Isar get _isar => _isarService.isar;

  @override
  Future<LighthouseEntity> getLighthouseState({required String userId}) async {
    final collection = await _isar.lighthouseCollections
        .where()
        .userIdEqualTo(userId)
        .findFirst();

    if (collection == null) {
      return LighthouseEntity();
    }

    return LighthouseEntity(
      totalFocusSeconds: collection.totalFocusSeconds,
      currentStreak: collection.currentStreak,
      longestStreak: collection.longestStreak,
      unlockedAchievementIds: collection.unlockedAchievementIds,
    );
  }

  @override
  Future<void> saveLighthouseState({
    required String userId,
    required LighthouseEntity state,
  }) async {
    await _isar.writeTxn(() async {
      final existing = await _isar.lighthouseCollections
          .where()
          .userIdEqualTo(userId)
          .findFirst();

      if (existing != null) {
        final updated = LighthouseCollection(
          id: existing.id,
          userId: userId,
          totalFocusSeconds: state.totalFocusSeconds,
          currentStreak: state.currentStreak,
          longestStreak: state.longestStreak,
          unlockedAchievementIds: state.unlockedAchievementIds,
        );
        await _isar.lighthouseCollections.put(updated);
      } else {
        final created = LighthouseCollection(
          userId: userId,
          totalFocusSeconds: state.totalFocusSeconds,
          currentStreak: state.currentStreak,
          longestStreak: state.longestStreak,
          unlockedAchievementIds: state.unlockedAchievementIds,
        );
        await _isar.lighthouseCollections.put(created);
      }
    });
  }

  @override
  Future<FocusSessionSummary> getFocusSessionSummary({
    required String userId,
  }) async {
    final now = clock.now();
    final allCompleted = await completedSessions(
      _isarService,
      userId: userId,
      through: now,
    );
    final todayStart = localDay(now);
    final weekAgo = localDay(todayStart, -6);
    final completedDates = <DateTime>{};

    bool hasDeep = false;
    bool hasEarly = false;
    bool hasLate = false;
    int weeklyCount = 0;
    int totalFocusSeconds = 0;
    int focusCompletedCount = 0;

    for (final session in allCompleted) {
      focusCompletedCount++;
      totalFocusSeconds += session.durationMinutes * 60;
      if (session.durationMinutes >= 50) {
        hasDeep = true;
      }

      final completedAt = session.completedAt;
      if (completedAt == null) continue;

      if (completedAt.hour < 8) {
        hasEarly = true;
      }
      if (completedAt.hour >= 22) {
        hasLate = true;
      }

      completedDates.add(localDay(completedAt));
      if (!completedAt.isBefore(weekAgo)) {
        weeklyCount++;
      }
    }

    final streaks = focusStreaks(completedDates, today: now);

    return FocusSessionSummary(
      completedCount: focusCompletedCount,
      totalSeconds: totalFocusSeconds,
      hasDeepSession: hasDeep,
      hasEarlySession: hasEarly,
      hasLateSession: hasLate,
      currentStreak: streaks.currentStreak,
      bestStreak: streaks.bestStreak,
      hasFocusedToday: completedDates.contains(todayStart),
      weeklyCount: weeklyCount,
    );
  }

  @override
  Future<List<AchievementEntity>> getAchievements({
    required String userId,
    required LighthouseEntity lighthouse,
  }) async {
    final allUnlocked = lighthouse.unlockedAchievementIds.toSet();

    return AchievementEntity.definitions.map((def) {
      if (allUnlocked.contains(def.id)) {
        return def.copyWith(isUnlocked: true, unlockedAt: clock.now());
      }
      return def;
    }).toList();
  }
}
