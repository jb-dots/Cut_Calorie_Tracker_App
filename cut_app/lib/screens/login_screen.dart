import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/account_provider.dart';
import '../widgets/auth_form.dart';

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
      ],
      submitLabel: 'SIGN IN',
      onSubmit: () => ref.read(accountProvider.notifier).signInWithEmail(
            _email.text.trim(),
            _password.text,
            register: false,
          ),
      switchQuestion: 'New to Cut?',
      switchLabel: 'Create an account',
      switchTo: AuthPage.register,
    );
  }
}
