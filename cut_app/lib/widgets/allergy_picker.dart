import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'labeled_field.dart';

const _commonAllergies = [
  'Peanuts',
  'Tree nuts',
  'Milk',
  'Eggs',
  'Fish',
  'Shellfish',
  'Soy',
  'Wheat',
  'Sesame',
];

/// Common allergies to tap, and a field to type in others.
class AllergyPicker extends StatefulWidget {
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  const AllergyPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<AllergyPicker> createState() => _AllergyPickerState();
}

class _AllergyPickerState extends State<AllergyPicker> {
  final _otherController = TextEditingController();

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  void _set(String allergy, bool selected) => widget.onChanged(selected
      ? {...widget.selected, allergy}
      : widget.selected.difference({allergy}));

  void _addOther() {
    final words = _otherController.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    if (words.isEmpty) return;
    _set(
      words
          .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
          .join(' '),
      true,
    );
    _otherController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final others = widget.selected.difference(_commonAllergies.toSet());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final allergy in [..._commonAllergies, ...others])
              FilterChip(
                label: Text(allergy),
                selected: widget.selected.contains(allergy),
                selectedColor: AppColors.accent.withValues(alpha: 0.24),
                checkmarkColor: AppColors.accent,
                labelStyle: TextStyle(
                  color: widget.selected.contains(allergy)
                      ? AppColors.text
                      : AppColors.muted,
                ),
                side: const BorderSide(color: AppColors.border),
                backgroundColor: AppColors.card,
                onSelected: (selected) => _set(allergy, selected),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: LabeledTextField(
                label: 'Other allergy',
                controller: _otherController,
                hint: 'e.g. Shrimp paste',
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _addOther,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.background,
                minimumSize: const Size(70, 46),
              ),
              child: const Text('Add'),
            ),
          ],
        ),
      ],
    );
  }
}
