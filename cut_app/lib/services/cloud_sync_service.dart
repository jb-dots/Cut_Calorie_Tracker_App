import 'package:cloud_firestore/cloud_firestore.dart';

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

  /// Returns null if the user has nothing in the cloud yet. Throws if offline.
  Future<CloudData?> fetch(String userId) async {
    final snapshot =
        await _doc(userId).get(const GetOptions(source: Source.server));
    final data = snapshot.data();
    return data == null ? null : parse(data);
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

  static CloudData parse(Map<String, dynamic> data) {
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
    );
  }
}
