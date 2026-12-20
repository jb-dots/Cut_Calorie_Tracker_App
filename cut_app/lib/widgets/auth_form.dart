import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../providers/account_provider.dart';
import '../theme/app_colors.dart';
import 'cut_logo.dart';
import 'guest_data_dialog.dart';
import 'labeled_field.dart';

/// The layout shared by the sign-in and registration pages. Also runs the
/// sign-in and shows what went wrong.
class AuthForm extends ConsumerStatefulWidget {
  final String title;
  final String subtitle;

  /// Builds the fields; the last one calls `submit` from the keyboard.
  final List<Widget> Function(VoidCallback submit) fields;
  final String submitLabel;

  /// Called once every field is valid.
  final Future<void> Function() onSubmit;

  /// The line that leads to the other page.
  final String switchQuestion;
  final String switchLabel;
  final AuthPage switchTo;

  const AuthForm({
    super.key,
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
    required this.switchQuestion,
    required this.switchLabel,
    required this.switchTo,
  });

  @override
  ConsumerState<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends ConsumerState<AuthForm> {
  static final _buttonShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

  final _formKey = GlobalKey<FormState>();
  bool _busy = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await _run(widget.onSubmit);
  }

  Future<void> _run(Future<void> Function() signIn) async {
    if (_busy) return;
    // Signing in replaces this page, so get the messenger up front.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await signIn();
    } catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.read(accountProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: CutLogo(size: 88)),
                      const SizedBox(height: 16),
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'BebasNeue',
                          color: AppColors.accent,
                          fontSize: 44,
                          letterSpacing: 1.6,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.subtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),
                      for (final field in widget.fields(_submit)) ...[
                        AbsorbPointer(absorbing: _busy, child: field),
                        const SizedBox(height: 14),
                      ],
                      const SizedBox(height: 6),
                      _submitButton(),
                      const SizedBox(height: 16),
                      const _OrDivider(),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _run(() => account.signInWithGoogle(
                                  onGuestDataConflict: () =>
                                      askGuestDataChoice(context),
                                )),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.border),
                          foregroundColor: AppColors.text,
                          minimumSize: const Size.fromHeight(50),
                          shape: _buttonShape,
                        ),
                        icon: const FaIcon(FontAwesomeIcons.google, size: 16),
                        label: const Text('Continue with Google'),
                      ),
                      const SizedBox(height: 16),
                      _switchLine(),
                      TextButton(
                        onPressed: _busy ? null : account.continueAsGuest,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.muted,
                        ),
                        child: const Text('Continue as guest'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _submitButton() {
    return ElevatedButton(
      onPressed: _busy ? null : _submit,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.background,
        disabledBackgroundColor: AppColors.border,
        minimumSize: const Size.fromHeight(50),
        shape: _buttonShape,
      ),
      child: _busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.accent,
              ),
            )
          : Text(
              widget.submitLabel,
              style: const TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 18,
                letterSpacing: 1.4,
              ),
            ),
    );
  }

  Widget _switchLine() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          widget.switchQuestion,
          style: const TextStyle(color: AppColors.muted, fontSize: 14),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () =>
                  ref.read(authPageProvider.notifier).state = widget.switchTo,
          child: Text(widget.switchLabel),
        ),
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: AppColors.border)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'or',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ),
        Expanded(child: Divider(color: AppColors.border)),
      ],
    );
  }
}

class EmailField extends StatelessWidget {
  final TextEditingController controller;

  /// Set when this is the last field of the form.
  final VoidCallback? onSubmit;

  const EmailField({super.key, required this.controller, this.onSubmit});

  @override
  Widget build(BuildContext context) {
    final onSubmit = this.onSubmit;
    return FieldLabel(
      label: 'Email',
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        textInputAction:
            onSubmit == null ? TextInputAction.next : TextInputAction.done,
        onFieldSubmitted: onSubmit == null ? null : (_) => onSubmit(),
        autofillHints: const [AutofillHints.email],
        autocorrect: false,
        style: const TextStyle(color: AppColors.text),
        decoration: appInputDecoration('you@example.com'),
        validator: (value) =>
            RegExp(r'^\S+@\S+\.\S+$').hasMatch((value ?? '').trim())
                ? null
                : 'Enter a valid email',
      ),
    );
  }
}

class PasswordField extends StatefulWidget {
  final String label;
  final String? hint;
  final TextEditingController controller;
  final bool isNew;
  final FormFieldValidator<String> validator;

  /// Set on the last field of the form.
  final VoidCallback? onSubmit;

  const PasswordField({
    super.key,
    this.label = 'Password',
    this.hint,
    required this.controller,
    this.isNew = false,
    required this.validator,
    this.onSubmit,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final onSubmit = widget.onSubmit;
    return FieldLabel(
      label: widget.label,
      child: TextFormField(
        controller: widget.controller,
        obscureText: !_visible,
        textInputAction:
            onSubmit == null ? TextInputAction.next : TextInputAction.done,
        onFieldSubmitted: onSubmit == null ? null : (_) => onSubmit(),
        autofillHints: [
          widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
        ],
        style: const TextStyle(color: AppColors.text),
        decoration: appInputDecoration(widget.hint).copyWith(
          suffixIcon: IconButton(
            tooltip: _visible ? 'Hide password' : 'Show password',
            onPressed: () => setState(() => _visible = !_visible),
            icon: Icon(
              _visible ? Icons.visibility_off : Icons.visibility,
              color: AppColors.muted,
              size: 20,
            ),
          ),
        ),
        validator: widget.validator,
      ),
    );
  }
}

String authErrorMessage(
  Object error, {
  String fallback = 'Sign-in failed. Try again.',
}) {
  switch (error) {
    case TimeoutException():
      return 'This is taking too long. Check your internet and try again.';
    case AccountLoadException():
      return 'Could not load your account data. Check your internet and try again.';
    case FirebaseAuthException(:final code, :final message):
      return switch (code) {
        'email-already-in-use' =>
          'That email already has an account. Sign in instead.',
        'invalid-email' => 'That email address is not valid.',
        'weak-password' => 'That password is too weak. Try a longer one.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' =>
          'Wrong email or password.',
        'network-request-failed' =>
          'No connection. Check your internet and try again.',
        'too-many-requests' => 'Too many tries. Wait a bit, then try again.',
        _ => message ?? fallback,
      };
    case PlatformException(:final code, :final message):
      final raw = '$code ${message ?? ''}'.toLowerCase();
      final misconfigured = raw.contains('developer_error') ||
          raw.contains('apiexception: 10') ||
          raw.contains('sign_in_failed');
      return misconfigured
          ? 'Google sign-in is not configured. Add SHA-1/SHA-256 in Firebase and download a fresh google-services.json.'
          : (message ?? 'Google sign-in failed. Try again.');
    default:
      return fallback;
  }
}
