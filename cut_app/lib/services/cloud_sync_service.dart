import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../models/cloud_data.dart';
import '../models/user_profile.dart';
import '../utils/day_key.dart';

/// Reads and writes a signed-in user's `cut_users/{uid}` document.
///
/// All days live in that one document, so opening the app costs a single read.
/// Firestore limits a document to 1 MiB, which is well over a year of logging.
class CloudSyncService {
  final FirebaseFirestore _db;

  CloudSyncService(this._db);

  DocumentReference<Map<String, dynamic>> _doc(String userId) =>
      _db.collection('cut_users').doc(userId);

  DocumentReference<Map<String, dynamic>> _workoutsDoc(String userId) =>
      _doc(userId).collection('workouts').doc('data');

  /// Returns null if the user has nothing in the cloud yet. Throws if offline.
  ///
  /// Workouts are read separately and never make this fail: if they cannot be
  /// read, the food log and profile still load.
  Future<CloudData?> fetch(String userId) async {
    // Both documents are requested at once. The workouts read never throws.
    final workoutsRequest = _fetchWorkouts(userId);
    final snapshot =
        await _doc(userId).get(const GetOptions(source: Source.server));
    final workouts = await workoutsRequest;
    final data = snapshot.data();
    if (data == null && (workouts == null || workouts.isEmpty)) return null;
    return parse(data ?? const {}, workouts: workouts);
  }

  Future<CloudWorkouts?> _fetchWorkouts(String userId) async {
    try {
      final snapshot = await _workoutsDoc(userId)
          .get(const GetOptions(source: Source.server));
      final data = snapshot.data();
      return data == null ? const CloudWorkouts() : parseWorkouts(data);
    } catch (e) {
      debugPrint('Could not load workouts: $e');
      return null;
    }
  }

  /// Uploads the routine and the workouts given; the rest is left alone.
  Future<void> pushWorkouts(
    String userId, {
    Map<String, dynamic>? routine,
    Map<String, Map<String, dynamic>> sessions = const {},
  }) {
    return _workoutsDoc(userId).set({
      if (routine != null) 'routine': routine,
      // An empty map would overwrite every workout, even when merging.
      if (sessions.isNotEmpty) 'sessions': sessions,
      'syncedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static CloudWorkouts parseWorkouts(Map<String, dynamic> data) {
    final routine = data['routine'];
    return CloudWorkouts(
      routine: routine is Map ? Map<String, dynamic>.from(routine) : null,
      sessions: _mapOfMaps(data['sessions']),
    );
  }

  /// Uploads only what is given; everything else in the cloud is left alone.
  Future<void> push(
    String userId, {
    UserProfile? profile,
    Map<String, Map<String, dynamic>> days = const {},
    Map<String, Map<String, dynamic>> foods = const {},
  }) {
    return _doc(userId).set({
      if (profile != null) 'profile': profile.toJson(),
      // An empty map would overwrite every day, even when merging.
      if (days.isNotEmpty) 'days': days,
      if (foods.isNotEmpty) 'foods': foods,
      // Not 'updatedAt': that field dates the legacy log (see [parse]).
      'syncedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Map<String, Map<String, dynamic>> _mapOfMaps(dynamic raw) => {
        if (raw is Map)
          for (final MapEntry(:key, :value) in raw.entries)
            if (value is Map) key.toString(): Map<String, dynamic>.from(value),
      };

  static CloudData parse(Map<String, dynamic> data, {CloudWorkouts? workouts}) {
    UserProfile? profile;
    final rawProfile = data['profile'];
    if (rawProfile is Map) {
      try {
        profile = UserProfile.fromJson(Map<String, dynamic>.from(rawProfile));
      } catch (_) {
        // Ignore an unreadable profile and keep the rest.
      }
    }

    final updatedAt = data['updatedAt'];
    final legacyLog = data['dailyLog'];
    return CloudData(
      profile: profile,
      days: _mapOfMaps(data['days']),
      foods: _mapOfMaps(data['foods']),
      legacyDay: updatedAt is Timestamp ? dayKey(updatedAt.toDate()) : null,
      legacyLog: legacyLog is List ? legacyLog : const [],
      workouts: workouts,
    );
  }
}
