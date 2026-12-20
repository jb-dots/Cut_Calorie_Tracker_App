import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cut/models/food.dart';
import 'package:cut/models/food_entry.dart';
import 'package:cut/models/workout.dart';
import 'package:cut/models/workout_log.dart';
import 'package:cut/providers/workout_provider.dart';
import 'package:cut/services/exercise_library.dart';
import 'package:cut/services/routine_generator.dart';
import 'package:cut/providers/account_provider.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/services/cloud_sync_service.dart';
import 'package:cut/services/storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late FakeCloud cloud;

  Future<ProviderContainer> device(
      [Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      cloudSyncServiceProvider.overrideWithValue(cloud),
      clockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  List<int> logIds(ProviderContainer c) =>
      c.read(foodLogProvider).map((e) => e.id).toList();
  Future<void> addFood(ProviderContainer c, int id) =>
      c.read(foodLogProvider.notifier).add(food(id));
  Future<void> connect(ProviderContainer c, String uid) async {
    await c.read(accountProvider.notifier).connect(uid);
    await c.read(syncProvider.notifier).push();
  }

  setUp(() {
    now = DateTime(2026, 3, 9, 23, 59);
    cloud = FakeCloud();
  });

  group('workouts', () {
    const survey = WorkoutSurvey(
      goal: TrainingGoal.muscle,
      experience: Experience.beginner,
      setting: Setting.gym,
      daysPerWeek: 3,
      minutes: 45,
    );

    WorkoutSession session(int id, {String name = 'Day 1'}) => WorkoutSession(
          id: id,
          finishedAt: now,
          dayName: name,
          exercises: const [
            LoggedExercise(
              exerciseId: 'leg_press',
              name: 'Leg press',
              sets: [LoggedSet(weightKg: 80, reps: 10)],
            ),
          ],
        );

    Future<ProviderContainer> signedIn(String uid) async {
      final c = await device();
      await c.read(userProfileProvider.notifier).updateProfile(person());
      await connect(c, uid);
      return c;
    }

    test('a different account never sees the previous routine or history',
        () async {
      final c = await signedIn('ana');
      await c.read(routineProvider.notifier).createFrom(survey);
      await c.read(sessionsProvider.notifier).add(session(1));
      expect(c.read(routineProvider), isNotNull);
      expect(c.read(sessionsProvider), hasLength(1));

      await connect(c, 'bob');
      expect(c.read(routineProvider), isNull);
      expect(c.read(sessionsProvider), isEmpty);
      expect(c.read(storageServiceProvider).loadRoutine(), isNull);
    });

    test('the routine and workouts are backed up', () async {
      final c = await signedIn('ana');
      await c.read(routineProvider.notifier).createFrom(survey);
      await c.read(sessionsProvider.notifier).add(session(1));
      await c.read(syncProvider.notifier).push();

      expect(cloud.routines['ana'], isNotNull);
      expect(cloud.sessions['ana']!.keys, ['1']);
      expect(c.read(storageServiceProvider).hasUnsyncedChanges, isFalse);
    });

    test('guest workouts never overwrite an account that cannot be read',
        () async {
      final first = await signedIn('ana');
      await first.read(routineProvider.notifier).createFrom(survey);
      await first.read(syncProvider.notifier).push();
      final original = cloud.routines['ana'];

      cloud.workoutsDenied = true;
      final phone = await device();
      await phone.read(routineProvider.notifier).createFrom(const WorkoutSurvey(
            goal: TrainingGoal.strength,
            experience: Experience.beginner,
            setting: Setting.gym,
            daysPerWeek: 2,
            minutes: 45,
          ));
      await expectLater(
          phone.read(accountProvider.notifier).connect('ana'), throwsException);
      cloud.workoutsDenied = false;
      await phone.read(syncProvider.notifier).push();

      expect(phone.read(accountProvider), isNull);
      expect(cloud.routines['ana'], original);
    });

    test('guests keep their workouts on the device', () async {
      final c = await device();
      await c.read(routineProvider.notifier).createFrom(survey);
      await c.read(syncProvider.notifier).push();
      expect(cloud.routines, isEmpty);
    });

    test('a new phone gets the routine and the history', () async {
      final first = await signedIn('ana');
      await first.read(routineProvider.notifier).createFrom(survey);
      await first.read(sessionsProvider.notifier).add(session(1));
      await first.read(syncProvider.notifier).push();

      final phone = await device();
      await connect(phone, 'ana');
      expect(phone.read(routineProvider)!.survey.goal, TrainingGoal.muscle);
      expect(phone.read(sessionsProvider).map((s) => s.id), [1]);
      expect(phone.read(storageServiceProvider).hasUnsyncedChanges, isFalse);
    });

    test('a swapped exercise and a deleted workout reach the other device',
        () async {
      final first = await signedIn('ana');
      await first.read(routineProvider.notifier).createFrom(survey);
      await first.read(sessionsProvider.notifier).add(session(1));
      await first.read(sessionsProvider.notifier).add(session(2));
      await first.read(syncProvider.notifier).push();

      final phone = await device();
      await connect(phone, 'ana');
      expect(phone.read(sessionsProvider), hasLength(2));

      final routine = first.read(routineProvider)!;
      final replacement =
          routine.days.first.exercises.first.exerciseId == 'leg_press'
              ? exerciseById('goblet_squat')!
              : exerciseById('leg_press')!;
      await first.read(routineProvider.notifier).swap(0, 0, replacement);
      await first.read(sessionsProvider.notifier).remove(1);
      await first.read(syncProvider.notifier).push();

      await phone.read(syncProvider.notifier).pull();
      expect(phone.read(routineProvider)!.days.first.exercises.first.exerciseId,
          replacement.id);
      expect(phone.read(sessionsProvider).map((s) => s.id), [2]);
    });

    test('a workout logged offline is not lost when the cloud is read',
        () async {
      final first = await signedIn('ana');
      await first.read(sessionsProvider.notifier).add(session(1));
      await first.read(syncProvider.notifier).push();

      final phone = await device();
      await connect(phone, 'ana');
      // Logged with no connection: saved on the phone, not uploaded.
      await phone.read(storageServiceProvider).saveSession(session(2));

      // Another device's workout arrives; the offline one stays.
      await first.read(sessionsProvider.notifier).add(session(3));
      await first.read(syncProvider.notifier).push();
      await phone.read(syncProvider.notifier).pull();

      expect(phone.read(sessionsProvider).map((s) => s.id), [3, 2, 1]);
      expect(cloud.sessions['ana']!.keys, unorderedEquals(['1', '2', '3']));
    });

    test('an unsynced routine edit wins over the cloud', () async {
      final first = await signedIn('ana');
      await first.read(routineProvider.notifier).createFrom(survey);
      await first.read(syncProvider.notifier).push();

      final phone = await device();
      await connect(phone, 'ana');
      // Rebuilt with no connection: saved on the phone, not uploaded.
      await phone
          .read(storageServiceProvider)
          .saveRoutine(generateRoutine(const WorkoutSurvey(
            goal: TrainingGoal.strength,
            experience: Experience.beginner,
            setting: Setting.gym,
            daysPerWeek: 2,
            minutes: 45,
          )));
      await phone.read(syncProvider.notifier).pull();

      expect(phone.read(routineProvider)!.survey.goal, TrainingGoal.strength);
      expect(cloud.routines['ana']!['survey']['goal'], 'strength');
    });

    test('food still backs up and sign-in works while workouts are refused',
        () async {
      cloud.workoutsDenied = true;
      final c = await signedIn('ana');
      await addFood(c, 1);
      await c.read(routineProvider.notifier).createFrom(survey);
      await c.read(sessionsProvider.notifier).add(session(1));

      expect(await c.read(syncProvider.notifier).push(), isFalse);
      expect(c.read(syncProvider), SyncStatus.failed);
      // The food went up anyway.
      expect(cloud.days['ana']!['2026-3-9']!['food'], hasLength(1));
      expect(c.read(storageServiceProvider).hasUnsyncedMain, isFalse);
      expect(c.read(storageServiceProvider).hasUnsyncedWorkouts, isTrue);
      // And nothing local was lost.
      expect(c.read(routineProvider), isNotNull);

      // Once the rules allow it, the workouts follow.
      cloud.workoutsDenied = false;
      expect(await c.read(syncProvider.notifier).push(), isTrue);
      expect(cloud.routines['ana'], isNotNull);
      expect(cloud.sessions['ana']!.keys, ['1']);
    });

    test('workouts from before backups existed get backed up too', () async {
      final c = await device();
      final storage = c.read(storageServiceProvider);
      await storage.saveSession(session(1));
      await storage.saveRoutine(generateRoutine(survey));
      // As if saved by a version that did not track what was uploaded.
      final prefs = c.read(sharedPrefsProvider);
      await prefs.remove('cutUnsyncedSessions');
      await prefs.remove('cutUnsyncedRoutine');

      await connect(c, 'ana');
      expect(cloud.routines['ana'], isNotNull);
      expect(cloud.sessions['ana']!.keys, ['1']);
    });

    test('history saved in the first format still loads', () async {
      final c = await device({
        'cutWorkoutSessions': jsonEncode([session(7).toJson()]),
      });
      expect(c.read(sessionsProvider).map((s) => s.id), [7]);
    });
  });

  group('day change', () {
    test('an entry added after midnight does not bring yesterday along',
        () async {
      final c = await device();
      await addFood(c, 1);
      await c.read(waterIntakeProvider.notifier).add(250);

      now = DateTime(2026, 3, 10, 0, 1);
      await addFood(c, 2);

      expect(logIds(c), [2]);
      expect(c.read(waterIntakeProvider), 0);
      final storage = c.read(storageServiceProvider);
      expect(storage.loadFoodForDate('2026-3-9').single.id, 1);
      expect(storage.loadFoodForDate('2026-3-10').single.id, 2);
    });

    test("yesterday's cloud log stays on yesterday", () async {
      final c = await device();
      await connect(c, 'ana');
      await addFood(c, 1);
      await c.read(syncProvider.notifier).push();

      now = DateTime(2026, 3, 10, 8);
      final other = await device();
      await connect(other, 'ana');

      expect(logIds(other), isEmpty);
      expect(
        other
            .read(storageServiceProvider)
            .loadFoodForDate('2026-3-9')
            .single
            .id,
        1,
      );
    });

    test('the undated log of older versions goes to the day it was saved', () {
      final data = CloudSyncService.parse({
        'dailyLog': [food(1).toJson()],
        'updatedAt': Timestamp.fromDate(DateTime(2026, 3, 8, 12)),
      });
      expect(data.legacyDay, '2026-3-8');
      expect(data.legacyLog, hasLength(1));
    });
  });

  group('offline', () {
    test('adding food finishes, and is uploaded later', () async {
      final c = await device();
      await connect(c, 'ana');

      cloud.offline = true;
      await addFood(c, 1).timeout(const Duration(seconds: 1));
      expect(logIds(c), [1]);
      expect(c.read(storageServiceProvider).hasUnsyncedChanges, isTrue);
    });

    test('a download does not overwrite food logged offline', () async {
      cloud.days['ana'] = {
        '2026-3-9': {
          'food': [food(1).toJson()],
          'waterMl': 0
        },
      };
      // Restarted after logging food 2 offline.
      final c = await device({
        'cutDataOwner': 'ana',
        'cutUnsyncedDays': ['2026-3-9'],
        'cutHistoryByDate':
            '{"2026-3-9":{"food":[{"id":2,"name":"x","gramsEaten":1,"calPer100":1}],"waterMl":0}}',
      });
      await c.read(syncProvider.notifier).pull();

      expect(logIds(c), [2]);
      expect((cloud.days['ana']!['2026-3-9']!['food'] as List).single['id'], 2);
      expect(c.read(storageServiceProvider).hasUnsyncedChanges, isFalse);
    });
  });

  group('accounts', () {
    test('guest data stays on the device', () async {
      final c = await device();
      await addFood(c, 1);
      await c.read(syncProvider.notifier).push();
      expect(cloud.days, isEmpty);
    });

    test('guest food is added to the account on sign-in', () async {
      cloud.profiles['ana'] = person(weightKg: 55);
      cloud.days['ana'] = {
        '2026-3-9': {
          'food': [food(1).toJson()],
          'waterMl': 500
        },
      };
      final c = await device();
      await c.read(userProfileProvider.notifier).updateProfile(person());
      await addFood(c, 2);
      await connect(c, 'ana');

      expect(logIds(c), [1, 2]);
      expect(c.read(waterIntakeProvider), 500);
      expect(c.read(userProfileProvider).weightKg, 55);
      expect(cloud.days['ana']!['2026-3-9']!['food'], hasLength(2));
    });

    test('the next account does not get the previous one\'s data', () async {
      final c = await device();
      await c.read(userProfileProvider.notifier).updateProfile(person());
      await connect(c, 'ana');
      await addFood(c, 1);
      await c.read(syncProvider.notifier).push();

      await c.read(accountProvider.notifier).signOut();
      expect(logIds(c), isEmpty);

      await connect(c, 'ben');
      expect(logIds(c), isEmpty);
      expect(cloud.profiles['ben'], isNull);
      // Ben is new, so he still has to fill in his details.
      expect(c.read(onboardingCompleteProvider), isFalse);

      await connect(c, 'ana');
      expect(logIds(c), [1]);
      expect(c.read(onboardingCompleteProvider), isTrue);
    });

    test('a failed sign-in leaves guest data alone', () async {
      final c = await device();
      await addFood(c, 1);
      cloud.offline = true;
      await expectLater(
          c.read(accountProvider.notifier).connect('ana'), throwsException);
      expect(c.read(accountProvider), isNull);
      expect(logIds(c), [1]);
    });

    group('a guest signing in to an account that already has data', () {
      Future<ProviderContainer> guestWithFood() async {
        final first = await device();
        await addFood(first, 1);
        await connect(first, 'ana');
        final phone = await device();
        await addFood(phone, 2);
        return phone;
      }

      test('can add the guest data to the account', () async {
        final phone = await guestWithFood();
        await phone.read(accountProvider.notifier).connect('ana',
            onGuestDataConflict: () async => GuestDataChoice.combine);
        await phone.read(syncProvider.notifier).push();
        expect(logIds(phone), [1, 2]);
        expect(cloud.days['ana']!['2026-3-9']!['food'], hasLength(2));
      });

      test('can use the account only, which removes the guest data', () async {
        final phone = await guestWithFood();
        await phone.read(accountProvider.notifier).connect('ana',
            onGuestDataConflict: () async => GuestDataChoice.useAccount);
        await phone.read(syncProvider.notifier).push();
        expect(logIds(phone), [1]);
        expect(cloud.days['ana']!['2026-3-9']!['food'], hasLength(1));
      });

      test('cancelling changes nothing', () async {
        final phone = await guestWithFood();
        await expectLater(
          phone
              .read(accountProvider.notifier)
              .connect('ana', onGuestDataConflict: () async => null),
          throwsA(isA<SignInCancelled>()),
        );
        expect(phone.read(accountProvider), isNull);
        expect(logIds(phone), [2]);
        expect(cloud.days['ana']!['2026-3-9']!['food'], hasLength(1));
      });

      test('is not asked when there is nothing to lose', () async {
        final first = await device();
        await addFood(first, 1);
        await connect(first, 'ana');

        // Only a profile, as after the setup questions.
        final phone = await device();
        await phone.read(userProfileProvider.notifier).updateProfile(person());
        var asked = false;
        await phone.read(accountProvider.notifier).connect('ana',
            onGuestDataConflict: () async {
          asked = true;
          return GuestDataChoice.combine;
        });
        expect(asked, isFalse);
        expect(logIds(phone), [1]);

        // And a new account has nothing to ask about.
        final other = await device();
        await addFood(other, 2);
        await other.read(accountProvider.notifier).connect('new', isNew: true,
            onGuestDataConflict: () async {
          asked = true;
          return null;
        });
        expect(asked, isFalse);
        expect(logIds(other), [2]);
      });
    });
  });

  group('my foods', () {
    Food snack(String id) => Food(id: id, name: 'Snack $id', calPer100: 400);
    List<String?> ids(ProviderContainer c) =>
        c.read(userFoodsProvider).map((f) => f.id).toList();

    test('reach other devices, and so do deletions', () async {
      final c = await device();
      await connect(c, 'ana');
      await c.read(userFoodsProvider.notifier).save(snack('a'));
      await c.read(userFoodsProvider.notifier).save(snack('b'));
      await c.read(userFoodsProvider.notifier).delete('a');
      await c.read(syncProvider.notifier).push();
      expect(c.read(storageServiceProvider).hasUnsyncedChanges, isFalse);
      expect(ids(c), ['b']);

      final other = await device();
      await connect(other, 'ana');
      expect(ids(other), ['b']);

      await other.read(accountProvider.notifier).signOut();
      expect(ids(other), isEmpty);
    });

    test('are found by search, before bundled foods', () async {
      final c = await device();
      await c.read(userFoodsProvider.notifier).save(snack('a'));
      expect(c.read(foodSearchProvider('snack')).single.id, 'a');
    });
  });

  test('food history lists frequent and recent foods', () async {
    final c = await device();
    for (final (id, name) in [(1, 1), (2, 1), (3, 2), (4, 1), (5, 3)]) {
      now = now.add(const Duration(hours: 8));
      await c
          .read(foodLogProvider.notifier)
          .add(FoodEntry.fromJson({...food(name).toJson(), 'id': id}));
    }
    final history = c.read(foodHistoryProvider);
    expect(history.frequent.map((f) => f.food.name), ['Food 1']);
    expect(history.recent.map((f) => f.food.name), ['Food 3', 'Food 2']);
  });

  test('a deleted entry can be restored in place', () async {
    final c = await device();
    for (final id in [1, 2, 3]) {
      await addFood(c, id);
    }
    await c.read(foodLogProvider.notifier).remove(2);
    await c.read(foodLogProvider.notifier).restore(food(2));
    expect(logIds(c), [1, 2, 3]);
  });

  test('history from before sync tracking still gets backed up', () async {
    SharedPreferences.setMockInitialValues({
      'cutDate': '2026-3-1',
      'cutLog': '[{"id":1,"name":"x","gramsEaten":1,"calPer100":1}]',
    });
    final storage = StorageService(await SharedPreferences.getInstance());
    expect(storage.loadFoodForDate('2026-3-1').single.id, 1);
    expect(storage.unsyncedDays(), {'2026-3-1'});
  });
}
