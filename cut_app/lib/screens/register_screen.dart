import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/account_provider.dart';
import '../widgets/auth_form.dart';

/// Comes after the setup questions, to save the answers to an account.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthForm(
      title: 'Create your account',
      subtitle: 'Last step! Save your plan and food log, and use them on any device.',
      fields: (submit) => [
        EmailField(controller: _email),
        PasswordField(
          controller: _password,
          hint: 'At least 6 characters',
          isNew: true,
          // Firebase's own minimum.
          validator: (value) =>
              (value ?? '').length < 6 ? 'Use at least 6 characters' : null,
        ),
        PasswordField(
          label: 'Confirm password',
          controller: _confirm,
          isNew: true,
          validator: (value) =>
              value == _password.text ? null : 'The passwords do not match',
          onSubmit: submit,
        ),
      ],
      submitLabel: 'CREATE ACCOUNT',
      onSubmit: () => ref.read(accountProvider.notifier).signInWithEmail(
            _email.text.trim(),
            _password.text,
            register: true,
          ),
      switchQuestion: 'Already have an account?',
      switchLabel: 'Sign in',
      switchTo: AuthPage.signIn,
    );
  }
}
