import 'dart:async';

import 'package:cut/main.dart';
import 'package:cut/providers/account_provider.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/screens/login_screen.dart';
import 'package:cut/screens/main_nav_screen.dart';
import 'package:cut/screens/onboarding_screen.dart';
import 'package:cut/screens/register_screen.dart';
import 'package:cut/screens/splash_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

class FakeUser extends Fake implements User {
  @override
  String get uid => 'ana';

  @override
  String? get email => 'ana@example.com';
}

/// Real account logic, with Firebase Auth itself replaced.
class FakeAccount extends AccountNotifier {
  final users = StreamController<User?>();
  final calls = <(String, String, bool)>[];
  Object? error;
  final resets = <String>[];

  @override
  Future<void> sendPasswordReset(String email) async {
    if (error case final error?) throw error;
    resets.add(email);
  }

  @override
  Future<void> signInWithEmail(
    String email,
    String password, {
    required bool register,
  }) async {
    calls.add((email, password, register));
    if (error case final error?) throw error;
    users.add(FakeUser());
    await connect('ana', isNew: register);
  }
}

void main() {
  late FakeAccount account;
  late FakeCloud cloud;

  setUp(() {
    account = FakeAccount();
    cloud = FakeCloud();
  });

  Future<void> openApp(WidgetTester tester, {bool onboarded = false}) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'cutOnboardingDone': onboarded});
    final prefs = await SharedPreferences.getInstance();
    account.users.add(null);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          foodCatalogProvider.overrideWithValue(catalog),
          firebaseReadyProvider.overrideWithValue(true),
          firebaseAuthProvider.overrideWithValue(null),
          cloudSyncServiceProvider.overrideWithValue(cloud),
          accountProvider.overrideWith(() => account),
          authStateChangesProvider.overrideWith((_) => account.users.stream),
        ],
        child: const CutApp(),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> answerSetup(WidgetTester tester) async {
    for (final label in ['Cut', 'NEXT', 'Female', 'NEXT']) {
      await tap(tester, label);
    }
    await chooseFrom(tester, 'Year', '1999');
    await chooseFrom(tester, 'Month', 'Mar');
    await chooseFrom(tester, 'Day', '9');
    await tap(tester, 'NEXT');
    await tester.enterText(find.byType(TextField).at(0), '160');
    await tester.enterText(find.byType(TextField).at(1), '60');
    await tester.pump();
    await tap(tester, 'NEXT');
    await tap(tester, 'NO ALLERGIES');
  }

  Future<void> fill(WidgetTester tester, List<String> values) async {
    for (final (i, value) in values.indexed) {
      await tester.enterText(find.byType(TextFormField).at(i), value);
    }
  }

  testWidgets('New users answer the questions, then register', (tester) async {
    // A new account must not depend on the database being reachable.
    cloud.offline = true;
    await openApp(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    await answerSetup(tester);
    await tap(tester, 'SAVE MY PLAN');
    expect(find.byType(RegisterScreen), findsOneWidget);

    await fill(tester, [' ana@example.com ', 'secret1', 'secret1']);
    await tap(tester, 'CREATE ACCOUNT');

    expect(account.calls, [('ana@example.com', 'secret1', true)]);
    expect(find.byType(MainNavScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('Registration checks the fields first', (tester) async {
    await openApp(tester);
    await answerSetup(tester);
    await tap(tester, 'SAVE MY PLAN');
    await fill(tester, ['ana', '123', '124']);
    await tap(tester, 'CREATE ACCOUNT');

    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Use at least 6 characters'), findsOneWidget);
    expect(find.text('The passwords do not match'), findsOneWidget);
    expect(account.calls, isEmpty);
  });

  testWidgets('A taken email is explained', (tester) async {
    account.error = FirebaseAuthException(code: 'email-already-in-use');
    await openApp(tester);
    await answerSetup(tester);
    await tap(tester, 'SAVE MY PLAN');
    await fill(tester, ['ana@example.com', 'secret1', 'secret1']);
    await tap(tester, 'CREATE ACCOUNT');

    expect(find.text('That email already has an account. Sign in instead.'),
        findsOneWidget);
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('Signing in to an existing account skips the setup',
      (tester) async {
    cloud.profiles['ana'] = person();
    await openApp(tester);
    await tap(tester, 'I already have an account');
    await fill(tester, ['ana@example.com', 'secret1']);
    await tap(tester, 'SIGN IN');

    expect(account.calls.single.$3, isFalse);
    expect(find.byType(MainNavScreen), findsOneWidget);
  });

  testWidgets('Forgot password sends a link, and shows errors',
      (tester) async {
    await openApp(tester, onboarded: true);
    await fill(tester, ['ana@example.com']);
    await tap(tester, 'Forgot password?');

    account.error = FirebaseAuthException(code: 'network-request-failed');
    await tap(tester, 'Send link');
    expect(find.text('No connection. Check your internet and try again.'),
        findsOneWidget);

    account.error = null;
    await tap(tester, 'Send link');
    expect(account.resets, ['ana@example.com']);
    expect(find.text('Reset your password'), findsNothing);
    expect(find.textContaining('a reset link is on its way'), findsOneWidget);
  });

  testWidgets('Guests answer the questions once', (tester) async {
    await openApp(tester);
    await answerSetup(tester);
    await tap(tester, 'SAVE MY PLAN');
    await tap(tester, 'Continue as guest');
    expect(find.byType(MainNavScreen), findsOneWidget);
  });

  testWidgets('A guest without a profile is asked the questions',
      (tester) async {
    await openApp(tester);
    await tap(tester, 'I already have an account');
    expect(find.byType(LoginScreen), findsOneWidget);
    await tap(tester, 'Continue as guest');
    await answerSetup(tester);
    await tap(tester, 'START TRACKING');
    expect(find.byType(MainNavScreen), findsOneWidget);
  });

  testWidgets('Creating an account from sign in starts with the questions',
      (tester) async {
    await openApp(tester, onboarded: true);
    await tap(tester, 'Create an account');
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });

  testWidgets('Returning users see sign in, not registration', (tester) async {
    await openApp(tester, onboarded: true);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('Loading page shows until the app is ready, and can retry',
      (tester) async {
    SharedPreferences.setMockInitialValues({'cutOnboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    var tries = 0;
    await tester.pumpWidget(StartupApp(load: () async {
      if (++tries == 1) throw Exception('no luck');
      return [
        sharedPrefsProvider.overrideWithValue(prefs),
        foodCatalogProvider.overrideWithValue(catalog),
      ];
    }));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Try again'), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.tap(find.text('Try again'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MainNavScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });
}
