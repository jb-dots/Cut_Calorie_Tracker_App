import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cut/main.dart';
import 'package:cut/providers/calorie_provider.dart';

void main() {
  testWidgets('App renders home screen shell', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'cutOnboardingDone': true,
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
        ],
        child: const CutApp(),
      ),
    );

    expect(find.text('CUT'), findsOneWidget);
    expect(find.text("TODAY'S LOG"), findsOneWidget);
  });
}
