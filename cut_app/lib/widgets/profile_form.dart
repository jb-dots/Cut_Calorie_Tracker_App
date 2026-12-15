import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import 'allergy_picker.dart';
import 'birthday_field.dart';
import 'labeled_field.dart';
import 'section_card.dart';

/// Body details, goal and allergies, for editing on the Profile tab.
class ProfileForm extends StatefulWidget {
  final UserProfile initial;
  final String saveLabel;
  final Future<void> Function(UserProfile profile) onSave;

  const ProfileForm({
    super.key,
    required this.initial,
    required this.saveLabel,
    required this.onSave,
  });

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();

  late DateTime _birthDate;
  late Gender _gender;
  late GoalMode _goalMode;
  late Set<String> _allergies;
  late bool _noAllergies;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _weightController.text = initial.weightKg.toStringAsFixed(1);
    _heightController.text = initial.heightCm.toStringAsFixed(0);
    _birthDate = initial.birthDate;
    _gender = initial.gender;
    _goalMode = initial.goalMode;
    _allergies = initial.allergies.toSet();
    _noAllergies = initial.allergies.isEmpty;
  }

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final weight = parseAmount(_weightController.text);
    final height = parseAmount(_heightController.text);
    final error = UserProfile.bodyError(weightKg: weight, heightCm: height);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await widget.onSave(UserProfile(
        weightKg: weight!,
        heightCm: height!,
        birthDate: _birthDate,
        gender: _gender,
        goalMode: _goalMode,
        allergies: _allergies.toList()..sort(),
      ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SectionCard(child: _buildDetails()),
        const SizedBox(height: 14),
        SectionCard(child: _buildAllergies()),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.background,
              disabledBackgroundColor: AppColors.border,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              widget.saveLabel,
              style: const TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 18,
                letterSpacing: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Your details'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: LabeledTextField(
                label: 'Weight (kg)',
                controller: _weightController,
                hint: 'e.g. 70',
                isNumber: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LabeledTextField(
                label: 'Height (cm)',
                controller: _heightController,
                hint: 'e.g. 170',
                isNumber: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Dropdown<Gender>(
          label: 'Gender',
          value: _gender,
          options: {for (final g in Gender.values) g: g.label},
          onChanged: (value) => setState(() => _gender = value),
        ),
        const SizedBox(height: 12),
        _Dropdown<GoalMode>(
          label: 'Goal',
          value: _goalMode,
          options: {for (final m in GoalMode.values) m: m.label},
          onChanged: (value) => setState(() => _goalMode = value),
        ),
        const SizedBox(height: 12),
        FieldLabel(
          label: 'Birthday',
          child: BirthdayField(
            value: _birthDate,
            onChanged: (value) => setState(() => _birthDate = value),
          ),
        ),
      ],
    );
  }

  Widget _buildAllergies() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Allergies (optional)'),
        const SizedBox(height: 4),
        const Text(
          'Saved to your profile for your own reference.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _noAllergies,
          activeThumbColor: AppColors.accent,
          activeTrackColor: AppColors.accent.withValues(alpha: 0.35),
          title: const Text(
            'I do not have allergies',
            style: TextStyle(color: AppColors.text, fontSize: 13),
          ),
          onChanged: (value) {
            setState(() {
              _noAllergies = value;
              if (value) _allergies = {};
            });
          },
        ),
        if (!_noAllergies)
          AllergyPicker(
            selected: _allergies,
            onChanged: (value) => setState(() => _allergies = value),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.text,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _Dropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const _Dropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: DropdownButton<T>(
          value: value,
          items: [
            for (final MapEntry(key: option, value: name) in options.entries)
              DropdownMenuItem(value: option, child: Text(name)),
          ],
          isExpanded: true,
          dropdownColor: AppColors.card,
          underline: const SizedBox.shrink(),
          style: const TextStyle(
            fontFamily: 'DMSans',
            color: AppColors.text,
            fontSize: 14,
          ),
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ),
    );
  }
}
