import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A titled question with its answer widgets below. Shared by the setup flows.
class QuestionStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const QuestionStep({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'BebasNeue',
            color: AppColors.text,
            fontSize: 38,
            letterSpacing: 1.2,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 24),
        ...children,
      ],
    );
  }
}

/// A tappable option card.
class ChoiceCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? details;
  final bool selected;
  final VoidCallback onTap;

  const ChoiceCard({
    super.key,
    required this.icon,
    required this.label,
    this.details,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final details = this.details;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.12)
              : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? AppColors.accent : AppColors.border,
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 28,
                    color: selected ? AppColors.accent : AppColors.muted,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (details != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            details,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
