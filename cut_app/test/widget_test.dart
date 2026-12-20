import 'package:cut/main.dart';
import 'package:cut/models/user_profile.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/screens/main_nav_screen.dart';
import 'package:cut/screens/onboarding_screen.dart';
import 'package:cut/services/storage_service.dart';
import 'package:cut/widgets/food_log_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  Future<SharedPreferences> openApp(
    WidgetTester tester, {
    required bool onboarded,
  }) async {
    // Tall enough to show every form without scrolling.
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': onboarded});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          foodCatalogProvider.overrideWithValue(catalog),
        ],
        child: const CutApp(),
      ),
    );
    return prefs;
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('App renders home screen shell', (tester) async {
    await openApp(tester, onboarded: true);

    expect(find.text('CUT'), findsOneWidget);
    expect(find.text("TODAY'S LOG"), findsOneWidget);
  });

  testWidgets('Saving the profile keeps the app open', (tester) async {
    final prefs = await openApp(tester, onboarded: true);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '82');
    await tapButton(tester, 'SAVE PROFILE');

    expect(find.byType(MainNavScreen), findsOneWidget);
    expect(find.text('Profile updated.'), findsOneWidget);
    expect(StorageService(prefs).loadProfile(kDefaultUserProfile).weightKg, 82);
  });

  testWidgets('Log a serving, edit it, delete it and undo', (tester) async {
    await openApp(tester, onboarded: true);
    await tapButton(tester, 'ADD FOOD');
    await tester.enterText(find.byType(TextField), 'white rice');
    await tester.pumpAndSettle();
    await tapButton(tester, 'White rice (cooked)');
    await tester.tap(find.byTooltip('More'));
    await tapButton(tester, 'ADD TO LOG');

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('2 × 1 cup (320 g)'), findsOneWidget);
    // The weekly card shows the same number as an average, so look in the log.
    expect(
      find.descendant(of: find.byType(FoodLogItem), matching: find.text('416')),
      findsOneWidget,
    );

    await tapButton(tester, 'White rice (cooked)');
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    await tapButton(tester, 'SAVE CHANGES');
    expect(find.text('1 cup (160 g)'), findsOneWidget);

    // Cancelling keeps the entry.
    await tester.tap(find.byTooltip('Delete entry'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this entry?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('1 cup (160 g)'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('1 cup (160 g)'), findsNothing);
    await tapButton(tester, 'UNDO');
    expect(find.text('1 cup (160 g)'), findsOneWidget);
  });

  testWidgets('Add my own food from a label and log it', (tester) async {
    await openApp(tester, onboarded: true);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tapButton(tester, 'Add my own food');
    for (final (i, text) in ['Mama adobo', '50', '120'].indexed) {
      await tester.enterText(find.byType(TextField).at(i), text);
    }
    await tapButton(tester, 'SAVE FOOD');
    expect(
        find.text('240 kcal per 100 g • macros are estimates'), findsOneWidget);
    await tapButton(tester, 'ADD TO LOG');

    expect(find.text('MY FOODS'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('120 kcal'), findsNWidgets(2));
  });

  testWidgets('Setup asks one thing at a time and needs every answer',
      (tester) async {
    final prefs = await openApp(tester, onboarded: false);

    // Without an answer the button does nothing.
    await tapButton(tester, 'NEXT');
    expect(find.text('What is your goal?'), findsOneWidget);

    await tapButton(tester, 'Bulk');
    await tapButton(tester, 'NEXT');
    await tapButton(tester, 'Female');
    await tapButton(tester, 'NEXT');

    // Going back keeps the answers.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('What is your gender?'), findsOneWidget);
    await tapButton(tester, 'NEXT');

    // Feb 29 does not exist in 1999, so it becomes Feb 28.
    await chooseFrom(tester, 'Month', 'Feb');
    await chooseFrom(tester, 'Day', '29');
    await tapButton(tester, 'NEXT');
    expect(find.text('When were you born?'), findsOneWidget);
    await chooseFrom(tester, 'Year', '1999');
    await tapButton(tester, 'NEXT');

    await tester.enterText(find.byType(TextField).at(0), '16');
    await tester.enterText(find.byType(TextField).at(1), '60');
    await tester.pump();
    await tapButton(tester, 'NEXT');
    expect(find.text('Enter a height between 100 and 240 cm.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '160');
    await tester.pump();
    await tapButton(tester, 'NEXT');

    await tapButton(tester, 'Peanuts');
    await tester.enterText(find.byType(TextField), 'shrimp paste');
    await tapButton(tester, 'Add');
    await tapButton(tester, 'NEXT');
    expect(find.text('Your daily target'), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    await tapButton(tester, 'START TRACKING');

    expect(find.byType(MainNavScreen), findsOneWidget);
    final profile = StorageService(prefs).loadProfile(kDefaultUserProfile);
    expect(profile.gender, Gender.female);
    expect(profile.goalMode, GoalMode.bulk);
    expect(profile.birthDate, DateTime(1999, 2, 28));
    expect(profile.heightCm, 160);
    expect(profile.weightKg, 60);
    expect(profile.allergies, ['Peanuts', 'Shrimp Paste']);
  });
}
