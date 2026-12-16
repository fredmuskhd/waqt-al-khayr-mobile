import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class LocalNotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initialization;

  Future<void> initialize() {
    if (kIsWeb) return Future.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    timezone_data.initializeTimeZones();
    final timezoneInfo = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(timezoneInfo.identifier));

    final settings = InitializationSettings(
      android: const AndroidInitializationSettings('ic_stat_notification'),
      iOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      linux: const LinuxInitializationSettings(
        defaultActionName: 'Ouvrir Waqt Al Khayr',
      ),
      windows: const WindowsInitializationSettings(
        appName: 'Waqt Al Khayr',
        appUserModelId: 'WaqtAlKhayr.App',
        guid: '1d2b03a4-3980-47a6-a0c2-5cb91504fa61',
      ),
    );
    final initialized = await _plugin.initialize(settings);
    if (initialized == false) {
      throw StateError(
        'Le service de notifications locales n’a pas pu être initialisé.',
      );
    }
  }

  Future<bool> requestPermission() async {
    await initialize();
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }
    return true;
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();
    if (kIsWeb) return;
    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'waqt_al_khayr_updates',
          'Actualités et rappels',
          channelDescription:
              'Mises à jour de vos engagements et de la communauté.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
        linux: LinuxNotificationDetails(
          defaultActionName: 'Ouvrir Waqt Al Khayr',
        ),
      ),
      payload: payload,
    );
  }

  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime date,
    String? payload,
  }) async {
    validateScheduledDate(
      date: date,
      now: DateTime.now(),
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    );
    await initialize();
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      timezone.TZDateTime.from(date, timezone.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'waqt_al_khayr_reminders',
          'Rappels solidaires',
          channelDescription:
              'Rappels planifiés pour vos missions et campagnes.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  Future<void> cancel(int id) async {
    await initialize();
    if (kIsWeb) return;
    await _plugin.cancel(id);
  }

  static int stableId(String value) {
    var hash = 0;
    for (final unit in value.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  static void validateScheduledDate({
    required DateTime date,
    required DateTime now,
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    if (isWeb) {
      throw UnsupportedError(
        'Les notifications programmées ne sont pas prises en charge sur le Web.',
      );
    }
    if (!date.isAfter(now)) {
      throw ArgumentError.value(date, 'date', 'La date doit être future.');
    }
    if (platform == TargetPlatform.linux) {
      throw UnsupportedError(
        'Les notifications programmées ne sont pas prises en charge sous Linux.',
      );
    }
  }
}
