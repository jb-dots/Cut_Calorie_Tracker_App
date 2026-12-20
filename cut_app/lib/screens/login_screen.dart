import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/account_provider.dart';
import '../providers/calorie_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/auth_form.dart';
import '../widgets/guest_data_dialog.dart';
import '../widgets/reset_password_dialog.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
    final messenger = ScaffoldMessenger.of(context);
    final sentTo = await showDialog<String>(
      context: context,
      builder: (_) => ResetPasswordDialog(initialEmail: _email.text.trim()),
    );
    if (sentTo == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: Text('If $sentTo has an account, a reset link is on its way. '
            'Check your spam folder too.'),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return AuthForm(
      title: 'Welcome back',
      subtitle: 'Sign in to get your food log and profile on this device.',
      fields: (submit) => [
        EmailField(controller: _email),
        PasswordField(
          controller: _password,
          validator: (value) =>
              (value ?? '').isEmpty ? 'Enter your password' : null,
          onSubmit: submit,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _resetPassword,
            style: TextButton.styleFrom(foregroundColor: AppColors.muted),
            child: const Text('Forgot password?'),
          ),
        ),
      ],
      submitLabel: 'SIGN IN',
      onSubmit: () => ref.read(accountProvider.notifier).signInWithEmail(
            _email.text.trim(),
            _password.text,
            register: false,
            onGuestDataConflict: () => askGuestDataChoice(context),
          ),
      switchQuestion: 'New to Cut?',
      switchLabel: 'Create an account',
      // New users answer the setup questions first.
      switchTo: ref.read(storageServiceProvider).hasProfile
          ? AuthPage.register
          : AuthPage.setup,
    );
  }
}
