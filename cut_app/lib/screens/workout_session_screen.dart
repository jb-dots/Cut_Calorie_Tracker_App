import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/workout.dart';
import '../models/workout_log.dart';
import '../providers/calorie_provider.dart';
import '../providers/reminder_provider.dart' show notificationsProvider;
import '../providers/workout_provider.dart';
import '../services/notification_service.dart' show AppNotifications;
import '../services/progression.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/labeled_field.dart';

/// One set being filled in.
class _SetEntry {
  final TextEditingController weight;
  final TextEditingController reps;
  bool done = false;

  _SetEntry({String weight = '', String reps = ''})
      : weight = TextEditingController(text: weight),
        reps = TextEditingController(text: reps);

  void dispose() {
    weight.dispose();
    reps.dispose();
  }
}

/// Logs one workout: the weight and reps of every set, with what the user did
/// last time shown for reference.
class WorkoutSessionScreen extends ConsumerStatefulWidget {
  final RoutineDay day;

  const WorkoutSessionScreen({super.key, required this.day});

  @override
  ConsumerState<WorkoutSessionScreen> createState() =>
      _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends ConsumerState<WorkoutSessionScreen>
    with WidgetsBindingObserver {
  late final List<List<_SetEntry>> _entries;
  late final List<LoggedExercise?> _last;
  bool _saving = false;

  /// Seconds of rest left, and how long the "rest is over" message stays.
  int _restLeft = 0;
  int _overFor = 0;
  Timer? _restTimer;

  /// When the rest ends. The countdown is worked out from this and the clock,
  /// not by counting ticks, so it stays right when the phone sleeps.
  DateTime? _restEndsAt;

  /// The app left the screen during the rest, so a notification was set to
  /// tell the user, and the bell is not rung again on return.
  bool _awayDuringRest = false;
  bool _askedToNotify = false;
  // Read now: ref cannot be used once the screen is being taken down.
  late final AppNotifications _notifications;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notifications = ref.read(notificationsProvider);
    final sessions = ref.read(sessionsProvider);
    _last = [
      for (final e in widget.day.exercises) lastTime(sessions, e.exerciseId),
    ];
    _entries = [
      for (final (i, e) in widget.day.exercises.indexed)
        [
          if (e.isCardio)
            // The planned time, so that doing it is one tick.
            _SetEntry(reps: '${e.minutes}')
          else
            for (var s = 0; s < e.sets; s++)
              // Start from the weight used last time.
              _SetEntry(weight: _startingWeight(_last[i], s)),
        ],
    ];
  }

  static String _startingWeight(LoggedExercise? last, int setIndex) {
    if (last == null) return '';
    final sets = last.sets;
    final weight =
        sets[setIndex < sets.length ? setIndex : sets.length - 1].weightKg;
    return weight > 0 ? formatAmount(weight) : '';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restTimer?.cancel();
    _notifications.cancelRestOver();
    for (final sets in _entries) {
      for (final entry in sets) {
        entry.dispose();
      }
    }
    super.dispose();
  }

  bool get _anyDone => _entries.any((sets) => sets.any((s) => s.done));

  void _toggle(_SetEntry entry) {
    final reps = int.tryParse(entry.reps.text.trim());
    if (!entry.done && (reps == null || reps <= 0)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Enter the reps first.')));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => entry.done = !entry.done);
    if (entry.done) {
      _startRestAfter(entry);
    } else {
      _stopRest();
    }
  }

  /// Rest between sets. Cardio has no sets, and nothing follows the last one.
  void _startRestAfter(_SetEntry entry) {
    for (final (i, sets) in _entries.indexed) {
      if (!sets.contains(entry)) continue;
      final exercise = widget.day.exercises[i];
      final allDone = _entries.every((s) => s.every((e) => e.done));
      if (exercise.isCardio || allDone) return;
      _startRest(exercise.restSeconds);
      return;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final end = _restEndsAt;
    if (state == AppLifecycleState.paused && end != null) {
      // The app is no longer on screen: let a notification say when rest ends.
      _awayDuringRest = true;
      _notifications.scheduleRestOver(end);
    } else if (state == AppLifecycleState.resumed) {
      // Timers stand still while the phone sleeps, so catch up first.
      _tick();
      _notifications.cancelRestOver();
      if (_restEndsAt != null) _awayDuringRest = false;
    }
  }

  void _startRest(int seconds) {
    _restTimer?.cancel();
    _restEndsAt = clock.now().add(Duration(seconds: seconds));
    _awayDuringRest = false;
    setState(() {
      _restLeft = seconds;
      _overFor = 0;
    });
    _restTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (!_askedToNotify) {
      // Android 13 and up ask the user the first time.
      _askedToNotify = true;
      _notifications.requestPermission();
    }
  }

  void _tick() {
    if (!mounted) return;
    var ring = false;
    setState(() {
      final end = _restEndsAt;
      if (end != null) {
        final left = (end.difference(clock.now()).inMilliseconds / 1000).ceil();
        if (left > 0) {
          _restLeft = left;
          return;
        }
        // Time is up. If the app was away, the notification has said so.
        _restEndsAt = null;
        _restLeft = 0;
        _overFor = 4;
        ring = !_awayDuringRest;
        _awayDuringRest = false;
      } else if (_overFor > 0) {
        _overFor--;
      }
      if (_restLeft == 0 && _overFor == 0) _restTimer?.cancel();
    });
    if (ring) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    }
  }

  void _stopRest() {
    _restTimer?.cancel();
    _restEndsAt = null;
    _awayDuringRest = false;
    _notifications.cancelRestOver();
    setState(() {
      _restLeft = 0;
      _overFor = 0;
    });
  }

  void _adjustRest(int seconds) {
    // Adding time after the bell starts a fresh rest.
    if (_restLeft == 0) return _startRest(seconds.clamp(5, 600));
    final left = (_restLeft + seconds).clamp(1, 600);
    _restEndsAt = clock.now().add(Duration(seconds: left));
    setState(() => _restLeft = left);
  }

  Future<void> _finish() async {
    final exercises = <LoggedExercise>[];
    for (final (i, planned) in widget.day.exercises.indexed) {
      final sets = [
        for (final entry in _entries[i])
          if (entry.done)
            LoggedSet(
              weightKg: (parseAmount(entry.weight.text) ?? 0).clamp(0, 1000),
              reps: int.parse(entry.reps.text.trim()),
            ),
      ];
      if (sets.isNotEmpty) {
        exercises.add(LoggedExercise(
          exerciseId: planned.exerciseId,
          name: planned.name,
          sets: sets,
          cardio: planned.isCardio,
        ));
      }
    }
    if (exercises.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            const SnackBar(content: Text('Tick off at least one set.')));
      return;
    }

    setState(() => _saving = true);
    final now = ref.read(clockProvider)();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(sessionsProvider.notifier).add(WorkoutSession(
          id: now.microsecondsSinceEpoch,
          finishedAt: now,
          dayName: widget.day.name,
          exercises: exercises,
        ));
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Workout saved.')));
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Leave this workout?'),
        content: const Text('The sets you ticked off will not be saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep going'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_anyDone || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave()) navigator.pop();
      },
      child: Scaffold(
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
                          tooltip: 'Close',
                          icon: const Icon(Icons.close),
                          color: AppColors.text,
                        ),
                        Expanded(
                          child: Text(
                            widget.day.name.toUpperCase(),
                            style: const TextStyle(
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
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      children: [
                        for (final (i, e) in widget.day.exercises.indexed) ...[
                          _ExerciseLog(
                            exercise: e,
                            last: _last[i],
                            sets: _entries[i],
                            onToggle: _toggle,
                            onEdited: (entry) =>
                                setState(() => entry.done = false),
                            onAddSet: () =>
                                setState(() => _entries[i].add(_SetEntry())),
                            onRemoveSet: _entries[i].length <= 1
                                ? null
                                : () => setState(
                                    () => _entries[i].removeLast().dispose()),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                  if (_restLeft > 0 || _overFor > 0)
                    _RestBar(
                      secondsLeft: _restLeft,
                      onAdjust: _adjustRest,
                      onSkip: _stopRest,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: ElevatedButton(
                      onPressed: _saving ? null : _finish,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.background,
                        disabledBackgroundColor: AppColors.border,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'FINISH WORKOUT',
                        style: TextStyle(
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
}

/// The countdown shown between sets.
class _RestBar extends StatelessWidget {
  final int secondsLeft;
  final ValueChanged<int> onAdjust;
  final VoidCallback onSkip;

  const _RestBar({
    required this.secondsLeft,
    required this.onAdjust,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final over = secondsLeft == 0;
    final time =
        '${secondsLeft ~/ 60}:${(secondsLeft % 60).toString().padLeft(2, '0')}';
    // Compact buttons, so that the time and all three fit on one line.
    final button = TextButton.styleFrom(
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Container(
      key: const ValueKey('rest-bar'),
      // As wide as the button below it, however the contents wrap.
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: over ? AppColors.accent : AppColors.border),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_outlined,
                  size: 20, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                over ? 'Rest over. Next set!' : 'REST  $time',
                style: TextStyle(
                  fontFamily: over ? null : 'BebasNeue',
                  color: over ? AppColors.accent : AppColors.text,
                  fontSize: over ? 15 : 24,
                  fontWeight: over ? FontWeight.w500 : FontWeight.normal,
                  letterSpacing: over ? 0 : 1.2,
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => onAdjust(-15),
                style: button,
                child: const Text('-15s'),
              ),
              TextButton(
                onPressed: () => onAdjust(15),
                style: button,
                child: const Text('+15s'),
              ),
              TextButton(
                onPressed: onSkip,
                style: button.copyWith(
                  foregroundColor:
                      const WidgetStatePropertyAll(AppColors.muted),
                ),
                child: Text(over ? 'Dismiss' : 'Skip'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExerciseLog extends StatelessWidget {
  final RoutineExercise exercise;
  final LoggedExercise? last;
  final List<_SetEntry> sets;
  final ValueChanged<_SetEntry> onToggle;
  final ValueChanged<_SetEntry> onEdited;
  final VoidCallback onAddSet;
  final VoidCallback? onRemoveSet;

  const _ExerciseLog({
    required this.exercise,
    required this.last,
    required this.sets,
    required this.onToggle,
    required this.onEdited,
    required this.onAddSet,
    required this.onRemoveSet,
  });

  @override
  Widget build(BuildContext context) {
    final timed = exercise.isTimed;
    final cardio = exercise.isCardio;
    final last = this.last;
    final suggestion = suggestedWeightKg(last, exercise);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            exercise.name,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            cardio
                ? 'Goal: ${exercise.minutes} minutes, easy pace'
                : 'Goal: ${exercise.sets} × ${exercise.reps}'
                    '${timed ? '' : ' reps'}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          if (last != null) ...[
            const SizedBox(height: 2),
            Text(
              'Last time: ${describeSets(last, timed: timed)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
          if (suggestion != null) ...[
            const SizedBox(height: 2),
            Text(
              'You hit the top of the range. Try ${formatAmount(suggestion)} '
              'kg today.',
              style: const TextStyle(color: AppColors.accent, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          for (final (i, entry) in sets.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontFamily: 'BebasNeue',
                        color: AppColors.accent,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  if (!timed && !cardio) ...[
                    Expanded(child: _numberField(entry.weight, 'kg', entry)),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: _numberField(
                      entry.reps,
                      cardio ? 'minutes' : (timed ? 'seconds' : 'reps'),
                      entry,
                      whole: true,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Checkbox(
                    value: entry.done,
                    onChanged: (_) => onToggle(entry),
                    activeColor: AppColors.accent,
                    checkColor: AppColors.background,
                    side: const BorderSide(color: AppColors.muted, width: 1.5),
                  ),
                ],
              ),
            ),
          if (!cardio)
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: onAddSet,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add set'),
                ),
                if (onRemoveSet != null)
                  TextButton(
                    onPressed: onRemoveSet,
                    style:
                        TextButton.styleFrom(foregroundColor: AppColors.muted),
                    child: const Text('Remove last'),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String hint,
    _SetEntry entry, {
    bool whole = false,
  }) {
    return TextField(
      controller: controller,
      // Editing a set that was ticked off means it needs ticking again.
      onChanged: (_) {
        if (entry.done) onEdited(entry);
      },
      keyboardType: TextInputType.numberWithOptions(decimal: !whole),
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.text),
      decoration: appInputDecoration(hint),
    );
  }
}
