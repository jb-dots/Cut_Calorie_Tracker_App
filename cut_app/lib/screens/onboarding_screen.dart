import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import '../providers/account_provider.dart';
import '../providers/calorie_provider.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/allergy_picker.dart';
import '../widgets/birthday_field.dart';
import '../widgets/labeled_field.dart';

enum _Step { goal, gender, birthday, body, allergies, result }

/// First-run setup, one question at a time. Ends with the daily target, then
/// leads to registration unless the user has an account or is a guest.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _weight = TextEditingController();
  final _height = TextEditingController();

  _Step _step = _Step.goal;
  GoalMode? _goal;
  Gender? _gender;
  DateTime? _birthDate;
  Set<String> _allergies = {};
  String? _bodyError;
  bool _saving = false;

  @override
  void dispose() {
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  /// Only complete from the allergies step on.
  UserProfile get _profile => UserProfile(
        weightKg: parseAmount(_weight.text)!,
        heightCm: parseAmount(_height.text)!,
        birthDate: _birthDate!,
        gender: _gender!,
        goalMode: _goal!,
        allergies: _allergies.toList()..sort(),
      );

  bool get _isAnswered => switch (_step) {
        _Step.goal => _goal != null,
        _Step.gender => _gender != null,
        _Step.birthday => _birthDate != null,
        _Step.body =>
          _weight.text.trim().isNotEmpty && _height.text.trim().isNotEmpty,
        _Step.allergies || _Step.result => true,
      };

  void _move(int steps) {
    FocusScope.of(context).unfocus();
    setState(() => _step = _Step.values[_step.index + steps]);
  }

  Future<void> _next() async {
    if (_step == _Step.body) {
      final error = UserProfile.bodyError(
        weightKg: parseAmount(_weight.text),
        heightCm: parseAmount(_height.text),
      );
      setState(() => _bodyError = error);
      if (error != null) return;
    }
    if (_step != _Step.result) return _move(1);

    setState(() => _saving = true);
    final onboarding = ref.read(onboardingCompleteProvider.notifier);
    final authPage = ref.read(authPageProvider.notifier);
    await ref.read(userProfileProvider.notifier).updateProfile(_profile);
    await onboarding.setCompleted(true);
    authPage.state = AuthPage.register;
  }

  @override
  Widget build(BuildContext context) {
    final isFirst = _step == _Step.goal;
    final canSignIn =
        ref.watch(firebaseReadyProvider) && ref.watch(accountProvider) == null;
    final registersNext = canSignIn && !ref.watch(authBypassProvider);

    return PopScope(
      // The phone's back button goes to the previous question.
      canPop: isFirst,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _move(-1);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  _Progress(
                    step: _step,
                    onBack: isFirst || _saving ? null : () => _move(-1),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      // Keeps the titles at the same height on every step.
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        fit: StackFit.expand,
                        children: [...previous, if (current != null) current],
                      ),
                      child: SingleChildScrollView(
                        key: ValueKey(_step),
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                        child: SizedBox(
                          width: double.infinity,
                          child: _buildStep(),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Column(
                      children: [
                        _buildNextButton(registersNext),
                        if (isFirst && canSignIn) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            // The profile then comes from the account.
                            onPressed:
                                ref.read(accountProvider.notifier).showSignIn,
                            child: const Text('I already have an account'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNextButton(bool registersNext) {
    return ElevatedButton(
      onPressed: _isAnswered && !_saving ? _next : null,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.background,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.faint,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        switch (_step) {
          _Step.allergies when _allergies.isEmpty => 'NO ALLERGIES',
          _Step.result when registersNext => 'SAVE MY PLAN',
          _Step.result => 'START TRACKING',
          _ => 'NEXT',
        },
        style: const TextStyle(
          fontFamily: 'BebasNeue',
          fontSize: 18,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _buildStep() {
    return switch (_step) {
      _Step.goal => _Question(
          title: 'What is your goal?',
          subtitle: 'Welcome to Cut! A few quick questions will set your daily '
              'calories.',
          children: [
            for (final goal in GoalMode.values)
              _Choice(
                icon: switch (goal) {
                  GoalMode.cut => Icons.trending_down,
                  GoalMode.maintain => Icons.trending_flat,
                  GoalMode.bulk => Icons.trending_up,
                },
                label: goal.label,
                details: switch (goal) {
                  GoalMode.cut => 'Lose weight by eating a little less',
                  GoalMode.maintain => 'Stay around your current weight',
                  GoalMode.bulk => 'Gain weight by eating a little more',
                },
                selected: _goal == goal,
                onTap: () => setState(() => _goal = goal),
              ),
          ],
        ),
      _Step.gender => _Question(
          title: 'What is your gender?',
          subtitle: 'The calorie formula uses it to estimate what you burn.',
          children: [
            for (final gender in Gender.values)
              _Choice(
                icon: switch (gender) {
                  Gender.male => Icons.male,
                  Gender.female => Icons.female,
                },
                label: gender.label,
                selected: _gender == gender,
                onTap: () => setState(() => _gender = gender),
              ),
          ],
        ),
      _Step.birthday => _Question(
          title: 'When were you born?',
          subtitle: 'The calories you need change with age.',
          children: [
            BirthdayField(
              value: _birthDate,
              onChanged: (value) => setState(() => _birthDate = value),
            ),
          ],
        ),
      _Step.body => _Question(
          title: 'How tall and heavy are you?',
          subtitle: 'An estimate is fine. You can update it any time.',
          children: [
            LabeledTextField(
              label: 'Height (cm)',
              controller: _height,
              hint: 'e.g. 170',
              isNumber: true,
              onChanged: (_) => setState(() => _bodyError = null),
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Weight (kg)',
              controller: _weight,
              hint: 'e.g. 70',
              isNumber: true,
              onChanged: (_) => setState(() => _bodyError = null),
            ),
            if (_bodyError case final error?) ...[
              const SizedBox(height: 12),
              Text(
                error,
                style: const TextStyle(color: AppColors.danger, fontSize: 13),
              ),
            ],
          ],
        ),
      _Step.allergies => _Question(
          title: 'Any food allergies?',
          subtitle: 'Saved to your profile for your own reference.',
          children: [
            AllergyPicker(
              selected: _allergies,
              onChanged: (value) => setState(() => _allergies = value),
            ),
          ],
        ),
      _Step.result => _buildResult(),
    };
  }

  Widget _buildResult() {
    return _Question(
      title: 'Your daily target',
      subtitle: switch (_goal!) {
        GoalMode.cut => 'A steady pace for losing weight.',
        GoalMode.maintain => 'About what you burn in a day.',
        GoalMode.bulk => 'A bit more than you burn in a day.',
      },
      children: [
        const SizedBox(height: 12),
        Center(
          child: Text(
            formatWhole(dailyTargetFor(_profile)),
            style: const TextStyle(
              fontFamily: 'BebasNeue',
              color: AppColors.accent,
              fontSize: 96,
              height: 1,
            ),
          ),
        ),
        const Center(
          child: Text(
            'KCAL PER DAY',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              letterSpacing: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'This is an estimate. You can change your details any time in the '
          'Profile tab, and the target updates with them.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 14, height: 1.4),
        ),
      ],
    );
  }
}

/// Back button and a bar showing how far along the setup is.
class _Progress extends StatelessWidget {
  final _Step step;
  final VoidCallback? onBack;

  const _Progress({required this.step, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back),
            color: AppColors.text,
            disabledColor: Colors.transparent,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (step.index + 1) / _Step.values.length),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: AppColors.accent,
                backgroundColor: AppColors.border,
                semanticsLabel: 'Setup progress',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _Question({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'BebasNeue',
            color: AppColors.text,
            fontSize: 38,
            letterSpacing: 1.2,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 24),
        ...children,
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? details;
  final bool selected;
  final VoidCallback onTap;

  const _Choice({
    required this.icon,
    required this.label,
    this.details,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final details = this.details;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.12)
              : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? AppColors.accent : AppColors.border,
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 28,
                    color: selected ? AppColors.accent : AppColors.muted,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (details != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            details,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
