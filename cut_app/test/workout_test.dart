import 'dart:io';

import 'package:cut/main.dart';
import 'package:cut/models/workout.dart';
import 'package:cut/models/workout_log.dart';
import 'package:cut/services/progression.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cut/services/exercise_library.dart';
import 'package:cut/services/routine_generator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

WorkoutSurvey survey({
  TrainingGoal goal = TrainingGoal.muscle,
  Experience experience = Experience.intermediate,
  Setting setting = Setting.gym,
  int days = 4,
  int minutes = 60,
  Set<Limitation> limitations = const {},
}) =>
    WorkoutSurvey(
      goal: goal,
      experience: experience,
      setting: setting,
      daysPerWeek: days,
      minutes: minutes,
      limitations: limitations,
    );

void main() {
  test('every days-per-week choice gives that many training days', () {
    for (final days in [2, 3, 4, 5, 6]) {
      for (final experience in Experience.values) {
        final routine =
            generateRoutine(survey(days: days, experience: experience));
        expect(routine.days.length, days);
      }
    }
  });

  test('beginners get full-body days, intermediates a split, on 3 days', () {
    final beginner =
        generateRoutine(survey(days: 3, experience: Experience.beginner));
    final regular = generateRoutine(survey(days: 3));
    expect(beginner.days.first.name, contains('Full body'));
    expect(regular.days.map((d) => d.name).join(), contains('Push'));
  });

  test('longer sessions get more exercises, never an empty day', () {
    final short = generateRoutine(survey(minutes: 30));
    final long = generateRoutine(survey(minutes: 90));
    expect(short.days.first.exercises.length, 4);
    expect(long.days.first.exercises.length, greaterThan(4));
  });

  test('no equipment means only bodyweight exercises', () {
    final routine = generateRoutine(survey(setting: Setting.bodyweight));
    for (final day in routine.days) {
      expect(day.exercises, isNotEmpty);
      for (final e in day.exercises) {
        expect(exerciseById(e.exerciseId)!.needs, Setting.bodyweight);
      }
    }
  });

  test('home with dumbbells never uses gym equipment', () {
    final routine = generateRoutine(survey(setting: Setting.dumbbells));
    for (final e in routine.days.expand((d) => d.exercises)) {
      expect(exerciseById(e.exerciseId)!.needs, isNot(Setting.gym));
    }
  });

  test('limitations leave out the exercises that load that area', () {
    for (final limitation in Limitation.values) {
      for (final setting in Setting.values) {
        final routine = generateRoutine(
            survey(setting: setting, limitations: {limitation}));
        for (final e in routine.days.expand((d) => d.exercises)) {
          expect(
              exerciseById(e.exerciseId)!.stresses, isNot(contains(limitation)),
              reason: '${e.name} with $limitation at ${setting.name}');
        }
      }
    }
  });

  test('no exercise appears twice on the same day', () {
    for (final setting in Setting.values) {
      final routine = generateRoutine(survey(setting: setting, days: 6));
      for (final day in routine.days) {
        final ids = day.exercises.map((e) => e.exerciseId).toList();
        expect(ids.toSet().length, ids.length, reason: day.name);
      }
    }
  });

  test('the same answers always give the same routine', () {
    final now = DateTime(2026, 1, 1);
    expect(
      generateRoutine(survey(), now: now).toJson(),
      generateRoutine(survey(), now: now).toJson(),
    );
  });

  test('strength uses fewer reps than fat loss for the main lifts', () {
    final strength = generateRoutine(survey(goal: TrainingGoal.strength))
        .days
        .first
        .exercises
        .first;
    final fatLoss = generateRoutine(survey(goal: TrainingGoal.fatLoss))
        .days
        .first
        .exercises
        .first;
    expect(strength.reps, '4-6');
    expect(fatLoss.reps, '10-12');
    expect(strength.restSeconds, greaterThan(fatLoss.restSeconds));
  });

  test('a routine survives being saved and loaded', () {
    final routine = generateRoutine(
        survey(limitations: {Limitation.knees, Limitation.wrists}));
    final copy = WorkoutRoutine.fromJson(routine.toJson());
    expect(copy.toJson(), routine.toJson());
  });

  test('swapping offers other exercises of the same kind', () {
    final routine = generateRoutine(survey());
    final day = routine.days.first;
    final options = alternativesFor(day.exercises.first, day, routine.survey);
    expect(options, isNotEmpty);
    final original = exerciseById(day.exercises.first.exerciseId)!;
    for (final o in options) {
      expect(o.pattern, original.pattern);
      expect(o.id, isNot(original.id));
    }
  });

  test('every exercise with a demo has both pictures bundled', () {
    for (final e in exerciseLibrary.where((e) => e.hasDemo)) {
      for (final frame in [0, 1]) {
        expect(File('assets/exercises/${e.id}_$frame.jpg').existsSync(), isTrue,
            reason: '${e.id} frame $frame');
      }
    }
  });

  test('the tutorial link is a YouTube search for the exercise', () {
    final url = tutorialUrl('Goblet squat');
    expect(url.host, 'www.youtube.com');
    expect(url.queryParameters['search_query'], contains('Goblet squat'));
  });

  testWidgets('The survey builds a routine that is saved and shown',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        foodCatalogProvider.overrideWithValue(catalog),
      ],
      child: const CutApp(),
    ));

    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BUILD MY ROUTINE'));
    await tester.pumpAndSettle();

    Future<void> answer(String choice) async {
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      await tester.tap(find.text('NEXT'));
      await tester.pumpAndSettle();
    }

    await answer('Build muscle');
    await answer('Beginner');
    await answer('Gym');
    await answer('3');
    await answer('45');
    await tester.tap(find.text('Knees'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BUILD MY ROUTINE'));
    await tester.pumpAndSettle();

    expect(find.text('YOUR ROUTINE'), findsOneWidget);
    expect(find.text('DAY 1: FULL BODY A'), findsOneWidget);

    final saved = StorageService(prefs).loadRoutine()!;
    expect(saved.survey.goal, TrainingGoal.muscle);
    expect(saved.survey.limitations, {Limitation.knees});
    expect(saved.days, hasLength(3));

    // Opening an exercise shows its demonstration and the tutorial link.
    await tester.tap(find.textContaining('1. ').first);
    await tester.pumpAndSettle();
    expect(find.text('WATCH A TUTORIAL'), findsOneWidget);
    expect(find.text('Start and end positions of one rep.'), findsOneWidget);
  });

  group('Progression', () {
    RoutineExercise planned(String reps, {int sets = 3}) => RoutineExercise(
          exerciseId: 'bench_press',
          name: 'Bench',
          sets: sets,
          reps: reps,
          restSeconds: 90,
          cue: '',
        );
    LoggedExercise did(List<(double, int)> sets) => LoggedExercise(
          exerciseId: 'bench_press',
          name: 'Bench',
          sets: [for (final (w, r) in sets) LoggedSet(weightKg: w, reps: r)],
        );

    test('reads the top of a rep range', () {
      expect(topOfRange('8-12'), 12);
      expect(topOfRange('30-45 s'), 45);
      expect(topOfRange('10'), 10);
      expect(topOfRange('AMRAP'), isNull);
    });

    test('suggests more weight only after every set hit the top', () {
      final all = did([(40, 12), (40, 12), (40, 12)]);
      expect(suggestedWeightKg(all, planned('8-12')), 42.5);

      final short = did([(40, 12), (40, 12), (40, 10)]);
      expect(suggestedWeightKg(short, planned('8-12')), isNull);

      final missingSet = did([(40, 12), (40, 12)]);
      expect(suggestedWeightKg(missingSet, planned('8-12')), isNull);
    });

    test('suggests nothing for bodyweight, timed, or first-time exercises', () {
      expect(
          suggestedWeightKg(did([(0, 20), (0, 20), (0, 20)]), planned('10-20')),
          isNull);
      expect(
          suggestedWeightKg(
              did([(0, 45), (0, 45), (0, 45)]), planned('30-45 s')),
          isNull);
      expect(suggestedWeightKg(null, planned('8-12')), isNull);
    });

    test('finds the latest time an exercise was done', () {
      final older = WorkoutSession(
        id: 1,
        finishedAt: DateTime(2026, 1, 1),
        dayName: 'Day 1',
        exercises: [did([(30, 10)])],
      );
      final newer = WorkoutSession(
        id: 2,
        finishedAt: DateTime(2026, 1, 8),
        dayName: 'Day 1',
        exercises: [did([(35, 10)])],
      );
      // Newest first, as stored.
      expect(lastTime([newer, older], 'bench_press')!.sets.first.weightKg, 35);
      expect(lastTime([newer, older], 'deadlift'), isNull);
    });

    test('describes sets in a short readable way', () {
      expect(describeSets(did([(40, 12), (40, 12), (40, 10)]), timed: false),
          '40 kg × 12, 12, 10');
      expect(describeSets(did([(40, 10), (45, 8)]), timed: false),
          '40 × 10, 45 × 8');
      expect(describeSets(did([(0, 15), (0, 12)]), timed: false),
          '15, 12 reps');
    });

    test('a session adds up its sets and the weight lifted', () {
      final session = WorkoutSession(
        id: 1,
        finishedAt: DateTime(2026, 1, 1),
        dayName: 'Day 1',
        exercises: [did([(40, 10), (40, 10)]), did([(0, 20)])],
      );
      expect(session.totalSets, 3);
      expect(session.volumeKg, 800);
      final copy = WorkoutSession.fromJson(session.toJson());
      expect(copy.toJson(), session.toJson());
    });
  });

  testWidgets('Log a workout, then see it as last time on the next one',
      (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    final routine = generateRoutine(survey(days: 3));
    await StorageService(prefs).saveRoutine(routine);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        foodCatalogProvider.overrideWithValue(catalog),
      ],
      child: const CutApp(),
    ));

    Future<void> openFirstDay() async {
      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('START WORKOUT').first);
      await tester.tap(find.text('START WORKOUT').first);
      await tester.pumpAndSettle();
    }

    await openFirstDay();
    final first = routine.days.first.exercises.first;
    expect(find.text(first.name), findsOneWidget);
    expect(find.textContaining('Last time'), findsNothing);

    // Ticking a set without reps is refused.
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(find.text('Enter the reps first.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '40');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byType(Checkbox).first).value, isTrue);

    await tester.tap(find.text('FINISH WORKOUT'));
    await tester.pumpAndSettle();
    expect(find.text('Workout saved.'), findsOneWidget);
    expect(find.text('RECENT WORKOUTS'), findsOneWidget);

    final saved = StorageService(prefs).loadSessions();
    expect(saved, hasLength(1));
    expect(saved.single.exercises.single.exerciseId, first.exerciseId);
    expect(saved.single.exercises.single.sets.single.weightKg, 40);
    expect(saved.single.exercises.single.sets.single.reps, 10);

    // The next workout shows it, and starts from the same weight.
    await openFirstDay();
    expect(find.text('Last time: 40 kg × 10'), findsOneWidget);
    expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
        '40');
  });

  testWidgets('Leaving a workout with ticked sets asks first', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    await StorageService(prefs).saveRoutine(generateRoutine(survey()));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        foodCatalogProvider.overrideWithValue(catalog),
      ],
      child: const CutApp(),
    ));
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('START WORKOUT').first);
    await tester.tap(find.text('START WORKOUT').first);
    await tester.pumpAndSettle();

    // Nothing ticked: closing just leaves.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('FINISH WORKOUT'), findsNothing);

    await tester.ensureVisible(find.text('START WORKOUT').first);
    await tester.tap(find.text('START WORKOUT').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '8');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Leave this workout?'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('FINISH WORKOUT'), findsNothing);
    expect(StorageService(prefs).loadSessions(), isEmpty);
  });
}
