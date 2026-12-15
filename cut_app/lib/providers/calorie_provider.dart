// lib/providers/calorie_provider.dart

import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_entry.dart';
import '../models/user_profile.dart';
import '../services/storage_service.dart';
import '../utils/day_key.dart';
import 'account_provider.dart';

/// Only used until the user has completed the setup.
final UserProfile kDefaultUserProfile = UserProfile(
  weightKg: 70,
  heightCm: 170,
  birthDate: DateTime(2000, 1, 1),
  gender: Gender.male,
  goalMode: GoalMode.cut,
  allergies: const [],
);

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  // Overridden in main.dart after awaiting SharedPreferences.getInstance()
  throw UnimplementedError('SharedPreferences not yet initialized');
});

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService(ref.watch(sharedPrefsProvider));
});

// ---------------------------------------------------------------------------
// Current day — the log and water intake reload when it changes
// ---------------------------------------------------------------------------

/// Replaceable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class CurrentDayNotifier extends Notifier<String> {
  @override
  String build() => _today();

  /// Moves to a new day if midnight has passed. Returns today's key.
  ///
  /// Called before changing today's data, so it never lands on the wrong day.
  String refresh() {
    final today = _today();
    if (today != state) state = today;
    return today;
  }

  String _today() => dayKey(ref.read(clockProvider)());
}

final currentDayProvider =
    NotifierProvider<CurrentDayNotifier, String>(CurrentDayNotifier.new);

// ---------------------------------------------------------------------------
// Today's food and water
// ---------------------------------------------------------------------------

class FoodLogNotifier extends Notifier<List<FoodEntry>> {
  @override
  List<FoodEntry> build() {
    final day = ref.watch(currentDayProvider);
    return ref.read(storageServiceProvider).loadFoodForDate(day);
  }

  Future<void> add(FoodEntry entry) => _update((log) => [...log, entry]);

  Future<void> remove(int id) =>
      _update((log) => log.where((e) => e.id != id).toList());

  /// Puts back an entry that was just removed, in its original position.
  Future<void> restore(FoodEntry entry) => _update(
      (log) => [...log, entry]..sort((a, b) => a.id.compareTo(b.id)));

  Future<void> replace(FoodEntry entry) => _update(
      (log) => [for (final e in log) e.id == entry.id ? entry : e]);

  Future<void> reset() => _update((_) => []);

  Future<void> _update(
      List<FoodEntry> Function(List<FoodEntry> log) change) async {
    // Read these first: ref is off limits once the day has changed.
    final storage = ref.read(storageServiceProvider);
    final sync = ref.read(syncProvider.notifier);
    final day = ref.read(currentDayProvider.notifier).refresh();
    state = change(state);
    await storage.saveFoodForDate(day, state);
    sync.request();
  }
}

final foodLogProvider =
    NotifierProvider<FoodLogNotifier, List<FoodEntry>>(FoodLogNotifier.new);

class WaterIntakeNotifier extends Notifier<int> {
  @override
  int build() {
    final day = ref.watch(currentDayProvider);
    return ref.read(storageServiceProvider).loadWaterMlForDate(day);
  }

  Future<void> add(int ml) => _update((current) => current + ml);

  Future<void> remove(int ml) => _update((current) => current - ml);

  Future<void> reset() => _update((_) => 0);

  Future<void> _update(int Function(int current) change) async {
    // Read these first: ref is off limits once the day has changed.
    final storage = ref.read(storageServiceProvider);
    final sync = ref.read(syncProvider.notifier);
    final day = ref.read(currentDayProvider.notifier).refresh();
    state = change(state).clamp(0, 1000000);
    await storage.saveWaterMlForDate(day, state);
    sync.request();
  }
}

final waterIntakeProvider =
    NotifierProvider<WaterIntakeNotifier, int>(WaterIntakeNotifier.new);

final waterGoalMlProvider = Provider<int>((ref) => 2000);

// ---------------------------------------------------------------------------
// Profile and app flags
// ---------------------------------------------------------------------------

class UserProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() {
    return ref.read(storageServiceProvider).loadProfile(kDefaultUserProfile);
  }

  Future<void> updateProfile(UserProfile profile) async {
    state = profile;
    await ref.read(storageServiceProvider).saveProfile(profile);
    ref.read(syncProvider.notifier).request();
  }
}

final userProfileProvider =
    NotifierProvider<UserProfileNotifier, UserProfile>(UserProfileNotifier.new);

class OnboardingNotifier extends Notifier<bool> {
  @override
  bool build() {
    return ref.read(storageServiceProvider).isOnboardingComplete();
  }

  Future<void> setCompleted(bool isComplete) async {
    state = isComplete;
    await ref.read(storageServiceProvider).saveOnboardingComplete(isComplete);
  }
}

final onboardingCompleteProvider =
    NotifierProvider<OnboardingNotifier, bool>(OnboardingNotifier.new);

/// True when the user chose to continue as a guest.
class AuthBypassNotifier extends Notifier<bool> {
  @override
  bool build() {
    return ref.read(storageServiceProvider).isAuthBypassed();
  }

  Future<void> setBypassed(bool bypassed) async {
    state = bypassed;
    await ref.read(storageServiceProvider).saveAuthBypass(bypassed);
  }
}

final authBypassProvider =
    NotifierProvider<AuthBypassNotifier, bool>(AuthBypassNotifier.new);

// ---------------------------------------------------------------------------
// Daily calorie target
// ---------------------------------------------------------------------------

/// Mifflin-St Jeor with a light activity factor, adjusted for the goal.
double dailyTargetFor(UserProfile profile) {
  final age = profile.age.clamp(15, 90);

  final genderOffset = profile.gender == Gender.male ? 5.0 : -161.0;
  final bmr =
      (10 * profile.weightKg) + (6.25 * profile.heightCm) - (5 * age) + genderOffset;
  final maintenance = bmr * 1.35;

  final adjusted = switch (profile.goalMode) {
    GoalMode.cut => maintenance - 450,
    GoalMode.maintain => maintenance,
    GoalMode.bulk => maintenance + 300,
  };

  return adjusted.clamp(1200, 4200);
}

final dailyTargetProvider =
    Provider<double>((ref) => dailyTargetFor(ref.watch(userProfileProvider)));

/// Daily grams: 1.6 g of protein per kg of body weight (at most 35% of the
/// calories), 30% of the calories from fat, and the rest from carbs.
final macroTargetsProvider =
    Provider<({double carbs, double fats, double protein})>((ref) {
  final calories = ref.watch(dailyTargetProvider);
  final weight = ref.watch(userProfileProvider).weightKg;

  final protein = min(weight * 1.6, calories * 0.35 / 4);
  final fats = calories * 0.3 / 9;
  final carbs = (calories - protein * 4 - fats * 9) / 4;
  return (carbs: carbs, fats: fats, protein: protein);
});
