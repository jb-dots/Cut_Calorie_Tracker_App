import 'dart:io';

import 'package:cut/main.dart';
import 'package:cut/models/workout_log.dart';
import 'package:cut/providers/account_provider.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/providers/progress_provider.dart';
import 'package:cut/services/weekly_progress.dart';
import 'package:cut/utils/day_key.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A Wednesday.
  final wednesday = DateTime(2026, 3, 11, 12);
  late FakeCloud cloud;

  Future<ProviderContainer> device([
    Map<String, Object> saved = const {},
    DateTime? now,
  ]) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      cloudSyncServiceProvider.overrideWithValue(cloud),
      clockProvider.overrideWithValue(() => now ?? wednesday),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  setUp(() => cloud = FakeCloud());

  group('the week', () {
    WorkoutSession workout(int id, DateTime at) => WorkoutSession(
          id: id,
          finishedAt: at,
          dayName: 'Day 1',
          exercises: const [],
        );

    test('runs Monday to Sunday, and counts only the days with food', () async {
      final c = await device();
      final storage = c.read(storageServiceProvider);
      // Monday 1,000 kcal, Tuesday nothing, Wednesday (today) 2,000 kcal.
      await storage.saveFoodForDate('2026-3-9', [food(1), food(2)]);
      await storage
          .saveFoodForDate('2026-3-11', [for (var i = 0; i < 4; i++) food(i)]);
      // Last Sunday belongs to last week.
      await storage.saveFoodForDate('2026-3-8', [food(9)]);
      await storage.saveWaterMlForDate('2026-3-9', 1500);

      final week = computeWeek(
        start: weekStartOf(wednesday),
        today: wednesday,
        storage: storage,
        sessions: [
          workout(1, DateTime(2026, 3, 8, 20)), // last week
          workout(2, DateTime(2026, 3, 9, 7)),
          workout(3, DateTime(2026, 3, 11, 9)),
        ],
      );

      expect(week.days.first.date, DateTime(2026, 3, 9));
      expect(week.days.last.date, DateTime(2026, 3, 15));
      expect(week.daysLogged, 2);
      expect(week.avgKcal, 300); // (200 + 400) / 2
      expect(week.workouts, 2);
      expect(week.avgWaterMl, 1500);
      expect(week.days[3].future, isTrue); // Thursday
      expect(week.days[1].logged, isFalse);
    });

    test('Sunday still belongs to the week that started on Monday', () {
      expect(weekStartOf(DateTime(2026, 3, 15, 23, 59)), DateTime(2026, 3, 9));
      expect(weekStartOf(DateTime(2026, 3, 9)), DateTime(2026, 3, 9));
    });

    test('shows what was just logged, before it is saved', () async {
      final c = await device();
      await c.read(foodLogProvider.notifier).add(food(1));
      expect(c.read(weeklyProgressProvider).thisWeek.daysLogged, 1);
      expect(c.read(weeklyProgressProvider).thisWeek.avgKcal, 100);
    });
  });

  group('weigh-ins', () {
    test('are saved with the day, and weighing again replaces it', () async {
      final c = await device();
      final log = c.read(weighInsProvider.notifier);
      expect(await log.log(72.44), isTrue);
      expect(c.read(weighInsProvider), {'2026-3-11': 72.4});
      expect(await log.log(71.9), isTrue);
      expect(c.read(weighInsProvider), {'2026-3-11': 71.9});
      expect(await log.log(72.0, day: '2026-3-9'), isTrue);
      expect(c.read(storageServiceProvider).loadWeights(),
          {'2026-3-11': 71.9, '2026-3-9': 72.0});
    });

    test('that are not a real weight are refused', () async {
      final c = await device();
      final log = c.read(weighInsProvider.notifier);
      expect(await log.log(0), isFalse);
      expect(await log.log(19.9), isFalse);
      expect(await log.log(401), isFalse);
      expect(await log.log(double.nan), isFalse);
      expect(c.read(weighInsProvider), isEmpty);
    });

    test('do not disturb the food or water of that day', () async {
      final c = await device();
      await c.read(foodLogProvider.notifier).add(food(1));
      await c.read(waterIntakeProvider.notifier).add(500);
      await c.read(weighInsProvider.notifier).log(70);
      expect(c.read(foodLogProvider), hasLength(1));
      await c.read(foodLogProvider.notifier).reset();
      expect(c.read(waterIntakeProvider), 500);
      expect(c.read(weighInsProvider), {'2026-3-11': 70.0});
    });

    test('sort oldest first', () {
      final list = sortedWeighIns({'2026-3-11': 70, '2026-2-27': 71.5});
      expect(list.map((w) => dayKey(w.date)), ['2026-2-27', '2026-3-11']);
    });

    test('are backed up, and reach a new phone', () async {
      final first = await device();
      await first.read(userProfileProvider.notifier).updateProfile(person());
      await first.read(accountProvider.notifier).connect('ana');
      await first.read(weighInsProvider.notifier).log(72.4);
      await first.read(syncProvider.notifier).push();
      expect(cloud.days['ana']!['2026-3-11']!['weightKg'], 72.4);

      final phone = await device();
      await phone.read(accountProvider.notifier).connect('ana');
      expect(phone.read(weighInsProvider), {'2026-3-11': 72.4});
    });

    test('survive a guest being added to an account', () async {
      final first = await device();
      await first.read(accountProvider.notifier).connect('ana');
      await first.read(weighInsProvider.notifier).log(80);
      await first.read(syncProvider.notifier).push();

      final phone = await device();
      await phone.read(weighInsProvider.notifier).log(70, day: '2026-3-10');
      await phone.read(accountProvider.notifier).connect('ana');
      expect(
          phone.read(weighInsProvider), {'2026-3-11': 80.0, '2026-3-10': 70.0});
    });
  });

  group('on screen', () {
    Future<void> loadFonts(WidgetTester tester) => tester.runAsync(() async {
          for (final (family, files) in [
            ('DMSans', ['DMSans-Regular.ttf', 'DMSans-Medium.ttf']),
            ('BebasNeue', ['BebasNeue-Regular.ttf']),
          ]) {
            final loader = FontLoader(family);
            for (final f in files) {
              loader.addFont(Future.value(ByteData.sublistView(
                  File('assets/fonts/$f').readAsBytesSync())));
            }
            await loader.load();
          }
        });

    Future<void> openHome(
      WidgetTester tester, {
      Size size = const Size(500, 1800),
      double textScale = 1,
      Map<String, Object> saved = const {},
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      SharedPreferences.setMockInitialValues(
          {'cutOnboardingDone': true, ...saved});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          foodCatalogProvider.overrideWithValue(catalog),
        ],
        child: const CutApp(),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> logWeight(WidgetTester tester, String kg) async {
      await tester.tap(find.text('LOG WEIGHT'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), kg);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }

    testWidgets('Home shows the week, and a weigh-in is logged from it',
        (tester) async {
      await openHome(tester);
      expect(find.text('WEEKLY PROGRESS'), findsOneWidget);
      expect(find.text('No weigh-ins yet'), findsOneWidget);

      await logWeight(tester, '72,4');
      expect(find.text('72.4 kg · ${_today()}'), findsOneWidget);
      expect(find.text('Weight saved'), findsOneWidget);
      expect(find.text('No weigh-ins yet'), findsNothing);

      // A nonsense weight is not accepted, and the dialog stays open.
      await tester.tap(find.text('LOG WEIGHT'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
          find.text('Enter a weight between 20 and 400 kg.'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('72.4 kg · ${_today()}'), findsOneWidget);
    });

    testWidgets('the full screen shows the graph and lets a weigh-in be fixed',
        (tester) async {
      final today = DateTime.now();
      final earlier = DateTime(today.year, today.month, today.day - 3);
      await openHome(tester, saved: {
        'cutHistoryByDate':
            '{"${dayKey(earlier)}":{"food":[],"waterMl":0,"weightKg":73.0}}',
      });
      await logWeight(tester, '72.4');

      await tester.tap(find.text('WEEKLY PROGRESS'));
      await tester.pumpAndSettle();
      expect(find.text('CALORIES PER DAY'), findsOneWidget);
      expect(find.text('WEIGHT'), findsOneWidget);
      expect(find.textContaining('72.4 kg  (-0.6 kg'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      // Fix the older one.
      await tester.scrollUntilVisible(find.text('73 kg'), 200,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('73 kg'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '73.5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('73.5 kg'), findsOneWidget);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      await loadFonts(tester);
      await openHome(tester, size: const Size(320, 568), textScale: 1.5);
      final early = tester.takeException();
      if (early != null) fail('home did not build: $early');
      for (var i = 0;
          i < 20 && find.text('LOG WEIGHT').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -250));
        await tester.pump();
      }
      await tester.ensureVisible(find.text('LOG WEIGHT'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await logWeight(tester, '72.4');

      await tester.tap(find.text('WEEKLY PROGRESS'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (var i = 0;
          i < 20 && find.text('WEIGH-INS').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -250));
        await tester.pump();
      }
      expect(find.text('WEIGH-INS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

String _today() {
  final now = DateTime.now();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[now.month - 1]} ${now.day}';
}
