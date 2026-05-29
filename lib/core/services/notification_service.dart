import 'dart:async';

class NotificationPayload {
  final String? screen;
  final String? id;

  const NotificationPayload({this.screen, this.id});

  factory NotificationPayload.fromJson(Map<String, dynamic> json) {
    return NotificationPayload(
      screen: json['screen'] as String?,
      id: json['id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (screen != null) 'screen': screen,
        if (id != null) 'id': id,
      };
}

abstract class NotificationService {
  Stream<NotificationPayload?> get onNotificationTap;

  Future<void> initialize();
  Future<void> show({
    required int id,
    required String title,
    required String body,
    NotificationPayload? payload,
  });
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    NotificationPayload? payload,
    bool recurring = false,
  });
  Future<void> cancel(int id);
  Future<void> cancelAll();
  Future<bool> requestPermission();

  /// Returns the actual system-level notification permission status.
  /// On Android 13+, this queries the system setting rather than
  /// just returning the plugin's request result.
  Future<bool> areNotificationsEnabled();

  /// Releases resources held by the service (stream controllers, etc.).
  void dispose();
}
