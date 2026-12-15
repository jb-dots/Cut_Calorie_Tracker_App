import 'package:cut/models/user_profile.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/services/food_lookup_service.dart';
import 'package:cut/services/macro_estimator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('search', () {
    List<String> names(String query) =>
        FoodLookupService.search(query).map((f) => f.name).toList();

    test('short aliases only match whole words', () {
      expect(names('milk').first, startsWith('Milk'));
      expect(names('milk').where((n) => n.startsWith('Mang Inasal')), isEmpty);
    });

    test('aliases still work, also while typing', () {
      expect(names('mi').first, startsWith('Mang Inasal'));
      expect(names('jollibee'), contains('Fast food chickenjoy style'));
      expect(names('jolli'), contains('Fast food chickenjoy style'));
      expect(names('kwek-kwek'), contains('Kwek-kwek'));
    });

    test('symbols alone find nothing', () => expect(names('--'), isEmpty));
  });

  group('macros', () {
    test('real values match the calories', () {
      for (final query in ['boiled egg', 'banana', 'salmon', 'olive oil',
          'white rice', 'peanut butter', 'oats', 'whole wheat', 'cheddar']) {
        final item = FoodLookupService.search(query).first;
        final kcal = item.resolvedCarbsPer100 * 4 +
            item.resolvedFatsPer100 * 9 +
            item.resolvedProteinPer100 * 4;
        expect(kcal, closeTo(item.calPer100, item.calPer100 * 0.15 + 5),
            reason: item.name);
      }
    });

    double fatShare(String name) =>
        MacroEstimator.estimate(caloriesPer100: 100, foodName: name)
            .fatsPer100 * 9 / 100;

    test('estimates look at whole words', () {
      expect(fatShare('Boiled peas'), lessThan(0.5));
      expect(
        MacroEstimator.estimate(caloriesPer100: 205, foodName: 'Caldereta goat')
            .proteinPer100,
        greaterThan(15),
      );
      expect(fatShare('Tuna flakes in oil'), closeTo(0.5, 0.05));
      expect(fatShare('Chicken oil rice'), closeTo(0.15, 0.05));
      expect(fatShare('Extra chicken oil'), closeTo(0.95, 0.05));
    });
  });

  test('daily target follows gender and goal', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    Future<double> target(UserProfile p) async {
      await c.read(userProfileProvider.notifier).updateProfile(p);
      return c.read(dailyTargetProvider);
    }

    final woman = await target(person(weightKg: 80));
    final man = await target(person(weightKg: 80, gender: Gender.male));
    final cutting = await target(
        person(weightKg: 80, gender: Gender.male, goalMode: GoalMode.cut));
    expect(man - woman, closeTo(166 * 1.35, 0.01));
    expect(man - cutting, closeTo(450, 0.01));
  });
}
