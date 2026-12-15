import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/food.dart';
import '../providers/food_provider.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/labeled_field.dart';
import '../widgets/section_card.dart';

/// Adds or edits one of the user's own foods. Pops with the saved [Food], or
/// null if nothing was saved.
class CustomFoodScreen extends ConsumerStatefulWidget {
  final Food? food;
  final String initialName;
  final String? barcode;

  const CustomFoodScreen({
    super.key,
    this.food,
    this.initialName = '',
    this.barcode,
  });

  @override
  ConsumerState<CustomFoodScreen> createState() => _CustomFoodScreenState();
}

class _CustomFoodScreenState extends ConsumerState<CustomFoodScreen> {
  final _name = TextEditingController();
  final _grams = TextEditingController(text: '100');
  final _calories = TextEditingController();
  final _carbs = TextEditingController();
  final _fats = TextEditingController();
  final _protein = TextEditingController();

  @override
  void initState() {
    super.initState();
    final food = widget.food;
    if (food == null) {
      _name.text = widget.initialName;
      return;
    }

    // Show the numbers for one serving, as they were entered from the label.
    final grams = food.servings.firstOrNull?.grams ?? 100;
    String scaled(double? per100) =>
        per100 == null ? '' : formatAmount(per100 * grams / 100);
    _name.text = food.name;
    _grams.text = formatAmount(grams);
    _calories.text = scaled(food.calPer100);
    _carbs.text = scaled(food.carbsPer100);
    _fats.text = scaled(food.fatsPer100);
    _protein.text = scaled(food.proteinPer100);
  }

  @override
  void dispose() {
    for (final c in [_name, _grams, _calories, _carbs, _fats, _protein]) {
      c.dispose();
    }
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final grams = parseAmount(_grams.text) ?? 0;
    final calories = parseAmount(_calories.text) ?? 0;
    if (name.isEmpty || grams <= 0 || calories <= 0) {
      _showError('Enter a name, the serving size and the calories.');
      return;
    }
    // Pure fat has 900 kcal per 100 g, so anything above is a typo.
    if (calories / grams * 100 > 905) {
      _showError('That is too many calories for ${formatAmount(grams)} g. Check the label.');
      return;
    }

    final macros = <double?>[];
    for (final field in [_carbs, _fats, _protein]) {
      final value = parseAmount(field.text);
      if (field.text.trim().isNotEmpty &&
          (value == null || value < 0 || value > grams)) {
        _showError('Carbs, fats and protein must fit in the serving size.');
        return;
      }
      macros.add(value == null ? null : value / grams * 100);
    }

    final old = widget.food;
    final barcode = widget.barcode;
    final food = Food(
      id: old?.id ??
          (barcode != null
              ? Food.barcodeId(barcode)
              : 'food_${DateTime.now().millisecondsSinceEpoch}'),
      name: name,
      calPer100: calories / grams * 100,
      carbsPer100: macros[0],
      fatsPer100: macros[1],
      proteinPer100: macros[2],
      servings: [
        if (grams != 100)
          Serving(old?.servings.firstOrNull?.label ?? '1 serving', grams),
        ...?old?.servings.skip(1),
      ],
    );
    final navigator = Navigator.of(context);
    await ref.read(userFoodsProvider.notifier).save(food);
    navigator.pop(food);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text(
          'Delete this food?',
          style: TextStyle(color: AppColors.text),
        ),
        content: const Text(
          'It will no longer show up in search. Days you already logged do not change.',
          style: TextStyle(color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context);
    await ref.read(userFoodsProvider.notifier).delete(widget.food!.id!);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.food == null;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        title: Text(
          isNew ? 'ADD MY OWN FOOD' : 'EDIT FOOD',
          style: const TextStyle(
            fontFamily: 'BebasNeue',
            color: AppColors.accent,
            fontSize: 24,
            letterSpacing: 1.5,
          ),
        ),
        actions: [
          if (!isNew)
            IconButton(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete food',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Copy the numbers from the nutrition label. If it lists values per 100 g, keep 100 as the serving size.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  LabeledTextField(
                    label: 'Name',
                    controller: _name,
                    hint: "e.g. Mama's adobo",
                  ),
                  const SizedBox(height: 12),
                  _pair(
                    _number('Serving size (g)', _grams, '100'),
                    _number('Calories per serving', _calories, 'e.g. 250'),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Macros per serving (optional, estimated if empty)',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _number('Carbs (g)', _carbs, '')),
                      const SizedBox(width: 10),
                      Expanded(child: _number('Fats (g)', _fats, '')),
                      const SizedBox(width: 10),
                      Expanded(child: _number('Protein (g)', _protein, '')),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.background,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'SAVE FOOD',
                  style: TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 18,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pair(Widget a, Widget b) => Row(
        children: [
          Expanded(child: a),
          const SizedBox(width: 10),
          Expanded(child: b),
        ],
      );

  Widget _number(String label, TextEditingController controller, String hint) =>
      LabeledTextField(
        label: label,
        controller: controller,
        hint: hint,
        isNumber: true,
      );
}
