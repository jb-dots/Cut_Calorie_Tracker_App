import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../models/food.dart';
import '../models/food_entry.dart';
import '../providers/calorie_provider.dart';
import '../providers/food_provider.dart';
import '../providers/meal_photo_provider.dart';
import '../services/food_search.dart';
import '../services/meal_photo_service.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/food_amount_sheet.dart';
import '../widgets/labeled_field.dart';
import 'custom_food_screen.dart';

const _noticeKey = 'cutPhotoScanNoticeSeen';

/// Photo of a meal -> the AI names the foods -> the user confirms each one
/// from the app's own food list and sets the amount -> it is logged.
class MealPhotoScreen extends ConsumerStatefulWidget {
  final ImageSource source;

  const MealPhotoScreen({super.key, required this.source});

  @override
  ConsumerState<MealPhotoScreen> createState() => _MealPhotoScreenState();
}

class _Line {
  final DetectedFood seen;
  final List<Food> candidates;
  Food? food;
  FoodEntry? entry;

  _Line(this.seen, this.candidates);
}

enum _Stage { picking, scanning, review, failed }

class _MealPhotoScreenState extends ConsumerState<MealPhotoScreen> {
  _Stage _stage = _Stage.picking;
  Uint8List? _photo;
  String _error = '';
  List<_Line> _lines = [];
  late final int _idBase = DateTime.now().millisecondsSinceEpoch;
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    if (!await _confirmNotice() || !mounted) return _leave();
    final picked = await ref.read(photoPickerProvider)(widget.source);
    if (picked == null || !mounted) return _leave();
    setState(() {
      _photo = picked.bytes;
      _stage = _Stage.scanning;
    });
    try {
      final result = await ref
          .read(mealPhotoServiceProvider)
          .identify(picked.bytes, picked.mimeType);
      if (!mounted) return;
      if (!result.isFood) {
        return _fail('No food found in that photo. Try again, closer and in '
            'good light.');
      }
      final mine = FoodSearch(ref.read(userFoodsProvider));
      final all = FoodSearch(ref.read(foodCatalogProvider));
      final lines = <_Line>[
        for (final item in result.foods)
          _Line(item, candidatesFor(item, mine, all)),
      ];
      for (final line in lines) {
        final first = line.candidates.firstOrNull;
        if (first != null) _choose(line, first);
      }
      setState(() {
        _lines = lines;
        _stage = _Stage.review;
      });
    } on MealPhotoException catch (e) {
      if (mounted) _fail(e.message);
    } catch (_) {
      if (mounted) _fail('Could not scan that photo. Try again.');
    }
  }

  void _leave() {
    if (mounted) Navigator.of(context).pop();
  }

  void _fail(String message) => setState(() {
        _error = message;
        _stage = _Stage.failed;
      });

  /// Photos go to Google, so say so once.
  Future<bool> _confirmNotice() async {
    final prefs = ref.read(sharedPrefsProvider);
    if (prefs.getBool(_noticeKey) ?? false) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Scan your meal'),
        content: const Text(
          'Your photo is sent to Google\'s Gemini AI to name the foods in it. '
          'On the free plan Google may use it to improve its products, so '
          'keep faces and private things out of the shot.\n\n'
          'The AI only names the food. You pick the matching food and the '
          'amount, and the calories come from the food list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (ok == true) await prefs.setBool(_noticeKey, true);
    return ok == true;
  }

  /// Picks [food] for [line], with the amount the AI guessed.
  void _choose(_Line line, Food food) {
    line.food = food;
    final hint = servingFor(food, line.seen);
    line.entry = FoodEntry.of(
      food,
      id: _idBase + _nextId++,
      grams: hint == null ? line.seen.grams : hint.serving.grams * hint.count,
      serving: hint?.serving,
    );
  }

  Future<void> _pickOther(_Line line) async {
    final food = await showModalBottomSheet<Food>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _FoodPickerSheet(initial: line.seen.name),
    );
    if (food != null && mounted) setState(() => _choose(line, food));
  }

  Future<void> _addOwn(_Line line) async {
    final food = await Navigator.of(context).push<Food>(MaterialPageRoute(
      builder: (_) => CustomFoodScreen(initialName: line.seen.name),
    ));
    if (food != null && mounted) setState(() => _choose(line, food));
  }

  Future<void> _changeAmount(_Line line) async {
    final entry = line.entry;
    final food = line.food;
    if (entry == null || food == null) return;
    final updated = await showFoodAmountSheet(
      context,
      food: food,
      previous: entry,
      entryId: entry.id,
    );
    if (updated != null && mounted) setState(() => line.entry = updated);
  }

  List<FoodEntry> get _entries => [
        for (final l in _lines)
          if (l.entry != null) l.entry!
      ];

  Future<void> _logAll() async {
    final entries = _entries;
    final notifier = ref.read(foodLogProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    for (final e in entries) {
      await notifier.add(e);
    }
    final kcal = entries.fold<double>(0, (a, e) => a + e.calories);
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text('${entries.length} foods added '
              '(${formatWhole(kcal)} kcal)')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        title: const Text(
          'SCAN MEAL',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 24,
            letterSpacing: 1.5,
            color: AppColors.accent,
          ),
        ),
      ),
      body: switch (_stage) {
        _Stage.picking => const SizedBox.shrink(),
        _Stage.scanning => _scanning(),
        _Stage.failed => _failed(),
        _Stage.review => _review(),
      },
    );
  }

  Widget _photoPreview({double height = 180}) => _photo == null
      ? const SizedBox.shrink()
      : ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(_photo!,
              height: height, width: double.infinity, fit: BoxFit.cover),
        );

  Widget _scanning() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _photoPreview(height: 240),
          const SizedBox(height: 28),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 16),
          const Center(
            child: Text('Looking at your meal...',
                style: TextStyle(color: AppColors.muted)),
          ),
        ],
      );

  Widget _failed() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _photoPreview(),
          const SizedBox(height: 20),
          Text(_error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.text, fontSize: 15)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.background,
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Back to search'),
          ),
        ],
      );

  Widget _review() {
    final entries = _entries;
    final kcal = entries.fold<double>(0, (a, e) => a + e.calories);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              _photoPreview(height: 150),
              const SizedBox(height: 10),
              const Text(
                'Check each food. The AI can be wrong, so tap the right match '
                'and fix the amount.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 10),
              if (_lines.isEmpty)
                const Text('Nothing left to add.',
                    style: TextStyle(color: AppColors.muted)),
              for (final line in List.of(_lines)) _lineCard(line),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: entries.isEmpty ? null : _logAll,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.background,
                minimumSize: const Size.fromHeight(52),
              ),
              child: Text(
                entries.isEmpty
                    ? 'ADD TO LOG'
                    : 'ADD ${entries.length} TO LOG · ${formatWhole(kcal)} KCAL',
                style: const TextStyle(
                    fontFamily: 'BebasNeue', fontSize: 18, letterSpacing: 1.4),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _lineCard(_Line line) {
    final entry = line.entry;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'SEEN: ${line.seen.name.toUpperCase()}',
                  style: const TextStyle(
                      color: AppColors.muted, fontSize: 11, letterSpacing: 1),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18, color: AppColors.muted),
                onPressed: () => setState(() => _lines.remove(line)),
              ),
            ],
          ),
          if (entry == null) ...[
            const Text('Not in the food list yet.',
                style: TextStyle(color: AppColors.text, fontSize: 15)),
          ] else ...[
            Text(entry.name,
                style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            InkWell(
              onTap: () => _changeAmount(line),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${entry.amountLabel}  ·  tap to change',
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 13),
                      ),
                    ),
                    Text('${formatWhole(entry.calories)} kcal',
                        style: const TextStyle(
                            color: AppColors.accent, fontSize: 15)),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 0,
            children: [
              for (final c in line.candidates)
                if (c.name != line.food?.name)
                  ActionChip(
                    label: Text(c.name, overflow: TextOverflow.ellipsis),
                    onPressed: () => setState(() => _choose(line, c)),
                  ),
              ActionChip(
                avatar: const Icon(Icons.search, size: 16),
                label: const Text('Search another'),
                onPressed: () => _pickOther(line),
              ),
              if (entry == null)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('Add as my own food'),
                  onPressed: () => _addOwn(line),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A small search to pick a different food.
class _FoodPickerSheet extends ConsumerStatefulWidget {
  final String initial;

  const _FoodPickerSheet({required this.initial});

  @override
  ConsumerState<_FoodPickerSheet> createState() => _FoodPickerSheetState();
}

class _FoodPickerSheetState extends ConsumerState<_FoodPickerSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.trim();
    final foods =
        query.isEmpty ? const <Food>[] : ref.watch(foodSearchProvider(query));
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: AppColors.text, fontSize: 15),
                decoration: appInputDecoration('Search food').copyWith(
                  prefixIcon: const Icon(Icons.search, color: AppColors.muted),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (foods.isEmpty && query.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Nothing found.',
                          style: TextStyle(color: AppColors.muted)),
                    ),
                  for (final f in foods)
                    ListTile(
                      title: Text(f.name,
                          style: const TextStyle(
                              color: AppColors.text, fontSize: 15)),
                      trailing: Text('${formatWhole(f.calPer100)} /100 g',
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 12)),
                      onTap: () => Navigator.pop(context, f),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
