// lib/models/food_entry.dart

import '../services/macro_estimator.dart';
import '../utils/format.dart';
import 'food.dart';

class FoodEntry {
  final int id;
  final String name;
  final double gramsEaten;
  final double calPer100;
  final double carbsPer100;
  final double fatsPer100;
  final double proteinPer100;

  /// The measure used when logging, or null if it was entered in grams.
  final Serving? serving;

  const FoodEntry({
    required this.id,
    required this.name,
    required this.gramsEaten,
    required this.calPer100,
    required this.carbsPer100,
    required this.fatsPer100,
    required this.proteinPer100,
    this.serving,
  });

  factory FoodEntry.of(
    Food food, {
    required int id,
    required double grams,
    Serving? serving,
  }) =>
      FoodEntry(
        id: id,
        name: food.name,
        gramsEaten: grams,
        calPer100: food.calPer100,
        carbsPer100: food.resolvedCarbsPer100,
        fatsPer100: food.resolvedFatsPer100,
        proteinPer100: food.resolvedProteinPer100,
        serving: serving,
      );

  /// This entry's food, with the nutrition as it was logged.
  Food toFood({List<Serving> servings = const []}) => Food(
        name: name,
        calPer100: calPer100,
        carbsPer100: carbsPer100,
        fatsPer100: fatsPer100,
        proteinPer100: proteinPer100,
        servings: [
          if (serving != null && !servings.contains(serving)) serving!,
          ...servings,
        ],
      );

  double get calories => (calPer100 / 100) * gramsEaten;
  double get carbs => (carbsPer100 / 100) * gramsEaten;
  double get fats => (fatsPer100 / 100) * gramsEaten;
  double get protein => (proteinPer100 / 100) * gramsEaten;

  /// e.g. "150 g", "1 cup (160 g)" or "2 × 1 cup (320 g)".
  String get amountLabel {
    final grams = '${formatAmount(gramsEaten)} g';
    final serving = this.serving;
    if (serving == null) return grams;
    final count = formatAmount(gramsEaten / serving.grams);
    return '${count == '1' ? '' : '$count × '}${serving.label} ($grams)';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gramsEaten': gramsEaten,
        'calPer100': calPer100,
        'carbsPer100': carbsPer100,
        'fatsPer100': fatsPer100,
        'proteinPer100': proteinPer100,
        if (serving != null) 'serving': serving!.toJson(),
      };

  factory FoodEntry.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String;
    final calPer100 = (json['calPer100'] as num).toDouble();
    final estimated = MacroEstimator.estimate(
      caloriesPer100: calPer100,
      foodName: name,
    );
    final serving = json['serving'];

    return FoodEntry(
      id: json['id'] as int,
      name: name,
      gramsEaten: (json['gramsEaten'] as num).toDouble(),
      calPer100: calPer100,
      carbsPer100:
          (json['carbsPer100'] as num?)?.toDouble() ?? estimated.carbsPer100,
      fatsPer100:
          (json['fatsPer100'] as num?)?.toDouble() ?? estimated.fatsPer100,
      proteinPer100: (json['proteinPer100'] as num?)?.toDouble() ??
          estimated.proteinPer100,
      serving: serving is Map ? Serving.fromJson(serving) : null,
    );
  }
}
