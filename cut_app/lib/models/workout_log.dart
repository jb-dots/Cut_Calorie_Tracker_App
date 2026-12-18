// What the user actually did in a workout, as opposed to the plan.

/// One finished set. [weightKg] is 0 for bodyweight. For timed exercises
/// such as a plank, [reps] holds the seconds.
class LoggedSet {
  final double weightKg;
  final int reps;

  const LoggedSet({required this.weightKg, required this.reps});

  Map<String, dynamic> toJson() => {'weightKg': weightKg, 'reps': reps};

  factory LoggedSet.fromJson(Map<String, dynamic> json) => LoggedSet(
        weightKg: (json['weightKg'] as num).toDouble(),
        reps: (json['reps'] as num).toInt(),
      );
}

class LoggedExercise {
  final String exerciseId;

  /// Kept so history still reads well if the library changes.
  final String name;
  final List<LoggedSet> sets;

  /// Cardio is logged as one entry whose [LoggedSet.reps] is the minutes.
  final bool cardio;

  const LoggedExercise({
    required this.exerciseId,
    required this.name,
    required this.sets,
    this.cardio = false,
  });

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'name': name,
        'sets': [for (final s in sets) s.toJson()],
        if (cardio) 'cardio': true,
      };

  factory LoggedExercise.fromJson(Map<String, dynamic> json) => LoggedExercise(
        exerciseId: json['exerciseId'] as String,
        name: json['name'] as String,
        sets: [
          for (final s in json['sets'] as List<dynamic>)
            LoggedSet.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
        cardio: json['cardio'] == true,
      );
}

class WorkoutSession {
  /// Unique, and also orders sessions by when they were saved.
  final int id;
  final DateTime finishedAt;

  /// The routine day this followed, such as "Day 1: Push".
  final String dayName;
  final List<LoggedExercise> exercises;

  const WorkoutSession({
    required this.id,
    required this.finishedAt,
    required this.dayName,
    required this.exercises,
  });

  /// Sets of weights and bodyweight work. Cardio is counted in minutes.
  int get totalSets => exercises
      .where((e) => !e.cardio)
      .fold(0, (sum, e) => sum + e.sets.length);

  int get cardioMinutes => exercises
      .where((e) => e.cardio)
      .fold(0, (sum, e) => sum + e.sets.fold(0, (m, set) => m + set.reps));

  /// Weight lifted: kg times reps, summed. Timed exercises do not count.
  double get volumeKg => exercises.fold(
        0.0,
        (sum, e) =>
            sum + e.sets.fold(0.0, (s, set) => s + set.weightKg * set.reps),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'finishedAt': finishedAt.toIso8601String(),
        'dayName': dayName,
        'exercises': [for (final e in exercises) e.toJson()],
      };

  factory WorkoutSession.fromJson(Map<String, dynamic> json) => WorkoutSession(
        id: (json['id'] as num).toInt(),
        finishedAt: DateTime.parse(json['finishedAt'] as String),
        dayName: json['dayName'] as String,
        exercises: [
          for (final e in json['exercises'] as List<dynamic>)
            LoggedExercise.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
      );
}
