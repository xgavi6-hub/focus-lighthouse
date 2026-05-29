import 'package:focus_lighthouse/core/domain/entities/achievement_notification_data.dart';

abstract class AchievementNotificationHandler {
  /// Sends a local notification for a newly unlocked achievement.
  /// [title] and [body] allow callers to pass localized strings;
  /// falls back to defaults in the implementation.
  Future<void> notifyUnlock(
    AchievementNotificationData achievement, {
    String? title,
    String? body,
  });

  /// Sends a batch notification for multiple newly unlocked achievements.
  Future<void> notifyMultipleUnlocks(
    List<AchievementNotificationData> achievements, {
    String? title,
  });

  /// Checks the current lighthouse state and sends notifications for
  /// any newly unlocked achievements since the last known state.
  /// Returns the number of newly unlocked achievements.
  /// [unlockTitle] and [multiUnlockTitle] allow callers to pass
  /// localized notification title templates.
  Future<int> handleNewUnlocks({
    required List<AchievementNotificationData> currentAchievements,
    required List<String> previousUnlockedIds,
    String? unlockTitle,
    String? multiUnlockTitle,
  });
}
