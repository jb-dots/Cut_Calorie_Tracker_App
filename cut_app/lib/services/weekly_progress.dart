import '../models/food_entry.dart';
import '../models/workout_log.dart';
import '../utils/day_key.dart';
import 'storage_service.dart';

/// One day of a week.
class DayStat {
  final DateTime date;
  final int kcal;
  final int waterMl;

  /// Whether any food was logged.
  final bool logged;

  /// A day that has not happened yet.
  final bool future;

  const DayStat({
    required this.date,
    required this.kcal,
    required this.waterMl,
    required this.logged,
    required this.future,
  });
}

/// Monday to Sunday.
class WeekStats {
  final List<DayStat> days;
  final int workouts;

  const WeekStats({required this.days, required this.workouts});

  int get daysLogged => days.where((d) => d.logged).length;

  /// Average over the days with food logged, so a day off the app does not
  /// pull it down. Null if nothing was logged.
  double? get avgKcal {
    final logged = days.where((d) => d.logged).toList();
    if (logged.isEmpty) return null;
    return logged.fold<int>(0, (sum, d) => sum + d.kcal) / logged.length;
  }

  /// Average over the days with any water tracked. Null if none was.
  double? get avgWaterMl {
    final tracked = days.where((d) => d.waterMl > 0).toList();
    if (tracked.isEmpty) return null;
    return tracked.fold<int>(0, (sum, d) => sum + d.waterMl) / tracked.length;
  }
}

class WeeklyProgress {
  final WeekStats thisWeek;
  final WeekStats lastWeek;

  /// Workouts in the routine per week, or 0 without a routine.
  final int plannedWorkouts;
  final double targetKcal;

  const WeeklyProgress({
    required this.thisWeek,
    required this.lastWeek,
    required this.plannedWorkouts,
    required this.targetKcal,
  });
}

/// The Monday of the week [date] is in, at midnight.
DateTime weekStartOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// Today's food and water are passed in, because they are on screen before
/// they have been saved.
WeekStats computeWeek({
  required DateTime start,
  required DateTime today,
  required StorageService storage,
  required List<WorkoutSession> sessions,
  List<FoodEntry>? todayFood,
  int? todayWaterMl,
}) {
  final todayDate = DateTime(today.year, today.month, today.day);
  final days = <DayStat>[];
  for (var i = 0; i < 7; i++) {
    final date = DateTime(start.year, start.month, start.day + i);
    final future = date.isAfter(todayDate);
    final isToday = date == todayDate;
    final food = future
        ? const <FoodEntry>[]
        : isToday && todayFood != null
            ? todayFood
            : storage.loadFoodForDate(dayKey(date));
    final water = future
        ? 0
        : isToday && todayWaterMl != null
            ? todayWaterMl
            : storage.loadWaterMlForDate(dayKey(date));
    days.add(DayStat(
      date: date,
      kcal: food.fold<double>(0, (sum, e) => sum + e.calories).round(),
      waterMl: water,
      logged: food.isNotEmpty,
      future: future,
    ));
  }
  final end = DateTime(start.year, start.month, start.day + 7);
  final workouts = sessions
      .where((s) => !s.finishedAt.isBefore(start) && s.finishedAt.isBefore(end))
      .length;
  return WeekStats(days: days, workouts: workouts);
}

/// One weigh-in.
class WeighIn {
  final DateTime date;
  final double kg;

  const WeighIn(this.date, this.kg);
}

/// Oldest first.
List<WeighIn> sortedWeighIns(Map<String, double> weights) {
  final list = <WeighIn>[
    for (final MapEntry(key: day, value: kg) in weights.entries)
      if (parseDayKey(day) case final date?) WeighIn(date, kg),
  ];
  return list..sort((a, b) => a.date.compareTo(b.date));
}
