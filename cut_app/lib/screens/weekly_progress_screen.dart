import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/calorie_provider.dart' show currentDayProvider;
import '../providers/progress_provider.dart';
import '../services/weekly_progress.dart';
import '../theme/app_colors.dart';
import '../utils/day_key.dart';
import '../utils/format.dart';
import '../widgets/log_weight_dialog.dart';
import '../widgets/section_card.dart';
import '../widgets/weekly_progress_card.dart' show logWeightToday, signed;
import '../widgets/weight_chart.dart';

/// This week against last week, and body weight over time.
class WeeklyProgressScreen extends ConsumerWidget {
  const WeeklyProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(weeklyProgressProvider);
    final week = progress.thisWeek;
    final last = progress.lastWeek;
    final start = week.days.first.date;
    final end = week.days.last.date;
    final range = '${DateFormat.MMMd().format(start)} - '
        '${DateFormat.MMMd().format(end)}';

    String vsLast(num now, num? before, {String unit = ''}) {
      if (before == null) return 'no data last week';
      final diff = now - before;
      if (diff.round() == 0) return 'same as last week';
      final sign = diff > 0 ? '+' : '-';
      return '$sign${formatWhole(diff.abs())}$unit vs last week';
    }

    final avg = week.avgKcal;
    final avgWater = week.avgWaterMl;
    final weighInsThisWeek = ref
        .watch(weighInsProvider)
        .keys
        .map(parseDayKey)
        .where((d) => d != null && !d.isBefore(start) && !d.isAfter(end))
        .length;
    final planned = progress.plannedWorkouts;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        tooltip: 'Back',
                        icon: const Icon(Icons.arrow_back),
                        color: AppColors.text,
                      ),
                      const Expanded(
                        child: Text(
                          'WEEKLY PROGRESS',
                          style: TextStyle(
                            fontFamily: 'BebasNeue',
                            color: AppColors.text,
                            fontSize: 26,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      Text(
                        'This week, $range',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      const SizedBox(height: 12),
                      SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('CALORIES PER DAY'),
                            const SizedBox(height: 4),
                            Text(
                              avg == null
                                  ? 'Nothing logged yet this week'
                                  : '${formatWhole(avg)} kcal average, '
                                      'target ${formatWhole(progress.targetKcal.round())}',
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 15,
                              ),
                            ),
                            if (avg != null)
                              Text(
                                vsLast(avg, last.avgKcal, unit: ' kcal'),
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            const SizedBox(height: 12),
                            _DayBars(
                              days: week.days,
                              target: progress.targetKcal,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _Stat(
                            label: 'DAYS LOGGED',
                            value: '${week.daysLogged}/7',
                            note: vsLast(week.daysLogged,
                                last.daysLogged == 0 ? null : last.daysLogged),
                          ),
                          const SizedBox(width: 8),
                          _Stat(
                            label: 'WORKOUTS',
                            value: planned > 0
                                ? '${week.workouts}/$planned'
                                : '${week.workouts}',
                            note: vsLast(week.workouts,
                                last.workouts == 0 ? null : last.workouts),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _Stat(
                            label: 'AVG WATER',
                            value: avgWater == null
                                ? '-'
                                : '${formatWhole(avgWater)} ml',
                            note: avgWater == null
                                ? 'none tracked'
                                : vsLast(avgWater, last.avgWaterMl,
                                    unit: ' ml'),
                          ),
                          const SizedBox(width: 8),
                          _Stat(
                            label: 'WEIGH-INS',
                            value: '$weighInsThisWeek',
                            note: 'this week',
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const _WeightSection(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.muted,
          letterSpacing: 1,
        ),
      );
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String note;

  const _Stat({required this.label, required this.value, required this.note});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'BebasNeue',
                color: AppColors.text,
                fontSize: 28,
              ),
            ),
            _Label(label),
            const SizedBox(height: 2),
            Text(
              note,
              style: const TextStyle(color: AppColors.faint, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seven bars, Monday to Sunday, with a line at the daily target.
class _DayBars extends StatelessWidget {
  static const _height = 110.0;

  final List<DayStat> days;
  final double target;

  const _DayBars({required this.days, required this.target});

  @override
  Widget build(BuildContext context) {
    final most = days.fold<int>(0, (m, d) => d.kcal > m ? d.kcal : m);
    final scale = (most > target ? most : target) * 1.1;

    return Column(
      children: [
        SizedBox(
          height: _height,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: _height * target / scale,
                child: Container(height: 1, color: AppColors.faint),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in days)
                    Expanded(
                      child: Semantics(
                        label: '${DateFormat.EEEE().format(day.date)}: '
                            '${day.logged ? '${formatWhole(day.kcal)} kcal' : 'nothing logged'}',
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 22,
                            height: day.logged
                                ? (_height * day.kcal / scale)
                                    .clamp(4.0, _height)
                                : 4,
                            decoration: BoxDecoration(
                              color: day.logged
                                  ? AppColors.accent
                                  : AppColors.border,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final day in days)
              Expanded(
                child: Text(
                  DateFormat.E().format(day.date).substring(0, 1),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: day.future ? AppColors.faint : AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _WeightSection extends ConsumerStatefulWidget {
  const _WeightSection();

  @override
  ConsumerState<_WeightSection> createState() => _WeightSectionState();
}

class _WeightSectionState extends ConsumerState<_WeightSection> {
  /// How many days to show; 0 is everything.
  int _range = 30;

  Future<void> _edit(WeighIn entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final kg = await showLogWeightDialog(
      context,
      title: DateFormat('EEE, MMM d').format(entry.date),
      initial: entry.kg,
    );
    if (kg == null) return;
    final saved = await ref
        .read(weighInsProvider.notifier)
        .log(kg, day: dayKey(entry.date));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(saved ? 'Weight saved' : 'That is not a sensible weight'),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final all = sortedWeighIns(ref.watch(weighInsProvider));
    final today = ref.read(currentDayProvider);
    final now = parseDayKey(today) ?? DateTime.now();
    final shown = _range == 0
        ? all
        : all
            .where((p) => !p.date
                .isBefore(DateTime(now.year, now.month, now.day - _range)))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Label('WEIGHT'),
        const SizedBox(height: 8),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final (label, days) in [
                    ('30 days', 30),
                    ('90 days', 90),
                    ('All', 0),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: _range == days,
                      showCheckmark: false,
                      selectedColor: AppColors.accent,
                      backgroundColor: AppColors.card,
                      side: BorderSide(
                        color: _range == days
                            ? AppColors.accent
                            : AppColors.border,
                      ),
                      labelStyle: TextStyle(
                        color: _range == days
                            ? AppColors.background
                            : AppColors.text,
                      ),
                      onSelected: (_) => setState(() => _range = days),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (all.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'Weigh yourself and log it. Your line shows up here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                )
              else if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No weigh-ins in this time. Try a longer range.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                )
              else ...[
                Text(
                  '${formatAmount(shown.last.kg)} kg'
                  '${shown.length > 1 ? '  (${signed(shown.last.kg - shown.first.kg)} kg in this time)' : ''}',
                  style: const TextStyle(color: AppColors.text, fontSize: 15),
                ),
                const SizedBox(height: 8),
                WeightChart(points: shown),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => logWeightToday(context, ref),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.background,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('LOG TODAY\'S WEIGHT'),
                ),
              ),
            ],
          ),
        ),
        if (all.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _Label('WEIGH-INS'),
          const SizedBox(height: 8),
          for (final entry in all.reversed.take(14))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SectionCard(
                child: InkWell(
                  onTap: () => _edit(entry),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          DateFormat('EEE, MMM d').format(entry.date),
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                      Text(
                        '${formatAmount(entry.kg)} kg',
                        style: const TextStyle(color: AppColors.text),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.edit_outlined,
                          size: 16, color: AppColors.faint),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
