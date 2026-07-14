import 'dart:convert';

enum Gender { male, female, other }
enum UnitSystem { metric, imperial }
enum ActivityLevel { sedentary, lightlyActive, moderatelyActive, veryActive, extraActive }

class UserProfile {
  final Gender gender;
  final int birthYear;
  final UnitSystem unitSystem;
  final double height; // stored in cm internally
  final double currentWeight; // stored in kg internally
  final double targetWeight; // stored in kg internally
  final ActivityLevel activityLevel;

  UserProfile({
    required this.gender,
    required this.birthYear,
    required this.unitSystem,
    required this.height,
    required this.currentWeight,
    required this.targetWeight,
    required this.activityLevel,
  });

  int get age => DateTime.now().year - birthYear;

  // Calculate Base Metabolic Rate (BMR) using Mifflin-St Jeor Equation
  double get _bmr {
    double bmr = (10 * currentWeight) + (6.25 * height) - (5 * age);
    if (gender == Gender.female) {
      bmr -= 161;
    } else {
      bmr += 5; // Default to male formula for male/other
    }
    return bmr;
  }

  // Calculate Total Daily Energy Expenditure (TDEE)
  double get _tdee {
    double multiplier;
    switch (activityLevel) {
      case ActivityLevel.sedentary:
        multiplier = 1.2;
        break;
      case ActivityLevel.lightlyActive:
        multiplier = 1.375;
        break;
      case ActivityLevel.moderatelyActive:
        multiplier = 1.55;
        break;
      case ActivityLevel.veryActive:
        multiplier = 1.725;
        break;
      case ActivityLevel.extraActive:
        multiplier = 1.9;
        break;
    }
    return _bmr * multiplier;
  }

  // Calculate target daily calories
  int get dailyCalorieTarget {
    double tdee = _tdee;
    if (targetWeight < currentWeight) {
      // Weight loss: create a 500 kcal deficit
      return (tdee - 500).round();
    } else if (targetWeight > currentWeight) {
      // Weight gain: create a 500 kcal surplus
      return (tdee + 500).round();
    }
    // Maintenance
    return tdee.round();
  }

  // Serialization for SharedPreferences
  Map<String, dynamic> toMap() {
    return {
      'gender': gender.index,
      'birthYear': birthYear,
      'unitSystem': unitSystem.index,
      'height': height,
      'currentWeight': currentWeight,
      'targetWeight': targetWeight,
      'activityLevel': activityLevel.index,
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      gender: Gender.values[map['gender']],
      birthYear: map['birthYear'],
      unitSystem: UnitSystem.values[map['unitSystem']],
      height: map['height'],
      currentWeight: map['currentWeight'],
      targetWeight: map['targetWeight'],
      activityLevel: ActivityLevel.values[map['activityLevel']],
    );
  }

  String toJson() => json.encode(toMap());

  factory UserProfile.fromJson(String source) => UserProfile.fromMap(json.decode(source));
}
