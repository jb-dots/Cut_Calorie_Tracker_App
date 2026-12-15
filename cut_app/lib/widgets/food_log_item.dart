// lib/widgets/food_log_item.dart

import 'package:flutter/material.dart';

import '../models/food_entry.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';

class FoodLogItem extends StatelessWidget {
  final FoodEntry entry;

  /// Null for past days, which are read-only.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const FoodLogItem({
    super.key,
    required this.entry,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    const details = TextStyle(color: AppColors.muted, fontSize: 12);

    return Card(
      color: AppColors.card,
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, onDelete == null ? 16 : 4, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(entry.amountLabel, style: details),
                    Text(
                      'C ${entry.carbs.round()} g • F ${entry.fats.round()} g • P ${entry.protein.round()} g',
                      style: details,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatWhole(entry.calories),
                style: const TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 24,
                  color: AppColors.accent,
                ),
              ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Delete entry',
                  icon: const Icon(Icons.close,
                      color: AppColors.muted, size: 18),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
