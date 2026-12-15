import 'package:cut/main.dart';
import 'package:cut/models/user_profile.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/screens/main_nav_screen.dart';
import 'package:cut/screens/onboarding_screen.dart';
import 'package:cut/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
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

  testWidgets('Setup requires gender, goal and birthday', (tester) async {
    final prefs = await openApp(tester, onboarded: false);
    await tester.enterText(find.byType(TextField).at(0), '60');
    await tester.enterText(find.byType(TextField).at(1), '160');
    await tapButton(tester, 'SAVE AND START');
    expect(find.byType(OnboardingScreen), findsOneWidget);

    for (final choice in ['Female', 'Bulk']) {
      final dropdown = find.text('Choose').first;
      await tester.ensureVisible(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(dropdown, warnIfMissed: false);
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
    }
    await tapButton(tester, 'Choose your birthday');
    await tapButton(tester, '1999');
    await tapButton(tester, 'OK');
    await tapButton(tester, 'SAVE AND START');

    expect(find.byType(MainNavScreen), findsOneWidget);
    final profile = StorageService(prefs).loadProfile(kDefaultUserProfile);
    expect(profile.gender, Gender.female);
    expect(profile.goalMode, GoalMode.bulk);
    expect(profile.birthDate.year, 1999);
  });
}
