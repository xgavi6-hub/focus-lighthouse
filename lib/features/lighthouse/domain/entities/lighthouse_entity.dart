class LighthouseEntity {
  final int totalFocusSeconds;
  final int currentStreak;
  final int longestStreak;
  final List<String> unlockedAchievementIds;

  const LighthouseEntity({
    this.totalFocusSeconds = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.unlockedAchievementIds = const [],
  });

  LighthouseEntity copyWith({
    int? totalFocusSeconds,
    int? currentStreak,
    int? longestStreak,
    List<String>? unlockedAchievementIds,
  }) {
    return LighthouseEntity(
      totalFocusSeconds: totalFocusSeconds ?? this.totalFocusSeconds,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      unlockedAchievementIds:
          unlockedAchievementIds ?? this.unlockedAchievementIds,
    );
  }
}
