import 'dart:async';
import 'dart:io';

import 'package:cut/models/cloud_data.dart';
import 'package:cut/models/food.dart';
import 'package:cut/models/food_entry.dart';
import 'package:cut/models/user_profile.dart';
import 'package:cut/services/cloud_sync_service.dart';
import 'package:cut/services/food_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

/// The foods that ship with the app.
final catalog = [
  ...parseFoods(
      File('assets/foods/foods.json').readAsStringSync(), FoodSource.common),
  ...parseFoods(
      File('assets/foods/foods_usda.json').readAsStringSync(), FoodSource.usda),
];

/// In-memory stand-in for Firestore.
class FakeCloud implements CloudSyncService {
  final profiles = <String, UserProfile>{};
  final days = <String, Map<String, Map<String, dynamic>>>{};
  final foods = <String, Map<String, Map<String, dynamic>>>{};

  /// Offline, Firestore uploads never complete and downloads fail.
  bool offline = false;

  @override
  Future<CloudData?> fetch(String userId) async {
    if (offline) throw Exception('offline');
    if (!profiles.containsKey(userId) && !days.containsKey(userId)) return null;
    return CloudData(
      profile: profiles[userId],
      days: {...?days[userId]},
      foods: {...?foods[userId]},
    );
  }

  @override
  Future<void> push(
    String userId, {
    UserProfile? profile,
    Map<String, Map<String, dynamic>> days = const {},
    Map<String, Map<String, dynamic>> foods = const {},
  }) async {
    if (offline) return Completer<void>().future;
    if (profile != null) profiles[userId] = profile;
    this.days.putIfAbsent(userId, () => {}).addAll(days);
    this.foods.putIfAbsent(userId, () => {}).addAll(foods);
  }
}

Future<void> chooseFrom(
    WidgetTester tester, String dropdown, String option) async {
  // The hint itself ignores taps; the dropdown behind it takes them.
  await tester.tap(find.text(dropdown), warnIfMissed: false);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text(option), 150,
      scrollable: find.byType(Scrollable).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}
