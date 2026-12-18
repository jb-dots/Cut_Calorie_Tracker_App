import '../models/workout.dart';
import '../models/workout_log.dart';
import '../utils/format.dart';

/// Smallest weight jump that most gyms and dumbbell sets allow.
const weightStepKg = 2.5;

/// The most recent time [exerciseId] was logged, from [sessions] newest first.
LoggedExercise? lastTime(List<WorkoutSession> sessions, String exerciseId) {
  for (final session in sessions) {
    for (final exercise in session.exercises) {
      if (exercise.exerciseId == exerciseId && exercise.sets.isNotEmpty) {
        return exercise;
      }
    }
  }
  return null;
}

/// The top of a rep range: "8-12" is 12, "30-45 s" is 45, "10" is 10.
int? topOfRange(String reps) {
  final numbers = RegExp(r'\d+').allMatches(reps).map((m) => m.group(0)!);
  return numbers.isEmpty ? null : int.parse(numbers.last);
}

/// A heavier weight to try, once every set last time reached the top of the
/// rep range with some weight on the bar. Null means keep going as before.
double? suggestedWeightKg(LoggedExercise? last, RoutineExercise planned) {
  if (last == null || planned.isCardio || planned.reps.endsWith('s')) {
    return null;
  }
  final top = topOfRange(planned.reps);
  if (top == null) return null;

  final weight =
      last.sets.map((s) => s.weightKg).reduce((a, b) => a > b ? a : b);
  if (weight <= 0) return null;
  final hitTop =
      last.sets.length >= planned.sets && last.sets.every((s) => s.reps >= top);
  return hitTop ? weight + weightStepKg : null;
}

/// "40 kg × 12, 12, 10" or "12, 11, 10 reps" for bodyweight.
String describeSets(LoggedExercise exercise, {required bool timed}) {
  final sets = exercise.sets;
  if (exercise.cardio) return '${sets.fold(0, (m, s) => m + s.reps)} min';
  final unit = timed ? ' s' : ' reps';
  final sameWeight = sets.every((s) => s.weightKg == sets.first.weightKg);
  if (sets.first.weightKg <= 0) {
    return '${sets.map((s) => s.reps).join(', ')}$unit';
  }
  if (sameWeight) {
    return '${formatAmount(sets.first.weightKg)} kg × '
        '${sets.map((s) => s.reps).join(', ')}';
  }
  return sets.map((s) => '${formatAmount(s.weightKg)} × ${s.reps}').join(', ');
}
