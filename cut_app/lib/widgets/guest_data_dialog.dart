import 'package:flutter/material.dart';

import '../providers/account_provider.dart';
import '../theme/app_colors.dart';

/// Asked when a guest with logged data signs in to an account that already
/// has data, so that neither side is replaced without the user's say.
/// Returns null if the user cancels.
Future<GuestDataChoice?> askGuestDataChoice(BuildContext context) {
  return showDialog<GuestDataChoice>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.card,
      title: const Text(
        'This account already has data',
        style: TextStyle(color: AppColors.text),
      ),
      content: const Text(
        'You logged food or workouts on this phone as a guest. What should '
        'happen to them?\n\n'
        'Use my account only: the guest data on this phone is deleted.\n'
        'Add to my account: the guest data is combined with the account.',
        style: TextStyle(color: AppColors.muted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(GuestDataChoice.combine),
          child: const Text('Add to my account'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(GuestDataChoice.useAccount),
          child: const Text('Use my account only'),
        ),
      ],
    ),
  );
}
