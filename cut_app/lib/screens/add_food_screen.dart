// lib/screens/add_food_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../models/food.dart';
import '../models/food_entry.dart';
import '../providers/calorie_provider.dart';
import '../providers/food_provider.dart';
import '../services/barcode_lookup_service.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/food_amount_sheet.dart';
import '../widgets/labeled_field.dart';
import 'barcode_scanner_screen.dart';
import 'custom_food_screen.dart';
import 'meal_photo_screen.dart';

class AddFoodScreen extends ConsumerStatefulWidget {
  const AddFoodScreen({super.key});

  @override
  ConsumerState<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends ConsumerState<AddFoodScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _isBarcodeLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _log(Food food, {FoodEntry? previous}) async {
    FocusScope.of(context).unfocus();
    final entry =
        await showFoodAmountSheet(context, food: food, previous: previous);
    if (entry == null || !mounted) return;

    await ref.read(foodLogProvider.notifier).add(entry);
    if (!mounted) return;
    _searchController.clear();
    setState(() => _query = '');
    _showMessage('${entry.name} added (${formatWhole(entry.calories)} kcal)');
  }

  /// Opens the form for a new food, then goes straight to logging it.
  Future<void> _createFood({String name = '', String? barcode}) async {
    final food = await Navigator.of(context).push<Food>(MaterialPageRoute(
      builder: (_) => CustomFoodScreen(initialName: name, barcode: barcode),
    ));
    if (food != null && mounted) await _log(food);
  }

  Future<void> _editFood(Food food) => Navigator.of(context).push<Food>(
      MaterialPageRoute(builder: (_) => CustomFoodScreen(food: food)));

  Future<void> _scanMeal() async {
    FocusScope.of(context).unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => MealPhotoScreen(source: source)),
    );
  }

  Future<void> _scanBarcode() async {
    final code = (await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    ))
        ?.trim();
    if (!mounted || code == null || code.isEmpty) return;

    // Scanned before: no internet needed.
    final known = ref
        .read(userFoodsProvider)
        .where((f) => f.id == Food.barcodeId(code))
        .firstOrNull;
    if (known != null) return _log(known);

    setState(() => _isBarcodeLoading = true);
    final BarcodeProduct? product;
    try {
      product = await BarcodeLookupService.lookup(code);
    } catch (_) {
      if (mounted) {
        _showMessage(
            'Barcode lookup failed. Check your internet and try again.');
      }
      return;
    } finally {
      if (mounted) setState(() => _isBarcodeLoading = false);
    }
    if (!mounted) return;

    final food = product?.food;
    if (food == null) {
      _showMessage(product == null
          ? 'Product not found. Add it once and it is saved for next time.'
          : 'No calories listed for this product. Copy them from the label.');
      return _createFood(name: product?.name ?? '', barcode: code);
    }
    await ref.read(userFoodsProvider.notifier).save(food);
    if (mounted) await _log(food);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        title: const Text(
          'LOG FOOD',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 24,
            letterSpacing: 1.5,
            color: AppColors.accent,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value.trim()),
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(color: AppColors.text, fontSize: 15),
                  decoration: appInputDecoration('Search food').copyWith(
                    prefixIcon:
                        const Icon(Icons.search, color: AppColors.muted),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon:
                                const Icon(Icons.close, color: AppColors.muted),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _isBarcodeLoading ? null : _scanBarcode,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.card,
                    foregroundColor: AppColors.accent,
                    disabledForegroundColor: AppColors.muted,
                    side: const BorderSide(color: AppColors.accent),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: _isBarcodeLoading
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const FaIcon(FontAwesomeIcons.barcode, size: 20),
                  label: Text(
                    _isBarcodeLoading
                        ? 'Looking up product...'
                        : 'Scan barcode',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _scanMeal,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.card,
                    foregroundColor: AppColors.accent,
                    side: const BorderSide(color: AppColors.accent),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.photo_camera_outlined, size: 20),
                  label: const Text('Scan a meal photo',
                      style: TextStyle(fontSize: 15)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: _query.isEmpty ? _suggestions() : _results(),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _results() {
    final foods = ref.watch(foodSearchProvider(_query));
    return [
      if (foods.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Nothing found for "$_query".',
            style: const TextStyle(color: AppColors.muted),
          ),
        ),
      for (final food in foods) _foodTile(food),
      _addOwnButton('Add "$_query" as my own food', name: _query),
    ];
  }

  List<Widget> _suggestions() {
    final history = ref.watch(foodHistoryProvider);
    final mine = ref.watch(userFoodsProvider);
    return [
      _addOwnButton('Add my own food'),
      if (history.frequent.isNotEmpty) ...[
        const _SectionLabel('FREQUENT'),
        for (final item in history.frequent)
          _foodTile(item.food, previous: item.last),
      ],
      if (history.recent.isNotEmpty) ...[
        const _SectionLabel('RECENT'),
        for (final item in history.recent)
          _foodTile(item.food, previous: item.last),
      ],
      if (mine.isNotEmpty) ...[
        const _SectionLabel('MY FOODS'),
        for (final food in mine) _foodTile(food),
      ],
      if (history.recent.isEmpty && history.frequent.isEmpty && mine.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text(
            'Search for a food, like sinigang, kwek-kwek or banana. Foods you log will show up here.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      const Padding(
        padding: EdgeInsets.only(top: 20),
        child: Text(
          'Food data: USDA FoodData Central and Open Food Facts. Values for Filipino dishes and their servings are estimates.',
          style: TextStyle(color: AppColors.muted, fontSize: 11),
        ),
      ),
    ];
  }

  Widget _addOwnButton(String label, {String name = ''}) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => _createFood(name: name),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          padding: const EdgeInsets.symmetric(horizontal: 4),
        ),
        icon: const Icon(Icons.add_circle_outline, size: 20),
        label: Text(label, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Widget _foodTile(Food food, {FoodEntry? previous}) {
    final serving = food.servings.firstOrNull;
    final (String amount, double grams) = previous != null
        ? (previous.amountLabel, previous.gramsEaten)
        : serving != null
            ? (
                '${serving.label} (${formatAmount(serving.grams)} g)',
                serving.grams
              )
            : ('100 g', 100);

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        onTap: () => _log(food, previous: previous),
        title: Text(
          food.name,
          style: const TextStyle(color: AppColors.text, fontSize: 15),
        ),
        subtitle: Text(
          amount,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${formatWhole(food.calPer100 * grams / 100)} kcal',
              style: const TextStyle(color: AppColors.accent, fontSize: 14),
            ),
            if (food.id != null)
              IconButton(
                onPressed: () => _editFood(food),
                tooltip: 'Edit food',
                icon: const Icon(Icons.edit_outlined,
                    size: 18, color: AppColors.muted),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 2, left: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 12,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
