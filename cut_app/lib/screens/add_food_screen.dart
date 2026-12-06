// lib/screens/add_food_screen.dart

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/food_entry.dart';
import '../providers/calorie_provider.dart';
import '../services/barcode_lookup_service.dart';
import '../services/food_lookup_service.dart';
import 'barcode_scanner_screen.dart';

class AddFoodScreen extends ConsumerStatefulWidget {
  final bool embedded;

  const AddFoodScreen({
    super.key,
    this.embedded = false,
  });

  @override
  ConsumerState<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends ConsumerState<AddFoodScreen> {
  Timer? _searchDebounce;
  String _searchQuery = '';
  bool _isSubmitting = false;
  bool _isBarcodeLoading = false;
  String? _selectedName;
  double? _selectedCalPer100;
  double? _selectedCarbsPer100;
  double? _selectedFatsPer100;
  double? _selectedProteinPer100;

  bool get _supportsBarcodeCameraScan {
    if (kIsWeb) return true;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        return true;
      default:
        return false;
    }
  }

  final _searchController = TextEditingController();
  final _gramsController = TextEditingController();

  double get _grams => double.tryParse(_gramsController.text) ?? 0;

  double get _previewCalories => ((_selectedCalPer100 ?? 0) / 100) * _grams;
  double get _previewCarbs => ((_selectedCarbsPer100 ?? 0) / 100) * _grams;
  double get _previewFats => ((_selectedFatsPer100 ?? 0) / 100) * _grams;
  double get _previewProtein => ((_selectedProteinPer100 ?? 0) / 100) * _grams;

  bool get _isValid =>
      (_selectedName?.trim().isNotEmpty ?? false) &&
      (_selectedCalPer100 ?? 0) > 0 &&
      _grams > 0;

  List<FoodLookupItem> get _searchResults =>
      FoodLookupService.search(_searchQuery);

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _gramsController.dispose();
    super.dispose();
  }

  void _setSelectedFood({
    required String name,
    required double calPer100,
    required double carbsPer100,
    required double fatsPer100,
    required double proteinPer100,
  }) {
    setState(() {
      _selectedName = name;
      _selectedCalPer100 = calPer100;
      _selectedCarbsPer100 = carbsPer100;
      _selectedFatsPer100 = fatsPer100;
      _selectedProteinPer100 = proteinPer100;
      _searchController.clear();
      _searchQuery = '';
      if (_gramsController.text.trim().isEmpty) {
        _gramsController.text = '100';
      }
    });
  }

  void _applySuggestion(FoodLookupItem item) {
    _setSelectedFood(
      name: item.name,
      calPer100: item.calPer100,
      carbsPer100: item.resolvedCarbsPer100,
      fatsPer100: item.resolvedFatsPer100,
      proteinPer100: item.resolvedProteinPer100,
    );

    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Loaded ${item.name} (${item.calPer100.round()} kcal, C ${item.resolvedCarbsPer100.toStringAsFixed(1)}g, F ${item.resolvedFatsPer100.toStringAsFixed(1)}g, P ${item.resolvedProteinPer100.toStringAsFixed(1)}g per 100g)',
        ),
        backgroundColor: const Color(0xFFC8F135),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_isValid) return;
    setState(() => _isSubmitting = true);

    try {
      final entry = FoodEntry(
        id: DateTime.now().millisecondsSinceEpoch,
        name: _selectedName!.trim(),
        calPer100: _selectedCalPer100!,
        carbsPer100: _selectedCarbsPer100!,
        fatsPer100: _selectedFatsPer100!,
        proteinPer100: _selectedProteinPer100!,
        gramsEaten: _grams,
      );

      await ref.read(foodLogProvider.notifier).add(entry);
      if (!mounted) return;

      if (widget.embedded) {
        setState(() {
          _selectedName = null;
          _selectedCalPer100 = null;
          _selectedCarbsPer100 = null;
          _selectedFatsPer100 = null;
          _selectedProteinPer100 = null;
        });
        _gramsController.clear();
      } else {
        Navigator.pop(context);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${entry.name} added ✓'),
          backgroundColor: const Color(0xFFC8F135),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _scanAndLookupBarcode() async {
    if (_isBarcodeLoading) return;

    final barcode = _supportsBarcodeCameraScan
        ? await _openScannerSafely()
        : await _askManualBarcode();

    if (!mounted || barcode == null || barcode.trim().isEmpty) return;

    setState(() => _isBarcodeLoading = true);
    try {
      final result = await BarcodeLookupService.lookup(barcode);
      if (!mounted) return;

      if (result == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No product found for barcode $barcode.'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
        );
        return;
      }

      final calories = result.calPer100;
      if (calories == null || calories <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Found ${result.name}, but calories were not available.'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
        );
        return;
      }

      final carbs = result.carbsPer100 ?? 0;
      final fats = result.fatsPer100 ?? 0;
      final protein = result.proteinPer100 ?? 0;
      _setSelectedFood(
        name: result.name,
        calPer100: calories,
        carbsPer100: carbs,
        fatsPer100: fats,
        proteinPer100: protein,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Loaded ${result.name} (${calories.round()} kcal, C ${carbs.toStringAsFixed(1)}g, F ${fats.toStringAsFixed(1)}g, P ${protein.toStringAsFixed(1)}g per 100g)',
          ),
          backgroundColor: const Color(0xFFC8F135),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Barcode lookup failed. Check your internet and try again.'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isBarcodeLoading = false);
      }
    }
  }

  Future<String?> _openScannerSafely() async {
    try {
      return await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
      );
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Scanner plugin unavailable here. Use manual barcode entry.'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
        );
      }
      return _askManualBarcode();
    }
  }

  Future<String?> _askManualBarcode() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Enter barcode', style: TextStyle(color: Color(0xFFF0F0F0))),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            style: const TextStyle(color: Color(0xFFF0F0F0)),
            decoration: const InputDecoration(
              hintText: 'e.g. 4800016647153',
              hintStyle: TextStyle(color: Color(0xFF777777)),
            ),
            onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Use'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    return code?.trim();
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC8F135);
    const surface = Color(0xFF171717);
    const card = Color(0xFF1E1E1E);
    const border = Color(0xFF2A2A2A);
    const muted = Color(0xFF777777);
    const textColor = Color(0xFFF0F0F0);

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E0E),
        foregroundColor: textColor,
        title: const Text(
          'LOG FOOD',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 22,
            letterSpacing: 2,
            color: accent,
          ),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Food Search ───────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SEARCH AVERAGE KCAL / 100G',
                    style: TextStyle(
                      fontSize: 11,
                      color: muted,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isBarcodeLoading ? null : _scanAndLookupBarcode,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        side: const BorderSide(color: border),
                        minimumSize: const Size.fromHeight(40),
                      ),
                      icon: _isBarcodeLoading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _supportsBarcodeCameraScan
                                  ? Icons.qr_code_scanner
                                  : Icons.numbers,
                              size: 18,
                            ),
                      label: Text(_isBarcodeLoading
                          ? 'Checking barcode...'
                          : (_supportsBarcodeCameraScan
                              ? 'Scan barcode or type code'
                              : 'Manual barcode lookup (desktop)')),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      _searchDebounce?.cancel();
                      _searchDebounce = Timer(const Duration(milliseconds: 160), () {
                        if (!mounted) return;
                        setState(() {
                          _searchQuery = value;
                        });
                      });
                    },
                    style: const TextStyle(
                      color: textColor,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Try: sinigang, kwek-kwek, isaw, chickenjoy',
                      hintStyle: const TextStyle(color: Color(0xFF444444)),
                      filled: true,
                      fillColor: const Color(0xFF171717),
                      prefixIcon:
                          const Icon(Icons.search, color: Color(0xFF777777), size: 20),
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
                        borderSide: const BorderSide(color: accent),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    ),
                  ),
                  if (_searchQuery.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    if (_searchResults.isEmpty)
                      const Text(
                        'No close match found. You can still enter values manually.',
                        style: TextStyle(color: muted, fontSize: 12),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _searchResults.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1, color: Color(0xFF2A2A2A)),
                          itemBuilder: (context, index) {
                            final item = _searchResults[index];
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 2),
                              title: Text(
                                item.name,
                                style: const TextStyle(color: textColor, fontSize: 13),
                              ),
                              subtitle: Text(
                                'C ${item.resolvedCarbsPer100.toStringAsFixed(1)}g • F ${item.resolvedFatsPer100.toStringAsFixed(1)}g • P ${item.resolvedProteinPer100.toStringAsFixed(1)}g per 100g',
                                style: const TextStyle(color: muted, fontSize: 11),
                              ),
                              trailing: Text(
                                '${item.calPer100.round()} kcal/100g',
                                style: const TextStyle(color: accent, fontSize: 11),
                              ),
                              onTap: () => _applySuggestion(item),
                            );
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Hint ──────────────────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1F0E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF2D3A10)),
              ),
              child: const Text.rich(
                TextSpan(
                  style: TextStyle(fontSize: 12, color: muted),
                  children: [
                      TextSpan(text: '⚖️  Choose a food first, then edit only '),
                    TextSpan(
                      text: 'grams eaten',
                      style: TextStyle(
                          color: accent, fontWeight: FontWeight.w600),
                    ),
                    TextSpan(text: '. Calories, carbs, fats, and protein scale automatically.'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Form Card ─────────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              child: Column(
                children: [
                  _StaticField(
                    label: 'Food name',
                    value: _selectedName ?? 'Pick from search results or barcode',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StaticField(
                          label: 'Calories / 100g',
                          value: _selectedCalPer100 == null
                              ? '--'
                              : _selectedCalPer100!.toStringAsFixed(0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StaticField(
                          label: 'Protein / 100g',
                          value: _selectedProteinPer100 == null
                              ? '--'
                              : '${_selectedProteinPer100!.toStringAsFixed(1)}g',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StaticField(
                          label: 'Carbs / 100g',
                          value: _selectedCarbsPer100 == null
                              ? '--'
                              : '${_selectedCarbsPer100!.toStringAsFixed(1)}g',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    label: 'Grams eaten',
                    controller: _gramsController,
                    placeholder: '150',
                    isNumber: true,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Live Preview ──────────────────────────────────────────────
            AnimatedOpacity(
              opacity: _previewCalories > 0 ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _MacroPreview(
                        label: 'Calories',
                        value: '${_previewCalories.round()} kcal',
                      ),
                    ),
                    Expanded(
                      child: _MacroPreview(
                        label: 'Carbs',
                        value: '${_previewCarbs.toStringAsFixed(1)}g',
                      ),
                    ),
                    Expanded(
                      child: _MacroPreview(
                        label: 'Fats',
                        value: '${_previewFats.toStringAsFixed(1)}g',
                      ),
                    ),
                    Expanded(
                      child: _MacroPreview(
                        label: 'Protein',
                        value: '${_previewProtein.toStringAsFixed(1)}g',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ── Submit ────────────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_isValid && !_isSubmitting) ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  disabledBackgroundColor: const Color(0xFF2A2A2A),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF0E0E0E),
                        ),
                      )
                    : Text(
                        '+ ADD TO LOG',
                        style: TextStyle(
                          fontFamily: 'BebasNeue',
                          fontSize: 18,
                          letterSpacing: 1.5,
                          color: _isValid
                              ? const Color(0xFF0E0E0E)
                              : const Color(0xFF555555),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaticField extends StatelessWidget {
  final String label;
  final String value;

  const _StaticField({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF777777),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF2A2A2A)),
          ),
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFFF0F0F0),
              fontSize: 14,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _MacroPreview extends StatelessWidget {
  final String label;
  final String value;

  const _MacroPreview({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF777777), fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 20,
            color: Color(0xFFC8F135),
          ),
        ),
      ],
    );
  }
}

// ── Reusable field widget ──────────────────────────────────────────────────

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String placeholder;
  final bool isNumber;
  final ValueChanged<String>? onChanged;

  const _Field({
    required this.label,
    required this.controller,
    required this.placeholder,
    this.isNumber = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF777777),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType:
              isNumber ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          onChanged: onChanged,
          style: const TextStyle(
            color: Color(0xFFF0F0F0),
            fontSize: 14,
          ),
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle: const TextStyle(color: Color(0xFF444444)),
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
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
      ],
    );
  }
}
