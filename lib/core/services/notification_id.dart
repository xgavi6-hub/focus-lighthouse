/// Notification ID namespaces to prevent collisions across subsystems.
///
/// flutter_local_notifications uses the ID as a primary key —
/// scheduling a notification with the same ID silently replaces
/// the previous one. These ranges keep subsystems isolated.
///
/// ── Range allocation ──
/// Focus:         1000 – 1999
/// Reminders:     2000 – 2999
/// Achievements:  3000 – 3999
class NotificationId {
  NotificationId._();

  // ── Focus (1000–1999) ──

  static const int focusCompletion = 1000;

  // ── Reminders (2000–2999) ──

  static const int dailyReminder = 2000;
  static const int streakWarning = 2001;

  // ── Achievements (3000–3999) ──

  static const int achievementBase = 3000;

  /// Returns the next achievement notification id.
  /// Callers should track a counter starting from [achievementBase].
  static int achievementId(int offset) => achievementBase + offset;
}
