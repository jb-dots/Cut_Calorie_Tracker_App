import 'dart:async';

import 'package:cut/models/cloud_data.dart';
import 'package:cut/models/food_entry.dart';
import 'package:cut/models/user_profile.dart';
import 'package:cut/services/cloud_sync_service.dart';

FoodEntry food(int id) => FoodEntry(
      id: id,
      name: 'Food $id',
      gramsEaten: 100,
      calPer100: 100,
      carbsPer100: 10,
      fatsPer100: 2,
      proteinPer100: 5,
    );

UserProfile person({
  double weightKg = 60,
  Gender gender = Gender.female,
  GoalMode goalMode = GoalMode.maintain,
}) =>
    UserProfile(
      weightKg: weightKg,
      heightCm: 160,
      birthDate: DateTime(1995, 5, 5),
      gender: gender,
      goalMode: goalMode,
      allergies: const [],
    );

/// In-memory stand-in for Firestore.
class FakeCloud implements CloudSyncService {
  final profiles = <String, UserProfile>{};
  final days = <String, Map<String, Map<String, dynamic>>>{};

  /// Offline, Firestore uploads never complete and downloads fail.
  bool offline = false;

  @override
  Future<CloudData?> fetch(String userId) async {
    if (offline) throw Exception('offline');
    if (!profiles.containsKey(userId) && !days.containsKey(userId)) return null;
    return CloudData(
      profile: profiles[userId],
      days: {...?days[userId]},
    );
  }

  @override
  Future<void> push(
    String userId, {
    UserProfile? profile,
    Map<String, Map<String, dynamic>> days = const {},
  }) async {
    if (offline) return Completer<void>().future;
    if (profile != null) profiles[userId] = profile;
    this.days.putIfAbsent(userId, () => {}).addAll(days);
  }
}
