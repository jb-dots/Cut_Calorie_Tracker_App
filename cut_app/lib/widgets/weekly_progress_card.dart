import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/progress_provider.dart';
import '../screens/weekly_progress_screen.dart';
import '../services/weekly_progress.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import 'log_weight_dialog.dart';
import 'section_card.dart';

/// This week at a glance, with a shortcut to log a weigh-in.
class WeeklyProgressCard extends ConsumerWidget {
  const WeeklyProgressCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(weeklyProgressProvider);
    final week = progress.thisWeek;
    final weighIns = sortedWeighIns(ref.watch(weighInsProvider));

    final avg = week.avgKcal;
    final planned = progress.plannedWorkouts;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const WeeklyProgressScreen())),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'WEEKLY PROGRESS',
                        style: TextStyle(
                          fontFamily: 'BebasNeue',
                          color: AppColors.text,
                          fontSize: 22,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Mini(label: 'DAYS LOGGED', value: '${week.daysLogged}/7'),
                    _Mini(
                      label: 'AVG KCAL',
                      value: avg == null ? '-' : formatWhole(avg),
                    ),
                    _Mini(
                      label: 'WORKOUTS',
                      value: planned > 0
                          ? '${week.workouts}/$planned'
                          : '${week.workouts}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: AppColors.border),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                _weightLine(weighIns),
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              OutlinedButton.icon(
                onPressed: () => logWeightToday(context, ref),
                icon: const Icon(Icons.monitor_weight_outlined, size: 18),
                label: const Text('LOG WEIGHT'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  side: const BorderSide(color: AppColors.accent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _weightLine(List<WeighIn> weighIns) {
    if (weighIns.isEmpty) return 'No weigh-ins yet';
    final latest = weighIns.last;
    final line = '${formatAmount(latest.kg)} kg';
    if (weighIns.length < 2) {
      return '$line · ${DateFormat.MMMd().format(latest.date)}';
    }
    final change = latest.kg - weighIns[weighIns.length - 2].kg;
    return '$line (${signed(change)} since last)';
  }
}

/// "+0.4", "-1.2", "0".
String signed(double value) {
  final rounded = (value * 10).round() / 10;
  if (rounded == 0) return '0';
  return '${rounded > 0 ? '+' : '-'}${formatAmount(rounded.abs())}';
}

/// Asks for today's weight and saves it.
Future<void> logWeightToday(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final weighIns = sortedWeighIns(ref.read(weighInsProvider));
  final kg = await showLogWeightDialog(
    context,
    initial: weighIns.isEmpty ? null : weighIns.last.kg,
  );
  if (kg == null) return;
  final saved = await ref.read(weighInsProvider.notifier).log(kg);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(saved ? 'Weight saved' : 'That is not a sensible weight'),
    ));
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;

  const _Mini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'BebasNeue',
              color: AppColors.text,
              fontSize: 26,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}
