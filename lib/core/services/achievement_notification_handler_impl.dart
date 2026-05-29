import 'package:focus_lighthouse/core/domain/entities/achievement_notification_data.dart';
import 'package:focus_lighthouse/core/services/achievement_notification_handler.dart';
import 'package:focus_lighthouse/core/services/notification_id.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';

class AchievementNotificationHandlerImpl
    implements AchievementNotificationHandler {
  final NotificationService _notificationService;

  AchievementNotificationHandlerImpl(this._notificationService);

  int _nextNotificationId = NotificationId.achievementBase;

  @override
  Future<void> notifyUnlock(
    AchievementNotificationData achievement, {
    String? title,
    String? body,
  }) async {
    await _notificationService.show(
      id: _nextNotificationId++,
      title: title ?? 'Achievement Unlocked!',
      body: body ?? '${achievement.iconEmoji} ${achievement.name}: ${achievement.description}',
      payload: const NotificationPayload(screen: 'lighthouse'),
    );
  }

  @override
  Future<void> notifyMultipleUnlocks(
    List<AchievementNotificationData> achievements, {
    String? title,
  }) async {
    if (achievements.isEmpty) return;

    if (achievements.length == 1) {
      await notifyUnlock(achievements.first, title: title);
      return;
    }

    final names =
        achievements.map((a) => '${a.iconEmoji} ${a.name}').join(', ');
    await _notificationService.show(
      id: _nextNotificationId++,
      title: title ?? '${achievements.length} Achievements Unlocked!',
      body: names,
      payload: const NotificationPayload(screen: 'lighthouse'),
    );
  }

  @override
  Future<int> handleNewUnlocks({
    required List<AchievementNotificationData> currentAchievements,
    required List<String> previousUnlockedIds,
    String? unlockTitle,
    String? multiUnlockTitle,
  }) async {
    final previous = previousUnlockedIds.toSet();
    final newlyUnlocked = currentAchievements
        .where((a) => !previous.contains(a.id))
        .toList();

    if (newlyUnlocked.isNotEmpty) {
      if (newlyUnlocked.length == 1) {
        await notifyUnlock(newlyUnlocked.first, title: unlockTitle);
      } else {
        await notifyMultipleUnlocks(newlyUnlocked, title: multiUnlockTitle);
      }
    }

    return newlyUnlocked.length;
  }
}
