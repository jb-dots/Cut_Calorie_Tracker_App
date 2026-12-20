import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/weekly_progress.dart';
import 'account_provider.dart';
import 'calorie_provider.dart';
import 'workout_provider.dart';

/// Body weight by day (day key -> kg). One weigh-in per day: weighing in again
/// the same day replaces it.
class WeighInsNotifier extends Notifier<Map<String, double>> {
  @override
  Map<String, double> build() => ref.read(storageServiceProvider).loadWeights();

  /// Logs [kg] for [day], or for today. Returns false if it is not a sensible
  /// weight, which is also never saved.
  Future<bool> log(double kg, {String? day}) async {
    if (!kg.isFinite || kg < 20 || kg > 400) return false;
    // Read these first: ref is off limits once the day has changed.
    final storage = ref.read(storageServiceProvider);
    final sync = ref.read(syncProvider.notifier);
    final key = day ?? ref.read(currentDayProvider.notifier).refresh();
    final rounded = (kg * 10).round() / 10;
    state = {...state, key: rounded};
    await storage.saveWeightKgForDate(key, rounded);
    sync.request();
    return true;
  }
}

final weighInsProvider =
    NotifierProvider<WeighInsNotifier, Map<String, double>>(
        WeighInsNotifier.new);

/// This week and the one before, Monday to Sunday.
final weeklyProgressProvider = Provider<WeeklyProgress>((ref) {
  ref.watch(currentDayProvider); // so it moves on at midnight
  final todayFood = ref.watch(foodLogProvider);
  final todayWater = ref.watch(waterIntakeProvider);
  final sessions = ref.watch(sessionsProvider);
  final routine = ref.watch(routineProvider);
  final target = ref.watch(dailyTargetProvider);
  final storage = ref.read(storageServiceProvider);
  final today = ref.read(clockProvider)();

  final start = weekStartOf(today);
  return WeeklyProgress(
    thisWeek: computeWeek(
      start: start,
      today: today,
      storage: storage,
      sessions: sessions,
      todayFood: todayFood,
      todayWaterMl: todayWater,
    ),
    lastWeek: computeWeek(
      start: DateTime(start.year, start.month, start.day - 7),
      today: today,
      storage: storage,
      sessions: sessions,
    ),
    plannedWorkouts: routine?.days.length ?? 0,
    targetKcal: target,
  );
});
