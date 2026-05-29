import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/lighthouse_collection.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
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
  Future<void> ensureState({
    required String userId,
    required LighthouseEntity state,
  }) async {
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
      await _isar.writeTxn(() async {
        await _isar.lighthouseCollections.put(updated);
      });
    } else {
      final created = LighthouseCollection(
        userId: userId,
        totalFocusSeconds: state.totalFocusSeconds,
        currentStreak: state.currentStreak,
        longestStreak: state.longestStreak,
        unlockedAchievementIds: state.unlockedAchievementIds,
      );
      await _isar.writeTxn(() async {
        await _isar.lighthouseCollections.put(created);
      });
    }
  }

  @override
  Future<FocusSessionSummary> getFocusSessionSummary({
    required String userId,
  }) async {
    final allCompleted = await _isar.focusSessionCollections
        .where()
        .userIdEqualTo(userId)
        .filter()
        .timerStatusEqualTo(TimerStatus.completed)
        .findAll();

    // Read isFocusSession flags from SharedPreferences
    final prefs = await SharedPreferences.getInstance();

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekAgo = todayStart.subtract(const Duration(days: 6));

    bool hasDeep = false;
    bool hasEarly = false;
    bool hasLate = false;
    int weeklyCount = 0;
    int totalFocusSeconds = 0;
    int focusCompletedCount = 0;

    for (final session in allCompleted) {
      // Only count focus sessions (not simple timer)
      final isFocus = prefs.getBool('session_type_${session.sessionId}') ?? true;
      if (!isFocus) continue;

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

      if (completedAt.isAfter(weekAgo)) {
        weeklyCount++;
      }
    }

    // Streak is calculated from focus-only sessions already filtered above
    // but we need ALL focus sessions dates for streak, so re-iterate
    int streak = 0;
    final completedDates = <String>{};
    for (final session in allCompleted) {
      final isFocus = prefs.getBool('session_type_${session.sessionId}') ?? true;
      if (!isFocus) continue;
      final completedAt = session.completedAt;
      if (completedAt == null) continue;
      final key =
          '${completedAt.year}-${completedAt.month.toString().padLeft(2, '0')}-${completedAt.day.toString().padLeft(2, '0')}';
      completedDates.add(key);
    }

    for (int i = 0; i < 365; i++) {
      final date = todayStart.subtract(Duration(days: i));
      final key =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      if (completedDates.contains(key)) {
        streak++;
      } else {
        break;
      }
    }

    return FocusSessionSummary(
      completedCount: focusCompletedCount,
      totalSeconds: totalFocusSeconds,
      hasDeepSession: hasDeep,
      hasEarlySession: hasEarly,
      hasLateSession: hasLate,
      currentStreak: streak,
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
        return def.copyWith(isUnlocked: true, unlockedAt: DateTime.now());
      }
      return def;
    }).toList();
  }
}
