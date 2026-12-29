import '../entities/achievement_entity.dart';
import '../entities/lighthouse_entity.dart';

/// Focus session data needed by the usecase to compute lighthouse state.
class FocusSessionSummary {
  final int completedCount;
  final int totalSeconds;
  final bool hasDeepSession;
  final bool hasEarlySession;
  final bool hasLateSession;
  final int currentStreak;
  final int weeklyCount;
  final int bestStreak;
  final bool hasFocusedToday;

  const FocusSessionSummary({
    this.completedCount = 0,
    this.totalSeconds = 0,
    this.hasDeepSession = false,
    this.hasEarlySession = false,
    this.hasLateSession = false,
    this.currentStreak = 0,
    this.weeklyCount = 0,
    this.bestStreak = 0,
    this.hasFocusedToday = false,
  });
}

abstract class LighthouseRepository {
  Future<LighthouseEntity> getLighthouseState({required String userId});
  Future<void> saveLighthouseState({
    required String userId,
    required LighthouseEntity state,
  });
  Future<FocusSessionSummary> getFocusSessionSummary({required String userId});
  Future<List<AchievementEntity>> getAchievements({
    required String userId,
    required LighthouseEntity lighthouse,
  });
}
