/// Lightweight DTO used by core services to describe an achievement
/// for notification purposes — avoids a core→features dependency on
/// [AchievementEntity] from features/lighthouse/.
class AchievementNotificationData {
  final String id;
  final String name;
  final String description;
  final String iconEmoji;

  const AchievementNotificationData({
    required this.id,
    required this.name,
    required this.description,
    required this.iconEmoji,
  });
}
