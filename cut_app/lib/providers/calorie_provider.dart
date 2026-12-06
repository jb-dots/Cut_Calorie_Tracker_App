// lib/providers/calorie_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_entry.dart';
import '../models/user_profile.dart';
import '../services/cloud_sync_service.dart';
import '../services/storage_service.dart';

final UserProfile kDefaultUserProfile = UserProfile(
  weightKg: 70,
  heightCm: 170,
  birthDate: DateTime(2000, 1, 1),
  gender: Gender.male,
  goalMode: GoalMode.cut,
  allergies: const [],
);

// ---------------------------------------------------------------------------
// StorageService provider — initialized async before the app starts
// ---------------------------------------------------------------------------
final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  // Overridden in main.dart after awaiting SharedPreferences.getInstance()
  throw UnimplementedError('SharedPreferences not yet initialized');
});

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService(ref.watch(sharedPrefsProvider));
});

final firebaseReadyProvider = Provider<bool>((ref) => false);

final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return null;
  return FirebaseAuth.instance;
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  if (auth == null) return const Stream.empty();
  return auth.authStateChanges();
});

enum SyncStatus { idle, syncing, synced, failed }

final syncStatusProvider = StateProvider<SyncStatus>((ref) => SyncStatus.idle);

final cloudSyncServiceProvider = Provider<CloudSyncService?>((ref) {
  final enabled = ref.watch(firebaseReadyProvider);
  if (!enabled) return null;
  return CloudSyncService(FirebaseFirestore.instance, ref.watch(storageServiceProvider));
});

// ---------------------------------------------------------------------------
// Food log notifier
// ---------------------------------------------------------------------------
class FoodLogNotifier extends Notifier<List<FoodEntry>> {
  @override
  List<FoodEntry> build() {
    // Load from storage on first build
    return ref.read(storageServiceProvider).loadLog();
  }

  Future<void> add(FoodEntry entry) async {
    state = [...state, entry];
    await _persist();
    await _syncToCloud();
  }

  Future<void> remove(int id) async {
    state = state.where((e) => e.id != id).toList();
    await _persist();
    await _syncToCloud();
  }

  Future<void> reset() async {
    state = [];
    await ref.read(storageServiceProvider).clearLog();
    await _syncToCloud();
  }

  Future<void> _persist() async {
    await ref.read(storageServiceProvider).saveLog(state);
  }

  Future<void> _syncToCloud() async {
    final sync = ref.read(cloudSyncServiceProvider);
    if (sync == null) return;

    final profile = ref.read(userProfileProvider);
    final auth = ref.read(firebaseAuthProvider);

    ref.read(syncStatusProvider.notifier).state = SyncStatus.syncing;
    try {
      await sync.syncUserData(
        profile: profile,
        log: state,
        userId: auth?.currentUser?.uid,
      );
      ref.read(syncStatusProvider.notifier).state = SyncStatus.synced;
    } catch (_) {
      ref.read(syncStatusProvider.notifier).state = SyncStatus.failed;
    }
  }
}

final foodLogProvider =
    NotifierProvider<FoodLogNotifier, List<FoodEntry>>(FoodLogNotifier.new);

class WaterIntakeNotifier extends Notifier<int> {
  @override
  int build() {
    return ref.read(storageServiceProvider).loadWaterMlForDate(_todayKey());
  }

  Future<void> add(int ml) async {
    if (ml <= 0) return;
    state += ml;
    await ref.read(storageServiceProvider).saveWaterMlForDate(_todayKey(), state);
  }

  Future<void> remove(int ml) async {
    if (ml <= 0) return;
    state = (state - ml).clamp(0, 1000000);
    await ref.read(storageServiceProvider).saveWaterMlForDate(_todayKey(), state);
  }

  Future<void> reset() async {
    state = 0;
    await ref.read(storageServiceProvider).saveWaterMlForDate(_todayKey(), 0);
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }
}

final waterIntakeProvider =
    NotifierProvider<WaterIntakeNotifier, int>(WaterIntakeNotifier.new);

class UserProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() {
    return ref.read(storageServiceProvider).loadProfile(kDefaultUserProfile);
  }

  Future<void> updateProfile(UserProfile profile) async {
    state = profile;
    await ref.read(storageServiceProvider).saveProfile(profile);

    final sync = ref.read(cloudSyncServiceProvider);
    if (sync != null) {
      final log = ref.read(foodLogProvider);
      final auth = ref.read(firebaseAuthProvider);

      ref.read(syncStatusProvider.notifier).state = SyncStatus.syncing;
      try {
        await sync.syncUserData(
          profile: profile,
          log: log,
          userId: auth?.currentUser?.uid,
        );
        ref.read(syncStatusProvider.notifier).state = SyncStatus.synced;
      } catch (_) {
        ref.read(syncStatusProvider.notifier).state = SyncStatus.failed;
      }
    }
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
// Derived providers — computed from the log
// ---------------------------------------------------------------------------

/// Total calories consumed today
final totalCaloriesProvider = Provider<double>((ref) {
  final log = ref.watch(foodLogProvider);
  return log.fold(0.0, (acc, e) => acc + e.calories);
});

/// Total carbs consumed today in grams
final totalCarbsProvider = Provider<double>((ref) {
  final log = ref.watch(foodLogProvider);
  return log.fold(0.0, (acc, e) => acc + e.carbs);
});

/// Total fats consumed today in grams
final totalFatsProvider = Provider<double>((ref) {
  final log = ref.watch(foodLogProvider);
  return log.fold(0.0, (acc, e) => acc + e.fats);
});

/// Total protein consumed today in grams
final totalProteinProvider = Provider<double>((ref) {
  final log = ref.watch(foodLogProvider);
  return log.fold(0.0, (acc, e) => acc + e.protein);
});

final waterGoalMlProvider = Provider<int>((ref) => 2000);

final waterProgressProvider = Provider<double>((ref) {
  final intake = ref.watch(waterIntakeProvider).toDouble();
  final goal = ref.watch(waterGoalMlProvider).toDouble();
  if (goal <= 0) return 0;
  return (intake / goal).clamp(0, 1);
});

final waterRemainingMlProvider = Provider<int>((ref) {
  final intake = ref.watch(waterIntakeProvider);
  final goal = ref.watch(waterGoalMlProvider);
  return (goal - intake).clamp(0, 1000000);
});

/// Dynamic daily target using an estimated cutting target from profile values.
final dailyTargetProvider = Provider<double>((ref) {
  final profile = ref.watch(userProfileProvider);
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
});

/// Remaining calories (can be negative if over target)
final remainingCaloriesProvider = Provider<double>((ref) {
  return ref.watch(dailyTargetProvider) - ref.watch(totalCaloriesProvider);
});

/// Progress as a 0.0–1.0 value (clamped at 1.0)
final calorieProgressProvider = Provider<double>((ref) {
  final total = ref.watch(totalCaloriesProvider);
  final target = ref.watch(dailyTargetProvider);
  return (total / target).clamp(0.0, 1.0);
});

/// True when user has exceeded their daily target
final isOverTargetProvider = Provider<bool>((ref) {
  return ref.watch(totalCaloriesProvider) > ref.watch(dailyTargetProvider);
});
