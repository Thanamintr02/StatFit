class HealthCalculator {
  /// Calculates Body Mass Index (BMI)
  /// Formula: weight (kg) / [height (m)]^2
  static double calculateBMI(double weightKg, double heightMeters) {
    if (heightMeters <= 0) return 0.0;
    final bmi = weightKg / (heightMeters * heightMeters);
    return double.parse(bmi.toStringAsFixed(2));
  }

  /// Calculates Basal Metabolic Rate (BMR) using the Mifflin-St Jeor Equation
  /// weight: weight in kg
  /// heightMeters: height in meters (converted to cm for the formula)
  /// age: age in years
  /// isMale: true for male, false for female
  static double calculateBMR({
    required double weightKg,
    required double heightMeters,
    required int age,
    required bool isMale,
  }) {
    final heightCm = heightMeters * 100;
    double bmr;
    if (isMale) {
      bmr = (10 * weightKg) + (6.25 * heightCm) - (5 * age) + 5;
    } else {
      bmr = (10 * weightKg) + (6.25 * heightCm) - (5 * age) - 161;
    }
    return double.parse(bmr.toStringAsFixed(2));
  }

  /// Calculates Total Daily Energy Expenditure (TDEE)
  /// Formula: BMR * activityMultiplier
  static double calculateTDEE(double bmr, double activityMultiplier) {
    final tdee = bmr * activityMultiplier;
    return double.parse(tdee.toStringAsFixed(2));
  }
}
