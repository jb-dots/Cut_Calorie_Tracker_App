import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Everything the app asks of notifications. The real one talks to Android;
/// tests and platforms without notifications use [NoopNotifications].
abstract class AppNotifications {
  /// Asks to show notifications (Android 13 and up ask the user). Returns
  /// whether they are allowed.
  Future<bool> requestPermission();

  /// Shows a live countdown to [at] in the notification shade and on the lock
  /// screen, and "rest is over" when it ends, even if the app is closed or the
  /// phone is locked.
  Future<void> scheduleRestOver(DateTime at);

  Future<void> cancelRestOver();

  /// Shows a notification right now, to check that they get through.
  Future<void> showTest();

  /// A daily reminder at [at] to log meals, or none if null.
  Future<void> setMealReminder(TimeOfDay? at);

  /// A weekly reminder on [weekday] ([DateTime.monday] to [DateTime.sunday])
  /// at [at], or none if either is null.
  Future<void> setWeighInReminder({int? weekday, TimeOfDay? at});
}

class NoopNotifications implements AppNotifications {
  const NoopNotifications();

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleRestOver(DateTime at) async {}

  @override
  Future<void> cancelRestOver() async {}

  @override
  Future<void> showTest() async {}

  @override
  Future<void> setMealReminder(TimeOfDay? at) async {}

  @override
  Future<void> setWeighInReminder({int? weekday, TimeOfDay? at}) async {}
}

class LocalNotifications implements AppNotifications {
  static const _restId = 1;
  static const _restLiveId = 5;
  static const _mealId = 2;
  static const _weighInId = 3;
  static const _testId = 4;

  static const _restChannel = AndroidNotificationDetails(
    'rest_timer',
    'Rest timer',
    channelDescription: 'Tells you when your rest between sets is over',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_cut',
    category: AndroidNotificationCategory.alarm,
  );

  static AndroidNotificationDetails _countdown(DateTime end, int remainingMs) =>
      AndroidNotificationDetails(
        'rest_running',
        'Rest countdown',
        channelDescription: 'Shows the time left while you rest between sets',
        // Low importance: it sits in the shade without a sound or a pop-up.
        importance: Importance.low,
        priority: Priority.low,
        icon: 'ic_stat_cut',
        playSound: false,
        enableVibration: false,
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        showWhen: true,
        // The phone itself draws and updates the countdown, so it keeps
        // running with the app closed and shows on the lock screen.
        when: end.millisecondsSinceEpoch,
        usesChronometer: true,
        chronometerCountDown: true,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.progress,
        // Goes away by itself as "rest is over" takes its place.
        timeoutAfter: remainingMs,
      );

  static const _reminderChannel = AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'Reminders to log your meals and your weight',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    icon: 'ic_stat_cut',
  );

  final FlutterLocalNotificationsPlugin _plugin;
  final bool _hasLocalZone;

  LocalNotifications._(this._plugin, this._hasLocalZone);

  /// Sets everything up. Throws if the platform cannot do notifications.
  static Future<LocalNotifications> create() async {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_cut'),
      ),
    );

    tz_data.initializeTimeZones();
    var hasZone = false;
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
      hasZone = true;
    } catch (e) {
      // Without the phone's time zone, reminders would fire at the wrong hour.
      debugPrint('Could not read the time zone, reminders are off: $e');
    }
    return LocalNotifications._(plugin, hasZone);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? true;

  @override
  Future<void> scheduleRestOver(DateTime at) async {
    try {
      final remainingMs = at.difference(DateTime.now()).inMilliseconds;
      if (remainingMs > 1000) {
        await _plugin.show(
          id: _restLiveId,
          title: 'Resting',
          body: 'Your next set is when the timer reaches zero.',
          notificationDetails: NotificationDetails(
            android: _countdown(at, remainingMs),
          ),
        );
      }
      await _plugin.zonedSchedule(
        id: _restId,
        title: 'Rest over',
        body: 'Time for your next set.',
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: const NotificationDetails(android: _restChannel),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Could not schedule the rest alert: $e');
    }
  }

  @override
  Future<void> cancelRestOver() async {
    await _plugin.cancel(id: _restLiveId);
    await _plugin.cancel(id: _restId);
  }

  @override
  Future<void> showTest() => _plugin.show(
        id: _testId,
        title: 'Notifications are working',
        body: 'Rest timer alerts and reminders will show up like this.',
        notificationDetails:
            const NotificationDetails(android: _reminderChannel),
      );

  @override
  Future<void> setMealReminder(TimeOfDay? at) async {
    await _plugin.cancel(id: _mealId);
    if (at == null || !_hasLocalZone) return;
    await _repeat(
      id: _mealId,
      title: 'Log your meals',
      body: 'Take a minute to add what you ate today.',
      first: _next(at),
      repeat: DateTimeComponents.time,
    );
  }

  @override
  Future<void> setWeighInReminder({int? weekday, TimeOfDay? at}) async {
    await _plugin.cancel(id: _weighInId);
    if (weekday == null || at == null || !_hasLocalZone) return;
    await _repeat(
      id: _weighInId,
      title: 'Weigh-in day',
      body: 'Step on the scale and log your weight.',
      first: _next(at, weekday: weekday),
      repeat: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  Future<void> _repeat({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime first,
    required DateTimeComponents repeat,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: first,
        notificationDetails:
            const NotificationDetails(android: _reminderChannel),
        // A reminder a few minutes late does no harm, and this needs no
        // special permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: repeat,
      );
    } catch (e) {
      debugPrint('Could not schedule a reminder: $e');
    }
  }

  /// The next time the clock reads [at], on [weekday] if given.
  static tz.TZDateTime _next(TimeOfDay at, {int? weekday}) {
    final now = tz.TZDateTime.now(tz.local);
    for (var day = 0; day < 8; day++) {
      final candidate = tz.TZDateTime(
          tz.local, now.year, now.month, now.day + day, at.hour, at.minute);
      if (candidate.isAfter(now) &&
          (weekday == null || candidate.weekday == weekday)) {
        return candidate;
      }
    }
    return tz.TZDateTime(
        tz.local, now.year, now.month, now.day + 1, at.hour, at.minute);
  }
}
