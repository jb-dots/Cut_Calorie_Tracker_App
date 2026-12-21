import 'package:clock/clock.dart';
import 'package:cut/main.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/providers/reminder_provider.dart';
import 'package:cut/services/notification_service.dart';
import 'package:cut/services/routine_generator.dart';
import 'package:cut/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';
import 'workout_test.dart' show survey;

class FakeNotifications implements AppNotifications {
  final rest = <DateTime>[];
  var restCancels = 0;
  var permissionAsks = 0;
  var allowed = true;
  TimeOfDay? meal;
  int? weighInDay;
  TimeOfDay? weighInTime;

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return allowed;
  }

  @override
  Future<void> scheduleRestOver(DateTime at) async => rest.add(at);

  @override
  Future<void> cancelRestOver() async => restCancels++;

  var tests = 0;

  @override
  Future<void> showTest() async => tests++;

  @override
  Future<void> setMealReminder(TimeOfDay? at) async => meal = at;

  @override
  Future<void> setWeighInReminder({int? weekday, TimeOfDay? at}) async {
    weighInDay = weekday;
    weighInTime = at;
  }
}

/// The steps Android goes through, which the framework checks for.
void leaveApp(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void returnToApp(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  late FakeNotifications notifications;
  setUp(() => notifications = FakeNotifications());

  group('reminders', () {
    Future<ProviderContainer> device(
        [Map<String, Object> saved = const {}]) async {
      SharedPreferences.setMockInitialValues(saved);
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        notificationsProvider.overrideWithValue(notifications),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('are off until the user turns them on', () async {
      final c = await device();
      final settings = c.read(reminderProvider);
      expect(settings.meals, isFalse);
      expect(settings.weighIn, isFalse);
      await c.read(reminderProvider.notifier).apply();
      expect(notifications.meal, isNull);
      expect(notifications.weighInDay, isNull);
    });

    test('a meal reminder asks permission, then is scheduled at its time',
        () async {
      final c = await device();
      final reminders = c.read(reminderProvider.notifier);
      expect(await reminders.setMeals(true), isTrue);
      expect(notifications.permissionAsks, 1);
      expect(notifications.meal, const TimeOfDay(hour: 19, minute: 0));

      await reminders.setMealTime(const TimeOfDay(hour: 12, minute: 30));
      expect(notifications.meal, const TimeOfDay(hour: 12, minute: 30));

      await reminders.setMeals(false);
      expect(notifications.meal, isNull);
    });

    test('stay off when the user does not allow notifications', () async {
      final c = await device();
      notifications.allowed = false;
      expect(await c.read(reminderProvider.notifier).setMeals(true), isFalse);
      expect(c.read(reminderProvider).meals, isFalse);
      expect(notifications.meal, isNull);
      expect(await c.read(reminderProvider.notifier).setWeighIn(true), isFalse);
      expect(c.read(reminderProvider).weighIn, isFalse);
    });

    test('the weigh-in reminder keeps its day and time', () async {
      final c = await device();
      final reminders = c.read(reminderProvider.notifier);
      await reminders.setWeighIn(true);
      expect(notifications.weighInDay, DateTime.monday);
      expect(notifications.weighInTime, const TimeOfDay(hour: 7, minute: 0));

      await reminders.setWeighInDay(DateTime.saturday);
      await reminders.setWeighInTime(const TimeOfDay(hour: 8, minute: 15));
      expect(notifications.weighInDay, DateTime.saturday);
      expect(notifications.weighInTime, const TimeOfDay(hour: 8, minute: 15));
    });

    test('are remembered, and scheduled again when the app starts', () async {
      final first = await device();
      await first.read(reminderProvider.notifier).setMeals(true);
      await first
          .read(reminderProvider.notifier)
          .setMealTime(const TimeOfDay(hour: 21, minute: 5));
      await first.read(reminderProvider.notifier).setWeighIn(true);
      await first
          .read(reminderProvider.notifier)
          .setWeighInDay(DateTime.friday);

      final prefs = first.read(sharedPrefsProvider);
      notifications = FakeNotifications();
      final second = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        notificationsProvider.overrideWithValue(notifications),
      ]);
      addTearDown(second.dispose);

      final settings = second.read(reminderProvider);
      expect(settings.meals, isTrue);
      expect(settings.mealTime, const TimeOfDay(hour: 21, minute: 5));
      expect(settings.weighInDay, DateTime.friday);
      await second.read(reminderProvider.notifier).apply();
      expect(notifications.meal, const TimeOfDay(hour: 21, minute: 5));
      expect(notifications.weighInDay, DateTime.friday);
    });

    testWidgets('can be switched on from the Profile screen', (tester) async {
      tester.view.physicalSize = const Size(500, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          foodCatalogProvider.overrideWithValue(catalog),
          notificationsProvider.overrideWithValue(notifications),
        ],
        child: const CutApp(),
      ));
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Log your meals'), findsOneWidget);
      expect(find.textContaining('At '), findsNothing);
      await tester.tap(find.text('Log your meals'));
      await tester.pumpAndSettle();
      expect(notifications.meal, const TimeOfDay(hour: 19, minute: 0));
      expect(find.textContaining('At '), findsOneWidget);

      await tester.tap(find.text('Weekly weigh-in'));
      await tester.pumpAndSettle();
      expect(notifications.weighInDay, DateTime.monday);
      expect(find.text('Monday'), findsOneWidget);

      // The test notification is sent on request, and only if allowed.
      await tester.tap(find.text('Send a test notification'));
      await tester.pumpAndSettle();
      expect(notifications.tests, 1);
      notifications.allowed = false;
      await tester.tap(find.text('Send a test notification'));
      await tester.pumpAndSettle();
      expect(notifications.tests, 1);
      expect(
          find.textContaining('Notifications are off for Cut'), findsOneWidget);
    });
  });

  group('the rest timer', () {
    final platformCalls = <String>[];

    Future<int> startWorkout(WidgetTester tester) async {
      tester.view.physicalSize = const Size(500, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      platformCalls.clear();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          platformCalls.add(call.method);
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
      final prefs = await SharedPreferences.getInstance();
      final routine = generateRoutine(survey(days: 3));
      await StorageService(prefs).saveRoutine(routine);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          foodCatalogProvider.overrideWithValue(catalog),
          notificationsProvider.overrideWithValue(notifications),
        ],
        child: const CutApp(),
      ));
      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('START WORKOUT').first);
      await tester.pump();
      await tester.tap(find.text('START WORKOUT').first);
      await tester.pumpAndSettle();
      return routine.days.first.exercises.first.restSeconds;
    }

    Future<void> tickFirstSet(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField).at(0), '40');
      await tester.enterText(find.byType(TextField).at(1), '10');
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();
      // Typing and tapping make their own sounds; only the bell is of interest.
      platformCalls.clear();
    }

    bool rang() => platformCalls
        .any((c) => c.startsWith('HapticFeedback') || c == 'SystemSound.play');

    testWidgets('asks to show notifications once, when the first rest starts',
        (tester) async {
      await startWorkout(tester);
      expect(notifications.permissionAsks, 0);
      await tickFirstSet(tester);
      expect(notifications.permissionAsks, 1);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pump();
      expect(notifications.permissionAsks, 1);
    });

    testWidgets('rings in the app, with no notification, while it is open',
        (tester) async {
      final rest = await startWorkout(tester);
      await tickFirstSet(tester);
      await tester.pump(Duration(seconds: rest));
      expect(find.text('Rest over. Next set!'), findsOneWidget);
      expect(rang(), isTrue);
      expect(notifications.rest, isEmpty);
    });

    testWidgets('sets a notification for the end of rest when the app is left',
        (tester) async {
      final rest = await startWorkout(tester);
      await tickFirstSet(tester);
      final started = clock.now();
      await tester.pump(const Duration(seconds: 10));

      leaveApp(tester);
      await tester.pump();
      expect(notifications.rest, hasLength(1));
      final difference =
          notifications.rest.single.difference(started).inSeconds;
      expect(difference, closeTo(rest, 1));

      // Rest runs out while away: no bell then, as the notification says it.
      await tester.pump(Duration(seconds: rest - 10 + 2));
      expect(rang(), isFalse);

      // Back in the app, it shows that rest is over and takes the alert away.
      final cancels = notifications.restCancels;
      returnToApp(tester);
      await tester.pump();
      expect(notifications.restCancels, greaterThan(cancels));
      expect(find.text('Rest over. Next set!'), findsOneWidget);
      expect(rang(), isFalse);
    });

    testWidgets('keeps counting right after a short trip out of the app',
        (tester) async {
      final rest = await startWorkout(tester);
      await tickFirstSet(tester);
      leaveApp(tester);
      await tester.pump(const Duration(seconds: 20));
      returnToApp(tester);
      await tester.pump();

      final left = rest - 20;
      final clockText =
          '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}';
      expect(find.text(clockText), findsOneWidget);

      // Still in time, so the bell is rung here as usual.
      await tester.pump(Duration(seconds: left));
      expect(find.text('Rest over. Next set!'), findsOneWidget);
      expect(rang(), isTrue);
    });

    testWidgets('skipping or un-ticking takes the notification away',
        (tester) async {
      await startWorkout(tester);
      await tickFirstSet(tester);
      final before = notifications.restCancels;
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(notifications.restCancels, greaterThan(before));
    });
  });
}
