import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/workout.dart';
import '../models/workout_log.dart';
import '../services/exercise_library.dart';
import '../services/routine_generator.dart';
import 'calorie_provider.dart';

/// The user's current routine, or null before they have taken the survey.
class RoutineNotifier extends Notifier<WorkoutRoutine?> {
  @override
  WorkoutRoutine? build() => ref.read(storageServiceProvider).loadRoutine();

  /// Builds a new routine from the survey, replacing the old one.
  Future<void> createFrom(WorkoutSurvey survey) =>
      _save(generateRoutine(survey));

  Future<void> swap(int dayIndex, int exerciseIndex, Exercise replacement) {
    final routine = state;
    if (routine == null) return Future.value();
    final day = routine.days[dayIndex];
    final removed = day.exercises[exerciseIndex];
    final updated = day.withExercise(
      exerciseIndex,
      swapExercise(removed, replacement, routine.survey),
    );
    // Remember what they swapped away from, so that it does not come back
    // when they build a new routine.
    final survey = routine.survey.withAvoided({
      ...routine.survey.avoided,
      removed.exerciseId,
    }..remove(replacement.id));
    return _save(routine.withDay(dayIndex, updated).withSurvey(survey));
  }

  Future<void> clear() async {
    state = null;
    await ref.read(storageServiceProvider).saveRoutine(null);
  }

  Future<void> _save(WorkoutRoutine routine) async {
    state = routine;
    await ref.read(storageServiceProvider).saveRoutine(routine);
  }
}

final routineProvider =
    NotifierProvider<RoutineNotifier, WorkoutRoutine?>(RoutineNotifier.new);

/// Finished workouts, newest first.
class SessionsNotifier extends Notifier<List<WorkoutSession>> {
  @override
  List<WorkoutSession> build() =>
      ref.read(storageServiceProvider).loadSessions();

  Future<void> add(WorkoutSession session) =>
      _save([session, ...state]..sort((a, b) => b.id.compareTo(a.id)));

  Future<void> remove(int id) => _save([
        for (final s in state)
          if (s.id != id) s
      ]);

  Future<void> _save(List<WorkoutSession> sessions) async {
    state = sessions;
    await ref.read(storageServiceProvider).saveSessions(sessions);
  }
}

final sessionsProvider =
    NotifierProvider<SessionsNotifier, List<WorkoutSession>>(
        SessionsNotifier.new);
