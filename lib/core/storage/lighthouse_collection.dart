import 'package:isar_community/isar.dart';

part 'lighthouse_collection.g.dart';

@collection
class LighthouseCollection {
  LighthouseCollection({
    this.id = Isar.autoIncrement,
    required this.userId,
    this.totalFocusSeconds = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.unlockedAchievementIds = const [],
  });

  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String userId;

  late int totalFocusSeconds;

  late int currentStreak;

  late int longestStreak;

  late List<String> unlockedAchievementIds;
}
