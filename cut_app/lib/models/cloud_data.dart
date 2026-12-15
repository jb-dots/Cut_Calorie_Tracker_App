import 'user_profile.dart';

/// A user's data as stored in the cloud.
class CloudData {
  final UserProfile? profile;

  /// Day key -> `{food: [...], waterMl: n}`.
  final Map<String, Map<String, dynamic>> days;

  /// Log written by older app versions, which did not record its date.
  /// [legacyDay] is the day it was last updated.
  final String? legacyDay;
  final List<dynamic> legacyLog;

  const CloudData({
    this.profile,
    this.days = const {},
    this.legacyDay,
    this.legacyLog = const [],
  });
}
