import 'user_profile.dart';

/// A user's workout routine and history as stored in the cloud. They live in
/// their own document, since a year of workouts would crowd the food log out
/// of the 1 MiB a document can hold.
class CloudWorkouts {
  /// The routine as JSON, if there is one.
  final Map<String, dynamic>? routine;

  /// Workout id -> the workout as JSON. A workout that was deleted stays,
  /// marked `deleted`, so that the deletion reaches the other devices.
  final Map<String, Map<String, dynamic>> sessions;

  const CloudWorkouts({
    this.routine,
    this.sessions = const {},
  });

  bool get isEmpty => routine == null && sessions.isEmpty;
}

/// A user's data as stored in the cloud.
class CloudData {
  final UserProfile? profile;

  /// Day key -> `{food: [...], waterMl: n}`.
  final Map<String, Map<String, dynamic>> days;

  /// The user's own foods by id.
  final Map<String, Map<String, dynamic>> foods;

  /// Log written by older app versions, which did not record its date.
  /// [legacyDay] is the day it was last updated.
  final String? legacyDay;
  final List<dynamic> legacyLog;

  /// Null when the workouts could not be read, which is not the same as
  /// having none. Everything else still loads.
  final CloudWorkouts? workouts;

  const CloudData({
    this.profile,
    this.days = const {},
    this.foods = const {},
    this.legacyDay,
    this.legacyLog = const [],
    this.workouts,
  });

  /// Whether the account holds anything at all.
  bool get hasContent =>
      profile != null ||
      days.isNotEmpty ||
      foods.isNotEmpty ||
      legacyLog.isNotEmpty ||
      !(workouts?.isEmpty ?? true);
}
