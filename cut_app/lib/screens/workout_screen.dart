import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/workout.dart';
import '../models/workout_log.dart';
import '../providers/workout_provider.dart';
import '../services/exercise_library.dart';
import '../services/routine_generator.dart';
import '../theme/app_colors.dart';
import '../widgets/exercise_demo.dart';
import '../widgets/section_card.dart';
import '../utils/format.dart';
import 'workout_session_screen.dart';
import 'workout_survey_screen.dart';

/// The Workout tab: the user's routine, or an invitation to build one.
class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({super.key});

  void _openSurvey(BuildContext context, WorkoutSurvey? initial) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => WorkoutSurveyScreen(initial: initial),
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routine = ref.watch(routineProvider);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: routine == null
              ? _Empty(onStart: () => _openSurvey(context, null))
              : _RoutineView(
                  routine: routine,
                  onRedo: () => _openSurvey(context, routine.survey),
                ),
        ),
      ),
    );
  }
}

const _titleStyle = TextStyle(
  fontFamily: 'BebasNeue',
  color: AppColors.text,
  fontSize: 34,
  letterSpacing: 1.2,
);

ButtonStyle get _primaryButton => ElevatedButton.styleFrom(
      backgroundColor: AppColors.accent,
      foregroundColor: AppColors.background,
      minimumSize: const Size.fromHeight(50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

const _buttonText = TextStyle(
  fontFamily: 'BebasNeue',
  fontSize: 18,
  letterSpacing: 1.4,
);

class _Empty extends StatelessWidget {
  final VoidCallback onStart;

  const _Empty({required this.onStart});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.fitness_center, size: 56, color: AppColors.accent),
          const SizedBox(height: 20),
          const Text('YOUR WORKOUT ROUTINE', style: _titleStyle),
          const SizedBox(height: 10),
          const Text(
            'Answer a few questions and get a weekly plan made for your goal, '
            'schedule, and equipment. Free, and it works offline.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 28),
          ElevatedButton(
            onPressed: onStart,
            style: _primaryButton,
            child: const Text('BUILD MY ROUTINE', style: _buttonText),
          ),
        ],
      ),
    );
  }
}

class _RoutineView extends ConsumerWidget {
  final WorkoutRoutine routine;
  final VoidCallback onRedo;

  const _RoutineView({required this.routine, required this.onRedo});

  Future<void> _swap(
    BuildContext context,
    WidgetRef ref,
    int dayIndex,
    int exerciseIndex,
  ) async {
    final day = routine.days[dayIndex];
    final current = day.exercises[exerciseIndex];
    final options = alternativesFor(current, day, routine.survey);
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No other options for your equipment and limits.'),
      ));
      return;
    }
    final notifier = ref.read(routineProvider.notifier);
    final choice = await showModalBottomSheet<Exercise>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  ExerciseDemo(
                    exerciseId: current.exerciseId,
                    hasDemo: exerciseById(current.exerciseId)?.hasDemo ?? false,
                    size: 44,
                    still: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Replace ${current.name} with:',
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final option in options)
              _SwapOption(
                option: option,
                tooHard: option.tooHardFor(routine.survey),
                onTap: () => Navigator.of(context).pop(option),
              ),
          ],
        ),
      ),
    );
    if (choice != null) await notifier.swap(dayIndex, exerciseIndex, choice);
  }

  void _startWorkout(BuildContext context, RoutineDay day) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => WorkoutSessionScreen(day: day),
    ));
  }

  void _showDetails(BuildContext context, RoutineExercise exercise) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _ExerciseSheet(exercise: exercise),
    );
  }

  Future<void> _confirmRedo(BuildContext context) async {
    final redo = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Build a new routine?'),
        content: const Text('This replaces your current routine, including '
            'any exercises you swapped.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Start over'),
          ),
        ],
      ),
    );
    if (redo == true) onRedo();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final survey = routine.survey;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('YOUR ROUTINE', style: _titleStyle),
        const SizedBox(height: 4),
        Text(
          '${survey.goal.label} · ${survey.daysPerWeek} days a week · '
          '${survey.minutes} min · ${survey.setting.label}',
          style: const TextStyle(color: AppColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 16),
        for (var d = 0; d < routine.days.length; d++) ...[
          _DayCard(
            day: routine.days[d],
            initiallyOpen: d == 0,
            onSwap: (e) => _swap(context, ref, d, e),
            onOpen: (e) => _showDetails(context, routine.days[d].exercises[e]),
            onStart: () => _startWorkout(context, routine.days[d]),
          ),
          const SizedBox(height: 12),
        ],
        const _RecentWorkouts(),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'HOW TO USE IT',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              for (final tip in routineTips(survey))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  ',
                          style: TextStyle(color: AppColors.accent)),
                      Expanded(
                        child: Text(
                          tip,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () => _confirmRedo(context),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.text,
            side: const BorderSide(color: AppColors.border),
            minimumSize: const Size.fromHeight(48),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('REDO THE SURVEY', style: _buttonText),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  final RoutineDay day;
  final bool initiallyOpen;
  final ValueChanged<int> onSwap;
  final ValueChanged<int> onOpen;
  final VoidCallback onStart;

  const _DayCard({
    required this.day,
    required this.initiallyOpen,
    required this.onSwap,
    required this.onOpen,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyOpen,
          iconColor: AppColors.accent,
          collapsedIconColor: AppColors.muted,
          title: Text(
            day.name.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'BebasNeue',
              color: AppColors.text,
              fontSize: 22,
              letterSpacing: 1.2,
            ),
          ),
          subtitle: Text(
            '${day.exercises.length} exercises',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 8, 12),
          children: [
            for (var i = 0; i < day.exercises.length; i++)
              _ExerciseRow(
                exercise: day.exercises[i],
                number: i + 1,
                onSwap: () => onSwap(i),
                onOpen: () => onOpen(i),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ElevatedButton(
                onPressed: onStart,
                style: _primaryButton,
                child: const Text('START WORKOUT', style: _buttonText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  final RoutineExercise exercise;
  final int number;
  final VoidCallback onSwap;
  final VoidCallback onOpen;

  const _ExerciseRow({
    required this.exercise,
    required this.number,
    required this.onSwap,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final hasDemo = exerciseById(exercise.exerciseId)?.hasDemo ?? false;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ExerciseDemo(
                exerciseId: exercise.exerciseId,
                hasDemo: hasDemo,
                still: true,
                size: 64,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$number. ${exercise.name}',
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    exercise.workload,
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onSwap,
              tooltip: 'Swap ${exercise.name}',
              icon: const Icon(Icons.swap_horiz),
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

/// The animated demonstration, form cue, and a link to a video tutorial.
class _ExerciseSheet extends StatelessWidget {
  final RoutineExercise exercise;

  const _ExerciseSheet({required this.exercise});

  Future<void> _watch(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        tutorialUrl(exercise.name),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // Reported below.
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the video link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDemo = exerciseById(exercise.exerciseId)?.hasDemo ?? false;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercise.name.toUpperCase(), style: _titleStyle),
                const SizedBox(height: 2),
                Text(
                  exercise.workload,
                  style: const TextStyle(color: AppColors.accent, fontSize: 14),
                ),
                const SizedBox(height: 16),
                if (hasDemo) ...[
                  ExerciseDemo(
                    exerciseId: exercise.exerciseId,
                    hasDemo: true,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Start and end positions of one rep.',
                    style: TextStyle(color: AppColors.faint, fontSize: 11),
                  ),
                  const SizedBox(height: 14),
                ],
                if (exercise.cue.isNotEmpty)
                  Text(
                    exercise.cue,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: () => _watch(context),
                  icon: const Icon(Icons.play_circle_outline),
                  label: const Text('WATCH A TUTORIAL', style: _buttonText),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    side: const BorderSide(color: AppColors.accent),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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

/// The last few finished workouts, with a way to remove a mistaken one.
class _RecentWorkouts extends ConsumerWidget {
  const _RecentWorkouts();

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final notifier = ref.read(sessionsProvider.notifier);
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete this workout?'),
        content: Text('${session.dayName} will be removed from your history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (remove == true) await notifier.remove(session.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider).take(5).toList();
    if (sessions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'RECENT WORKOUTS',
              style: TextStyle(
                color: AppColors.accent,
                fontSize: 12,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            for (final session in sessions)
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.dayName,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${DateFormat.MMMd().format(session.finishedAt)}'
                            '${session.totalSets > 0 ? ' · ${session.totalSets} sets' : ''}'
                            '${session.volumeKg > 0 ? ' · ${formatWhole(session.volumeKg)} kg lifted' : ''}'
                            '${session.cardioMinutes > 0 ? ' · ${session.cardioMinutes} min cardio' : ''}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _confirmDelete(context, ref, session),
                    tooltip: 'Delete workout',
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: AppColors.faint,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// One replacement to choose from. The picture comes first, since people
/// recognize a movement by how it looks before they know its name.
class _SwapOption extends StatelessWidget {
  final Exercise option;
  final bool tooHard;
  final VoidCallback onTap;

  const _SwapOption({
    required this.option,
    required this.tooHard,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExerciseDemo(
              exerciseId: option.id,
              hasDemo: option.hasDemo,
              width: 140,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.name,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (tooHard) ...[
                    const SizedBox(height: 3),
                    const Text(
                      'Harder than you said you can do now',
                      style: TextStyle(color: AppColors.accent, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    option.cue,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.35,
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
