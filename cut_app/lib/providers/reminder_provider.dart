import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notification_service.dart';
import 'calorie_provider.dart';

/// Replaced with the real thing in main.dart.
final notificationsProvider =
    Provider<AppNotifications>((ref) => const NoopNotifications());

/// The reminders the user chose. Kept on this phone only: notifications belong
/// to the device they are set up on.
class ReminderSettings {
  final bool meals;
  final TimeOfDay mealTime;
  final bool weighIn;

  /// [DateTime.monday] to [DateTime.sunday].
  final int weighInDay;
  final TimeOfDay weighInTime;

  const ReminderSettings({
    this.meals = false,
    this.mealTime = const TimeOfDay(hour: 19, minute: 0),
    this.weighIn = false,
    this.weighInDay = DateTime.monday,
    this.weighInTime = const TimeOfDay(hour: 7, minute: 0),
  });

  ReminderSettings copyWith({
    bool? meals,
    TimeOfDay? mealTime,
    bool? weighIn,
    int? weighInDay,
    TimeOfDay? weighInTime,
  }) =>
      ReminderSettings(
        meals: meals ?? this.meals,
        mealTime: mealTime ?? this.mealTime,
        weighIn: weighIn ?? this.weighIn,
        weighInDay: weighInDay ?? this.weighInDay,
        weighInTime: weighInTime ?? this.weighInTime,
      );
}

class ReminderNotifier extends Notifier<ReminderSettings> {
  static const _keyMeals = 'cutRemindMeals';
  static const _keyMealMinutes = 'cutRemindMealMinutes';
  static const _keyWeighIn = 'cutRemindWeighIn';
  static const _keyWeighInDay = 'cutRemindWeighInDay';
  static const _keyWeighInMinutes = 'cutRemindWeighInMinutes';

  static TimeOfDay _time(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60);
  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  @override
  ReminderSettings build() {
    final prefs = ref.read(sharedPrefsProvider);
    const defaults = ReminderSettings();
    final day = prefs.getInt(_keyWeighInDay) ?? defaults.weighInDay;
    return ReminderSettings(
      meals: prefs.getBool(_keyMeals) ?? false,
      mealTime: prefs.containsKey(_keyMealMinutes)
          ? _time(prefs.getInt(_keyMealMinutes)!)
          : defaults.mealTime,
      weighIn: prefs.getBool(_keyWeighIn) ?? false,
      weighInDay: day >= DateTime.monday && day <= DateTime.sunday
          ? day
          : defaults.weighInDay,
      weighInTime: prefs.containsKey(_keyWeighInMinutes)
          ? _time(prefs.getInt(_keyWeighInMinutes)!)
          : defaults.weighInTime,
    );
  }

  /// Schedules what was saved. Done at startup, since a reminder set up on an
  /// older version or lost with a time zone change would otherwise stay lost.
  Future<void> apply() async {
    final notifications = ref.read(notificationsProvider);
    await notifications.setMealReminder(state.meals ? state.mealTime : null);
    await notifications.setWeighInReminder(
      weekday: state.weighIn ? state.weighInDay : null,
      at: state.weighIn ? state.weighInTime : null,
    );
  }

  /// Shows a notification now. Returns false if the user did not allow them.
  Future<bool> sendTest() async {
    final notifications = ref.read(notificationsProvider);
    if (!await notifications.requestPermission()) return false;
    await notifications.showTest();
    return true;
  }

  /// Returns false if the user did not allow notifications, in which case the
  /// reminder stays off.
  Future<bool> setMeals(bool on) async {
    if (on && !await ref.read(notificationsProvider).requestPermission()) {
      return false;
    }
    state = state.copyWith(meals: on);
    await ref.read(sharedPrefsProvider).setBool(_keyMeals, on);
    await apply();
    return true;
  }

  Future<void> setMealTime(TimeOfDay time) async {
    state = state.copyWith(mealTime: time);
    await ref.read(sharedPrefsProvider).setInt(_keyMealMinutes, _minutes(time));
    await apply();
  }

  Future<bool> setWeighIn(bool on) async {
    if (on && !await ref.read(notificationsProvider).requestPermission()) {
      return false;
    }
    state = state.copyWith(weighIn: on);
    await ref.read(sharedPrefsProvider).setBool(_keyWeighIn, on);
    await apply();
    return true;
  }

  Future<void> setWeighInDay(int weekday) async {
    state = state.copyWith(weighInDay: weekday);
    await ref.read(sharedPrefsProvider).setInt(_keyWeighInDay, weekday);
    await apply();
  }

  Future<void> setWeighInTime(TimeOfDay time) async {
    state = state.copyWith(weighInTime: time);
    await ref
        .read(sharedPrefsProvider)
        .setInt(_keyWeighInMinutes, _minutes(time));
    await apply();
  }
}

final reminderProvider =
    NotifierProvider<ReminderNotifier, ReminderSettings>(ReminderNotifier.new);
