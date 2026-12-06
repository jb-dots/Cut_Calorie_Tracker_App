import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/calorie_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _otherController = TextEditingController();

  final Set<String> _selectedAllergies = <String>{};
  bool _noAllergies = false;
  bool _saving = false;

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

    if (profile.allergies.isNotEmpty) {
      _noAllergies = false;
      _selectedAllergies.addAll(profile.allergies);
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    _otherController.dispose();
    super.dispose();
  }

  void _addOtherAllergy() {
    final value = _otherController.text.trim();
    if (value.isEmpty) return;

    setState(() {
      _noAllergies = false;
      _selectedAllergies.add(_toTitleCase(value));
      _otherController.clear();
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

  Future<void> _saveSetup() async {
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

    setState(() => _saving = true);
    try {
      final profile = ref.read(userProfileProvider);
      final allergies = _noAllergies
          ? <String>[]
          : _selectedAllergies.toList()
            ..sort();

      final updatedProfile = profile.copyWith(
        weightKg: weight,
        heightCm: height,
        allergies: allergies,
      );

      await ref.read(userProfileProvider.notifier).updateProfile(updatedProfile);
      await ref.read(onboardingCompleteProvider.notifier).setCompleted(true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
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
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Welcome to CUT',
                style: TextStyle(
                  fontFamily: 'BebasNeue',
                  color: accent,
                  fontSize: 42,
                  letterSpacing: 1.6,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Let us set up your basics so calorie targets are personalized.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your details',
                      style: TextStyle(color: text, fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _Field(
                            label: 'Weight (kg)',
                            controller: _weightController,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Field(
                            label: 'Height (cm)',
                            controller: _heightController,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Allergies (optional)',
                      style: TextStyle(color: text, fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'If you have no allergies, leave this off and continue.',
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
                          if (value) {
                            _selectedAllergies.clear();
                          }
                        });
                      },
                    ),
                    if (!_noAllergies) ...[
                      const SizedBox(height: 6),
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
                              hint: 'e.g. Shrimp paste',
                              isNumber: false,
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
                                  onDeleted: () {
                                    setState(() {
                                      _selectedAllergies.remove(item);
                                    });
                                  },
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
                  onPressed: _saving ? null : _saveSetup,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: const Color(0xFF0E0E0E),
                    disabledBackgroundColor: const Color(0xFF2A2A2A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF0E0E0E),
                          ),
                        )
                      : const Text(
                          'SAVE AND START',
                          style: TextStyle(
                            fontFamily: 'BebasNeue',
                            fontSize: 20,
                            letterSpacing: 1.4,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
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
          style: const TextStyle(fontSize: 11, color: Color(0xFF777777), letterSpacing: 0.4),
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
