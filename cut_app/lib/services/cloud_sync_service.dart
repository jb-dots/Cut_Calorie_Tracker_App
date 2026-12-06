import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/food_entry.dart';
import '../models/user_profile.dart';
import 'storage_service.dart';

class CloudSyncService {
  final FirebaseFirestore _db;
  final StorageService _storage;

  CloudSyncService(this._db, this._storage);

  Future<void> syncUserData({
    required UserProfile profile,
    required List<FoodEntry> log,
    String? userId,
  }) async {
    final docId = await _resolveDocId(userId);

    await _db.collection('cut_users').doc(docId).set({
      'profile': profile.toJson(),
      'dailyLog': log.map((e) => e.toJson()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
      'docId': docId,
      'deviceId': await _storage.getOrCreateDeviceId(),
    }, SetOptions(merge: true));
  }

  Future<bool> pullUserDataToLocal({String? userId}) async {
    final deviceId = await _storage.getOrCreateDeviceId();

    final primaryId = userId ?? deviceId;
    var snapshot = await _db.collection('cut_users').doc(primaryId).get();

    if (!snapshot.exists && userId != null) {
      final fallback = await _db.collection('cut_users').doc(deviceId).get();
      if (fallback.exists) {
        final fallbackData = fallback.data()!;
        await _db.collection('cut_users').doc(userId).set(
          fallbackData,
          SetOptions(merge: true),
        );
        snapshot = await _db.collection('cut_users').doc(userId).get();
      }
    }

    if (!snapshot.exists) return false;

    final data = snapshot.data();
    if (data == null) return false;

    final profileData = data['profile'];
    if (profileData is Map<String, dynamic>) {
      final profile = UserProfile.fromJson(profileData);
      await _storage.saveProfile(profile);
      await _storage.saveOnboardingComplete(true);
    }

    final logData = data['dailyLog'];
    if (logData is List<dynamic>) {
      final entries = logData
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .map(FoodEntry.fromJson)
          .toList();
      await _storage.saveLog(entries);
    }

    return true;
  }

  Future<String> _resolveDocId(String? userId) async {
    if (userId != null && userId.isNotEmpty) {
      return userId;
    }
    return _storage.getOrCreateDeviceId();
  }
}
