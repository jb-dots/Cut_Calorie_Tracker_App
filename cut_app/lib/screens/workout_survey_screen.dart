import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/workout.dart';
import '../providers/workout_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/question_step.dart';

enum _Step {
  goal,
  experience,
  setting,
  ability,
  days,
  minutes,
  cardio,
  limitations,
}

/// The questions behind the workout routine, one at a time. Saves the new
/// routine and closes when the last one is answered.
class WorkoutSurveyScreen extends ConsumerStatefulWidget {
  /// Answers to start from, when redoing the survey.
  final WorkoutSurvey? initial;

  const WorkoutSurveyScreen({super.key, this.initial});

  @override
  ConsumerState<WorkoutSurveyScreen> createState() =>
      _WorkoutSurveyScreenState();
}

class _WorkoutSurveyScreenState extends ConsumerState<WorkoutSurveyScreen> {
  _Step _step = _Step.goal;
  TrainingGoal? _goal;
  Experience? _experience;
  Setting? _setting;
  Ability? _pushUps;
  Ability? _squats;
  Ability? _pullUps;
  CardioAmount? _cardio;
  CardioPref _cardioPref = CardioPref.any;
  Ability? _jogging;
  int? _days;
  int? _minutes;
  Set<Limitation> _limitations = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) return;
    _goal = initial.goal;
    _experience = initial.experience;
    _setting = initial.setting;
    _pushUps = initial.pushUps;
    _squats = initial.squats;
    _pullUps = initial.pullUps;
    _cardio = initial.cardio;
    _cardioPref = initial.cardioPref;
    _jogging = initial.jogging;
    _days = initial.daysPerWeek;
    _minutes = initial.minutes;
    _limitations = {...initial.limitations};
  }

  bool get _isAnswered => switch (_step) {
        _Step.goal => _goal != null,
        _Step.experience => _experience != null,
        _Step.setting => _setting != null,
        _Step.ability => _pushUps != null &&
            _squats != null &&
            (_setting != Setting.gym || _pullUps != null),
        _Step.days => _days != null,
        _Step.minutes => _minutes != null,
        _Step.cardio =>
          _cardio != null && (_cardio == CardioAmount.none || _jogging != null),
        _Step.limitations => true,
      };

  bool get _isLast => _step == _Step.values.last;

  void _move(int steps) => setState(() {
        _step = _Step.values[_step.index + steps];
        // Suggest an amount that suits the goal, which they can change.
        if (_step == _Step.cardio && _cardio == null) {
          _cardio = switch (_goal) {
            TrainingGoal.fatLoss => CardioAmount.regular,
            TrainingGoal.general => CardioAmount.light,
            _ => CardioAmount.light,
          };
        }
      });

  Future<void> _next() async {
    if (!_isLast) return _move(1);

    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    await ref.read(routineProvider.notifier).createFrom(WorkoutSurvey(
          goal: _goal!,
          experience: _experience!,
          setting: _setting!,
          daysPerWeek: _days!,
          minutes: _minutes!,
          limitations: _limitations,
          pushUps: _pushUps!,
          squats: _squats!,
          // Only asked at the gym, where there is a bar. Otherwise it changes
          // nothing, so any answer will do.
          pullUps: _pullUps ?? Ability.none,
          cardio: _cardio!,
          cardioPref: _cardioPref,
          // Only asked when there is cardio, where it decides between jogging
          // and walking.
          jogging: _jogging ?? Ability.some,
          // What they rejected before stays rejected.
          avoided: widget.initial?.avoided ?? const {},
        ));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isFirst = _step == _Step.goal;
    return PopScope(
      // The phone's back button goes to the previous question.
      canPop: isFirst,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _move(-1);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  _buildProgress(isFirst),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      padding: const EdgeInsets.all(20),
                      child: SizedBox(
                        width: double.infinity,
                        child: _buildStep(),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: ElevatedButton(
                      onPressed: _isAnswered && !_saving ? _next : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.background,
                        disabledBackgroundColor: AppColors.border,
                        disabledForegroundColor: AppColors.faint,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        switch (_step) {
                          _Step.limitations when _limitations.isEmpty =>
                            'NONE, BUILD MY ROUTINE',
                          _Step.limitations => 'BUILD MY ROUTINE',
                          _ => 'NEXT',
                        },
                        style: const TextStyle(
                          fontFamily: 'BebasNeue',
                          fontSize: 18,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress(bool isFirst) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
      child: Row(
        children: [
          IconButton(
            // On the first question, back leaves the survey.
            onPressed: _saving
                ? null
                : isFirst
                    ? () => Navigator.of(context).pop()
                    : () => _move(-1),
            tooltip: 'Back',
            icon: Icon(isFirst ? Icons.close : Icons.arrow_back),
            color: AppColors.text,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (_step.index + 1) / _Step.values.length),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: AppColors.accent,
                backgroundColor: AppColors.border,
                semanticsLabel: 'Survey progress',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep() {
    return switch (_step) {
      _Step.goal => QuestionStep(
          title: 'What do you want from training?',
          subtitle: 'This sets your reps, sets, and rest times.',
          children: [
            for (final goal in TrainingGoal.values)
              ChoiceCard(
                icon: switch (goal) {
                  TrainingGoal.strength => Icons.fitness_center,
                  TrainingGoal.muscle => Icons.accessibility_new,
                  TrainingGoal.fatLoss => Icons.local_fire_department,
                  TrainingGoal.general => Icons.favorite_border,
                },
                label: goal.label,
                details: goal.details,
                selected: _goal == goal,
                onTap: () => setState(() => _goal = goal),
              ),
          ],
        ),
      _Step.experience => QuestionStep(
          title: 'How experienced are you?',
          subtitle: 'Beginners get simpler exercises and fewer sets.',
          children: [
            for (final level in Experience.values)
              ChoiceCard(
                icon: switch (level) {
                  Experience.beginner => Icons.signal_cellular_alt_1_bar,
                  Experience.intermediate => Icons.signal_cellular_alt_2_bar,
                  Experience.advanced => Icons.signal_cellular_alt,
                },
                label: level.label,
                details: level.details,
                selected: _experience == level,
                onTap: () => setState(() => _experience = level),
              ),
          ],
        ),
      _Step.setting => QuestionStep(
          title: 'Where will you train?',
          subtitle: 'Only exercises you can actually do will be used.',
          children: [
            for (final setting in Setting.values)
              ChoiceCard(
                icon: switch (setting) {
                  Setting.bodyweight => Icons.self_improvement,
                  Setting.dumbbells => Icons.home_outlined,
                  Setting.gym => Icons.store_mall_directory_outlined,
                },
                label: setting.label,
                details: setting.details,
                selected: _setting == setting,
                onTap: () => setState(() => _setting = setting),
              ),
          ],
        ),
      _Step.ability => QuestionStep(
          title: 'What can you do right now?',
          subtitle: 'No wrong answers. This picks exercises you can do '
              'comfortably, and easier versions where you need them.',
          children: [
            _AbilityQuestion(
              question: 'How many push-ups in a row?',
              benchmark: Benchmark.pushUp,
              selected: _pushUps,
              onChanged: (value) => setState(() => _pushUps = value),
            ),
            _AbilityQuestion(
              question: 'How many full bodyweight squats?',
              benchmark: Benchmark.squat,
              selected: _squats,
              onChanged: (value) => setState(() => _squats = value),
            ),
            if (_setting == Setting.gym)
              _AbilityQuestion(
                question: 'How many pull-ups?',
                benchmark: Benchmark.pullUp,
                selected: _pullUps,
                onChanged: (value) => setState(() => _pullUps = value),
              ),
          ],
        ),
      _Step.days => QuestionStep(
          title: 'How many days a week?',
          subtitle: 'Choose what you can keep up. Consistency beats volume.',
          children: [
            _NumberChoices(
              values: const [2, 3, 4, 5, 6],
              selected: _days,
              suffix: 'days',
              onChanged: (value) => setState(() => _days = value),
            ),
          ],
        ),
      _Step.minutes => QuestionStep(
          title: 'How long is each session?',
          subtitle: 'Shorter sessions get fewer exercises, not rushed ones.',
          children: [
            _NumberChoices(
              values: const [30, 45, 60, 90],
              selected: _minutes,
              suffix: 'min',
              onChanged: (value) => setState(() => _minutes = value),
            ),
          ],
        ),
      _Step.cardio => QuestionStep(
          title: 'Want some cardio too?',
          subtitle: 'Walking, jogging, cycling, and more, added to your '
              'routine. Good for your heart, and for burning more.',
          children: [
            for (final amount in CardioAmount.values)
              ChoiceCard(
                icon: switch (amount) {
                  CardioAmount.none => Icons.block,
                  CardioAmount.light => Icons.directions_walk,
                  CardioAmount.regular => Icons.directions_run,
                },
                label: amount.label,
                details: amount.details,
                selected: _cardio == amount,
                onTap: () => setState(() => _cardio = amount),
              ),
            if (_cardio != null && _cardio != CardioAmount.none) ...[
              const SizedBox(height: 8),
              _ChipQuestion<CardioPref>(
                question: 'What do you like most?',
                values: CardioPref.values,
                label: (pref) => pref.label,
                selected: _cardioPref,
                onChanged: (value) => setState(() => _cardioPref = value),
              ),
              _AbilityQuestion(
                question: 'How long can you jog without stopping?',
                benchmark: Benchmark.jog,
                selected: _jogging,
                onChanged: (value) => setState(() => _jogging = value),
              ),
            ],
          ],
        ),
      _Step.limitations => QuestionStep(
          title: 'Anything that hurts?',
          subtitle: 'Exercises that load these areas are left out. Pick all '
              'that apply, or none.',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final limitation in Limitation.values)
                  FilterChip(
                    label: Text(limitation.label),
                    selected: _limitations.contains(limitation),
                    showCheckmark: false,
                    selectedColor: AppColors.accent.withValues(alpha: 0.2),
                    backgroundColor: AppColors.surface,
                    side: BorderSide(
                      color: _limitations.contains(limitation)
                          ? AppColors.accent
                          : AppColors.border,
                    ),
                    labelStyle: const TextStyle(color: AppColors.text),
                    onSelected: (on) => setState(() {
                      _limitations = {
                        for (final l in _limitations)
                          if (l != limitation) l,
                        if (on) limitation,
                      };
                    }),
                  ),
              ],
            ),
          ],
        ),
    };
  }
}

/// A row of numbers to pick one from.
class _NumberChoices extends StatelessWidget {
  final List<int> values;
  final int? selected;
  final String suffix;
  final ValueChanged<int> onChanged;

  const _NumberChoices({
    required this.values,
    required this.selected,
    required this.suffix,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final value in values)
          Semantics(
            button: true,
            selected: value == selected,
            child: Material(
              color: value == selected
                  ? AppColors.accent.withValues(alpha: 0.12)
                  : AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color:
                      value == selected ? AppColors.accent : AppColors.border,
                  width: 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(value),
                child: SizedBox(
                  width: 84,
                  height: 84,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$value',
                        style: TextStyle(
                          fontFamily: 'BebasNeue',
                          fontSize: 34,
                          height: 1,
                          color: value == selected
                              ? AppColors.accent
                              : AppColors.text,
                        ),
                      ),
                      Text(
                        suffix,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A question with a row of single-choice chips.
class _ChipQuestion<T> extends StatelessWidget {
  final String question;
  final List<T> values;
  final String Function(T) label;
  final T? selected;
  final ValueChanged<T> onChanged;

  const _ChipQuestion({
    required this.question,
    required this.values,
    required this.label,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in values)
                ChoiceChip(
                  label: Text(label(value)),
                  selected: selected == value,
                  showCheckmark: false,
                  selectedColor: AppColors.accent.withValues(alpha: 0.2),
                  backgroundColor: AppColors.surface,
                  side: BorderSide(
                    color:
                        selected == value ? AppColors.accent : AppColors.border,
                  ),
                  labelStyle: const TextStyle(color: AppColors.text),
                  onSelected: (_) => onChanged(value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One benchmark question with its four answers.
class _AbilityQuestion extends StatelessWidget {
  final String question;
  final Benchmark benchmark;
  final Ability? selected;
  final ValueChanged<Ability> onChanged;

  const _AbilityQuestion({
    required this.question,
    required this.benchmark,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => _ChipQuestion<Ability>(
        question: question,
        values: Ability.values,
        label: (ability) => abilityLabel(benchmark, ability),
        selected: selected,
        onChanged: onChanged,
      );
}
