import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';

class BirthdayField extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;

  const BirthdayField({super.key, required this.value, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime(2000),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      // Much quicker than paging back through the months.
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null && context.mounted) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month, color: AppColors.accent, size: 18),
            const SizedBox(width: 8),
            Text(
              value == null
                  ? 'Choose your birthday'
                  : DateFormat('MMM d, y').format(value),
              style: TextStyle(
                color: value == null ? AppColors.faint : AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
