import 'dart:convert';
import 'dart:math';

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
    // Too few matches: the word may be misspelled, so also take close ones.
    if (matches.length < _fuzzyBelow) {
      final seen = {for (final m in matches) m.$2};
      final folded = words.map(_fold).toList();
      for (final item in _index) {
        if (seen.contains(item)) continue;
        final score = item.fuzzyScore(folded);
        if (score != null) matches.add((score, item));
      }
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

/// Below this many exact matches, close spellings are added.
const _fuzzyBelow = 6;

class _Indexed {
  final Food food;
  final String name;
  final List<String> aliases;

  /// Every word of the name and aliases, spelled the simple way (see [_fold]).
  late final List<String> _foldedWords = {
    for (final w in _words.trim().split(' '))
      if (w.isNotEmpty) _fold(w),
  }.toList();

  /// Name and aliases with a space before each word.
  final String _words;

  _Indexed(this.food)
      : name = _normalize(food.name),
        aliases = food.aliases.map(_normalize).toList(),
        _words = ' ${[food.name, ...food.aliases].map(_normalize).join(' ')}';

  /// Matches a misspelled search, such as "kaldereta" for "caldereta" or
  /// "pansit" for "pancit". Always ranks after the exact matches.
  double? fuzzyScore(List<String> queryWords) {
    var total = 0;
    for (final q in queryWords) {
      final allowed = q.length <= 3 ? 0 : (q.length <= 6 ? 1 : 2);
      var best = allowed + 1;
      for (final w in _foldedWords) {
        // Typing in progress: compare with the start of the word too.
        final start = w.length > q.length ? w.substring(0, q.length) : w;
        final d = min(_distance(q, w), _distance(q, start));
        if (d < best) best = d;
        if (best == 0) break;
      }
      if (best > allowed) return null;
      total += best;
    }
    return 5.0 + total;
  }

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

/// Spells a word the simple way, so Filipino spelling variants look alike:
/// "kaldereta" and "caldereta", "pansit" and "pancit", "ñ" and "n",
/// "adobbo" and "adobo".
String _fold(String word) {
  final text = word
      .replaceAll('ñ', 'n')
      .replaceAll('ph', 'f')
      .replaceAll('k', 'c')
      .replaceAll('qu', 'c')
      .replaceAll('z', 's');
  final out = StringBuffer();
  String? last;
  for (final ch in text.split('')) {
    if (ch != last) out.write(ch);
    last = ch;
  }
  return out.toString();
}

/// Edit distance, counting a swap of two letters as one mistake.
int _distance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  final d = List.generate(a.length + 1, (i) => List.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      d[i][j] = min(
        min(d[i - 1][j] + 1, d[i][j - 1] + 1),
        d[i - 1][j - 1] + cost,
      );
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1);
      }
    }
  }
  return d[a.length][b.length];
}
