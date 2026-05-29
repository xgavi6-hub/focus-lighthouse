import '../entities/achievement_entity.dart';
import '../entities/lighthouse_entity.dart';
import '../repository/lighthouse_repository.dart';

class LighthouseUseCase {
  final LighthouseRepository _repository;

  const LighthouseUseCase(this._repository);

  // ── Level & XP calculation (pure functions, no side effects) ──

  /// Seconds needed to reach level N (cumulative).
  /// Uses triangular numbers: N*(N+1)/2 pomodoros × 25 min each.
  static int _secondsForLevel(int level) {
    if (level <= 0) return 0;
    const secondsPerPomodoro = 25 * 60;
    return (level * (level + 1)) ~/ 2 * secondsPerPomodoro;
  }

  /// Current level based on totalFocusSeconds.
  static int calculateLevel(int totalFocusSeconds) {
    int level = 1;
    while (_secondsForLevel(level) <= totalFocusSeconds) {
      level++;
    }
    return level - 1;
  }

  /// XP within the current level (0 to xpToNext).
  static int calculateCurrentXp(int totalFocusSeconds) {
    final level = calculateLevel(totalFocusSeconds);
    return totalFocusSeconds - _secondsForLevel(level);
  }

  /// XP needed to advance from current level to next.
  static int calculateXpToNext(int totalFocusSeconds) {
    final level = calculateLevel(totalFocusSeconds);
    return _secondsForLevel(level + 1) - _secondsForLevel(level);
  }

  /// Progress ratio within current level (0.0–1.0).
  static double calculateProgress(int totalFocusSeconds) {
    final xp = calculateCurrentXp(totalFocusSeconds);
    final toNext = calculateXpToNext(totalFocusSeconds);
    if (toNext <= 0) return 1.0;
    return xp / toNext;
  }

  /// Brightness value (0.0–1.0) based on level. Scales logarithmically.
  static double calculateBrightness(int totalFocusSeconds) {
    final level = calculateLevel(totalFocusSeconds);
    if (level <= 1) return 0.2;
    if (level >= 20) return 1.0;
    return 0.2 + (level - 1) / 19.0 * 0.8;
  }

  // ── Achievement evaluation ──

  static List<String> evaluateNewUnlocks(
    FocusSessionSummary summary,
    LighthouseEntity lighthouse,
  ) {
    final alreadyUnlocked = lighthouse.unlockedAchievementIds.toSet();
    final newlyUnlocked = <String>[];

    // Check each achievement condition
    if (!alreadyUnlocked.contains('first_light') &&
        summary.completedCount >= 1) {
      newlyUnlocked.add('first_light');
    }
    if (!alreadyUnlocked.contains('getting_focused') &&
        summary.completedCount >= 5) {
      newlyUnlocked.add('getting_focused');
    }
    if (!alreadyUnlocked.contains('deep_work') && summary.hasDeepSession) {
      newlyUnlocked.add('deep_work');
    }
    if (!alreadyUnlocked.contains('marathon') && summary.completedCount >= 25) {
      newlyUnlocked.add('marathon');
    }
    if (!alreadyUnlocked.contains('early_bird') && summary.hasEarlySession) {
      newlyUnlocked.add('early_bird');
    }
    if (!alreadyUnlocked.contains('night_owl') && summary.hasLateSession) {
      newlyUnlocked.add('night_owl');
    }
    if (!alreadyUnlocked.contains('streak_3') && summary.currentStreak >= 3) {
      newlyUnlocked.add('streak_3');
    }
    if (!alreadyUnlocked.contains('streak_7') && summary.currentStreak >= 7) {
      newlyUnlocked.add('streak_7');
    }
    if (!alreadyUnlocked.contains('centurion') &&
        summary.totalSeconds >= 6000) {
      newlyUnlocked.add('centurion');
    }
    if (!alreadyUnlocked.contains('beacon_master') &&
        calculateLevel(summary.totalSeconds) >= 5) {
      newlyUnlocked.add('beacon_master');
    }
    if (!alreadyUnlocked.contains('illuminator') &&
        calculateLevel(summary.totalSeconds) >= 10) {
      newlyUnlocked.add('illuminator');
    }
    if (!alreadyUnlocked.contains('storm_rider') && summary.weeklyCount >= 10) {
      newlyUnlocked.add('storm_rider');
    }

    return newlyUnlocked;
  }

  static List<AchievementEntity> buildAchievementList({
    required List<String> unlockedIds,
    required DateTime now,
  }) {
    return AchievementEntity.definitions.map((def) {
      if (unlockedIds.contains(def.id)) {
        return def.copyWith(isUnlocked: true, unlockedAt: now);
      }
      return def;
    }).toList();
  }

  // ── Orchestration ──

  /// Load full lighthouse state including achievements.
  Future<LighthouseState> loadState({required String userId}) async {
    final lighthouse = await _repository.getLighthouseState(userId: userId);
    final summary = await _repository.getFocusSessionSummary(userId: userId);

    // Evaluate new unlocks
    final newUnlocks = evaluateNewUnlocks(summary, lighthouse);

    // Merge newly unlocked into state
    LighthouseEntity updated;
    if (newUnlocks.isNotEmpty) {
      final merged = {...lighthouse.unlockedAchievementIds, ...newUnlocks};
      updated = lighthouse.copyWith(
        totalFocusSeconds: summary.totalSeconds,
        currentStreak: summary.currentStreak,
        longestStreak: summary.currentStreak > lighthouse.longestStreak
            ? summary.currentStreak
            : lighthouse.longestStreak,
        unlockedAchievementIds: merged.toList(),
      );
      await _repository.saveLighthouseState(
        userId: userId,
        state: updated,
      );
    } else {
      updated = lighthouse.copyWith(
        totalFocusSeconds: summary.totalSeconds,
        currentStreak: summary.currentStreak,
        longestStreak: summary.currentStreak > lighthouse.longestStreak
            ? summary.currentStreak
            : lighthouse.longestStreak,
      );
      await _repository.saveLighthouseState(
        userId: userId,
        state: updated,
      );
    }

    final achievements = buildAchievementList(
      unlockedIds: updated.unlockedAchievementIds,
      now: DateTime.now(),
    );

    return LighthouseState(
      totalFocusSeconds: updated.totalFocusSeconds,
      currentStreak: updated.currentStreak,
      longestStreak: updated.longestStreak,
      unlockedAchievementIds: updated.unlockedAchievementIds,
      achievements: achievements,
    );
  }
}

/// Immutable view of the full lighthouse state for the UI.
class LighthouseState {
  final int totalFocusSeconds;
  final int currentStreak;
  final int longestStreak;
  final List<String> unlockedAchievementIds;
  final List<AchievementEntity> achievements;

  const LighthouseState({
    required this.totalFocusSeconds,
    required this.currentStreak,
    required this.longestStreak,
    required this.unlockedAchievementIds,
    required this.achievements,
  });

  int get level => LighthouseUseCase.calculateLevel(totalFocusSeconds);
  int get currentXp => LighthouseUseCase.calculateCurrentXp(totalFocusSeconds);
  int get xpToNext => LighthouseUseCase.calculateXpToNext(totalFocusSeconds);
  double get progress => LighthouseUseCase.calculateProgress(totalFocusSeconds);
  double get brightness =>
      LighthouseUseCase.calculateBrightness(totalFocusSeconds);

  String formatSeconds(int totalSeconds) {
    if (totalSeconds < 60) return '${totalSeconds}s';
    if (totalSeconds < 3600) return '${totalSeconds ~/ 60}m';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    return '${hours}h ${minutes}m';
  }

  String get totalFormatted => formatSeconds(totalFocusSeconds);
  String get xpFormatted => formatSeconds(currentXp);
  String get xpToNextFormatted => formatSeconds(xpToNext);
}
