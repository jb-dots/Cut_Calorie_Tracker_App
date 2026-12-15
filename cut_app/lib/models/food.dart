import '../services/macro_estimator.dart';

/// A household measure, e.g. "1 cup" = 160 g.
class Serving {
  final String label;
  final double grams;

  const Serving(this.label, this.grams);

  factory Serving.fromJson(Map<dynamic, dynamic> json) =>
      Serving(json['label'] as String, (json['grams'] as num).toDouble());

  Map<String, dynamic> toJson() => {'label': label, 'grams': grams};

  @override
  bool operator ==(Object other) =>
      other is Serving && other.label == label && other.grams == grams;

  @override
  int get hashCode => Object.hash(label, grams);
}

enum FoodSource {
  /// Added or scanned by the user.
  mine,

  /// assets/foods/foods.json
  common,

  /// assets/foods/foods_usda.json
  usda,
}

/// A food that can be logged. Nutrition is per 100 g.
class Food {
  /// Only set for the user's own foods.
  final String? id;
  final String name;
  final double calPer100;

  /// Null when unknown; the resolved getters then give an estimate.
  final double? carbsPer100;
  final double? fatsPer100;
  final double? proteinPer100;
  final List<String> aliases;
  final List<Serving> servings;
  final FoodSource source;

  Food({
    this.id,
    required this.name,
    required this.calPer100,
    this.carbsPer100,
    this.fatsPer100,
    this.proteinPer100,
    this.aliases = const [],
    this.servings = const [],
    this.source = FoodSource.mine,
  });

  static String barcodeId(String barcode) => 'barcode_$barcode';

  bool get hasEstimatedMacros =>
      carbsPer100 == null || fatsPer100 == null || proteinPer100 == null;

  late final MacroEstimate _estimate =
      MacroEstimator.estimate(caloriesPer100: calPer100, foodName: name);

  double get resolvedCarbsPer100 => carbsPer100 ?? _estimate.carbsPer100;
  double get resolvedFatsPer100 => fatsPer100 ?? _estimate.fatsPer100;
  double get resolvedProteinPer100 => proteinPer100 ?? _estimate.proteinPer100;

  factory Food.fromJson(
    Map<dynamic, dynamic> json, {
    String? id,
    FoodSource source = FoodSource.mine,
  }) {
    return Food(
      id: id,
      name: json['name'] as String,
      calPer100: (json['kcal'] as num).toDouble(),
      carbsPer100: (json['carbs'] as num?)?.toDouble(),
      fatsPer100: (json['fat'] as num?)?.toDouble(),
      proteinPer100: (json['protein'] as num?)?.toDouble(),
      aliases: [...?(json['aliases'] as List?)?.cast<String>()],
      servings: [
        for (final s in (json['servings'] as List?) ?? const [])
          Serving.fromJson(s as Map),
      ],
      source: source,
    );
  }

  /// Keeps nulls: the cloud merges maps, so a missing key would leave an old
  /// value in place.
  Map<String, dynamic> toJson() => {
        'name': name,
        'kcal': calPer100,
        'carbs': carbsPer100,
        'fat': fatsPer100,
        'protein': proteinPer100,
        'servings': servings.map((s) => s.toJson()).toList(),
      };
}
