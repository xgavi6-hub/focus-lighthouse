class AchievementEntity {
  final String id;
  final String name;
  final String description;
  final String iconEmoji;
  final bool isUnlocked;
  final DateTime? unlockedAt;

  const AchievementEntity({
    required this.id,
    required this.name,
    required this.description,
    required this.iconEmoji,
    this.isUnlocked = false,
    this.unlockedAt,
  });

  AchievementEntity copyWith({
    String? id,
    String? name,
    String? description,
    String? iconEmoji,
    bool? isUnlocked,
    DateTime? unlockedAt,
  }) {
    return AchievementEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      unlockedAt: unlockedAt ?? this.unlockedAt,
    );
  }

  /// All achievement definitions. The usecase checks which are unlocked.
  static const List<AchievementEntity> definitions = [
    AchievementEntity(
      id: 'first_light',
      name: 'First Light',
      description: 'Complete your first focus session',
      iconEmoji: '🔆',
    ),
    AchievementEntity(
      id: 'getting_focused',
      name: 'Getting Focused',
      description: 'Complete 5 focus sessions',
      iconEmoji: '🎯',
    ),
    AchievementEntity(
      id: 'deep_work',
      name: 'Deep Work',
      description: 'Complete a 50+ minute session',
      iconEmoji: '🧠',
    ),
    AchievementEntity(
      id: 'marathon',
      name: 'Marathon',
      description: 'Complete 25 focus sessions',
      iconEmoji: '🏃',
    ),
    AchievementEntity(
      id: 'early_bird',
      name: 'Early Bird',
      description: 'Complete a session before 8 AM',
      iconEmoji: '🌅',
    ),
    AchievementEntity(
      id: 'night_owl',
      name: 'Night Owl',
      description: 'Complete a session after 10 PM',
      iconEmoji: '🦉',
    ),
    AchievementEntity(
      id: 'streak_3',
      name: 'Rising Tide',
      description: 'Reach a 3-day streak',
      iconEmoji: '🌊',
    ),
    AchievementEntity(
      id: 'streak_7',
      name: 'Lighthouse Keeper',
      description: 'Reach a 7-day streak',
      iconEmoji: '🏠',
    ),
    AchievementEntity(
      id: 'centurion',
      name: 'Centurion',
      description: 'Accumulate 100 total focus minutes',
      iconEmoji: '💯',
    ),
    AchievementEntity(
      id: 'beacon_master',
      name: 'Beacon Master',
      description: 'Reach lighthouse level 5',
      iconEmoji: '🌟',
    ),
    AchievementEntity(
      id: 'illuminator',
      name: 'Illuminator',
      description: 'Reach lighthouse level 10',
      iconEmoji: '💡',
    ),
    AchievementEntity(
      id: 'storm_rider',
      name: 'Storm Rider',
      description: 'Complete 10 focus sessions in one week',
      iconEmoji: '⛈️',
    ),
  ];
}
