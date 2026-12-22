import 'package:cut/models/food.dart';
import 'package:cut/models/food_entry.dart';
import 'package:cut/models/user_profile.dart';
import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/services/food_search.dart';
import 'package:cut/services/macro_estimator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('search', () {
    List<String> names(String query) =>
        FoodSearch(catalog).search(query).map((f) => f.name).toList();

    test('fast food chains can be found by name', () {
      for (final chain in [
        'chowking',
        'jollibee',
        'mcdonalds',
        'mang inasal'
      ]) {
        expect(names(chain.replaceAll('mcdonalds', "mcdonald's")), isNotEmpty,
            reason: chain);
      }
      expect(names('chowking').first, startsWith('Chowking'));
      expect(names('tender juicy'), isNotEmpty);
      expect(names('purefoods hotdog'), isNotEmpty);
      expect(names('lucky me pancit canton'), isNotEmpty);
      expect(names('crispy ulam burger').first, 'CDO: Crispy Ulam Burger');
      expect(names('cdo crispy burger'), contains('CDO: Crispy Ulam Burger'));
    });

    test('a misspelled search still finds the food', () {
      expect(names('kaldereta').first, contains('caldereta'));
      expect(names('pansit canton'), anyElement(contains('Pancit Canton')));
      expect(names('sinigan'), anyElement(startsWith('Sinigang')));
      expect(names('adobbo'), anyElement(contains('adobo')));
      expect(names('ciken adobo'), anyElement(contains('adobo')));
      expect(names('tocinoo'), anyElement(contains('ocino')));
      expect(names('jolibee'), isNotEmpty);
      expect(names('chowkin'), anyElement(startsWith('Chowking')));
    });

    test('exact matches stay ahead of close spellings', () {
      final found = names('rice');
      expect(found.first.toLowerCase(), contains('rice'));
      expect(names('xqzvw'), isEmpty);
    });

    test('the dishes that were missing can be found', () {
      for (final q in [
        'kare kare',
        'tapsilog',
        'halo halo',
        'sotanghon',
        'fishball',
        'chicharon',
        'pastillas',
        'biko',
        'hopia',
        'igado',
        'bagnet',
      ]) {
        expect(names(q), isNotEmpty, reason: q);
      }
    });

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

    test('words can be in any order, and local foods come first', () {
      expect(names('adobo chicken').first, 'Chicken adobo');
      expect(names('rice').first, isNot('Rice, white, cooked'));
      expect(names('lasagna'), isNotEmpty);
    });

    test('symbols alone find nothing', () => expect(names('--'), isEmpty));
  });

  test('the food files are bundled with the app', () async {
    expect(await loadFoodCatalog(rootBundle), hasLength(catalog.length));
  });

  test('every bundled food is usable', () {
    expect(catalog.length, greaterThan(3000));
    for (final food in catalog) {
      expect(food.calPer100, inInclusiveRange(0.1, 905), reason: food.name);
      expect(
        food.resolvedCarbsPer100 +
            food.resolvedFatsPer100 +
            food.resolvedProteinPer100,
        lessThan(102),
        reason: food.name,
      );
      for (final s in food.servings) {
        expect(s.grams, greaterThan(0), reason: food.name);
      }
    }
  });

  test('an entry remembers its serving', () {
    const cup = Serving('1 cup', 160);
    final rice = Food(name: 'Rice', calPer100: 130, servings: const [cup]);
    FoodEntry entry(double grams, [Serving? s]) => FoodEntry.fromJson(
        FoodEntry.of(rice, id: 1, grams: grams, serving: s).toJson());

    expect(entry(320, cup).amountLabel, '2 × 1 cup (320 g)');
    expect(entry(160, cup).amountLabel, '1 cup (160 g)');
    expect(entry(75).amountLabel, '75 g');
    expect(entry(160, cup).calories, 208);
  });

  group('macros', () {
    test('real values match the calories', () {
      for (final query in [
        'boiled egg',
        'banana',
        'salmon',
        'olive oil',
        'white rice',
        'peanut butter',
        'oats',
        'whole wheat',
        'cheddar'
      ]) {
        final item = FoodSearch(catalog).search(query).first;
        final kcal = item.resolvedCarbsPer100 * 4 +
            item.resolvedFatsPer100 * 9 +
            item.resolvedProteinPer100 * 4;
        expect(kcal, closeTo(item.calPer100, item.calPer100 * 0.15 + 5),
            reason: item.name);
      }
    });

    double fatShare(String name) =>
        MacroEstimator.estimate(caloriesPer100: 100, foodName: name)
            .fatsPer100 *
        9 /
        100;

    test('estimates look at whole words', () {
      // Real potato chips are about 35 g fat and 53 g carbs.
      final chips = MacroEstimator.estimate(
          caloriesPer100: 545, foodName: 'Potato chips');
      expect(chips.fatsPer100, closeTo(33, 3));
      expect(chips.carbsPer100, closeTo(50, 5));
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

  test('macro targets add up to the calorie target', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    final m = c.read(macroTargetsProvider);
    expect(m.carbs * 4 + m.fats * 9 + m.protein * 4,
        closeTo(c.read(dailyTargetProvider), 0.01));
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
