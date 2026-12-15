import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../widgets/loading_logo.dart';

/// Shown while the app starts and while an account's data is loading.
///
/// On the web, `web/index.html` draws the same page until Flutter is ready,
/// so keep the two looking alike.
class SplashScreen extends StatelessWidget {
  /// Set when starting failed; shows a button to try again.
  final VoidCallback? onRetry;

  const SplashScreen({super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LoadingLogo(),
            const SizedBox(height: 20),
            const Text(
              'CUT',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                color: AppColors.accent,
                fontSize: 48,
                letterSpacing: 4,
                height: 1,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              const Text(
                'Cut could not start.',
                style: TextStyle(color: AppColors.muted, fontSize: 14),
              ),
              TextButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}
