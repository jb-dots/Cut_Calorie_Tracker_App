import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/account_provider.dart';
import '../providers/calorie_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/profile_form.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboarding = ref.read(onboardingCompleteProvider.notifier);
    final profile = ref.read(userProfileProvider.notifier);
    final authBypass = ref.read(authBypassProvider.notifier);
    final canSignIn =
        ref.watch(firebaseReadyProvider) && ref.watch(accountProvider) == null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Welcome to CUT',
                style: TextStyle(
                  fontFamily: 'BebasNeue',
                  color: AppColors.accent,
                  fontSize: 42,
                  letterSpacing: 1.6,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Let us set up your basics so calorie targets are personalized.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 18),
              ProfileForm(
                saveLabel: 'SAVE AND START',
                onSave: (value) async {
                  await profile.updateProfile(value);
                  await onboarding.setCompleted(true);
                },
              ),
              if (canSignIn)
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    // Goes to the login screen; the profile then comes from
                    // the account.
                    onPressed: () async {
                      await authBypass.setBypassed(false);
                      await onboarding.setCompleted(true);
                    },
                    child: const Text('I already have an account'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
