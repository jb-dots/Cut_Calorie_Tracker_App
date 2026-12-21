import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:http/http.dart' as http;

import '../models/food.dart';
import 'food_search.dart';

/// One food the AI saw in a photo. It only names the food and guesses how
/// much there is; the calories come from the app's own food list.
class DetectedFood {
  final String name;

  /// Other names for it, for finding it in the food list.
  final List<String> searchTerms;

  /// Guessed weight of what is on the plate, in grams.
  final double grams;

  /// Guessed amount in a household measure, e.g. 1 and "cup".
  final double? amount;
  final String? unit;

  const DetectedFood({
    required this.name,
    this.searchTerms = const [],
    required this.grams,
    this.amount,
    this.unit,
  });

  factory DetectedFood.fromJson(Map<dynamic, dynamic> json) {
    final portion = json['portion'];
    return DetectedFood(
      name: (json['name'] as String).trim(),
      searchTerms: [
        for (final t in (json['search_terms'] as List?) ?? const [])
          if (t is String && t.trim().isNotEmpty) t.trim(),
      ],
      grams: ((json['grams'] as num?)?.toDouble() ?? 100).clamp(5, 2000),
      amount: portion is Map ? (portion['amount'] as num?)?.toDouble() : null,
      unit: portion is Map ? (portion['unit'] as String?)?.trim() : null,
    );
  }
}

/// What the AI made of a photo.
class MealPhotoResult {
  final bool isFood;
  final List<DetectedFood> foods;

  const MealPhotoResult({required this.isFood, required this.foods});

  static MealPhotoResult parse(String text) {
    final json = jsonDecode(text) as Map;
    final foods = <DetectedFood>[];
    for (final item in (json['items'] as List?) ?? const []) {
      try {
        foods.add(DetectedFood.fromJson(item as Map));
      } catch (_) {
        // One bad item should not lose the others.
      }
    }
    return MealPhotoResult(
      isFood: json['is_food'] != false && foods.isNotEmpty,
      foods: foods.take(8).toList(),
    );
  }
}

/// A scan that did not work, with words for the user.
class MealPhotoException implements Exception {
  final String message;

  const MealPhotoException(this.message);

  @override
  String toString() => message;
}

abstract class MealPhotoService {
  Future<MealPhotoResult> identify(Uint8List bytes, String mimeType);
}

/// Asks Gemini through Firebase AI Logic. No API key is in the app.
///
/// Needs the Firebase project to have the Gemini free tier, which school
/// (Workspace for Education) accounts often do not get.
class GeminiMealPhotoService implements MealPhotoService {
  /// Tried in order; the next one is used if a model is not found.
  static const models = [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
  ];

  static const _prompt =
      'You help log meals for a Filipino calorie tracker. Look at the photo '
      'and list every distinct food or drink you can see, as separate items '
      '(a dish, the rice, an egg, a drink). Use the common name, Filipino '
      'names where they fit (for example "Ginisang baguio beans with '
      'giniling", "Fried egg", "White rice"). For each give 2 or 3 '
      'search_terms: short alternative names. Estimate the weight in grams '
      'of what is on the plate, and also the portion in a household unit '
      '(cup, piece, tbsp, slice, bowl or serving) with a number. If the '
      'photo has no food, set is_food to false and return no items. '
      'Never include more than 8 items.';

  static final _schema = Schema.object(properties: {
    'is_food': Schema.boolean(),
    'items': Schema.array(
      items: Schema.object(properties: {
        'name': Schema.string(),
        'search_terms': Schema.array(items: Schema.string()),
        'grams': Schema.number(),
        'portion': Schema.object(properties: {
          'amount': Schema.number(),
          'unit': Schema.string(),
        }),
      }),
    ),
  });

  const GeminiMealPhotoService();

  @override
  Future<MealPhotoResult> identify(Uint8List bytes, String mimeType) async {
    Object? last;
    for (final model in models) {
      try {
        return await _ask(model, bytes, mimeType);
      } on MealPhotoException {
        rethrow;
      } catch (e) {
        last = e;
        if (!_modelMissing(e)) break;
      }
    }
    throw MealPhotoException(_explain(last!));
  }

  Future<MealPhotoResult> _ask(
      String model, Uint8List bytes, String mimeType) async {
    final ai = FirebaseAI.googleAI().generativeModel(
      model: model,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: _schema,
        temperature: 0.2,
      ),
    );
    final response = await ai.generateContent([
      Content.multi([TextPart(_prompt), InlineDataPart(mimeType, bytes)]),
    ]).timeout(const Duration(seconds: 45));
    final text = response.text;
    if (text == null || text.isEmpty) {
      throw const MealPhotoException(
          'Could not read that photo. Try again, or search by name.');
    }
    return MealPhotoResult.parse(text);
  }

  static bool _modelMissing(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('404') ||
        text.contains('not found') ||
        text.contains('is not supported') ||
        text.contains('free tier is not available') ||
        text.contains('quota');
  }

  static String _explain(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('quota') ||
        text.contains('429') ||
        text.contains('resource_exhausted') ||
        text.contains('rate')) {
      return 'The photo scan is busy or out of free scans for now. Try again '
          'in a bit, or search by name.';
    }
    if (text.contains('timeout')) {
      return 'The scan took too long. Check your internet and try again.';
    }
    if (text.contains('not enabled') ||
        text.contains('permission') ||
        text.contains('api has not been used') ||
        text.contains('403')) {
      return 'Photo scan is not switched on yet for this app.';
    }
    final detail = error.toString().replaceAll(RegExp(r'\s+'), ' ');
    final short =
        detail.length > 160 ? '${detail.substring(0, 160)}...' : detail;
    return 'Could not scan that photo. Check your internet, or search by '
        'name.\n\n($short)';
  }
}

/// Foods in the app's list that could be what [item] is, best first.
List<Food> candidatesFor(DetectedFood item, FoodSearch mine, FoodSearch all,
    {int limit = 4}) {
  final found = <Food>[];
  void add(Iterable<Food> foods) {
    for (final f in foods) {
      if (!found.any((x) => x.name == f.name)) found.add(f);
    }
  }

  final queries = [item.name, ...item.searchTerms];
  for (final q in queries) {
    add(mine.search(q, limit: 2));
    add(all.search(q, limit: 3));
    if (found.length >= limit) return found.take(limit).toList();
  }
  // Nothing exact: try the words alone, longest first.
  final words = {
    for (final q in queries)
      for (final w in q.toLowerCase().split(RegExp(r'[^a-z]+')))
        if (w.length > 3) w,
  }.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final w in words) {
    add(all.search(w, limit: 2));
    if (found.length >= limit) break;
  }
  return found.take(limit).toList();
}

/// The household measure of [food] that best fits what the AI said, and how
/// many of it; null if there is none, and grams should be used.
({Serving serving, double count})? servingFor(Food food, DetectedFood item) {
  final unit = item.unit?.toLowerCase();
  final amount = item.amount;
  if (unit == null || unit.isEmpty || amount == null || amount <= 0) {
    return null;
  }
  for (final s in food.servings) {
    if (s.label.toLowerCase().contains(unit)) {
      return (serving: s, count: amount.clamp(0.25, 20).toDouble());
    }
  }
  return null;
}

/// The same question, sent straight to the Gemini API with a key from
/// aistudio.google.com. The key is put in at build time (see
/// gemini_key.json) and is never committed.
class GeminiKeyMealPhotoService implements MealPhotoService {
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');

  final String key;
  final http.Client _client;

  GeminiKeyMealPhotoService({String? key, http.Client? client})
      : key = key ?? apiKey,
        _client = client ?? http.Client();

  static const _schema = {
    'type': 'OBJECT',
    'properties': {
      'is_food': {'type': 'BOOLEAN'},
      'items': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'name': {'type': 'STRING'},
            'search_terms': {
              'type': 'ARRAY',
              'items': {'type': 'STRING'},
            },
            'grams': {'type': 'NUMBER'},
            'portion': {
              'type': 'OBJECT',
              'properties': {
                'amount': {'type': 'NUMBER'},
                'unit': {'type': 'STRING'},
              },
            },
          },
          'required': ['name', 'grams'],
        },
      },
    },
    'required': ['is_food', 'items'],
  };

  @override
  Future<MealPhotoResult> identify(Uint8List bytes, String mimeType) async {
    Object? last;
    for (final model in GeminiMealPhotoService.models) {
      try {
        return await _ask(model, bytes, mimeType);
      } on MealPhotoException {
        rethrow;
      } catch (e) {
        last = e;
        if (!GeminiMealPhotoService._modelMissing(e)) break;
      }
    }
    throw MealPhotoException(GeminiMealPhotoService._explain(last!));
  }

  Future<MealPhotoResult> _ask(
      String model, Uint8List bytes, String mimeType) async {
    final response = await _client
        .post(
          Uri.https('generativelanguage.googleapis.com',
              '/v1beta/models/$model:generateContent'),
          headers: {'x-goog-api-key': key, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': GeminiMealPhotoService._prompt},
                  {
                    'inline_data': {
                      'mime_type': mimeType,
                      'data': base64Encode(bytes),
                    },
                  },
                ],
              },
            ],
            'generationConfig': {
              'responseMimeType': 'application/json',
              'responseSchema': _schema,
              'temperature': 0.2,
            },
          }),
        )
        .timeout(const Duration(seconds: 45));
    if (response.statusCode != 200) {
      // The text carries the status and message, which _explain reads.
      throw Exception('${response.statusCode} ${response.body}');
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    final parts = (((json['candidates'] as List?)?.firstOrNull
        as Map?)?['content'] as Map?)?['parts'] as List?;
    final text = parts
        ?.whereType<Map>()
        .map((p) => p['text'])
        .whereType<String>()
        .join();
    if (text == null || text.isEmpty) {
      throw const MealPhotoException(
          'Could not read that photo. Try again, or search by name.');
    }
    return MealPhotoResult.parse(text);
  }
}
