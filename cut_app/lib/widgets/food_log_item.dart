// lib/widgets/food_log_item.dart

import 'package:flutter/material.dart';
import '../models/food_entry.dart';
import '../theme/app_colors.dart';

class FoodLogItem extends StatelessWidget {
  final FoodEntry entry;
  final VoidCallback onDelete;
  final bool isDeleting;
  final bool canDelete;

  const FoodLogItem({
    super.key,
    required this.entry,
    required this.onDelete,
    this.isDeleting = false,
    this.canDelete = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Food name + grams
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.gramsEaten.toStringAsFixed(0)}g weighed',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'C ${entry.carbs.toStringAsFixed(1)}g • F ${entry.fats.toStringAsFixed(1)}g • P ${entry.protein.toStringAsFixed(1)}g',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          // Calories
          Text(
            entry.calories.round().toString(),
            style: const TextStyle(
              fontFamily: 'BebasNeue',
              fontSize: 24,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: 12),
          // Delete
          if (!canDelete)
            const SizedBox(width: 18)
          else if (isDeleting)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.muted,
              ),
            )
          else
            GestureDetector(
              onTap: onDelete,
              child: const Icon(
                Icons.close,
                color: AppColors.placeholder,
                size: 18,
              ),
            ),
        ],
      ),
    );
  }
}
