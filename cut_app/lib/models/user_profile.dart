enum Gender {
  male,
  female,
}

enum GoalMode {
  cut,
  maintain,
  bulk,
}

extension GenderX on Gender {
  String get label {
    switch (this) {
      case Gender.male:
        return 'Male';
      case Gender.female:
        return 'Female';
    }
  }
}

extension GoalModeX on GoalMode {
  String get label {
    switch (this) {
      case GoalMode.cut:
        return 'Cut';
      case GoalMode.maintain:
        return 'Maintain';
      case GoalMode.bulk:
        return 'Bulk';
    }
  }
}

class UserProfile {
  final double weightKg;
  final double heightCm;
  final DateTime birthDate;
  final Gender gender;
  final GoalMode goalMode;
  final List<String> allergies;

  const UserProfile({
    required this.weightKg,
    required this.heightCm,
    required this.birthDate,
    required this.gender,
    required this.goalMode,
    required this.allergies,
  });

  /// What is wrong with the typed values, or null if they are fine.
  static String? bodyError({double? weightKg, double? heightCm}) {
    if (heightCm == null || heightCm < 100 || heightCm > 240) {
      return 'Enter a height between 100 and 240 cm.';
    }
    if (weightKg == null || weightKg < 25 || weightKg > 300) {
      return 'Enter a weight between 25 and 300 kg.';
    }
    return null;
  }

  int get age {
    final now = DateTime.now();
    var years = now.year - birthDate.year;
    final hadBirthdayThisYear =
        (now.month > birthDate.month) ||
        (now.month == birthDate.month && now.day >= birthDate.day);
    if (!hadBirthdayThisYear) {
      years -= 1;
    }
    return years.clamp(0, 120);
  }

  UserProfile copyWith({
    double? weightKg,
    double? heightCm,
    DateTime? birthDate,
    Gender? gender,
    GoalMode? goalMode,
    List<String>? allergies,
  }) {
    return UserProfile(
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      birthDate: birthDate ?? this.birthDate,
      gender: gender ?? this.gender,
      goalMode: goalMode ?? this.goalMode,
      allergies: allergies ?? this.allergies,
    );
  }

  Map<String, dynamic> toJson() => {
        'weightKg': weightKg,
        'heightCm': heightCm,
        'birthDate': birthDate.toIso8601String(),
        'gender': gender.name,
        'goalMode': goalMode.name,
        'allergies': allergies,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final genderName = (json['gender'] as String?) ?? Gender.male.name;
    final goalModeName = (json['goalMode'] as String?) ?? GoalMode.cut.name;

    return UserProfile(
      weightKg: (json['weightKg'] as num).toDouble(),
      heightCm: (json['heightCm'] as num).toDouble(),
      birthDate: DateTime.parse(json['birthDate'] as String),
      gender: Gender.values.firstWhere(
        (g) => g.name == genderName,
        orElse: () => Gender.male,
      ),
      goalMode: GoalMode.values.firstWhere(
        (g) => g.name == goalModeName,
        orElse: () => GoalMode.cut,
      ),
      allergies: ((json['allergies'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}
