import 'dart:io';

import 'package:cut/main.dart';
import 'package:cut/models/workout.dart';
import 'package:cut/models/workout_log.dart';
import 'package:cut/services/progression.dart';
import 'package:cut/widgets/exercise_demo.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/providers/workout_provider.dart';
import 'package:cut/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cut/services/exercise_library.dart';
import 'package:cut/services/routine_generator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

WorkoutSurvey survey({
  TrainingGoal goal = TrainingGoal.muscle,
  Experience experience = Experience.intermediate,
  Setting setting = Setting.gym,
  int days = 4,
  int minutes = 60,
  Set<Limitation> limitations = const {},
  Ability pushUps = Ability.some,
  Ability squats = Ability.some,
  Ability pullUps = Ability.some,
  Set<String> avoided = const {},
  CardioAmount cardio = CardioAmount.none,
  CardioPref cardioPref = CardioPref.any,
  Ability jogging = Ability.some,
}) =>
    WorkoutSurvey(
      goal: goal,
      experience: experience,
      setting: setting,
      daysPerWeek: days,
      minutes: minutes,
      limitations: limitations,
      pushUps: pushUps,
      squats: squats,
      pullUps: pullUps,
      avoided: avoided,
      cardio: cardio,
      cardioPref: cardioPref,
      jogging: jogging,
    );

Set<String> usedIds(WorkoutRoutine routine) => {
      for (final e in routine.days.expand((d) => d.exercises)) e.exerciseId,
    };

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
    // The baseline questions.
    await tester.tap(find.text('1 to 5').first);
    await tester.pump();
    await tester.tap(find.text('11 to 25'));
    await tester.pump();
    await tester.tap(find.text('1 to 3'));
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pumpAndSettle();
    await answer('3');
    await answer('45');
    // Cardio: a little, jogging is a few minutes for now.
    await tester.tap(find.text('A little'));
    await tester.pump();
    await tester.tap(find.text('Walking'));
    await tester.pump();
    await tester.tap(find.text('A few minutes'));
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Knees'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BUILD MY ROUTINE'));
    await tester.pumpAndSettle();

    expect(find.text('YOUR ROUTINE'), findsOneWidget);
    expect(find.text('DAY 1: FULL BODY A'), findsOneWidget);

    final saved = StorageService(prefs).loadRoutine()!;
    expect(saved.survey.goal, TrainingGoal.muscle);
    expect(saved.survey.limitations, {Limitation.knees});
    expect(saved.survey.pushUps, Ability.few);
    expect(saved.survey.squats, Ability.some);
    expect(saved.survey.pullUps, Ability.few);
    expect(saved.survey.cardio, CardioAmount.light);
    expect(saved.survey.cardioPref, CardioPref.walk);
    expect(saved.survey.jogging, Ability.few);
    expect(saved.days, hasLength(3));

    // Opening an exercise shows its demonstration and the tutorial link.
    await tester.tap(find.textContaining('1. ').first);
    await tester.pumpAndSettle();
    expect(find.text('WATCH A TUTORIAL'), findsOneWidget);
    expect(find.text('Start and end positions of one rep.'), findsOneWidget);
  });

  group('Baseline', () {
    test('someone who cannot do a push-up gets the incline version', () {
      for (final setting in Setting.values) {
        final ids = usedIds(generateRoutine(
            survey(setting: setting, pushUps: Ability.none, days: 6)));
        expect(ids, isNot(contains('push_up')), reason: setting.name);
        expect(ids, isNot(contains('close_push_up')));
        expect(ids, isNot(contains('pike_push_up')));
      }
      final ids = usedIds(generateRoutine(
          survey(setting: Setting.bodyweight, pushUps: Ability.none)));
      expect(ids, contains('incline_push_up'));
    });

    test('someone who can do many gets the real thing, not the easy one', () {
      final ids = usedIds(generateRoutine(
          survey(setting: Setting.bodyweight, pushUps: Ability.many)));
      expect(ids, contains('push_up'));
      expect(ids, isNot(contains('incline_push_up')));
    });

    test('pull-ups only for people who can do at least one', () {
      expect(
        usedIds(generateRoutine(survey(pullUps: Ability.none, days: 6))),
        isNot(contains('pull_up')),
      );
      expect(
        usedIds(generateRoutine(survey(
            pullUps: Ability.many, experience: Experience.advanced, days: 6))),
        contains('pull_up'),
      );
    });

    test('someone who cannot squat much starts with the chair squat', () {
      final ids = usedIds(generateRoutine(
          survey(setting: Setting.bodyweight, squats: Ability.none)));
      expect(ids, contains('box_squat'));
      expect(ids, isNot(contains('bodyweight_squat')));
      expect(ids, isNot(contains('reverse_lunge')));
    });

    test('every answer, in every setting, still gives full days', () {
      for (final setting in Setting.values) {
        for (final ability in Ability.values) {
          final routine = generateRoutine(survey(
            setting: setting,
            pushUps: ability,
            squats: ability,
            pullUps: ability,
            limitations: {Limitation.knees, Limitation.wrists},
            days: 6,
            minutes: 45,
          ));
          for (final day in routine.days) {
            expect(day.exercises.length, greaterThanOrEqualTo(3),
                reason: '${setting.name} ${ability.name} ${day.name}');
            for (final e in day.exercises) {
              expect(exerciseById(e.exerciseId)!.suits(routine.survey), isTrue,
                  reason: e.name);
            }
          }
        }
      }
    });

    test('exercises the user rejected stay out of new routines', () {
      final ids = usedIds(generateRoutine(
          survey(setting: Setting.bodyweight, avoided: {'push_up'})));
      expect(ids, isNot(contains('push_up')));
    });

    test('a swap offers harder versions too, and says which', () {
      final routine = generateRoutine(
          survey(setting: Setting.bodyweight, pushUps: Ability.none));
      final day = routine.days.first;
      final current =
          day.exercises.firstWhere((e) => e.exerciseId == 'incline_push_up');
      final options = alternativesFor(current, day, routine.survey);
      final pushUp = options.firstWhere((o) => o.id == 'push_up');
      expect(pushUp.tooHardFor(routine.survey), isTrue);
    });

    test('routines saved before these questions still load', () {
      final old = WorkoutSurvey.fromJson({
        'goal': 'muscle',
        'experience': 'beginner',
        'setting': 'gym',
        'daysPerWeek': 3,
        'minutes': 45,
        'limitations': <String>[],
      });
      expect(old.pushUps, Ability.some);
      expect(old.avoided, isEmpty);
    });

    test('swapping away remembers the choice, and swapping back forgets it',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
      ]);
      addTearDown(container.dispose);
      final notifier = container.read(routineProvider.notifier);

      await notifier.createFrom(survey(setting: Setting.bodyweight));
      final routine = container.read(routineProvider)!;
      final dayIndex = routine.days
          .indexWhere((d) => d.exercises.any((e) => e.exerciseId == 'push_up'));
      final exerciseIndex = routine.days[dayIndex].exercises
          .indexWhere((e) => e.exerciseId == 'push_up');

      await notifier.swap(
          dayIndex, exerciseIndex, exerciseById('incline_push_up')!);
      var now = container.read(routineProvider)!;
      expect(now.survey.avoided, {'push_up'});
      expect(now.days[dayIndex].exercises[exerciseIndex].exerciseId,
          'incline_push_up');
      // It is saved with the routine.
      expect(StorageService(prefs).loadRoutine()!.survey.avoided, {'push_up'});

      await notifier.swap(dayIndex, exerciseIndex, exerciseById('push_up')!);
      now = container.read(routineProvider)!;
      expect(now.survey.avoided, {'incline_push_up'});
    });
  });

  group('Cardio', () {
    bool isCardio(RoutineExercise e) => e.isCardio;

    test('none adds no cardio at all', () {
      final routine = generateRoutine(survey(days: 5));
      expect(routine.days.expand((d) => d.exercises).any(isCardio), isFalse);
    });

    test('a little ends every training day with a short cardio finisher', () {
      final routine =
          generateRoutine(survey(cardio: CardioAmount.light, days: 4));
      expect(routine.days, hasLength(4));
      for (final day in routine.days) {
        expect(day.exercises.last.isCardio, isTrue, reason: day.name);
        expect(day.exercises.where(isCardio), hasLength(1));
        expect(day.exercises.last.minutes, 10);
      }
    });

    test('regular adds cardio days when there are few training days', () {
      int days(int perWeek) =>
          generateRoutine(survey(cardio: CardioAmount.regular, days: perWeek))
              .days
              .where((d) => d.name.endsWith('Cardio'))
              .length;
      expect([days(2), days(3), days(4), days(5), days(6)], [2, 2, 1, 0, 0]);

      final cardioDay =
          generateRoutine(survey(cardio: CardioAmount.regular, days: 3))
              .days
              .last;
      expect(cardioDay.exercises, hasLength(1));
      expect(cardioDay.exercises.single.minutes, 30);
    });

    test('cardio time comes out of the session, not on top of it', () {
      int strengthCount(CardioAmount amount) => generateRoutine(
              survey(cardio: amount, minutes: 45, goal: TrainingGoal.fatLoss))
          .days
          .first
          .exercises
          .where((e) => !e.isCardio)
          .length;
      expect(strengthCount(CardioAmount.none), 5);
      expect(strengthCount(CardioAmount.regular), lessThan(5));
    });

    test('someone who cannot jog gets walking or walk and jog intervals', () {
      for (final pref in CardioPref.values) {
        final ids = usedIds(generateRoutine(survey(
          setting: Setting.bodyweight,
          cardio: CardioAmount.regular,
          cardioPref: pref,
          jogging: Ability.none,
        )));
        expect(ids, isNot(contains('jog')), reason: pref.name);
      }
      final run = usedIds(generateRoutine(survey(
        cardio: CardioAmount.light,
        cardioPref: CardioPref.run,
        jogging: Ability.none,
      )));
      expect(run, contains('walk_jog'));
    });

    test('someone who can jog gets jogging, and not the intervals', () {
      final ids = usedIds(generateRoutine(survey(
        cardio: CardioAmount.light,
        cardioPref: CardioPref.run,
        jogging: Ability.many,
      )));
      expect(ids, contains('jog'));
      expect(ids, isNot(contains('walk_jog')));
    });

    test('the preferred kind wins when it is possible, else anything fits', () {
      expect(
        usedIds(generateRoutine(
            survey(cardio: CardioAmount.light, cardioPref: CardioPref.bike))),
        contains('stationary_bike'),
      );
      // No bike without a gym; they still get some cardio.
      final noGym = generateRoutine(survey(
        setting: Setting.bodyweight,
        cardio: CardioAmount.light,
        cardioPref: CardioPref.bike,
      ));
      expect(noGym.days.first.exercises.last.isCardio, isTrue);
    });

    test('sore knees rule out jogging, jumping, and intervals', () {
      for (final setting in Setting.values) {
        final ids = usedIds(generateRoutine(survey(
          setting: setting,
          cardio: CardioAmount.regular,
          limitations: {Limitation.knees},
          days: 3,
        )));
        for (final id in ['jog', 'walk_jog', 'jump_rope', 'jumping_jacks']) {
          expect(ids, isNot(contains(id)), reason: '$id at ${setting.name}');
        }
      }
    });

    test('swapping cardio keeps the minutes', () {
      final routine = generateRoutine(survey(cardio: CardioAmount.light));
      final day = routine.days.first;
      final finisher = day.exercises.last;
      final options = alternativesFor(finisher, day, routine.survey);
      expect(options, isNotEmpty);
      expect(options.every((o) => o.isCardio), isTrue);
      final swapped = swapExercise(finisher, options.first, routine.survey);
      expect(swapped.isCardio, isTrue);
      expect(swapped.minutes, finisher.minutes);
    });

    test('a cardio entry is counted in minutes, not sets', () {
      final session = WorkoutSession(
        id: 1,
        finishedAt: DateTime(2026, 1, 1),
        dayName: 'Day 1',
        exercises: [
          const LoggedExercise(
            exerciseId: 'bench_press',
            name: 'Bench',
            sets: [LoggedSet(weightKg: 40, reps: 10)],
          ),
          const LoggedExercise(
            exerciseId: 'brisk_walk',
            name: 'Brisk walk',
            cardio: true,
            sets: [LoggedSet(weightKg: 0, reps: 15)],
          ),
        ],
      );
      expect(session.totalSets, 1);
      expect(session.cardioMinutes, 15);
      expect(session.volumeKg, 400);
      expect(describeSets(session.exercises.last, timed: false), '15 min');
      final copy = WorkoutSession.fromJson(session.toJson());
      expect(copy.exercises.last.cardio, isTrue);
    });

    test('routines saved without cardio still load, with none', () {
      final old = WorkoutSurvey.fromJson({
        'goal': 'muscle',
        'experience': 'beginner',
        'setting': 'gym',
        'daysPerWeek': 3,
        'minutes': 45,
        'limitations': <String>[],
      });
      expect(old.cardio, CardioAmount.none);
    });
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
        exercises: [
          did([(30, 10)])
        ],
      );
      final newer = WorkoutSession(
        id: 2,
        finishedAt: DateTime(2026, 1, 8),
        dayName: 'Day 1',
        exercises: [
          did([(35, 10)])
        ],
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
      expect(
          describeSets(did([(0, 15), (0, 12)]), timed: false), '15, 12 reps');
    });

    test('a session adds up its sets and the weight lifted', () {
      final session = WorkoutSession(
        id: 1,
        finishedAt: DateTime(2026, 1, 1),
        dayName: 'Day 1',
        exercises: [
          did([(40, 10), (40, 10)]),
          did([(0, 20)])
        ],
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
    // The rest pop-up comes up; dismissing it leaves the workout as it was.
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('REST'), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    // Let the earlier "Enter the reps first." message go; it covers the button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('FINISH WORKOUT'));
    await tester.pump();
    await tester.tap(find.text('FINISH WORKOUT'));
    await tester.pumpAndSettle();
    expect(find.text('Workout saved.'), findsOneWidget);
    expect(find.text('RECENT WORKOUTS'), findsOneWidget);

    // The full history lists it, with the sets inside.
    await tester.ensureVisible(find.text('SEE ALL HISTORY (1)'));
    await tester.tap(find.text('SEE ALL HISTORY (1)'));
    await tester.pumpAndSettle();
    expect(find.text('WORKOUT HISTORY'), findsOneWidget);
    expect(find.text('THIS WEEK'), findsOneWidget);
    await tester.tap(find.text(routine.days.first.name));
    await tester.pumpAndSettle();
    expect(find.text('40 kg × 10'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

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

  testWidgets('Logging a workout fits a small phone with large text',
      (tester) async {
    // The default test font is far wider than real text, so load the real one.
    await tester.runAsync(() async {
      for (final (family, files) in [
        ('DMSans', ['DMSans-Regular.ttf', 'DMSans-Medium.ttf']),
        ('BebasNeue', ['BebasNeue-Regular.ttf']),
      ]) {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(Future.value(
              ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
        }
        await loader.load();
      }
    });
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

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
    await tester.pump();
    await tester.tap(find.text('START WORKOUT').first);
    await tester.pumpAndSettle();

    // The rest bar fits as well.
    await tester.enterText(find.byType(TextField).at(0), '40');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(find.text('REST'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // A second set puts "Remove last" next to "Add set"; a layout that
    // cannot fit both would throw an overflow here.
    await tester.ensureVisible(find.text('Add set').first);
    await tester.pump();
    await tester.tap(find.text('Add set').first);
    await tester.pumpAndSettle();
    expect(find.text('Remove last'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('The rest timer is a pop-up in the middle of the screen',
      (tester) async {
    await tester.runAsync(() async {
      for (final (family, files) in [
        ('DMSans', ['DMSans-Regular.ttf', 'DMSans-Medium.ttf']),
        ('BebasNeue', ['BebasNeue-Regular.ttf']),
      ]) {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(Future.value(
              ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
        }
        await loader.load();
      }
    });
    tester.view.physicalSize = const Size(392, 850);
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
    await tester.pump();
    await tester.tap(find.text('START WORKOUT').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '40');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();

    // It is a pop-up in the middle of the screen, not a bar above the button.
    final dialog = find.byType(Dialog);
    expect(dialog, findsOneWidget);
    final center = tester.getCenter(dialog);
    expect(center.dx, closeTo(392 / 2, 1));
    expect(center.dy, closeTo(850 / 2, 1));
    expect(tester.getSize(find.text('Skip')).width, lessThan(392 - 64));
    expect(find.byKey(const ValueKey('rest-bar')), findsNothing);
    for (final label in ['-15s', '+15s', 'Skip']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('Ticking a set starts a rest timer that can be adjusted',
      (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    final routine = generateRoutine(survey(days: 3));
    await StorageService(prefs).saveRoutine(routine);
    final rest = routine.days.first.exercises.first.restSeconds;
    String clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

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
    await tester.pump();
    await tester.tap(find.text('START WORKOUT').first);
    await tester.pumpAndSettle();

    expect(find.text('REST'), findsNothing);
    await tester.enterText(find.byType(TextField).at(0), '40');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(find.text(clock(rest)), findsOneWidget);

    // It counts down.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(clock(rest - 5)), findsOneWidget);

    // Time can be added or taken off.
    await tester.tap(find.text('+15s'));
    await tester.pump();
    expect(find.text(clock(rest - 5 + 15)), findsOneWidget);
    await tester.tap(find.text('-15s'));
    await tester.pump();
    expect(find.text(clock(rest - 5)), findsOneWidget);

    // Skipping ends it, and so does un-ticking the set.
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('REST'), findsNothing);

    // Tapping outside the pop-up also ends the rest.
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('REST'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('REST'), findsNothing);
  });

  testWidgets('The rest timer rings when time is up, then goes away',
      (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    final routine = generateRoutine(survey(days: 3));
    await StorageService(prefs).saveRoutine(routine);
    final rest = routine.days.first.exercises.first.restSeconds;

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
    await tester.pump();
    await tester.tap(find.text('START WORKOUT').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '40');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();

    await tester.pump(Duration(seconds: rest));
    expect(find.text('Rest over. Next set!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Rest over. Next set!'), findsNothing);
    expect(find.text('REST'), findsNothing);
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
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Leave this workout?'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('FINISH WORKOUT'), findsNothing);
    expect(StorageService(prefs).loadSessions(), isEmpty);
  });

  testWidgets('A cardio finisher is logged in minutes, one tick',
      (tester) async {
    tester.view.physicalSize = const Size(500, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    final routine = generateRoutine(
        survey(cardio: CardioAmount.light, cardioPref: CardioPref.walk));
    await StorageService(prefs).saveRoutine(routine);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        foodCatalogProvider.overrideWithValue(catalog),
      ],
      child: const CutApp(),
    ));
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();

    // The routine shows it as time, not sets.
    expect(find.textContaining('10 min · easy pace'), findsWidgets);

    await tester.ensureVisible(find.text('START WORKOUT').first);
    await tester.tap(find.text('START WORKOUT').first);
    await tester.pumpAndSettle();
    expect(find.text('Goal: 10 minutes, easy pace'), findsOneWidget);

    // Minutes are filled in already, so one tick is enough.
    await tester.ensureVisible(find.byType(Checkbox).last);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pump();
    if (find.text('Skip').evaluate().isNotEmpty) {
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('FINISH WORKOUT'));
    await tester.tap(find.text('FINISH WORKOUT'));
    await tester.pumpAndSettle();

    final saved = StorageService(prefs).loadSessions().single;
    expect(saved.exercises, hasLength(1));
    expect(saved.exercises.single.cardio, isTrue);
    expect(saved.exercises.single.sets.single.reps, 10);
    expect(saved.cardioMinutes, 10);
    expect(find.textContaining('10 min cardio'), findsOneWidget);
  });

  testWidgets('The swap list shows a picture for every option', (tester) async {
    tester.view.physicalSize = const Size(500, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    final routine = generateRoutine(survey(setting: Setting.bodyweight));
    await StorageService(prefs).saveRoutine(routine);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        foodCatalogProvider.overrideWithValue(catalog),
      ],
      child: const CutApp(),
    ));
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();

    final day = routine.days.first;
    final current = day.exercises.first;
    final options = alternativesFor(current, day, routine.survey);
    expect(options, isNotEmpty);

    await tester.tap(find.byTooltip('Swap ${current.name}'));
    await tester.pumpAndSettle();

    final inSheet = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(ExerciseDemo),
    );
    // One for the exercise being replaced, one for each option.
    expect(inSheet, findsNWidgets(options.length + 1));

    // Tapping an option swaps it in.
    await tester.tap(find.text(options.first.name));
    await tester.pumpAndSettle();
    expect(
        StorageService(prefs)
            .loadRoutine()!
            .days
            .first
            .exercises
            .first
            .exerciseId,
        options.first.id);
  });
}
