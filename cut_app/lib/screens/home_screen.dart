// lib/screens/home_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/food_entry.dart';
import '../providers/calorie_provider.dart';
import '../providers/food_provider.dart';
import '../theme/app_colors.dart';
import '../utils/day_key.dart';
import '../utils/format.dart';
import '../widgets/calorie_ring.dart';
import '../widgets/cut_logo.dart';
import '../widgets/food_amount_sheet.dart';
import '../widgets/food_log_item.dart';
import '../widgets/section_card.dart';
import '../widgets/weekly_progress_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  /// Opens the Add tab.
  final VoidCallback onAddFood;

  const HomeScreen({super.key, required this.onAddFood});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Past day being viewed, or null for today.
  DateTime? _historyDate;

  void _showDay(DateTime date) {
    setState(() {
      _historyDate = dayKey(date) == dayKey(DateTime.now()) ? null : date;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _historyDate ?? now,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && mounted) _showDay(picked);
  }

  Future<void> _edit(FoodEntry entry) async {
    final known = ref.read(foodByNameProvider)[entry.name];
    final updated = await showFoodAmountSheet(
      context,
      food: entry.toFood(servings: known?.servings ?? const []),
      previous: entry,
      entryId: entry.id,
    );
    if (updated != null) ref.read(foodLogProvider.notifier).replace(updated);
  }

  Future<void> _delete(FoodEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text(
          'Delete this entry?',
          style: TextStyle(color: AppColors.text),
        ),
        content: Text(
          '${entry.name} will be removed from your log.',
          style: const TextStyle(color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final log = ref.read(foodLogProvider.notifier);
    log.remove(entry.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${entry.name} deleted'),
        duration: const Duration(seconds: 5),
        // Without this, a message with a button stays until it is dismissed.
        persist: false,
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () => log.restore(entry),
        ),
      ));
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text(
          'Reset today?',
          style: TextStyle(color: AppColors.text),
        ),
        content: const Text(
          'This will clear all food entries and water intake for today.',
          style: TextStyle(color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child:
                const Text('Reset', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    ref.read(foodLogProvider.notifier).reset();
    ref.read(waterIntakeProvider.notifier).reset();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds at midnight, so the date shown stays correct.
    ref.watch(currentDayProvider);
    final todayLog = ref.watch(foodLogProvider);
    final todayWater = ref.watch(waterIntakeProvider);

    final storage = ref.read(storageServiceProvider);
    final historyDate = _historyDate;
    final isToday = historyDate == null;
    final log =
        isToday ? todayLog : storage.loadFoodForDate(dayKey(historyDate));
    final water =
        isToday ? todayWater : storage.loadWaterMlForDate(dayKey(historyDate));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _Header(
              date: historyDate,
              onPickDate: _pickDate,
              onShowDay: _showDay,
            ),
            const SizedBox(height: 12),
            _SummaryCard(log: log),
            // Food is always logged on the current day.
            if (isToday) ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: widget.onAddFood,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.background,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add, size: 22),
                label: const Text(
                  'ADD FOOD',
                  style: TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 18,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _WaterCard(waterMl: water, canEdit: isToday),
            if (isToday) ...[
              const SizedBox(height: 12),
              const WeeklyProgressCard(),
            ],
            const SizedBox(height: 20),
            Text(
              isToday ? "TODAY'S LOG" : 'LOG',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            if (log.isEmpty)
              SectionCard(
                child: Text(
                  isToday
                      ? 'No food logged yet. Add your first meal.'
                      : 'No food was logged on this day.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            for (final entry in log.reversed)
              FoodLogItem(
                key: ValueKey(entry.id),
                entry: entry,
                onEdit: isToday ? () => _edit(entry) : null,
                onDelete: isToday ? () => _delete(entry) : null,
              ),
            if (isToday && (log.isNotEmpty || water > 0))
              Align(
                child: TextButton(
                  onPressed: _confirmReset,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.muted,
                  ),
                  child: const Text('Reset today'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  /// Null for today.
  final DateTime? date;
  final VoidCallback onPickDate;
  final ValueChanged<DateTime> onShowDay;

  const _Header({
    required this.date,
    required this.onPickDate,
    required this.onShowDay,
  });

  @override
  Widget build(BuildContext context) {
    final date = this.date;
    final shown = date ?? DateTime.now();
    void move(int days) =>
        onShowDay(DateTime(shown.year, shown.month, shown.day + days));

    return Row(
      children: [
        const CutLogo(size: 34),
        const SizedBox(width: 8),
        const Text(
          'CUT',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 32,
            color: AppColors.accent,
            letterSpacing: 1.5,
            height: 1,
          ),
        ),
        const Spacer(),
        IconButton(
          onPressed: () => move(-1),
          tooltip: 'Previous day',
          icon: const Icon(Icons.chevron_left),
          color: AppColors.muted,
        ),
        TextButton(
          onPressed: onPickDate,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.text,
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          child: Text(
            date == null ? 'Today' : DateFormat('EEE, MMM d').format(date),
          ),
        ),
        IconButton(
          onPressed: date == null ? null : () => move(1),
          tooltip: 'Next day',
          icon: const Icon(Icons.chevron_right),
          color: AppColors.muted,
          disabledColor: AppColors.border,
        ),
      ],
    );
  }
}

class _SummaryCard extends ConsumerWidget {
  final List<FoodEntry> log;

  const _SummaryCard({required this.log});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Rounded first, so that eaten and left always add up to the target.
    final target = ref.watch(dailyTargetProvider).round();
    final macros = ref.watch(macroTargetsProvider);
    double total(double Function(FoodEntry e) value) =>
        log.fold(0, (sum, e) => sum + value(e));
    final eaten = total((e) => e.calories).round();

    return SectionCard(
      child: Row(
        children: [
          Column(
            children: [
              CalorieRing(consumed: eaten, target: target, size: 138),
              const SizedBox(height: 10),
              Text(
                '${formatWhole(eaten)} of ${formatWhole(target)} kcal',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                _MacroBar('Carbs', total((e) => e.carbs), macros.carbs),
                const SizedBox(height: 14),
                _MacroBar('Fats', total((e) => e.fats), macros.fats),
                const SizedBox(height: 14),
                _MacroBar('Protein', total((e) => e.protein), macros.protein),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double grams;
  final double target;

  const _MacroBar(this.label, this.grams, this.target);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            Text(
              label,
              style: const TextStyle(color: AppColors.text, fontSize: 13),
            ),
            Text(
              '${formatWhole(grams)} / ${formatWhole(target)} g',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 5),
        _Bar(value: grams / target, color: AppColors.accent),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  final double value;
  final Color color;

  const _Bar({required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return LinearProgressIndicator(
      value: value.clamp(0.0, 1.0),
      minHeight: 6,
      borderRadius: BorderRadius.circular(3),
      backgroundColor: AppColors.border,
      color: color,
    );
  }
}

class _WaterCard extends ConsumerWidget {
  static const _stepMl = 250;

  final int waterMl;
  final bool canEdit;

  const _WaterCard({required this.waterMl, required this.canEdit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(waterGoalMlProvider);
    final water = ref.read(waterIntakeProvider.notifier);

    return SectionCard(
      child: Row(
        children: [
          const Icon(Icons.water_drop, color: AppColors.water, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatWhole(waterMl)} / ${formatWhole(goal)} ml',
                  style: const TextStyle(color: AppColors.text, fontSize: 13),
                ),
                const SizedBox(height: 5),
                _Bar(value: waterMl / goal, color: AppColors.water),
              ],
            ),
          ),
          if (canEdit) ...[
            const SizedBox(width: 8),
            IconButton(
              onPressed: waterMl > 0 ? () => water.remove(_stepMl) : null,
              tooltip: 'Remove $_stepMl ml',
              icon: const Icon(Icons.remove),
              color: AppColors.water,
              disabledColor: AppColors.border,
            ),
            FilledButton(
              onPressed: () => water.add(_stepMl),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.water,
                foregroundColor: AppColors.background,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 40),
              ),
              child: const Text('+$_stepMl ml'),
            ),
          ],
        ],
      ),
    );
  }
}
