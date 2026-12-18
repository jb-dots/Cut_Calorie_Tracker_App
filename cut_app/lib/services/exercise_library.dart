import '../models/workout.dart';

/// The kind of movement an exercise trains. Routines are built by asking for
/// a pattern, not a specific exercise.
enum Pattern {
  squat,
  hinge,
  lunge,
  horizontalPush,
  verticalPush,
  horizontalPull,
  verticalPull,
  chestIsolation,
  sideDelt,
  rearDelt,
  biceps,
  triceps,
  calves,
  core,
  quadIsolation,
  hamstringIsolation,
  glutes,
  cardio,
}

/// What a cardio exercise feels like, for matching what the user prefers.
enum CardioKind { walk, run, bike, other }

extension PatternX on Pattern {
  /// Big multi-joint lifts get more sets, heavier reps, and longer rests.
  bool get isCompound => switch (this) {
        Pattern.squat ||
        Pattern.hinge ||
        Pattern.lunge ||
        Pattern.horizontalPush ||
        Pattern.verticalPush ||
        Pattern.horizontalPull ||
        Pattern.verticalPull =>
          true,
        _ => false,
      };
}

class Exercise {
  final String id;
  final String name;
  final Pattern pattern;

  /// The least equipment this exercise needs.
  final Setting needs;

  /// Body parts that this exercise loads enough to avoid when they hurt.
  final Set<Limitation> stresses;

  /// Easy to learn and hard to get wrong.
  final bool beginnerFriendly;

  /// Done for minutes at an easy pace, not in sets and reps.
  bool get isCardio => pattern == Pattern.cardio;

  /// Measured in seconds instead of reps.
  final bool timed;
  final String cue;

  /// Whether `assets/exercises/<id>_0.jpg` and `_1.jpg` (start and end of the
  /// movement) are bundled.
  final bool hasDemo;

  /// The survey move that shows whether someone can do this exercise, and the
  /// range of answers it suits. An easier version stops at [maxAbility] so
  /// that it is not given to someone who has outgrown it.
  final Benchmark? benchmark;
  final Ability minAbility;
  final Ability maxAbility;

  /// For cardio only.
  final CardioKind? cardioKind;

  const Exercise(
    this.id,
    this.name,
    this.pattern,
    this.needs,
    this.cue, {
    this.stresses = const {},
    this.beginnerFriendly = false,
    this.timed = false,
    this.hasDemo = true,
    this.benchmark,
    this.minAbility = Ability.none,
    this.maxAbility = Ability.many,
    this.cardioKind,
  });

  /// Whether the user can do this now, going by their survey answers.
  bool suits(WorkoutSurvey survey) {
    final benchmark = this.benchmark;
    if (benchmark == null) return true;
    final ability = survey.abilityFor(benchmark);
    return ability.index >= minAbility.index &&
        ability.index <= maxAbility.index;
  }

  /// Whether the user said they cannot do this yet.
  bool tooHardFor(WorkoutSurvey survey) {
    final benchmark = this.benchmark;
    return benchmark != null &&
        survey.abilityFor(benchmark).index < minAbility.index;
  }
}

/// Within a pattern, earlier is preferred.
const exerciseLibrary = <Exercise>[
  // Squat
  Exercise('leg_press', 'Leg press', Pattern.squat, Setting.gym,
      'Feet shoulder-width, lower until knees are bent about 90°, press up.',
      beginnerFriendly: true),
  Exercise(
      'back_squat',
      'Barbell back squat',
      Pattern.squat,
      Setting.gym,
      'Brace your core, sit down between your hips, drive up through your '
          'mid-foot.',
      stresses: {Limitation.knees, Limitation.lowerBack}),
  Exercise('goblet_squat', 'Goblet squat', Pattern.squat, Setting.dumbbells,
      'Hold one dumbbell at your chest, elbows inside your knees, chest tall.',
      beginnerFriendly: true),
  Exercise(
      'box_squat',
      'Squat to a chair',
      Pattern.squat,
      Setting.bodyweight,
      'Sit back until you touch the chair lightly, then stand up without '
          'rocking.',
      beginnerFriendly: true,
      benchmark: Benchmark.squat,
      maxAbility: Ability.few),
  Exercise(
      'bodyweight_squat',
      'Bodyweight squat',
      Pattern.squat,
      Setting.bodyweight,
      'Feet shoulder-width, sit down and back, chest tall, stand up fully.',
      beginnerFriendly: true,
      benchmark: Benchmark.squat,
      minAbility: Ability.few),

  // Hinge
  Exercise('rdl', 'Romanian deadlift', Pattern.hinge, Setting.gym,
      'Soft knees, push your hips back, bar close to your legs, flat back.',
      stresses: {Limitation.lowerBack}),
  Exercise(
      'db_rdl',
      'Dumbbell Romanian deadlift',
      Pattern.hinge,
      Setting.dumbbells,
      'Soft knees, push your hips back, dumbbells slide down your thighs.',
      beginnerFriendly: true,
      stresses: {Limitation.lowerBack}),
  Exercise('deadlift', 'Deadlift', Pattern.hinge, Setting.gym,
      'Bar over mid-foot, brace, push the floor away, stand tall.',
      stresses: {Limitation.lowerBack}),

  // Lunge
  Exercise(
      'split_squat',
      'Dumbbell split squat',
      Pattern.lunge,
      Setting.dumbbells,
      'Long stance, drop your back knee straight down, front heel stays '
          'planted.',
      stresses: {Limitation.knees},
      benchmark: Benchmark.squat,
      minAbility: Ability.few),
  Exercise(
      'step_up',
      'Dumbbell step-up',
      Pattern.lunge,
      Setting.dumbbells,
      'Whole foot on the step, drive through the front heel, control the way '
          'down.',
      beginnerFriendly: true),
  Exercise(
      'reverse_lunge',
      'Reverse lunge',
      Pattern.lunge,
      Setting.bodyweight,
      'Step back, lower until both knees are bent, push through the front '
          'foot.',
      beginnerFriendly: true,
      stresses: {Limitation.knees},
      benchmark: Benchmark.squat,
      minAbility: Ability.few),

  // Horizontal push
  Exercise(
      'machine_chest_press',
      'Machine chest press',
      Pattern.horizontalPush,
      Setting.gym,
      'Handles at mid-chest, press out without locking your elbows.',
      beginnerFriendly: true),
  Exercise(
      'bench_press',
      'Barbell bench press',
      Pattern.horizontalPush,
      Setting.gym,
      'Shoulder blades pinched back, lower to mid-chest, press up.',
      stresses: {Limitation.shoulders, Limitation.wrists}),
  Exercise(
      'db_bench',
      'Dumbbell bench press',
      Pattern.horizontalPush,
      Setting.dumbbells,
      'Elbows about 45° from your body, lower to chest level, press up.',
      beginnerFriendly: true,
      stresses: {Limitation.shoulders}),
  Exercise(
      'incline_push_up',
      'Incline push-up (hands on a counter or table)',
      Pattern.horizontalPush,
      Setting.bodyweight,
      'Hands on a sturdy raised surface, body in one line, lower your chest '
          'to it and press away. The higher the surface, the easier it is.',
      beginnerFriendly: true,
      stresses: {Limitation.wrists},
      benchmark: Benchmark.pushUp,
      maxAbility: Ability.few),
  Exercise('push_up', 'Push-up', Pattern.horizontalPush, Setting.bodyweight,
      'Body in one line, lower your chest to the floor, press away.',
      beginnerFriendly: true,
      stresses: {Limitation.wrists},
      benchmark: Benchmark.pushUp,
      minAbility: Ability.few),

  // Vertical push
  Exercise(
      'machine_shoulder_press',
      'Machine shoulder press',
      Pattern.verticalPush,
      Setting.gym,
      'Press straight up, ribs down, do not shrug.',
      beginnerFriendly: true,
      stresses: {Limitation.shoulders}),
  Exercise(
      'db_shoulder_press',
      'Dumbbell shoulder press',
      Pattern.verticalPush,
      Setting.dumbbells,
      'Start at ear level, press up and slightly in, ribs down.',
      beginnerFriendly: true,
      stresses: {Limitation.shoulders}),
  Exercise(
      'overhead_press',
      'Barbell overhead press',
      Pattern.verticalPush,
      Setting.gym,
      'Squeeze your glutes, press the bar up past your face, head through at '
          'the top.',
      stresses: {Limitation.shoulders, Limitation.lowerBack}),
  Exercise(
      'pike_push_up',
      'Pike push-up',
      Pattern.verticalPush,
      Setting.bodyweight,
      'Hips high, lower the top of your head toward the floor, press back up.',
      stresses: {Limitation.shoulders, Limitation.wrists},
      hasDemo: false,
      benchmark: Benchmark.pushUp,
      minAbility: Ability.some),

  // Horizontal pull
  Exercise('seated_row', 'Seated cable row', Pattern.horizontalPull,
      Setting.gym, 'Chest tall, pull to your belly, squeeze, return slowly.',
      beginnerFriendly: true),
  Exercise('barbell_row', 'Barbell row', Pattern.horizontalPull, Setting.gym,
      'Hinge forward with a flat back, pull the bar to your lower ribs.',
      stresses: {Limitation.lowerBack}),
  Exercise(
      'db_row',
      'One-arm dumbbell row',
      Pattern.horizontalPull,
      Setting.dumbbells,
      'Hand and knee on a bench, pull your elbow toward your hip.',
      beginnerFriendly: true),
  Exercise(
      'inverted_row',
      'Inverted row (under a sturdy table)',
      Pattern.horizontalPull,
      Setting.bodyweight,
      'Body straight, pull your chest to the edge, squeeze your shoulder '
          'blades.',
      beginnerFriendly: true),

  // Vertical pull
  Exercise('lat_pulldown', 'Lat pulldown', Pattern.verticalPull, Setting.gym,
      'Pull the bar to your upper chest, elbows down and back.',
      beginnerFriendly: true),
  Exercise(
      'pull_up',
      'Pull-up or chin-up',
      Pattern.verticalPull,
      Setting.gym,
      'Start from a full hang, pull your chest toward the bar. Use a band or '
          'assisted machine if needed.',
      stresses: {Limitation.shoulders},
      benchmark: Benchmark.pullUp,
      minAbility: Ability.few),
  Exercise(
      'db_pullover',
      'Dumbbell pullover',
      Pattern.verticalPull,
      Setting.dumbbells,
      'Lie across a bench, arc the dumbbell back over your head, pull it back '
          'over your chest.',
      stresses: {Limitation.shoulders}),

  // Chest isolation
  Exercise('pec_deck', 'Pec deck', Pattern.chestIsolation, Setting.gym,
      'Slight bend in the elbows, bring the handles together, pause.',
      beginnerFriendly: true),
  Exercise('cable_fly', 'Cable fly', Pattern.chestIsolation, Setting.gym,
      'Hug a big tree, squeeze your chest at the middle.',
      stresses: {Limitation.shoulders}),
  Exercise('db_fly', 'Dumbbell fly', Pattern.chestIsolation, Setting.dumbbells,
      'Soft elbows, open wide to chest level, bring them back together.',
      stresses: {Limitation.shoulders}),

  // Side delts
  Exercise(
      'lateral_raise',
      'Dumbbell lateral raise',
      Pattern.sideDelt,
      Setting.dumbbells,
      'Lead with your elbows, raise to shoulder height, lower slowly.',
      beginnerFriendly: true),
  Exercise(
      'cable_lateral_raise',
      'Cable lateral raise',
      Pattern.sideDelt,
      Setting.gym,
      'Lead with your elbow, raise to shoulder height, lower slowly.',
      beginnerFriendly: true),

  // Rear delts
  Exercise('face_pull', 'Face pull', Pattern.rearDelt, Setting.gym,
      'Pull the rope to your forehead, elbows high, squeeze your rear delts.',
      beginnerFriendly: true),
  Exercise(
      'rear_delt_fly',
      'Bent-over dumbbell reverse fly',
      Pattern.rearDelt,
      Setting.dumbbells,
      'Hinge forward, open your arms out to the sides, squeeze your upper '
          'back.',
      beginnerFriendly: true),
  Exercise('prone_y', 'Prone Y raise', Pattern.rearDelt, Setting.bodyweight,
      'Lie face down, raise your arms in a Y with thumbs up, hold briefly.',
      beginnerFriendly: true, hasDemo: false),

  // Biceps
  Exercise('db_curl', 'Dumbbell curl', Pattern.biceps, Setting.dumbbells,
      'Elbows by your sides, curl up, lower for a slow count of three.',
      beginnerFriendly: true),
  Exercise('barbell_curl', 'Barbell or EZ-bar curl', Pattern.biceps,
      Setting.gym, 'Elbows by your sides, no swinging, lower slowly.',
      stresses: {Limitation.wrists}),
  Exercise('hammer_curl', 'Hammer curl', Pattern.biceps, Setting.dumbbells,
      'Palms facing in, elbows by your sides, curl up slowly.',
      beginnerFriendly: true),

  // Triceps
  Exercise('pushdown', 'Triceps pushdown', Pattern.triceps, Setting.gym,
      'Elbows pinned to your sides, push down until your arms are straight.',
      beginnerFriendly: true),
  Exercise(
      'overhead_extension',
      'Overhead dumbbell extension',
      Pattern.triceps,
      Setting.dumbbells,
      'Hold one dumbbell overhead, lower behind your head, press back up.',
      stresses: {Limitation.shoulders}),
  Exercise(
      'close_push_up',
      'Close-grip push-up',
      Pattern.triceps,
      Setting.bodyweight,
      'Hands under your shoulders, elbows brushing your ribs on the way down.',
      stresses: {Limitation.wrists},
      benchmark: Benchmark.pushUp,
      minAbility: Ability.some),

  // Calves
  Exercise(
      'calf_raise',
      'Standing calf raise',
      Pattern.calves,
      Setting.bodyweight,
      'Rise onto your toes, pause at the top, lower below the step if you can.',
      beginnerFriendly: true),

  // Core
  Exercise('plank', 'Plank', Pattern.core, Setting.bodyweight,
      'Forearms down, body in one line, squeeze your glutes and abs.',
      beginnerFriendly: true, timed: true),
  Exercise('dead_bug', 'Dead bug', Pattern.core, Setting.bodyweight,
      'Lower back flat on the floor, move opposite arm and leg slowly.',
      beginnerFriendly: true),
  Exercise('hanging_knee_raise', 'Hanging knee raise', Pattern.core,
      Setting.gym, 'Hang from a bar, curl your knees up without swinging.',
      stresses: {Limitation.shoulders, Limitation.wrists}),
  Exercise('side_plank', 'Side plank', Pattern.core, Setting.bodyweight,
      'Elbow under your shoulder, hips high, hold each side.',
      timed: true),

  // Quads and hamstrings
  Exercise('leg_extension', 'Leg extension', Pattern.quadIsolation, Setting.gym,
      'Squeeze your quads at the top, lower slowly.',
      beginnerFriendly: true, stresses: {Limitation.knees}),
  Exercise('leg_curl', 'Lying or seated leg curl', Pattern.hamstringIsolation,
      Setting.gym, 'Curl until your hamstrings fully contract, lower slowly.',
      beginnerFriendly: true),

  // Glutes
  Exercise('hip_thrust', 'Hip thrust', Pattern.glutes, Setting.gym,
      'Upper back on a bench, drive your hips up, squeeze at the top.',
      beginnerFriendly: true),
  Exercise(
      'db_hip_thrust',
      'Dumbbell hip thrust',
      Pattern.glutes,
      Setting.dumbbells,
      'Upper back on a bench, dumbbell on your hips, drive up and squeeze.',
      beginnerFriendly: true),
  Exercise('glute_bridge', 'Glute bridge', Pattern.glutes, Setting.bodyweight,
      'Feet flat, drive your hips up, squeeze at the top, lower slowly.',
      beginnerFriendly: true),

  // Cardio. Listed in the order they are preferred.
  Exercise(
      'jog',
      'Jogging',
      Pattern.cardio,
      Setting.bodyweight,
      'A pace where you could still talk in short sentences. Slow down '
          'rather than stop.',
      beginnerFriendly: true,
      stresses: {Limitation.knees},
      benchmark: Benchmark.jog,
      minAbility: Ability.some,
      cardioKind: CardioKind.run),
  Exercise(
      'walk_jog',
      'Walk and jog intervals',
      Pattern.cardio,
      Setting.bodyweight,
      'Jog easily for 1 minute, then walk for 2, and repeat. Build up the '
          'jogging time week by week.',
      beginnerFriendly: true,
      stresses: {Limitation.knees},
      benchmark: Benchmark.jog,
      maxAbility: Ability.few,
      cardioKind: CardioKind.run),
  Exercise(
      'brisk_walk',
      'Brisk walk',
      Pattern.cardio,
      Setting.bodyweight,
      'Walk fast enough that your breathing picks up but you can still '
          'talk. Outdoors, or on a treadmill with a little incline.',
      beginnerFriendly: true,
      cardioKind: CardioKind.walk),
  Exercise(
      'stationary_bike',
      'Stationary bike',
      Pattern.cardio,
      Setting.gym,
      'Seat at hip height, steady pedaling, medium resistance. You should '
          'be able to hold a conversation.',
      beginnerFriendly: true,
      cardioKind: CardioKind.bike),
  Exercise(
      'elliptical',
      'Elliptical',
      Pattern.cardio,
      Setting.gym,
      'Stand tall, push and pull with your arms and legs, keep a steady '
          'rhythm.',
      beginnerFriendly: true,
      cardioKind: CardioKind.other),
  Exercise(
      'rowing_machine',
      'Rowing machine',
      Pattern.cardio,
      Setting.gym,
      'Push with your legs first, then lean back and pull. Arms, then body, '
          'then legs on the way back.',
      stresses: {Limitation.lowerBack},
      cardioKind: CardioKind.other),
  Exercise(
      'jump_rope',
      'Jump rope',
      Pattern.cardio,
      Setting.dumbbells,
      'Small hops on the balls of your feet, wrists turn the rope. Rest '
          'whenever you trip.',
      beginnerFriendly: true,
      stresses: {Limitation.knees},
      cardioKind: CardioKind.other),
  Exercise(
      'jumping_jacks',
      'Jumping jacks',
      Pattern.cardio,
      Setting.bodyweight,
      'Jump your feet out as your arms go overhead, then back in. A good '
          'indoor option with no equipment.',
      beginnerFriendly: true,
      stresses: {Limitation.knees},
      hasDemo: false,
      cardioKind: CardioKind.other),
];

Exercise? exerciseById(String id) {
  for (final exercise in exerciseLibrary) {
    if (exercise.id == id) return exercise;
  }
  return null;
}

/// A YouTube search for how to do [exercise] properly. A search link always
/// works, unlike a link to one particular video that could be taken down.
Uri tutorialUrl(String exerciseName) => Uri.https(
      'www.youtube.com',
      '/results',
      {'search_query': '$exerciseName proper form tutorial'},
    );
