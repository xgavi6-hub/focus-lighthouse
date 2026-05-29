/// User progression entity — all stats come from completed focus sessions.
class UserProgress {
  final int currentXP;
  final int currentLevel;
  final int totalFocusMinutes; // only completed sessions
  final int completedSessions;
  final int streakDays;

  const UserProgress({
    this.currentXP = 0,
    this.currentLevel = 1,
    this.totalFocusMinutes = 0,
    this.completedSessions = 0,
    this.streakDays = 0,
  });

  /// XP required for a given level: level² × 100
  static int xpForLevel(int level) => level * level * 100;

  /// XP required to reach the NEXT level.
  int get xpToNextLevel => xpForLevel(currentLevel);

  /// XP progress within current level (0.0–1.0).
  double get levelProgress =>
      xpToNextLevel > 0 ? (currentXP / xpToNextLevel).clamp(0.0, 1.0) : 0.0;

  /// Add XP from a completed session. Each completed minute = 1 XP.
  UserProgress addXP(int completedMinutes, {int streakDays = 0}) {
    final newXP = currentXP + completedMinutes;
    var newLevel = currentLevel;
    while (newXP >= xpForLevel(newLevel)) {
      newLevel++;
    }
    return UserProgress(
      currentXP: newXP,
      currentLevel: newLevel,
      totalFocusMinutes: totalFocusMinutes + completedMinutes,
      completedSessions: completedSessions + 1,
      streakDays: streakDays,
    );
  }

  UserProgress updateStreak(int streak) {
    return UserProgress(
      currentXP: currentXP,
      currentLevel: currentLevel,
      totalFocusMinutes: totalFocusMinutes,
      completedSessions: completedSessions,
      streakDays: streak,
    );
  }
}
