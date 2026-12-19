import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/workout_log.dart';
import '../providers/workout_provider.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/section_card.dart';

/// Every finished workout, newest first, with the sets behind each one.
class WorkoutHistoryScreen extends ConsumerWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider);
    final now = DateTime.now();
    final weekStart = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final thisWeek =
        sessions.where((s) => !s.finishedAt.isBefore(weekStart)).length;
    final lifted = sessions.fold<double>(0, (sum, s) => sum + s.volumeKg);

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
                          'WORKOUT HISTORY',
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
                  child: sessions.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'No workouts yet. Finish one and it shows up here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                          children: [
                            Row(
                              children: [
                                _Stat(
                                    label: 'TOTAL',
                                    value: '${sessions.length}'),
                                const SizedBox(width: 8),
                                _Stat(label: 'THIS WEEK', value: '$thisWeek'),
                                const SizedBox(width: 8),
                                _Stat(
                                  label: 'KG LIFTED',
                                  value: formatWhole(lifted),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            for (final session in sessions)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _SessionCard(session: session),
                              ),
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

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SectionCard(
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'BebasNeue',
                color: AppColors.text,
                fontSize: 28,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  final WorkoutSession session;

  const _SessionCard({required this.session});

  String _setText(LoggedExercise e) {
    if (e.cardio) {
      final minutes = e.sets.fold(0, (m, s) => m + s.reps);
      return '$minutes min';
    }
    final weights = e.sets.map((s) => s.weightKg).toSet();
    // The same weight every set reads best as "20 kg × 10, 9, 8".
    if (weights.length == 1 && weights.first > 0) {
      return '${formatAmount(weights.first)} kg × '
          '${e.sets.map((s) => s.reps).join(', ')}';
    }
    return e.sets
        .map((s) => s.weightKg > 0
            ? '${formatAmount(s.weightKg)} kg × ${s.reps}'
            : '${s.reps}')
        .join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final summary =
        '${session.totalSets > 0 ? '${session.totalSets} sets' : ''}'
        '${session.volumeKg > 0 ? ' · ${formatWhole(session.volumeKg)} kg lifted' : ''}'
        '${session.cardioMinutes > 0 ? '${session.totalSets > 0 ? ' · ' : ''}${session.cardioMinutes} min cardio' : ''}';

    return SectionCard(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          expandedAlignment: Alignment.centerLeft,
          childrenPadding: EdgeInsets.zero,
          iconColor: AppColors.muted,
          collapsedIconColor: AppColors.muted,
          title: Text(
            session.dayName,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: Text(
            '${DateFormat.yMMMEd().format(session.finishedAt)}'
            '${summary.isEmpty ? '' : '\n$summary'}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          children: [
            for (final e in session.exercises)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.name,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      _setText(e),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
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
