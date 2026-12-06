// lib/models/food_entry.dart

import '../services/macro_estimator.dart';

class FoodEntry {
  final int id;
  final String name;
  final double gramsEaten;
  final double calPer100;
  final double carbsPer100;
  final double fatsPer100;
  final double proteinPer100;

  const FoodEntry({
    required this.id,
    required this.name,
    required this.gramsEaten,
    required this.calPer100,
    required this.carbsPer100,
    required this.fatsPer100,
    required this.proteinPer100,
  });

  /// The actual calories for this entry based on grams weighed
  double get calories => (calPer100 / 100) * gramsEaten;
  double get carbs => (carbsPer100 / 100) * gramsEaten;
  double get fats => (fatsPer100 / 100) * gramsEaten;
  double get protein => (proteinPer100 / 100) * gramsEaten;

  FoodEntry copyWith({
    int? id,
    String? name,
    double? gramsEaten,
    double? calPer100,
    double? carbsPer100,
    double? fatsPer100,
    double? proteinPer100,
  }) {
    return FoodEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      gramsEaten: gramsEaten ?? this.gramsEaten,
      calPer100: calPer100 ?? this.calPer100,
      carbsPer100: carbsPer100 ?? this.carbsPer100,
      fatsPer100: fatsPer100 ?? this.fatsPer100,
      proteinPer100: proteinPer100 ?? this.proteinPer100,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gramsEaten': gramsEaten,
        'calPer100': calPer100,
        'carbsPer100': carbsPer100,
        'fatsPer100': fatsPer100,
        'proteinPer100': proteinPer100,
      };

  factory FoodEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as int;
    final name = json['name'] as String;
    final gramsEaten = (json['gramsEaten'] as num).toDouble();
    final calPer100 = (json['calPer100'] as num).toDouble();
    final estimated = MacroEstimator.estimate(
      caloriesPer100: calPer100,
      foodName: name,
    );

    return FoodEntry(
      id: id,
      name: name,
      gramsEaten: gramsEaten,
      calPer100: calPer100,
      carbsPer100: (json['carbsPer100'] as num?)?.toDouble() ?? estimated.carbsPer100,
      fatsPer100: (json['fatsPer100'] as num?)?.toDouble() ?? estimated.fatsPer100,
      proteinPer100:
          (json['proteinPer100'] as num?)?.toDouble() ?? estimated.proteinPer100,
    );
  }
}
