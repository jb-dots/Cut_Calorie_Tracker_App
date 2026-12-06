import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../providers/calorie_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _otherController = TextEditingController();

  final Set<String> _selectedAllergies = <String>{};

  bool _loading = false;
  bool _authLoading = false;
  bool _noAllergies = false;
  late DateTime _birthDate;
  late Gender _gender;
  late GoalMode _goalMode;

  static const List<String> _commonAllergies = [
    'Peanuts',
    'Tree nuts',
    'Milk',
    'Eggs',
    'Fish',
    'Shellfish',
    'Soy',
    'Wheat',
    'Sesame',
  ];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider);
    _weightController.text = profile.weightKg.toStringAsFixed(1);
    _heightController.text = profile.heightCm.toStringAsFixed(0);
    _birthDate = profile.birthDate;
    _gender = profile.gender;
    _goalMode = profile.goalMode;

    _selectedAllergies.addAll(profile.allergies);
    _noAllergies = profile.allergies.isEmpty;
  }

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    _otherController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _birthDate = picked;
      });
    }
  }

  void _addOtherAllergy() {
    final value = _otherController.text.trim();
    if (value.isEmpty) return;

    setState(() {
      _selectedAllergies.add(_toTitleCase(value));
      _otherController.clear();
      _noAllergies = false;
    });
  }

  String _toTitleCase(String input) {
    final words = input
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .toList();
    return words.join(' ');
  }

  Future<void> _save() async {
    final weight = double.tryParse(_weightController.text) ?? 0;
    final height = double.tryParse(_heightController.text) ?? 0;

    if (weight < 25 || weight > 300 || height < 100 || height > 240) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter valid values (weight 25-300 kg, height 100-240 cm).'),
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final profile = ref.read(userProfileProvider);
      final allergies = _noAllergies
          ? <String>[]
          : _selectedAllergies.toList()
            ..sort();

      final updated = profile.copyWith(
        weightKg: weight,
        heightCm: height,
        birthDate: _birthDate,
        gender: _gender,
        goalMode: _goalMode,
        allergies: allergies,
      );

      await ref.read(userProfileProvider.notifier).updateProfile(updated);

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _signOut() async {
    final auth = ref.read(firebaseAuthProvider);
    if (auth == null) return;

    setState(() => _authLoading = true);
    try {
      await auth.signOut();
      await ref.read(authBypassProvider.notifier).setBypassed(false);
      ref.read(syncStatusProvider.notifier).state = SyncStatus.idle;
    } finally {
      if (mounted) setState(() => _authLoading = false);
    }
  }

  Future<void> _showAuthDialog() async {
    final auth = ref.read(firebaseAuthProvider);
    final sync = ref.read(cloudSyncServiceProvider);
    if (auth == null || sync == null) return;

    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    var isRegister = false;
    var busy = false;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final dialogContext = context;
            final messenger = ScaffoldMessenger.of(this.context);

            Future<void> finishAuth(String? uid) async {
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

              ref.invalidate(userProfileProvider);
              ref.invalidate(foodLogProvider);
              ref.read(syncStatusProvider.notifier).state = SyncStatus.synced;
              await ref.read(authBypassProvider.notifier).setBypassed(false);
            }

            InputDecoration authInput(String hint) {
              return InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(color: Color(0xFF777777)),
                filled: true,
                fillColor: const Color(0xFF151515),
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

            return Dialog(
              backgroundColor: const Color(0xFF151515),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(
                          colors: [Color(0xFFC8F135), Color(0xFF98B822)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRegister ? 'Create your cloud account' : 'Sync your progress',
                            style: const TextStyle(
                              color: Color(0xFF0E0E0E),
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Keep your calories and profile backed up across devices.',
                            style: TextStyle(
                              color: Color(0xFF1C1C1C),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => setModalState(() => isRegister = false),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: isRegister
                                    ? const Color(0xFF2A2A2A)
                                    : const Color(0xFFC8F135),
                              ),
                              foregroundColor: isRegister
                                  ? const Color(0xFF777777)
                                  : const Color(0xFFC8F135),
                            ),
                            child: const Text('Sign in'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => setModalState(() => isRegister = true),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: isRegister
                                    ? const Color(0xFFC8F135)
                                    : const Color(0xFF2A2A2A),
                              ),
                              foregroundColor: isRegister
                                  ? const Color(0xFFC8F135)
                                  : const Color(0xFF777777),
                            ),
                            child: const Text('Create'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(color: Color(0xFFF0F0F0)),
                      decoration: authInput('Email'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      style: const TextStyle(color: Color(0xFFF0F0F0)),
                      decoration: authInput('Password (min 6 chars)'),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final email = emailController.text.trim();
                                final password = passwordController.text;

                                if (email.isEmpty || password.length < 6) {
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Enter a valid email and password (6+ chars).',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                setModalState(() => busy = true);
                                try {
                                  UserCredential cred;
                                  if (isRegister) {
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

                                  await finishAuth(cred.user?.uid);
                                  if (dialogContext.mounted) {
                                    Navigator.of(dialogContext).pop();
                                  }
                                } on FirebaseAuthException catch (e) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(e.message ?? 'Authentication failed.'),
                                    ),
                                  );
                                } finally {
                                  if (dialogContext.mounted) {
                                    setModalState(() => busy = false);
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFC8F135),
                          foregroundColor: const Color(0xFF0E0E0E),
                          minimumSize: const Size.fromHeight(44),
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(isRegister ? 'Create account' : 'Continue'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      children: [
                        Expanded(child: Divider(color: Color(0xFF2A2A2A))),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            'or',
                            style: TextStyle(color: Color(0xFF777777), fontSize: 12),
                          ),
                        ),
                        Expanded(child: Divider(color: Color(0xFF2A2A2A))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                setModalState(() => busy = true);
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
                                  await finishAuth(cred.user?.uid);
                                  if (dialogContext.mounted) {
                                    Navigator.of(dialogContext).pop();
                                  }
                                } on UnsupportedError {
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Google sign-in is not available on this platform yet.',
                                      ),
                                    ),
                                  );
                                } on PlatformException catch (e) {
                                  final raw =
                                      '${e.code} ${e.message ?? ''}'.toLowerCase();
                                  final misconfigured =
                                      raw.contains('developer_error') ||
                                          raw.contains('apiexception: 10') ||
                                          raw.contains('sign_in_failed');

                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        misconfigured
                                            ? 'Google sign-in is not configured yet. Add SHA-1/SHA-256 in Firebase Android app and download a fresh google-services.json.'
                                            : (e.message ?? 'Google sign-in failed. Try again.'),
                                      ),
                                    ),
                                  );
                                } on FirebaseAuthException catch (e) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        e.message ?? 'Google sign-in failed. Try again.',
                                      ),
                                    ),
                                  );
                                } catch (_) {
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Google sign-in failed on this device. Try email sign-in.',
                                      ),
                                    ),
                                  );
                                } finally {
                                  if (dialogContext.mounted) {
                                    setModalState(() => busy = false);
                                  }
                                }
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFF0F0F0),
                          side: const BorderSide(color: Color(0xFF2A2A2A)),
                          minimumSize: const Size.fromHeight(44),
                        ),
                        icon: const FaIcon(
                          FontAwesomeIcons.google,
                          size: 16,
                          color: Color(0xFFF0F0F0),
                        ),
                        label: const Text('Continue with Google'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: busy ? null : () => Navigator.of(dialogContext).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    emailController.dispose();
    passwordController.dispose();
  }

  Future<void> _showGuestLockedDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text(
            'Profile locked in guest mode',
            style: TextStyle(color: Color(0xFFF0F0F0)),
          ),
          content: const Text(
            'Sign up or sign in first to fill your profile data and keep it synced across devices.',
            style: TextStyle(color: Color(0xFFBBBBBB)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Maybe later'),
            ),
            ElevatedButton(
              onPressed: () async {
                final parentNavigator = Navigator.of(context);
                await ref.read(authBypassProvider.notifier).setBypassed(false);
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                if (mounted) {
                  parentNavigator.pop();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFC8F135),
                foregroundColor: const Color(0xFF0E0E0E),
              ),
              child: const Text('Sign up now'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC8F135);
    const muted = Color(0xFF777777);
    const text = Color(0xFFF0F0F0);
    const border = Color(0xFF2A2A2A);
    final authUser = ref.watch(authStateChangesProvider).valueOrNull;
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final authBypass = ref.watch(authBypassProvider);
    final isGuest = authBypass && authUser == null;

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E0E),
        foregroundColor: text,
        title: const Text(
          'PROFILE',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            color: accent,
            fontSize: 24,
            letterSpacing: 1.5,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cloud account',
                          style: TextStyle(
                            color: text,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          !firebaseReady
                              ? 'Firebase not ready'
                              : (authUser?.email ?? 'Not signed in'),
                          style: const TextStyle(color: muted, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_authLoading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (authUser == null)
                    ElevatedButton(
                      onPressed: firebaseReady ? _showAuthDialog : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: const Color(0xFF0E0E0E),
                      ),
                      child: const Text('SIGN IN'),
                    )
                  else
                    OutlinedButton(
                      onPressed: _signOut,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: muted,
                        side: const BorderSide(color: border),
                      ),
                      child: const Text('SIGN OUT'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (isGuest) ...[
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Profile placeholder',
                      style: TextStyle(
                        color: text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'You are in guest mode. Sign up first to fill in your profile data.',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    const _GuestPlaceholderRow(label: 'Weight', value: '-- kg'),
                    const SizedBox(height: 8),
                    const _GuestPlaceholderRow(label: 'Height', value: '-- cm'),
                    const SizedBox(height: 8),
                    const _GuestPlaceholderRow(label: 'Gender', value: '--'),
                    const SizedBox(height: 8),
                    const _GuestPlaceholderRow(label: 'Goal mode', value: '--'),
                    const SizedBox(height: 8),
                    const _GuestPlaceholderRow(label: 'Allergies', value: '--'),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _showGuestLockedDialog,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: const Color(0xFF0E0E0E),
                        ),
                        child: const Text('SIGN UP TO UNLOCK PROFILE'),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              _SectionCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _Field(
                            label: 'Weight (kg)',
                            controller: _weightController,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _Field(
                            label: 'Height (cm)',
                            controller: _heightController,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _DropdownField<Gender>(
                      label: 'Gender',
                      value: _gender,
                      items: Gender.values
                          .map((g) => DropdownMenuItem(value: g, child: Text(g.label)))
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _gender = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    _DropdownField<GoalMode>(
                      label: 'Goal mode',
                      value: _goalMode,
                      items: GoalMode.values
                          .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _goalMode = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickBirthday,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E1E),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month, color: accent, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Birthday: ${DateFormat('MMM d, y').format(_birthDate)}',
                              style: const TextStyle(color: text),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Allergies',
                      style: TextStyle(color: text, fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Manage allergies so you can remember and review them later.',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _noAllergies,
                      activeThumbColor: accent,
                      activeTrackColor: accent.withValues(alpha: 0.35),
                      title: const Text(
                        'I do not have allergies',
                        style: TextStyle(color: text, fontSize: 13),
                      ),
                      onChanged: (value) {
                        setState(() {
                          _noAllergies = value;
                          if (value) _selectedAllergies.clear();
                        });
                      },
                    ),
                    if (!_noAllergies) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _commonAllergies
                            .map(
                              (allergy) => FilterChip(
                                label: Text(allergy),
                                selected: _selectedAllergies.contains(allergy),
                                selectedColor: accent.withValues(alpha: 0.24),
                                checkmarkColor: accent,
                                labelStyle: TextStyle(
                                  color: _selectedAllergies.contains(allergy) ? text : muted,
                                ),
                                side: const BorderSide(color: border),
                                backgroundColor: const Color(0xFF1E1E1E),
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _selectedAllergies.add(allergy);
                                    } else {
                                      _selectedAllergies.remove(allergy);
                                    }
                                  });
                                },
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _Field(
                              label: 'Other allergy',
                              controller: _otherController,
                              isNumber: false,
                              hint: 'e.g. Shrimp paste',
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _addOtherAllergy,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: const Color(0xFF0E0E0E),
                              minimumSize: const Size(70, 46),
                            ),
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                      if (_selectedAllergies.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _selectedAllergies
                              .map(
                                (item) => InputChip(
                                  label: Text(item),
                                  onDeleted:
                                      () => setState(() => _selectedAllergies.remove(item)),
                                  backgroundColor: const Color(0xFF1E1E1E),
                                  side: const BorderSide(color: border),
                                  labelStyle: const TextStyle(color: text),
                                  deleteIconColor: muted,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: const Color(0xFF0E0E0E),
                    disabledBackgroundColor: const Color(0xFF2A2A2A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF0E0E0E),
                          ),
                        )
                      : const Text(
                          'SAVE PROFILE',
                          style: TextStyle(
                            fontFamily: 'BebasNeue',
                            fontSize: 18,
                            letterSpacing: 1.4,
                          ),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GuestPlaceholderRow extends StatelessWidget {
  final String label;
  final String value;

  const _GuestPlaceholderRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFF777777), fontSize: 12),
          ),
        ),
        Text(
          value,
          style: const TextStyle(color: Color(0xFFF0F0F0), fontSize: 13),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;

  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF171717),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2A2A2A)),
      ),
      child: child,
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool isNumber;

  const _Field({
    required this.label,
    required this.controller,
    this.hint,
    this.isNumber = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF777777), fontSize: 11),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: isNumber
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          style: const TextStyle(color: Color(0xFFF0F0F0), fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFF555555)),
            filled: true,
            fillColor: const Color(0xFF1E1E1E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFC8F135)),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
      ],
    );
  }
}

class _DropdownField<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _DropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF777777), fontSize: 11),
        ),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF2A2A2A)),
          ),
          child: DropdownButton<T>(
            value: value,
            items: items,
            isExpanded: true,
            dropdownColor: const Color(0xFF1E1E1E),
            underline: const SizedBox.shrink(),
            style: const TextStyle(color: Color(0xFFF0F0F0), fontSize: 14),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
