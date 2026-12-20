import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../providers/account_provider.dart';
import '../theme/app_colors.dart';
import 'auth_form.dart' show authErrorMessage;
import 'guest_data_dialog.dart';

/// What the user chose in the sign-in prompt.
enum SignInChoice {
  /// Backed out.
  notNow,

  /// Wants the sign-in page, which the caller should bring up.
  signInPage,

  /// Already signed in with Google from the prompt.
  signedIn,
}

/// Asks a guest to sign in before using [feature].
Future<SignInChoice> showSignInPrompt(
  BuildContext context, {
  required String feature,
}) async {
  final choice = await showDialog<SignInChoice>(
    context: context,
    builder: (_) => _SignInPrompt(feature: feature),
  );
  return choice ?? SignInChoice.notNow;
}

class _SignInPrompt extends ConsumerStatefulWidget {
  final String feature;

  const _SignInPrompt({required this.feature});

  @override
  ConsumerState<_SignInPrompt> createState() => _SignInPromptState();
}

class _SignInPromptState extends ConsumerState<_SignInPrompt> {
  static final _shape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

  bool _busy = false;
  String? _error;

  Future<void> _google() async {
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(accountProvider.notifier).signInWithGoogle(
            onGuestDataConflict: () => askGuestDataChoice(context),
          );
      // Closing the Google account picker does nothing, so check.
      if (ref.read(accountProvider) != null) {
        navigator.pop(SignInChoice.signedIn);
        return;
      }
    } catch (e) {
      _error = authErrorMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      icon: const Icon(Icons.lock_outline, color: AppColors.accent, size: 32),
      title: const Text('Sign in first', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Guests can track food and water. Sign in or create a free '
            'account to use ${widget.feature}. Everything you have logged so '
            'far comes with you.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, height: 1.4),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.danger, fontSize: 13),
            ),
          ],
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _busy
                ? null
                : () => Navigator.of(context).pop(SignInChoice.signInPage),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.background,
              minimumSize: const Size.fromHeight(46),
              shape: _shape,
            ),
            child: const Text('SIGN IN'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _google,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.border),
              foregroundColor: AppColors.text,
              minimumSize: const Size.fromHeight(46),
              shape: _shape,
            ),
            icon: const FaIcon(FontAwesomeIcons.google, size: 16),
            label: const Text('Continue with Google'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _busy
                ? null
                : () => Navigator.of(context).pop(SignInChoice.notNow),
            style: TextButton.styleFrom(foregroundColor: AppColors.muted),
            child: const Text('Not now'),
          ),
        ],
      ),
    );
  }
}
