import 'dart:math';

import '../models/workout.dart';
import 'exercise_library.dart';

// Builds a routine from survey answers using fixed rules, so it works
// offline and always gives the same plan for the same answers.

/// One exercise slot of a day. The patterns are tried in order, so a slot can
/// fall back to something else when nothing fits the user's equipment or
/// limitations.
typedef _Slot = List<Pattern>;

class _DayTemplate {
  final String name;
  final List<_Slot> slots;

  const _DayTemplate(this.name, this.slots);
}

const _fullBody = [
  _DayTemplate('Full body A', [
    [Pattern.squat],
    [Pattern.horizontalPush],
    [Pattern.horizontalPull],
    [Pattern.hinge, Pattern.glutes],
    [Pattern.verticalPush, Pattern.sideDelt],
    [Pattern.core],
    [Pattern.calves],
  ]),
  _DayTemplate('Full body B', [
    [Pattern.hinge, Pattern.glutes],
    [Pattern.verticalPush, Pattern.sideDelt],
    [Pattern.verticalPull, Pattern.horizontalPull],
    [Pattern.lunge, Pattern.squat],
    [Pattern.horizontalPush, Pattern.chestIsolation],
    [Pattern.core],
    [Pattern.rearDelt],
  ]),
  _DayTemplate('Full body C', [
    [Pattern.squat],
    [Pattern.horizontalPull],
    [Pattern.horizontalPush],
    [Pattern.glutes, Pattern.hinge],
    [Pattern.verticalPull, Pattern.horizontalPull],
    [Pattern.core],
    [Pattern.biceps, Pattern.triceps],
  ]),
];

const _push = _DayTemplate('Push', [
  [Pattern.horizontalPush],
  [Pattern.verticalPush, Pattern.sideDelt],
  [Pattern.chestIsolation, Pattern.horizontalPush],
  [Pattern.sideDelt],
  [Pattern.triceps],
  [Pattern.core],
]);

const _pull = _DayTemplate('Pull', [
  [Pattern.verticalPull, Pattern.horizontalPull],
  [Pattern.horizontalPull],
  [Pattern.rearDelt],
  [Pattern.biceps],
  [Pattern.biceps, Pattern.rearDelt],
  [Pattern.core],
]);

const _legs = _DayTemplate('Legs', [
  [Pattern.squat],
  [Pattern.hinge, Pattern.glutes],
  [Pattern.lunge, Pattern.quadIsolation],
  [Pattern.hamstringIsolation, Pattern.glutes],
  [Pattern.calves],
  [Pattern.core],
]);

const _upper = _DayTemplate('Upper', [
  [Pattern.horizontalPush],
  [Pattern.horizontalPull],
  [Pattern.verticalPush, Pattern.sideDelt],
  [Pattern.verticalPull, Pattern.horizontalPull],
  [Pattern.biceps],
  [Pattern.triceps],
  [Pattern.rearDelt],
]);

const _lower = _DayTemplate('Lower', [
  [Pattern.squat],
  [Pattern.hinge, Pattern.glutes],
  [Pattern.lunge, Pattern.quadIsolation],
  [Pattern.hamstringIsolation, Pattern.glutes],
  [Pattern.calves],
  [Pattern.core],
]);

List<_DayTemplate> _splitFor(WorkoutSurvey survey) {
  final days = survey.daysPerWeek;
  final beginner = survey.experience == Experience.beginner;
  // Without equipment there are too few exercises for push, pull, and legs
  // days to each be worth doing, so every day trains the whole body.
  if (survey.setting == Setting.bodyweight) {
    return [for (var i = 0; i < days; i++) _fullBody[i % _fullBody.length]];
  }
  return switch (days) {
    <= 2 => _fullBody.sublist(0, 2),
    3 when beginner => _fullBody,
    3 => const [_push, _pull, _legs],
    4 => const [_upper, _lower, _upper, _lower],
    5 => const [_push, _pull, _legs, _upper, _lower],
    _ => const [_push, _pull, _legs, _push, _pull, _legs],
  };
}

/// Minutes of cardio after the weights on each training day.
int _finisherMinutes(WorkoutSurvey survey) {
  if (survey.cardio == CardioAmount.none) return 0;
  var minutes = survey.cardio == CardioAmount.regular ? 15 : 10;
  if (survey.goal == TrainingGoal.fatLoss) minutes += 5;
  if (survey.experience == Experience.beginner && minutes > 15) minutes = 15;
  // Short sessions cannot give a third of their time to it.
  return min(minutes, survey.minutes ~/ 3);
}

/// Extra days of nothing but cardio, for people who want a lot of it.
int _cardioDays(WorkoutSurvey survey) {
  if (survey.cardio != CardioAmount.regular) return 0;
  return switch (survey.daysPerWeek) { <= 3 => 2, 4 => 1, _ => 0 };
}

int _cardioDayMinutes(WorkoutSurvey survey) {
  var minutes = survey.goal == TrainingGoal.fatLoss ? 35 : 30;
  if (survey.experience == Experience.beginner) minutes = 20;
  return min(minutes, survey.minutes);
}

/// How many exercises fit in the time the user has, after the cardio.
int _exerciseCount(WorkoutSurvey survey) {
  final count = switch (survey.minutes - _finisherMinutes(survey)) {
    <= 30 => 4,
    <= 45 => 5,
    <= 60 => 6,
    _ => 7,
  };
  return survey.experience == Experience.beginner && count > 6 ? 6 : count;
}

/// Exercises that suit the user for [pattern], best first.
///
/// A routine only uses what the user can do now and has not rejected. A swap
/// ([forSwap]) also offers harder or easier versions and ones they swapped
/// away from earlier, since they may want to try one.
List<Exercise> _candidates(
  Pattern pattern,
  WorkoutSurvey survey, {
  bool forSwap = false,
}) {
  final fits = [
    for (final exercise in exerciseLibrary)
      if (exercise.pattern == pattern &&
          exercise.needs.index <= survey.setting.index &&
          exercise.stresses.intersection(survey.limitations).isEmpty &&
          (forSwap ||
              (exercise.suits(survey) &&
                  !survey.avoided.contains(exercise.id))))
        exercise,
  ];
  if (pattern == Pattern.cardio && !forSwap) {
    // Walking, jogging, or cycling if they said so and it is possible.
    final liked = [
      for (final e in fits)
        if (_matchesPreference(e, survey.cardioPref)) e,
    ];
    if (liked.isNotEmpty) return liked;
  }
  if (survey.experience != Experience.beginner) return fits;
  final easy = fits.where((e) => e.beginnerFriendly).toList();
  return easy.isEmpty ? fits : easy;
}

bool _matchesPreference(Exercise exercise, CardioPref pref) => switch (pref) {
      CardioPref.any => true,
      CardioPref.walk => exercise.cardioKind == CardioKind.walk,
      CardioPref.run => exercise.cardioKind == CardioKind.run,
      CardioPref.bike => exercise.cardioKind == CardioKind.bike,
    };

RoutineExercise _prescribeCardio(Exercise exercise, int minutes) =>
    RoutineExercise(
      exerciseId: exercise.id,
      name: exercise.name,
      sets: 1,
      reps: '$minutes min',
      restSeconds: 0,
      cue: exercise.cue,
      minutes: minutes,
    );

RoutineExercise _prescribe(Exercise exercise, WorkoutSurvey survey) {
  final compound = exercise.pattern.isCompound;
  final beginner = survey.experience == Experience.beginner;
  final advanced = survey.experience == Experience.advanced;
  final goal = survey.goal;

  if (exercise.timed) {
    return RoutineExercise(
      exerciseId: exercise.id,
      name: exercise.name,
      sets: beginner ? 2 : 3,
      reps: '30-45 s',
      restSeconds: 45,
      cue: exercise.cue,
    );
  }

  final sets = compound
      ? (beginner ? 3 : (advanced || goal == TrainingGoal.strength ? 4 : 3))
      : (beginner ? 2 : 3);

  // Heavy low-rep sets need a barbell; with dumbbells or bodyweight, lighter
  // loads are safer and just as effective.
  final heavy = goal == TrainingGoal.strength && survey.setting == Setting.gym;
  var (reps, rest) = switch ((goal, compound)) {
    (TrainingGoal.strength, true) when heavy => (
        beginner ? '5-8' : '4-6',
        beginner ? 120 : 150
      ),
    (TrainingGoal.strength, true) => ('6-10', 120),
    (TrainingGoal.strength, false) => ('8-10', 90),
    (TrainingGoal.muscle, true) => ('6-10', 120),
    (TrainingGoal.muscle, false) => ('10-15', 60),
    (TrainingGoal.fatLoss, true) => ('10-12', 60),
    (TrainingGoal.fatLoss, false) => ('12-15', 45),
    (TrainingGoal.general, true) => ('8-12', 90),
    (TrainingGoal.general, false) => ('10-15', 60),
  };
  if (exercise.needs == Setting.bodyweight) reps = '10-20';

  return RoutineExercise(
    exerciseId: exercise.id,
    name: exercise.name,
    sets: sets,
    reps: reps,
    restSeconds: rest,
    cue: exercise.cue,
  );
}

WorkoutRoutine generateRoutine(WorkoutSurvey survey, {DateTime? now}) {
  final limit = _exerciseCount(survey);
  final timesUsed = <Pattern, int>{};
  final days = <RoutineDay>[];

  for (final template in _splitFor(survey)) {
    final chosen = <Exercise>[];
    for (final slot in template.slots) {
      if (chosen.length == limit) break;
      final exercise = _pick(slot, survey, chosen, timesUsed);
      if (exercise != null) chosen.add(exercise);
    }
    _topUp(chosen, survey, timesUsed, min(limit, _minimumPerDay));
    final exercises = [for (final e in chosen) _prescribe(e, survey)];
    final finisherMinutes = _finisherMinutes(survey);
    if (finisherMinutes > 0) {
      final finisher = _pick(const [Pattern.cardio], survey, chosen, timesUsed);
      if (finisher != null) {
        exercises.add(_prescribeCardio(finisher, finisherMinutes));
      }
    }
    days.add(RoutineDay(name: template.name, exercises: exercises));
  }

  for (var i = 0; i < _cardioDays(survey); i++) {
    final cardio = _pick(const [Pattern.cardio], survey, const [], timesUsed);
    if (cardio == null) break;
    days.add(RoutineDay(
      name: 'Cardio',
      exercises: [_prescribeCardio(cardio, _cardioDayMinutes(survey))],
    ));
  }

  return WorkoutRoutine(
    survey: survey,
    days: _numbered(days),
    createdAt: now ?? DateTime.now(),
  );
}

/// A day should never be nearly empty. When the user's equipment, limits, and
/// abilities rule out most of a day's template, these are added in turn.
const _minimumPerDay = 3;
const _fillers = <_Slot>[
  [Pattern.core],
  [Pattern.glutes],
  [Pattern.squat],
  [Pattern.horizontalPull],
  [Pattern.hinge],
  [Pattern.calves],
  [Pattern.lunge],
  [Pattern.rearDelt],
];

void _topUp(
  List<Exercise> chosen,
  WorkoutSurvey survey,
  Map<Pattern, int> timesUsed,
  int wanted,
) {
  for (final slot in _fillers) {
    if (chosen.length >= wanted) return;
    final exercise = _pick(slot, survey, chosen, timesUsed);
    if (exercise != null) chosen.add(exercise);
  }
}

/// The first pattern in [slot] that has an unused exercise. Each time a
/// pattern comes up again, the next exercise is used, so repeated days differ.
Exercise? _pick(
  _Slot slot,
  WorkoutSurvey survey,
  List<Exercise> chosen,
  Map<Pattern, int> timesUsed,
) {
  for (final pattern in slot) {
    final options = _candidates(pattern, survey);
    if (options.isEmpty) continue;
    final start = timesUsed[pattern] ?? 0;
    for (var i = 0; i < options.length; i++) {
      final option = options[(start + i) % options.length];
      if (chosen.contains(option)) continue;
      timesUsed[pattern] = start + i + 1;
      return option;
    }
  }
  return null;
}

/// Adds "Day 1:" and so on in front of the names.
List<RoutineDay> _numbered(List<RoutineDay> days) => [
      for (var i = 0; i < days.length; i++)
        RoutineDay(
          name: 'Day ${i + 1}: ${days[i].name}',
          exercises: days[i].exercises,
        ),
    ];

/// Other exercises that could replace [current] in the routine.
List<Exercise> alternativesFor(
  RoutineExercise current,
  RoutineDay day,
  WorkoutSurvey survey,
) {
  final original = exerciseById(current.exerciseId);
  if (original == null) return const [];
  final inDay = {for (final e in day.exercises) e.exerciseId};
  return [
    for (final option in _candidates(original.pattern, survey, forSwap: true))
      if (!inDay.contains(option.id)) option,
  ];
}

/// Swaps in [replacement], keeping the sets, reps, and rest that fit the
/// user's goal.
RoutineExercise swapExercise(
  RoutineExercise current,
  Exercise replacement,
  WorkoutSurvey survey,
) =>
    replacement.isCardio
        // Keep how long they were going to do it.
        ? _prescribeCardio(replacement, current.minutes ?? 15)
        : _prescribe(replacement, survey);

/// General advice that goes with every routine.
List<String> routineTips(WorkoutSurvey survey) => [
      'Warm up first: 5 minutes of easy cardio, then 1–2 light sets of your '
          'first exercise.',
      'Pick a weight that leaves 1–3 reps in reserve on every set. The last '
          'reps should be hard, but your form should stay clean.',
      'When you reach the top of the rep range on every set, add a little '
          'weight next session. That is how you keep progressing.',
      if (survey.cardio != CardioAmount.none)
        'Keep cardio at an easy pace where you can still talk. If it feels '
            'too easy for a few sessions in a row, add 2–5 minutes.',
      if (survey.goal == TrainingGoal.fatLoss)
        'Daily walking helps a lot when cutting. Aim for a steady step count '
            'on your rest days too.',
      'Leave at least one rest day between hard sessions for the same muscles.',
      'Stop any exercise that causes sharp pain, and ask a doctor or '
          'physiotherapist about injuries. This plan is general guidance, not '
          'medical advice.',
    ];
