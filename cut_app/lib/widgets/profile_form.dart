import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../theme/app_colors.dart';
import 'labeled_field.dart';
import 'section_card.dart';

const _commonAllergies = [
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

/// Body details, goal and allergies. Used by the first-run setup and the
/// Profile tab.
class ProfileForm extends StatefulWidget {
  /// Null during setup: the fields start empty so nothing is assumed.
  final UserProfile? initial;
  final String saveLabel;
  final Future<void> Function(UserProfile profile) onSave;

  const ProfileForm({
    super.key,
    this.initial,
    required this.saveLabel,
    required this.onSave,
  });

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _otherController = TextEditingController();
  final _allergies = <String>{};

  DateTime? _birthDate;
  Gender? _gender;
  GoalMode? _goalMode;
  bool _noAllergies = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) return;

    _weightController.text = initial.weightKg.toStringAsFixed(1);
    _heightController.text = initial.heightCm.toStringAsFixed(0);
    _birthDate = initial.birthDate;
    _gender = initial.gender;
    _goalMode = initial.goalMode;
    _allergies.addAll(initial.allergies);
    _noAllergies = initial.allergies.isEmpty;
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
      initialDate: _birthDate ?? DateTime(2000),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      // Much quicker than paging back through the months.
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null && mounted) setState(() => _birthDate = picked);
  }

  void _addOtherAllergy() {
    final words = _otherController.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    if (words.isEmpty) return;
    final name = words
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');

    setState(() {
      _allergies.add(name);
      _otherController.clear();
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final weight = double.tryParse(_weightController.text) ?? 0;
    final height = double.tryParse(_heightController.text) ?? 0;
    if (weight < 25 || weight > 300 || height < 100 || height > 240) {
      _showError(
          'Please enter valid values (weight 25-300 kg, height 100-240 cm).');
      return;
    }

    final birthDate = _birthDate;
    final gender = _gender;
    final goalMode = _goalMode;
    if (birthDate == null || gender == null || goalMode == null) {
      _showError('Please choose your gender, goal and birthday.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await widget.onSave(UserProfile(
        weightKg: weight,
        heightCm: height,
        birthDate: birthDate,
        gender: gender,
        goalMode: goalMode,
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
    final birthDate = _birthDate;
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
          child: InkWell(
            onTap: _pickBirthday,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month,
                    color: AppColors.accent,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    birthDate == null
                        ? 'Choose your birthday'
                        : DateFormat('MMM d, y').format(birthDate),
                    style: TextStyle(
                      color:
                          birthDate == null ? AppColors.faint : AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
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
              if (value) _allergies.clear();
            });
          },
        ),
        if (!_noAllergies) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final allergy in _commonAllergies)
                FilterChip(
                  label: Text(allergy),
                  selected: _allergies.contains(allergy),
                  selectedColor: AppColors.accent.withValues(alpha: 0.24),
                  checkmarkColor: AppColors.accent,
                  labelStyle: TextStyle(
                    color: _allergies.contains(allergy)
                        ? AppColors.text
                        : AppColors.muted,
                  ),
                  side: const BorderSide(color: AppColors.border),
                  backgroundColor: AppColors.card,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _allergies.add(allergy);
                      } else {
                        _allergies.remove(allergy);
                      }
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: LabeledTextField(
                  label: 'Other allergy',
                  controller: _otherController,
                  hint: 'e.g. Shrimp paste',
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _addOtherAllergy,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.background,
                  minimumSize: const Size(70, 46),
                ),
                child: const Text('Add'),
              ),
            ],
          ),
          if (_allergies.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final allergy in _allergies)
                  InputChip(
                    label: Text(allergy),
                    onDeleted: () => setState(() => _allergies.remove(allergy)),
                    backgroundColor: AppColors.card,
                    side: const BorderSide(color: AppColors.border),
                    labelStyle: const TextStyle(color: AppColors.text),
                    deleteIconColor: AppColors.muted,
                  ),
              ],
            ),
          ],
        ],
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
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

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
          hint: const Text('Choose', style: TextStyle(color: AppColors.faint)),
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
          onChanged: onChanged,
        ),
      ),
    );
  }
}
