import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class LocalNotificationService {
  LocalNotificationService._();

  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const int _dailySuggestionNotificationId = 8001;
  static const String _dailySuggestionChannelId =
      'daily_learning_suggestions_channel';
  static const String _dailySuggestionChannelName =
      'Daily Learning Suggestions';
  static const String _dailySuggestionChannelDescription =
      'Daily learning suggestions reminder notifications.';

  static Future<void> initialize() async {
    tz.initializeTimeZones();
    final timezoneName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezoneName));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      defaultPresentAlert: true,
      defaultPresentBadge: true,
      defaultPresentSound: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notificationsPlugin.initialize(initSettings);
  }

  static Future<void> requestPermissions() async {
    final androidImplementation = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImplementation?.requestNotificationsPermission();
    await androidImplementation?.requestExactAlarmsPermission();

    final iosImplementation = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await iosImplementation?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  static Future<void> scheduleDailyMorningLearningSuggestion() async {
    final now = tz.TZDateTime.now(tz.local);
    var next8AM = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      8,
      0,
    );

    if (!next8AM.isAfter(now)) {
      next8AM = next8AM.add(const Duration(days: 1));
    }

    const androidNotificationDetails = AndroidNotificationDetails(
      _dailySuggestionChannelId,
      _dailySuggestionChannelName,
      channelDescription: _dailySuggestionChannelDescription,
      importance: Importance.max,
      priority: Priority.high,
    );

    const iosNotificationDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const notificationDetails = NotificationDetails(
      android: androidNotificationDetails,
      iOS: iosNotificationDetails,
    );

    final androidScheduleMode = await _resolveAndroidScheduleMode();

    await _notificationsPlugin.zonedSchedule(
      _dailySuggestionNotificationId,
      'New topic suggestions are ready',
      'You have new suggestions to learn fresh topics today.',
      next8AM,
      notificationDetails,
      androidScheduleMode: androidScheduleMode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'daily_learning_suggestion',
    );
  }

  static Future<void> cancelDailyMorningLearningSuggestion() async {
    await _notificationsPlugin.cancel(_dailySuggestionNotificationId);
  }

  static Future<AndroidScheduleMode> _resolveAndroidScheduleMode() async {
    final androidImplementation = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidImplementation == null) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }

    final canScheduleExactAlarms =
        await androidImplementation.canScheduleExactNotifications() ?? false;

    if (canScheduleExactAlarms) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }

    return AndroidScheduleMode.inexactAllowWhileIdle;
  }
}
