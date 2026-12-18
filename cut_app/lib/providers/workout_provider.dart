import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/workout.dart';
import '../models/workout_log.dart';
import '../services/exercise_library.dart';
import '../services/routine_generator.dart';
import '../services/storage_service.dart';
import 'account_provider.dart';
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

  Future<void> _save(WorkoutRoutine routine) async {
    // Read first: ref is off limits once the account has changed.
    final storage = ref.read(storageServiceProvider);
    final sync = ref.read(syncProvider.notifier);
    state = routine;
    await storage.saveRoutine(routine);
    sync.request();
  }
}

final routineProvider =
    NotifierProvider<RoutineNotifier, WorkoutRoutine?>(RoutineNotifier.new);

/// Finished workouts, newest first.
class SessionsNotifier extends Notifier<List<WorkoutSession>> {
  @override
  List<WorkoutSession> build() =>
      ref.read(storageServiceProvider).loadSessions();

  Future<void> add(WorkoutSession session) => _change(
        (sessions) =>
            [session, ...sessions]..sort((a, b) => b.id.compareTo(a.id)),
        (storage) => storage.saveSession(session),
      );

  Future<void> remove(int id) => _change(
        (sessions) => [
          for (final s in sessions)
            if (s.id != id) s
        ],
        (storage) => storage.deleteSession(id),
      );

  Future<void> _change(
    List<WorkoutSession> Function(List<WorkoutSession>) change,
    Future<void> Function(StorageService) save,
  ) async {
    // Read first: ref is off limits once the account has changed.
    final storage = ref.read(storageServiceProvider);
    final sync = ref.read(syncProvider.notifier);
    state = change(state);
    await save(storage);
    sync.request();
  }
}

final sessionsProvider =
    NotifierProvider<SessionsNotifier, List<WorkoutSession>>(
        SessionsNotifier.new);
