import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../providers/calorie_provider.dart';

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

  Future<void> _finishAuth(String? uid) async {
    final sync = ref.read(cloudSyncServiceProvider);
    if (sync != null) {
      final pulled = await sync.pullUserDataToLocal(userId: uid);
      if (!pulled) {
        final profile = ref.read(userProfileProvider);
        final log = ref.read(foodLogProvider);
        await sync.syncUserData(
          profile: profile,
          log: log,
          userId: uid,
        );
      }
    }

    ref.invalidate(userProfileProvider);
    ref.invalidate(foodLogProvider);
    ref.read(syncStatusProvider.notifier).state = SyncStatus.synced;
    await ref.read(authBypassProvider.notifier).setBypassed(false);
  }

  Future<void> _continueAsGuest() async {
    await ref.read(authBypassProvider.notifier).setBypassed(true);
  }

  Future<void> _signInWithEmail() async {
    final auth = ref.read(firebaseAuthProvider);
    if (auth == null || _busy) return;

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

    setState(() => _busy = true);
    try {
      UserCredential cred;
      if (_isRegister) {
        cred = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        cred = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
      await _finishAuth(cred.user?.uid);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Authentication failed.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    final auth = ref.read(firebaseAuthProvider);
    if (auth == null || _busy) return;

    setState(() => _busy = true);
    try {
      final googleSignIn = GoogleSignIn();
      final account = await googleSignIn.signIn();
      if (account == null) return;

      final authData = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: authData.accessToken,
        idToken: authData.idToken,
      );

      final cred = await auth.signInWithCredential(credential);
      await _finishAuth(cred.user?.uid);
    } on PlatformException catch (e) {
      if (!mounted) return;

      final raw = '${e.code} ${e.message ?? ''}'.toLowerCase();
      final misconfigured = raw.contains('developer_error') ||
          raw.contains('apiexception: 10') ||
          raw.contains('sign_in_failed');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            misconfigured
                ? 'Google sign-in is not configured. Add SHA-1/SHA-256 in Firebase and download a fresh google-services.json.'
                : (e.message ?? 'Google sign-in failed. Try again.'),
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Google sign-in failed.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Google sign-in failed. Try email login.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC8F135);
    const text = Color(0xFFF0F0F0);
    const muted = Color(0xFF777777);
    const card = Color(0xFF171717);
    const border = Color(0xFF2A2A2A);

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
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
                      decoration: _input('Email'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      style: const TextStyle(color: text),
                      decoration: _input('Password'),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _busy ? null : _signInWithEmail,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: const Color(0xFF0E0E0E),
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
                        onPressed: _busy ? null : _continueAsGuest,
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

  InputDecoration _input(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF777777)),
      filled: true,
      fillColor: const Color(0xFF1E1E1E),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFC8F135)),
      ),
    );
  }
}
