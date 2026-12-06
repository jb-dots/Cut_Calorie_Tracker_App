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

class MacroEstimator {
  static MacroEstimate estimate({
    required double caloriesPer100,
    required String foodName,
  }) {
    final name = foodName.toLowerCase();

    double carbRatio = 0.45;
    double fatRatio = 0.35;

    if (_containsAny(name, const [
      'oil',
      'butter',
      'margarine',
      'lard',
      'mayo',
      'mayonnaise',
      'chicken oil',
    ])) {
      carbRatio = 0.02;
      fatRatio = 0.95;
    } else if (_containsAny(name, const [
      'rice',
      'bread',
      'pandesal',
      'pasta',
      'noodle',
      'oat',
      'cake',
      'pie',
      'cookie',
      'chips',
      'fries',
      'banana',
      'soda',
      'cola',
      'milk tea',
      'juice',
      'palabok',
      'spaghetti',
    ])) {
      carbRatio = 0.65;
      fatRatio = 0.15;
    } else if (_containsAny(name, const [
      'chicken',
      'beef',
      'pork',
      'fish',
      'tuna',
      'egg',
      'shrimp',
      'liempo',
      'sisig',
      'adobo',
      'tocino',
      'longganisa',
      'bangus',
      'galunggong',
      'tilapia',
      'steak',
    ])) {
      carbRatio = 0.1;
      fatRatio = 0.5;
    } else if (_containsAny(name, const [
      'nuts',
      'peanut',
      'almond',
      'walnut',
      'cheese',
      'chocolate',
      'ice cream',
      'sundae',
    ])) {
      carbRatio = 0.25;
      fatRatio = 0.6;
    }

    final safeCalories = caloriesPer100 < 0 ? 0 : caloriesPer100;
    final carbs = (safeCalories * carbRatio) / 4;
    final fats = (safeCalories * fatRatio) / 9;
    final proteinRatio = (1 - carbRatio - fatRatio).clamp(0, 1).toDouble();
    final protein = (safeCalories * proteinRatio) / 4;

    return MacroEstimate(
      carbsPer100: _round1(carbs),
      fatsPer100: _round1(fats),
      proteinPer100: _round1(protein),
    );
  }

  static bool _containsAny(String text, List<String> terms) {
    for (final term in terms) {
      if (text.contains(term)) return true;
    }
    return false;
  }

  static double _round1(double value) {
    return (value * 10).roundToDouble() / 10;
  }
}
