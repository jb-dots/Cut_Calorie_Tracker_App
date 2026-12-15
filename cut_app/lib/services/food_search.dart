import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/food.dart';

/// Loads the foods that ship with the app.
Future<List<Food>> loadFoodCatalog(AssetBundle bundle) async {
  final [common, usda] = await Future.wait([
    bundle.loadString('assets/foods/foods.json'),
    bundle.loadString('assets/foods/foods_usda.json'),
  ]);
  return [
    ...parseFoods(common, FoodSource.common),
    ...parseFoods(usda, FoodSource.usda),
  ];
}

List<Food> parseFoods(String json, FoodSource source) => [
      for (final food in jsonDecode(json) as List)
        Food.fromJson(food as Map, source: source),
    ];

/// Searches names and aliases. Every word typed must start a word of the food,
/// so "milk" finds "Milk (whole)" and "adob chick" finds "Chicken adobo".
class FoodSearch {
  final List<_Indexed> _index;

  FoodSearch(Iterable<Food> foods) : _index = foods.map(_Indexed.new).toList();

  List<Food> search(String query, {int limit = 30}) {
    final q = _normalize(query);
    if (q.isEmpty) return const [];
    final words = q.split(' ');

    final matches = <(double, _Indexed)>[];
    for (final item in _index) {
      final score = item.score(q, words);
      if (score != null) matches.add((score, item));
    }
    matches.sort((a, b) {
      final byScore = a.$1.compareTo(b.$1);
      if (byScore != 0) return byScore;
      final byLength = a.$2.name.length.compareTo(b.$2.name.length);
      return byLength != 0 ? byLength : a.$2.name.compareTo(b.$2.name);
    });
    return matches.take(limit).map((m) => m.$2.food).toList();
  }
}

class _Indexed {
  final Food food;
  final String name;
  final List<String> aliases;

  /// Name and aliases with a space before each word.
  final String _words;

  _Indexed(this.food)
      : name = _normalize(food.name),
        aliases = food.aliases.map(_normalize).toList(),
        _words = ' ${[food.name, ...food.aliases].map(_normalize).join(' ')}';

  /// Lower is better; null means no match.
  double? score(String query, List<String> words) {
    if (!words.every((w) => _words.contains(' $w'))) return null;

    // Your own foods and the local list come before the long USDA list.
    final penalty = switch (food.source) {
      FoodSource.mine => -0.5,
      FoodSource.common => 0.0,
      FoodSource.usda => 2.5,
    };
    if (name == query || aliases.contains(query)) return 0 + penalty;
    if (name.startsWith(query)) return 1 + penalty;
    if (aliases.any((a) => a.startsWith(query))) return 2 + penalty;
    return 3 + penalty;
  }
}

String _normalize(String text) => text
    .toLowerCase()
    .replaceAll("'", '')
    .replaceAll(RegExp(r'[^a-z0-9ñ]+'), ' ')
    .trim();
