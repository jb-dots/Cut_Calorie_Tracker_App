// What the user's workout survey asks, and the routine built from it.

enum TrainingGoal { strength, muscle, fatLoss, general }

enum Experience { beginner, intermediate, advanced }

/// Where the user trains. Each place includes the equipment of the ones
/// before it.
enum Setting { bodyweight, dumbbells, gym }

/// How many of a basic bodyweight move someone can do now. What counts as a
/// few or many depends on the move; see [abilityLabel].
enum Ability { none, few, some, many }

/// The moves the survey asks about, to find a comfortable starting point.
enum Benchmark { pushUp, squat, pullUp, jog }

/// How much cardio goes into the routine.
enum CardioAmount { none, light, regular }

/// The kind of cardio the user would rather do.
enum CardioPref { any, walk, run, bike }

/// Parts of the body that something should go easy on.
enum Limitation { knees, lowerBack, shoulders, wrists }

extension TrainingGoalX on TrainingGoal {
  String get label => switch (this) {
        TrainingGoal.strength => 'Get stronger',
        TrainingGoal.muscle => 'Build muscle',
        TrainingGoal.fatLoss => 'Lose fat',
        TrainingGoal.general => 'Stay fit',
      };

  String get details => switch (this) {
        TrainingGoal.strength => 'Heavier weights, fewer reps, longer rests',
        TrainingGoal.muscle => 'Moderate weights, 8–12 reps, more volume',
        TrainingGoal.fatLoss => 'Shorter rests to keep your heart rate up',
        TrainingGoal.general => 'A balanced mix of everything',
      };
}

extension ExperienceX on Experience {
  String get label => switch (this) {
        Experience.beginner => 'Beginner',
        Experience.intermediate => 'Intermediate',
        Experience.advanced => 'Advanced',
      };

  String get details => switch (this) {
        Experience.beginner => 'New to lifting, or under 6 months',
        Experience.intermediate => '6 months to 2 years, fairly regular',
        Experience.advanced => 'Over 2 years of steady training',
      };
}

extension SettingX on Setting {
  String get label => switch (this) {
        Setting.bodyweight => 'No equipment',
        Setting.dumbbells => 'Home with dumbbells',
        Setting.gym => 'Gym',
      };

  String get details => switch (this) {
        Setting.bodyweight => 'Bodyweight exercises only',
        Setting.dumbbells => 'Dumbbells and something to sit on',
        Setting.gym => 'Barbells, machines, and cables',
      };
}

/// The answer choices for [benchmark], in the words people count with.
String abilityLabel(Benchmark benchmark, Ability ability) =>
    switch ((benchmark, ability)) {
      (Benchmark.pushUp, Ability.none) => 'Not one yet',
      (Benchmark.pushUp, Ability.few) => '1 to 5',
      (Benchmark.pushUp, Ability.some) => '6 to 15',
      (Benchmark.pushUp, Ability.many) => '16 or more',
      (Benchmark.squat, Ability.none) => 'Not comfortably',
      (Benchmark.squat, Ability.few) => '1 to 10',
      (Benchmark.squat, Ability.some) => '11 to 25',
      (Benchmark.squat, Ability.many) => '26 or more',
      (Benchmark.pullUp, Ability.none) => 'Not one yet',
      (Benchmark.pullUp, Ability.few) => '1 to 3',
      (Benchmark.pullUp, Ability.some) => '4 to 8',
      (Benchmark.pullUp, Ability.many) => '9 or more',
      (Benchmark.jog, Ability.none) => 'Not yet',
      (Benchmark.jog, Ability.few) => 'A few minutes',
      (Benchmark.jog, Ability.some) => '10 to 20 minutes',
      (Benchmark.jog, Ability.many) => '30 minutes or more',
    };

extension CardioAmountX on CardioAmount {
  String get label => switch (this) {
        CardioAmount.none => 'No cardio',
        CardioAmount.light => 'A little',
        CardioAmount.regular => 'Regular cardio',
      };

  String get details => switch (this) {
        CardioAmount.none => 'Just the weights',
        CardioAmount.light => 'A short finisher after each workout',
        CardioAmount.regular =>
          'A finisher after workouts, plus extra cardio days',
      };
}

extension CardioPrefX on CardioPref {
  String get label => switch (this) {
        CardioPref.any => 'No preference',
        CardioPref.walk => 'Walking',
        CardioPref.run => 'Jogging',
        CardioPref.bike => 'Cycling',
      };
}

extension LimitationX on Limitation {
  String get label => switch (this) {
        Limitation.knees => 'Knees',
        Limitation.lowerBack => 'Lower back',
        Limitation.shoulders => 'Shoulders',
        Limitation.wrists => 'Wrists',
      };
}

T _byName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

/// The answers to the workout survey.
class WorkoutSurvey {
  final TrainingGoal goal;
  final Experience experience;
  final Setting setting;

  /// Days per week, 2 to 6.
  final int daysPerWeek;

  /// Minutes available per session.
  final int minutes;
  final Set<Limitation> limitations;

  /// How many of each move the user can do now.
  final Ability pushUps;
  final Ability squats;
  final Ability pullUps;
  final Ability jogging;

  final CardioAmount cardio;
  final CardioPref cardioPref;

  /// Exercises the user does not want, such as ones they swapped away from.
  /// They are left out of every routine built from these answers.
  final Set<String> avoided;

  const WorkoutSurvey({
    required this.goal,
    required this.experience,
    required this.setting,
    required this.daysPerWeek,
    required this.minutes,
    this.limitations = const {},
    this.pushUps = Ability.some,
    this.squats = Ability.some,
    this.pullUps = Ability.some,
    this.jogging = Ability.some,
    this.cardio = CardioAmount.none,
    this.cardioPref = CardioPref.any,
    this.avoided = const {},
  });

  Ability abilityFor(Benchmark benchmark) => switch (benchmark) {
        Benchmark.pushUp => pushUps,
        Benchmark.squat => squats,
        Benchmark.pullUp => pullUps,
        Benchmark.jog => jogging,
      };

  WorkoutSurvey withAvoided(Set<String> avoided) => WorkoutSurvey(
        goal: goal,
        experience: experience,
        setting: setting,
        daysPerWeek: daysPerWeek,
        minutes: minutes,
        limitations: limitations,
        pushUps: pushUps,
        squats: squats,
        pullUps: pullUps,
        jogging: jogging,
        cardio: cardio,
        cardioPref: cardioPref,
        avoided: avoided,
      );

  Map<String, dynamic> toJson() => {
        'goal': goal.name,
        'experience': experience.name,
        'setting': setting.name,
        'daysPerWeek': daysPerWeek,
        'minutes': minutes,
        'limitations': [for (final l in limitations) l.name],
        'pushUps': pushUps.name,
        'squats': squats.name,
        'pullUps': pullUps.name,
        'jogging': jogging.name,
        'cardio': cardio.name,
        'cardioPref': cardioPref.name,
        'avoided': avoided.toList(),
      };

  factory WorkoutSurvey.fromJson(Map<String, dynamic> json) {
    return WorkoutSurvey(
      goal: _byName(TrainingGoal.values, json['goal'], TrainingGoal.general),
      experience:
          _byName(Experience.values, json['experience'], Experience.beginner),
      setting: _byName(Setting.values, json['setting'], Setting.gym),
      daysPerWeek: ((json['daysPerWeek'] as num?)?.toInt() ?? 3).clamp(2, 6),
      minutes: ((json['minutes'] as num?)?.toInt() ?? 45).clamp(15, 180),
      limitations: {
        for (final name in (json['limitations'] as List<dynamic>?) ?? const [])
          for (final l in Limitation.values)
            if (l.name == name) l,
      },
      // Routines saved before these questions existed did not limit anything.
      pushUps: _byName(Ability.values, json['pushUps'], Ability.some),
      squats: _byName(Ability.values, json['squats'], Ability.some),
      pullUps: _byName(Ability.values, json['pullUps'], Ability.some),
      jogging: _byName(Ability.values, json['jogging'], Ability.some),
      cardio: _byName(CardioAmount.values, json['cardio'], CardioAmount.none),
      cardioPref:
          _byName(CardioPref.values, json['cardioPref'], CardioPref.any),
      avoided: {
        for (final id in (json['avoided'] as List<dynamic>?) ?? const [])
          id.toString(),
      },
    );
  }
}

/// One exercise placed in a routine, with how to do it.
class RoutineExercise {
  /// Key into the exercise library.
  final String exerciseId;
  final String name;
  final int sets;

  /// Rep range such as "8-12", or a time such as "30-45 s".
  final String reps;
  final int restSeconds;

  /// A short form cue.
  final String cue;

  /// How long to do it, for cardio. Null for strength exercises, which are
  /// counted in sets and reps.
  final int? minutes;

  const RoutineExercise({
    required this.exerciseId,
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    required this.cue,
    this.minutes,
  });

  bool get isCardio => minutes != null;

  /// Measured in seconds, such as a plank.
  bool get isTimed => !isCardio && reps.endsWith('s');

  /// "3 sets × 8-12 reps · rest 90s", or "20 min" for cardio.
  String get workload => isCardio
      ? '$minutes min · easy pace'
      : '$sets sets × $reps${isTimed ? '' : ' reps'} · rest ${restSeconds}s';

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'name': name,
        'sets': sets,
        'reps': reps,
        'restSeconds': restSeconds,
        'cue': cue,
        if (minutes != null) 'minutes': minutes,
      };

  factory RoutineExercise.fromJson(Map<String, dynamic> json) {
    return RoutineExercise(
      exerciseId: json['exerciseId'] as String,
      name: json['name'] as String,
      sets: (json['sets'] as num).toInt(),
      reps: json['reps'] as String,
      restSeconds: (json['restSeconds'] as num).toInt(),
      cue: (json['cue'] as String?) ?? '',
      minutes: (json['minutes'] as num?)?.toInt(),
    );
  }
}

/// One training day of the routine.
class RoutineDay {
  /// For example "Push" or "Full body A".
  final String name;
  final List<RoutineExercise> exercises;

  const RoutineDay({required this.name, required this.exercises});

  RoutineDay withExercise(int index, RoutineExercise exercise) => RoutineDay(
        name: name,
        exercises: [
          for (var i = 0; i < exercises.length; i++)
            i == index ? exercise : exercises[i],
        ],
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'exercises': [for (final e in exercises) e.toJson()],
      };

  factory RoutineDay.fromJson(Map<String, dynamic> json) {
    return RoutineDay(
      name: json['name'] as String,
      exercises: [
        for (final e in json['exercises'] as List<dynamic>)
          RoutineExercise.fromJson(Map<String, dynamic>.from(e as Map)),
      ],
    );
  }
}

class WorkoutRoutine {
  final WorkoutSurvey survey;
  final List<RoutineDay> days;
  final DateTime createdAt;

  const WorkoutRoutine({
    required this.survey,
    required this.days,
    required this.createdAt,
  });

  WorkoutRoutine withSurvey(WorkoutSurvey survey) => WorkoutRoutine(
        survey: survey,
        createdAt: createdAt,
        days: days,
      );

  WorkoutRoutine withDay(int index, RoutineDay day) => WorkoutRoutine(
        survey: survey,
        createdAt: createdAt,
        days: [
          for (var i = 0; i < days.length; i++) i == index ? day : days[i],
        ],
      );

  Map<String, dynamic> toJson() => {
        'survey': survey.toJson(),
        'days': [for (final d in days) d.toJson()],
        'createdAt': createdAt.toIso8601String(),
      };

  factory WorkoutRoutine.fromJson(Map<String, dynamic> json) {
    return WorkoutRoutine(
      survey: WorkoutSurvey.fromJson(
          Map<String, dynamic>.from(json['survey'] as Map)),
      days: [
        for (final d in json['days'] as List<dynamic>)
          RoutineDay.fromJson(Map<String, dynamic>.from(d as Map)),
      ],
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
