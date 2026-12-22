import 'dart:typed_data';

import 'package:cut/providers/calorie_provider.dart';
import 'package:cut/providers/food_provider.dart';
import 'package:cut/providers/meal_photo_provider.dart';
import 'package:cut/screens/add_food_screen.dart';
import 'package:cut/services/food_search.dart';
import 'package:cut/services/meal_photo_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

class FakeMealPhotos implements MealPhotoService {
  MealPhotoResult? result;
  MealPhotoException? failure;
  int calls = 0;

  @override
  Future<MealPhotoResult> identify(Uint8List bytes, String mimeType) async {
    calls++;
    if (failure != null) throw failure!;
    return result!;
  }
}

// A 1x1 transparent PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xFF, 0xFF, 0x3F,
  0x00, 0x05, 0xFE, 0x02, 0xFE, 0xA7, 0x35, 0x81, 0x84, 0x00, 0x00, 0x00,
  0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  group('reading the AI answer', () {
    test('parses foods and survives a bad item', () {
      final result = MealPhotoResult.parse('''
{"is_food": true, "items": [
  {"name": "White rice", "search_terms": ["rice"], "grams": 160,
   "portion": {"amount": 1, "unit": "cup"}},
  {"nonsense": true},
  {"name": "Fried egg", "grams": 46}
]}''');
      expect(result.isFood, isTrue);
      expect(result.foods.map((f) => f.name), ['White rice', 'Fried egg']);
      expect(result.foods.first.unit, 'cup');
      expect(result.foods.last.amount, isNull);
    });

    test('no items means no food', () {
      expect(MealPhotoResult.parse('{"is_food": false, "items": []}').isFood,
          isFalse);
      expect(MealPhotoResult.parse('{"items": []}').isFood, isFalse);
    });

    test('silly weights are held to a sane range', () {
      final f = DetectedFood.fromJson({'name': 'x', 'grams': 999999});
      expect(f.grams, 2000);
    });
  });

  group('asking Gemini with a key', () {
    String answer(String json) => jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': json}
                ]
              }
            }
          ]
        });

    test('sends the photo and reads the foods', () async {
      late http.Request sent;
      final service = GeminiKeyMealPhotoService(
        key: 'k',
        client: MockClient((request) async {
          sent = request;
          return http.Response(
              answer('{"is_food": true, "items": [{"name": "Fried egg", '
                  '"grams": 46}]}'),
              200);
        }),
      );
      final result = await service.identify(_png, 'image/png');
      expect(result.foods.single.name, 'Fried egg');
      expect(sent.headers['x-goog-api-key'], 'k');
      expect(sent.url.path, contains('gemini-3.5-flash-lite'));
      expect(sent.body, contains('inline_data'));
    });

    test('tries the next model when the free tier is not available', () async {
      final models = <String>[];
      final service = GeminiKeyMealPhotoService(
        key: 'k',
        client: MockClient((request) async {
          models.add(request.url.path);
          if (models.length == 1) {
            return http.Response(
                'The Gemini API free tier is not available', 429);
          }
          return http.Response(
              answer('{"is_food": true, "items": [{"name": "Rice", '
                  '"grams": 160}]}'),
              200);
        }),
      );
      final result = await service.identify(_png, 'image/png');
      expect(models, hasLength(2));
      expect(result.foods.single.name, 'Rice');
    });

    test('a real failure says what went wrong', () async {
      final service = GeminiKeyMealPhotoService(
        key: 'k',
        client: MockClient((request) async => http.Response('nope', 500)),
      );
      expect(
        service.identify(_png, 'image/png'),
        throwsA(isA<MealPhotoException>()),
      );
    });
  });

  group('matching to the food list', () {
    final all = FoodSearch(catalog);
    final mine = FoodSearch(const []);

    test('finds the food by name or by its other names', () {
      const item = DetectedFood(
          name: 'Steamed white rice', searchTerms: ['rice'], grams: 160);
      final found = candidatesFor(item, mine, all);
      expect(found, isNotEmpty);
      expect(found.length, lessThanOrEqualTo(4));
      expect(
          found.map((f) => f.name.toLowerCase()), anyElement(contains('rice')));
    });

    test('falls back to single words', () {
      const item = DetectedFood(name: 'Zzz chowking', grams: 100);
      final found = candidatesFor(item, mine, all);
      expect(found.any((f) => f.name.startsWith('Chowking')), isTrue);
    });

    test('a cup of rice uses the 1 cup measure', () {
      final rice = catalog.firstWhere((f) => f.name == 'White rice (cooked)');
      const item =
          DetectedFood(name: 'rice', grams: 300, amount: 1.5, unit: 'cup');
      final hint = servingFor(rice, item)!;
      expect(hint.serving.label, '1 cup');
      expect(hint.count, 1.5);
      expect(
          servingFor(rice, const DetectedFood(name: 'rice', grams: 1)), isNull);
    });
  });

  group('scanning a meal photo', () {
    late FakeMealPhotos photos;

    Future<SharedPreferences> openAddFood(WidgetTester tester) async {
      tester.view.physicalSize = const Size(500, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      photos = FakeMealPhotos();
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          foodCatalogProvider.overrideWithValue(catalog),
          mealPhotoServiceProvider.overrideWithValue(photos),
          photoPickerProvider.overrideWithValue(
              (source) async => (bytes: _png, mimeType: 'image/png')),
        ],
        child: const MaterialApp(home: AddFoodScreen()),
      ));
      return prefs;
    }

    Future<void> startScan(WidgetTester tester) async {
      await tester.tap(find.text('Scan a meal photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
    }

    testWidgets('names the foods, then logs them once confirmed',
        (tester) async {
      final prefs = await openAddFood(tester);
      photos.result = const MealPhotoResult(isFood: true, foods: [
        DetectedFood(
            name: 'White rice',
            searchTerms: ['rice'],
            grams: 160,
            amount: 1,
            unit: 'cup'),
        DetectedFood(name: 'Chowking chao fan', grams: 300),
      ]);
      await startScan(tester);

      // Told first that the photo goes to Google, once.
      expect(find.textContaining('sent to Google'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(prefs.getBool('cutPhotoScanNoticeSeen'), isTrue);

      expect(photos.calls, 1);
      expect(find.text('SEEN: WHITE RICE'), findsOneWidget);
      expect(find.textContaining('1 cup'), findsWidgets);
      expect(find.textContaining('ADD 2 TO LOG'), findsOneWidget);

      // A wrong guess can be thrown out.
      await tester.tap(find.byTooltip('Remove').last);
      await tester.pump();
      expect(find.textContaining('ADD 1 TO LOG'), findsOneWidget);

      await tester.tap(find.textContaining('ADD 1 TO LOG'));
      await tester.pumpAndSettle();
      final container =
          ProviderScope.containerOf(tester.element(find.byType(AddFoodScreen)));
      final log = container.read(foodLogProvider);
      expect(log, hasLength(1));
      expect(log.single.name, 'White rice (cooked)');
      expect(log.single.gramsEaten, 160);
      expect(find.textContaining('1 foods added'), findsOneWidget);
    });

    testWidgets('does not ask about the photo again', (tester) async {
      await openAddFood(tester);
      SharedPreferences.setMockInitialValues({'cutPhotoScanNoticeSeen': true});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          foodCatalogProvider.overrideWithValue(catalog),
          mealPhotoServiceProvider.overrideWithValue(photos),
          photoPickerProvider.overrideWithValue(
              (source) async => (bytes: _png, mimeType: 'image/png')),
        ],
        child: const MaterialApp(home: AddFoodScreen()),
      ));
      photos.result = const MealPhotoResult(
          isFood: true, foods: [DetectedFood(name: 'White rice', grams: 160)]);
      await startScan(tester);
      expect(find.textContaining('sent to Google'), findsNothing);
      expect(find.text('SEEN: WHITE RICE'), findsOneWidget);
    });

    testWidgets('says so when the scan fails', (tester) async {
      await openAddFood(tester);
      photos.failure = const MealPhotoException('Out of free scans.');
      await startScan(tester);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Out of free scans.'), findsOneWidget);
      await tester.tap(find.text('Back to search'));
      await tester.pumpAndSettle();
      expect(find.text('LOG FOOD'), findsOneWidget);
    });

    testWidgets('a photo with no food is explained', (tester) async {
      await openAddFood(tester);
      photos.result = const MealPhotoResult(isFood: false, foods: []);
      await startScan(tester);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No food found'), findsOneWidget);
    });

    testWidgets('a food that is not in the list can be searched for',
        (tester) async {
      await openAddFood(tester);
      photos.result = const MealPhotoResult(
          isFood: true, foods: [DetectedFood(name: 'Xqvwj plmgh', grams: 100)]);
      await startScan(tester);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Not in the food list yet.'), findsOneWidget);
      expect(find.text('Add as my own food'), findsOneWidget);

      await tester.tap(find.text('Search another'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'banana');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('Not in the food list yet.'), findsNothing);
      expect(find.textContaining('ADD 1 TO LOG'), findsOneWidget);
    });
  });
}
