import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../providers/account_provider.dart';
import '../widgets/labeled_field.dart';
import '../theme/app_colors.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegister = false;
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signInWithEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid email and password (min 6 characters).'),
        ),
      );
      return;
    }

    await _run(() => ref
        .read(accountProvider.notifier)
        .signInWithEmail(email, password, register: _isRegister));
  }

  Future<void> _signInWithGoogle() =>
      _run(ref.read(accountProvider.notifier).signInWithGoogle);

  Future<void> _run(Future<void> Function() signIn) async {
    if (_busy) return;
    // Signing in replaces this screen, so get the messenger up front.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await signIn();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_errorMessage(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _errorMessage(Object error) {
    switch (error) {
      case AccountLoadException():
        return 'Could not load your account data. Check your internet and try again.';
      case FirebaseAuthException(:final message):
        return message ?? 'Sign-in failed. Try again.';
      case PlatformException(:final code, :final message):
        final raw = '$code ${message ?? ''}'.toLowerCase();
        final misconfigured = raw.contains('developer_error') ||
            raw.contains('apiexception: 10') ||
            raw.contains('sign_in_failed');
        return misconfigured
            ? 'Google sign-in is not configured. Add SHA-1/SHA-256 in Firebase and download a fresh google-services.json.'
            : (message ?? 'Google sign-in failed. Try again.');
      default:
        return 'Sign-in failed on this device. Try email sign-in.';
    }
  }

  @override
  Widget build(BuildContext context) {
    const accent = AppColors.accent;
    const text = AppColors.text;
    const muted = AppColors.muted;
    const card = AppColors.surface;
    const border = AppColors.border;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 34, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.center,
                child: SizedBox(
                  width: 126,
                  height: 126,
                  child: Image.asset(
                    'assets/logo/Gemini_Generated_Image_nd1wcund1wcund1w.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Welcome Back',
                style: TextStyle(
                  fontFamily: 'BebasNeue',
                  color: accent,
                  fontSize: 44,
                  letterSpacing: 1.6,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sign in to sync your calories, logs, and profile across devices.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy ? null : () => setState(() => _isRegister = false),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: _isRegister ? border : accent,
                              ),
                              foregroundColor: _isRegister ? muted : accent,
                            ),
                            child: const Text('Sign in'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy ? null : () => setState(() => _isRegister = true),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: _isRegister ? accent : border,
                              ),
                              foregroundColor: _isRegister ? accent : muted,
                            ),
                            child: const Text('Create account'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(color: text),
                      decoration: appInputDecoration('Email'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      style: const TextStyle(color: text),
                      decoration: appInputDecoration('Password'),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _busy ? null : _signInWithEmail,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: AppColors.background,
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_isRegister ? 'Create account' : 'Continue'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Expanded(child: Divider(color: border)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('or', style: TextStyle(color: muted, fontSize: 12)),
                        ),
                        Expanded(child: Divider(color: border)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _signInWithGoogle,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: border),
                          foregroundColor: text,
                          minimumSize: const Size.fromHeight(46),
                        ),
                        icon: const FaIcon(FontAwesomeIcons.google, size: 16),
                        label: const Text('Continue with Google'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : ref.read(accountProvider.notifier).continueAsGuest,
                        child: const Text('Continue as guest'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
