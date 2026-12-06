import 'dart:convert';

import 'package:http/http.dart' as http;

import 'macro_estimator.dart';

class BarcodeLookupResult {
  final String barcode;
  final String name;
  final double? calPer100;
  final double? carbsPer100;
  final double? fatsPer100;
  final double? proteinPer100;

  const BarcodeLookupResult({
    required this.barcode,
    required this.name,
    required this.calPer100,
    required this.carbsPer100,
    required this.fatsPer100,
    required this.proteinPer100,
  });
}

class BarcodeLookupService {
  static Future<BarcodeLookupResult?> lookup(String barcode) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;

    final uri = Uri.parse('https://world.openfoodfacts.org/api/v0/product/$clean.json');
    final response = await http.get(uri);
    if (response.statusCode != 200) return null;

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;

    final status = decoded['status'];
    if (status != 1) return null;

    final product = decoded['product'];
    if (product is! Map<String, dynamic>) return null;

    final name = _firstNonEmptyString([
      product['product_name_en'],
      product['product_name'],
      product['generic_name'],
      product['brands'],
    ]) ??
        'Scanned product';

    final nutriments = product['nutriments'];
    double? calories;
    double? carbs;
    double? fats;
    double? protein;
    if (nutriments is Map<String, dynamic>) {
      calories = _toDouble(nutriments['energy-kcal_100g']) ??
          _toDouble(nutriments['energy-kcal_100ml']) ??
          _toDouble(nutriments['energy-kcal']) ??
          _kJToKcal(_toDouble(nutriments['energy_100g'])) ??
          _kJToKcal(_toDouble(nutriments['energy_100ml']));

      carbs = _toDouble(nutriments['carbohydrates_100g']) ??
          _toDouble(nutriments['carbohydrates_100ml']);
      fats = _toDouble(nutriments['fat_100g']) ?? _toDouble(nutriments['fat_100ml']);
      protein = _toDouble(nutriments['proteins_100g']) ??
          _toDouble(nutriments['proteins_100ml']);
    }

    if (calories != null && (carbs == null || fats == null || protein == null)) {
      final estimated = MacroEstimator.estimate(
        caloriesPer100: calories,
        foodName: name,
      );
      carbs ??= estimated.carbsPer100;
      fats ??= estimated.fatsPer100;
      protein ??= estimated.proteinPer100;
    }

    return BarcodeLookupResult(
      barcode: clean,
      name: name,
      calPer100: calories,
      carbsPer100: carbs,
      fatsPer100: fats,
      proteinPer100: protein,
    );
  }

  static String? _firstNonEmptyString(List<dynamic> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static double? _kJToKcal(double? kJ) {
    if (kJ == null) return null;
    return kJ / 4.184;
  }
}
