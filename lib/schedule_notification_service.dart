import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:svitlo/app_localization.dart';
import 'package:svitlo/schedule_reminder_plan.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class ScheduleNotificationService {
  ScheduleNotificationService._();

  static final instance = ScheduleNotificationService._();
  static const _channelId = 'schedule_reminders';
  String _languageCode = 'uk';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize({String languageCode = 'uk'}) async {
    _languageCode = languageCode;
    timezone_data.initializeTimeZones();
    final localTimeZone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimeZone.identifier));

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notification'),
      ),
    );
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await _createNotificationChannel(androidPlugin);
  }

  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'uk' && languageCode != 'en') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    _languageCode = languageCode;
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await _createNotificationChannel(androidPlugin);
  }

  Future<void> _createNotificationChannel(
    AndroidFlutterLocalNotificationsPlugin? androidPlugin,
  ) async {
    await androidPlugin?.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        localizeAppText('Нагадування про графік', _languageCode),
        description: localizeAppText(
          'Нагадування перед змінами за вибраною чергою.',
          _languageCode,
        ),
        importance: Importance.high,
      ),
    );
  }

  Future<bool> requestPermission() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await androidPlugin?.requestNotificationsPermission();
    return granted ?? await isPermissionGranted();
  }

  Future<bool> isPermissionGranted() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await androidPlugin?.areNotificationsEnabled() ?? false;
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  Future<void> schedule(
    List<ScheduleReminder> reminders, {
    String? languageCode,
  }) async {
    final currentLanguage = languageCode ?? _languageCode;
    final channelName = localizeAppText(
      'Нагадування про графік',
      currentLanguage,
    );
    final channelDescription = localizeAppText(
      'Нагадування перед змінами за вибраною чергою.',
      currentLanguage,
    );
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    for (final reminder in reminders) {
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: timezone.TZDateTime.from(
          reminder.triggerAt,
          timezone.local,
        ),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> showScheduleChanged({
    required String? queue,
    String? languageCode,
  }) async {
    final currentLanguage = languageCode ?? _languageCode;
    await _plugin.show(
      id: 3000,
      title: localizeAppText('Оновлено графік відключень', currentLanguage),
      body: localizeAppText(
        queue == null
            ? 'Перевірте актуальний графік на офіційному сайті.'
            : 'Черга $queue: перевірте нові інтервали графіка.',
        currentLanguage,
      ),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          localizeAppText('Нагадування про графік', currentLanguage),
          channelDescription: localizeAppText(
            'Нагадування перед змінами за вибраною чергою.',
            currentLanguage,
          ),
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
