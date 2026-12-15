import 'package:flutter/material.dart';

import '../models/food.dart';
import '../models/food_entry.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import 'labeled_field.dart';

/// Asks how much of [food] was eaten. Returns the entry, or null if closed.
///
/// Pass [previous] to start from an earlier amount. [entryId] is kept when
/// editing an entry, and new otherwise.
Future<FoodEntry?> showFoodAmountSheet(
  BuildContext context, {
  required Food food,
  FoodEntry? previous,
  int? entryId,
}) {
  return showModalBottomSheet<FoodEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => _FoodAmountSheet(
      food: food,
      previous: previous,
      entryId: entryId,
    ),
  );
}

class _FoodAmountSheet extends StatefulWidget {
  final Food food;
  final FoodEntry? previous;
  final int? entryId;

  const _FoodAmountSheet({required this.food, this.previous, this.entryId});

  @override
  State<_FoodAmountSheet> createState() => _FoodAmountSheetState();
}

class _FoodAmountSheetState extends State<_FoodAmountSheet> {
  static const _maxGrams = 5000;

  final _controller = TextEditingController();

  /// Null means grams.
  Serving? _serving;

  @override
  void initState() {
    super.initState();
    final previous = widget.previous;
    final servings = widget.food.servings;
    if (previous == null) {
      _serving = servings.firstOrNull;
      _setAmount(_serving == null ? 100 : 1);
    } else {
      _serving = servings.contains(previous.serving) ? previous.serving : null;
      _setAmount(previous.gramsEaten / (_serving?.grams ?? 1));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _amount => parseAmount(_controller.text) ?? 0;
  double get _grams => _amount * (_serving?.grams ?? 1);
  bool get _isValid => _grams > 0 && _grams <= _maxGrams;

  void _setAmount(double value) => _controller.text = formatAmount(value);

  void _selectServing(Serving? serving) {
    if (serving == _serving) return;
    setState(() {
      // Going to grams keeps the same portion, for fine-tuning.
      final grams = _grams;
      _serving = serving;
      _setAmount(serving == null ? (grams > 0 ? grams : 100) : 1);
    });
  }

  void _step(int direction) {
    final amount = _amount;
    final double next;
    if (_serving == null) {
      next = amount + 10 * direction;
    } else if (direction < 0 && amount <= 1) {
      next = 0.5;
    } else {
      next = amount + direction;
    }
    if (next > 0) setState(() => _setAmount(next));
  }

  void _submit() {
    Navigator.of(context).pop(FoodEntry.of(
      widget.food,
      id: widget.entryId ?? DateTime.now().millisecondsSinceEpoch,
      grams: _grams,
      serving: _serving,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    final grams = _isValid ? _grams : 0.0;
    double of(double per100) => per100 / 100 * grams;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            food.name,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${formatWhole(food.calPer100)} kcal per 100 g'
            '${food.hasEstimatedMacros ? ' • macros are estimates' : ''}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              for (final serving in food.servings)
                _unitChip(
                  '${serving.label} (${formatAmount(serving.grams)} g)',
                  serving,
                ),
              _unitChip('grams', null),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _StepButton(
                icon: Icons.remove,
                tooltip: 'Less',
                onPressed: () => _step(-1),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  textAlign: TextAlign.center,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  // Typing replaces the suggested amount.
                  onTap: () => _controller.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _controller.text.length,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (_isValid) _submit();
                  },
                  style: const TextStyle(color: AppColors.text, fontSize: 20),
                  decoration: appInputDecoration('0'),
                ),
              ),
              const SizedBox(width: 10),
              _StepButton(
                icon: Icons.add,
                tooltip: 'More',
                onPressed: () => _step(1),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            // Wraps the macros to a second line if they do not fit.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              runSpacing: 10,
              children: [
                Text.rich(
                  TextSpan(
                    text: formatWhole(of(food.calPer100)),
                    style: const TextStyle(
                      fontFamily: 'BebasNeue',
                      fontSize: 44,
                      color: AppColors.accent,
                      height: 1,
                    ),
                    children: const [
                      TextSpan(
                        text: ' kcal',
                        style: TextStyle(
                          fontFamily: 'DMSans',
                          fontSize: 14,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Macro('Carbs', of(food.resolvedCarbsPer100)),
                    const SizedBox(width: 14),
                    _Macro('Fats', of(food.resolvedFatsPer100)),
                    const SizedBox(width: 14),
                    _Macro('Protein', of(food.resolvedProteinPer100)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isValid ? _submit : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.background,
                disabledBackgroundColor: AppColors.border,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                widget.entryId == null ? 'ADD TO LOG' : 'SAVE CHANGES',
                style: const TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 18,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _unitChip(String label, Serving? serving) {
    final selected = serving == _serving;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => _selectServing(serving),
      selectedColor: AppColors.accent.withValues(alpha: 0.2),
      backgroundColor: AppColors.card,
      side: BorderSide(color: selected ? AppColors.accent : AppColors.border),
      labelStyle: TextStyle(
        color: selected ? AppColors.accent : AppColors.muted,
        fontSize: 13,
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon),
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.accent,
        side: const BorderSide(color: AppColors.border),
        fixedSize: const Size(48, 48),
      ),
    );
  }
}

class _Macro extends StatelessWidget {
  final String label;
  final double grams;

  const _Macro(this.label, this.grams);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '${grams.toStringAsFixed(1)} g',
          style: const TextStyle(color: AppColors.text, fontSize: 13),
        ),
        Text(
          label,
          style: const TextStyle(color: AppColors.muted, fontSize: 11),
        ),
      ],
    );
  }
}
