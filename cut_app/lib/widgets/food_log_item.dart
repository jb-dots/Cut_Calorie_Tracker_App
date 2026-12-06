// lib/widgets/food_log_item.dart

import 'package:flutter/material.dart';
import '../models/food_entry.dart';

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
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A2A2A)),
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
                    color: Color(0xFFF0F0F0),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.gramsEaten.toStringAsFixed(0)}g weighed',
                  style: const TextStyle(
                    color: Color(0xFF777777),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'C ${entry.carbs.toStringAsFixed(1)}g • F ${entry.fats.toStringAsFixed(1)}g • P ${entry.protein.toStringAsFixed(1)}g',
                  style: const TextStyle(
                    color: Color(0xFF777777),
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
              color: Color(0xFFC8F135),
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
                color: Color(0xFF777777),
              ),
            )
          else
            GestureDetector(
              onTap: onDelete,
              child: const Icon(
                Icons.close,
                color: Color(0xFF444444),
                size: 18,
              ),
            ),
        ],
      ),
    );
  }
}
