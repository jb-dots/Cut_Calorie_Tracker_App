import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Dropdown styled like the text fields. [options] maps values to their names.
class DropdownBox<T> extends StatelessWidget {
  final String? hint;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const DropdownBox({
    super.key,
    this.hint,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final hint = this.hint;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButton<T>(
        value: value,
        hint: hint == null
            ? null
            : Text(hint, style: const TextStyle(color: AppColors.faint)),
        items: [
          for (final MapEntry(key: option, value: name) in options.entries)
            DropdownMenuItem(value: option, child: Text(name)),
        ],
        isExpanded: true,
        menuMaxHeight: 360,
        dropdownColor: AppColors.card,
        underline: const SizedBox.shrink(),
        style: const TextStyle(
          fontFamily: 'DMSans',
          color: AppColors.text,
          fontSize: 14,
        ),
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}
