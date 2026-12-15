class MacroEstimate {
  final double carbsPer100;
  final double fatsPer100;
  final double proteinPer100;

  const MacroEstimate({
    required this.carbsPer100,
    required this.fatsPer100,
    required this.proteinPer100,
  });
}

/// Rough split of a food's calories, for foods without macro data.
class MacroEstimator {
  static const _maxMacroGrams = 95;

  static const _starchy = [
    'rice', 'bread', 'pandesal', 'pasta', 'noodle', 'oat', 'cake', 'pancake',
    'cheesecake', 'pie', 'cookie', 'chips', 'fries', 'potato', 'camote',
    'kamote', 'banana', 'soda', 'cola', 'milk tea', 'juice', 'palabok',
    'pancit', 'spaghetti', //
  ];
  static const _meaty = [
    'chicken', 'chickenjoy', 'beef', 'pork', 'goat', 'fish', 'bangus', 'tuna',
    'sardine', 'sardinas', 'galunggong', 'tilapia', 'salmon', 'shrimp', 'egg',
    'liempo', 'sisig', 'adobo', 'tocino', 'longganisa', 'steak', //
  ];
  static const _rich = [
    'nut', 'peanut', 'almond', 'walnut', 'cheese', 'chocolate', 'ice cream',
    'sundae', //
  ];
  static const _pureFat = [
    'oil', 'butter', 'margarine', 'lard', 'mayo', 'mayonnaise', //
  ];

  static MacroEstimate estimate({
    required double caloriesPer100,
    required String foodName,
  }) {
    // Chicken oil is an oil, not chicken.
    final name = foodName.toLowerCase().replaceAll('chicken oil', 'oil');

    // Fats come last: in "tuna in oil" or "peanut butter" the other word says
    // more about the food.
    var (double carbRatio, double fatRatio) = switch (name) {
      _ when _mentions(name, _starchy) => (0.65, 0.15),
      _ when _mentions(name, _meaty) => (0.1, 0.5),
      _ when _mentions(name, _rich) => (0.25, 0.6),
      _ when _mentions(name, _pureFat) => (0.02, 0.95),
      _ => (0.45, 0.35),
    };

    final calories = caloriesPer100 < 0 ? 0.0 : caloriesPer100;

    // 100 g of food holds at most about 95 g of macros. Above 380 kcal that
    // only works with enough fat, e.g. roughly half the calories of chips.
    if (calories > 0) {
      final minFatRatio = ((calories / 4 - _maxMacroGrams) /
              (calories * (1 / 4 - 1 / 9)))
          .clamp(0.0, 1.0);
      if (minFatRatio > fatRatio) {
        carbRatio *= (1 - minFatRatio) / (1 - fatRatio);
        fatRatio = minFatRatio;
      }
    }

    return MacroEstimate(
      carbsPer100: _round1(calories * carbRatio / 4),
      fatsPer100: _round1(calories * fatRatio / 9),
      proteinPer100: _round1(calories * (1 - carbRatio - fatRatio) / 4),
    );
  }

  /// Matches whole words only, so "boiled" is not "oil". Allows a plural s.
  static bool _mentions(String name, List<String> terms) =>
      terms.any((term) => RegExp('\\b${term}s?\\b').hasMatch(name));

  static double _round1(double value) => (value * 10).roundToDouble() / 10;
}
