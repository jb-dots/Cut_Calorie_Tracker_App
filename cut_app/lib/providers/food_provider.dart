import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/food.dart';
import '../models/food_entry.dart';
import '../services/food_search.dart';
import '../utils/day_key.dart';
import 'account_provider.dart';
import 'calorie_provider.dart';

/// Foods that ship with the app. Loaded in main.dart.
final foodCatalogProvider = Provider<List<Food>>((ref) => const []);

/// Foods the user added or scanned, newest first.
class UserFoodsNotifier extends Notifier<List<Food>> {
  @override
  List<Food> build() => ref.read(storageServiceProvider).loadUserFoods();

  Future<void> save(Food food) async {
    state = [food, ...state.where((f) => f.id != food.id)];
    await ref.read(storageServiceProvider).saveUserFood(food);
    ref.read(syncProvider.notifier).request();
  }

  Future<void> delete(String id) async {
    state = state.where((f) => f.id != id).toList();
    await ref.read(storageServiceProvider).deleteUserFood(id);
    ref.read(syncProvider.notifier).request();
  }
}

final userFoodsProvider =
    NotifierProvider<UserFoodsNotifier, List<Food>>(UserFoodsNotifier.new);

final _catalogSearchProvider =
    Provider((ref) => FoodSearch(ref.watch(foodCatalogProvider)));

final foodSearchProvider =
    Provider.autoDispose.family<List<Food>, String>((ref, query) {
  final mine = FoodSearch(ref.watch(userFoodsProvider)).search(query);
  final catalog = ref.watch(_catalogSearchProvider).search(query);
  return [...mine, ...catalog];
});

/// Finds a food by its exact name, the user's own foods first.
final foodByNameProvider = Provider<Map<String, Food>>((ref) => {
      for (final food in ref.watch(foodCatalogProvider).reversed)
        food.name: food,
      for (final food in ref.watch(userFoodsProvider).reversed) food.name: food,
    });

/// A food eaten before, with the amount used last time.
typedef LoggedFood = ({Food food, FoodEntry last});

typedef FoodHistory = ({List<LoggedFood> frequent, List<LoggedFood> recent});

/// What the user ate in the last 30 days, for quick logging.
final foodHistoryProvider = Provider.autoDispose<FoodHistory>((ref) {
  ref.watch(foodLogProvider);
  final known = ref.watch(foodByNameProvider);
  final now = ref.read(clockProvider)();
  final entries = ref.read(storageServiceProvider).loadEntriesForDates([
    for (var i = 0; i < 30; i++)
      dayKey(DateTime(now.year, now.month, now.day - i)),
  ])
    ..sort((a, b) => b.id.compareTo(a.id));

  final counts = <String, int>{};
  final latest = <String, FoodEntry>{};
  for (final entry in entries) {
    counts[entry.name] = (counts[entry.name] ?? 0) + 1;
    latest.putIfAbsent(entry.name, () => entry);
  }

  LoggedFood logged(FoodEntry last) =>
      (food: known[last.name] ?? last.toFood(), last: last);

  final frequent = latest.values
      .where((e) => counts[e.name]! >= 3)
      .toList()
    ..sort((a, b) => counts[b.name]!.compareTo(counts[a.name]!));
  final top = frequent.take(5).toList();
  return (
    frequent: top.map(logged).toList(),
    recent: latest.values
        .where((e) => !top.contains(e))
        .take(8)
        .map(logged)
        .toList(),
  );
});
