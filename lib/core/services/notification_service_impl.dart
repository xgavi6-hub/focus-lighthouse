import 'dart:async';
import 'dart:convert';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_init;
import 'package:timezone/timezone.dart' as tz;
import 'package:focus_lighthouse/core/services/notification_service.dart';

class NotificationServiceImpl implements NotificationService {
  SettingsBridge preferences = const SettingsBridge();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  final StreamController<NotificationPayload?> _tapController =
      StreamController<NotificationPayload?>.broadcast();

  @override
  Stream<NotificationPayload?> get onNotificationTap => _tapController.stream;

  static const _channelId = 'focus_lighthouse_v3';
  static const _channelName = 'Focus Lighthouse';
  static const _channelDescription =
      'Focus timer and achievement notifications';

  @override
  Future<void> initialize() async {
    tz_init.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings(
      '@drawable/ic_notification',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) {
        final raw = response.payload;
        if (raw != null && raw.isNotEmpty) {
          try {
            final json = jsonDecode(raw) as Map<String, dynamic>;
            _tapController.add(NotificationPayload.fromJson(json));
          } catch (_) {
            _tapController.add(null);
          }
        } else {
          _tapController.add(null);
        }
      },
    );

    const androidChannel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.high,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(androidChannel);
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    NotificationPayload? payload,
  }) async {
    if (!preferences.notificationsEnabled) return;
    await _plugin.show(
      id,
      title,
      body,
      _platformDetails(payload: payload),
      payload: payload != null ? jsonEncode(payload.toJson()) : null,
    );
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    NotificationPayload? payload,
    bool recurring = false,
  }) async {
    if (!preferences.notificationsEnabled) return;
    final tzDateTime = tz.TZDateTime.from(scheduledAt, tz.local);
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tzDateTime,
      _platformDetails(payload: payload),
      payload: payload != null ? jsonEncode(payload.toJson()) : null,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: recurring ? DateTimeComponents.time : null,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await _plugin.cancel(id);
  }

  @override
  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final g = await ios?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    if (android != null) return await areNotificationsEnabled();
    return g ?? true;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }
    return true;
  }

  @override
  void dispose() {
    _tapController.close();
  }

  NotificationDetails _platformDetails({NotificationPayload? payload}) {
    // Android freezes sound and vibration on first channel creation.
    final sound = preferences.soundEnabled;
    final vibrate = preferences.hapticEnabled;
    final channel = sound && vibrate
        ? _channelId
        : '${_channelId}_${sound}_$vibrate';
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        _channelName,
        playSound: sound,
        enableVibration: vibrate,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_notification',
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: sound,
      ),
    );
  }
}
