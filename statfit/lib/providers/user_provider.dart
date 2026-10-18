import 'package:flutter/foundation.dart';

/// UI state/cache only. Supabase public.profiles and public.calorie_logs
/// are the source of truth; call loadFromProfile after fetching the profile.
class UserProvider extends ChangeNotifier {
  double _tdeeTarget = 0;
  double _currentConsumedCalories = 0;
  double _height = 0;
  double _weight = 0;
  int _age = 0;
  String _gender = 'ชาย';
  String _activityLevel = 'ปานกลาง 3-5 วัน/สัปดาห์';

  double get tdeeTarget => _tdeeTarget;
  double get currentConsumedCalories => _currentConsumedCalories;
  double get height => _height;
  double get weight => _weight;
  int get age => _age;
  String get gender => _gender;
  String get activityLevel => _activityLevel;

  double _asDouble(dynamic value) => value is num ? value.toDouble() : 0.0;

  void loadFromProfile(Map<String, dynamic> data) {
    _height = _asDouble(data['height']);
    _weight = _asDouble(data['weight']);
    _age = data['age'] is num ? (data['age'] as num).toInt() : 0;
    _gender = data['gender'] as String? ?? 'ชาย';
    _activityLevel = data['activity_level'] as String? ?? 'ปานกลาง 3-5 วัน/สัปดาห์';
    _tdeeTarget = _asDouble(data['tdee_target']);
    notifyListeners();
  }

  Future<void> updateProfile({
    required double height,
    required double weight,
    required int age,
    required String gender,
    required String activityLevel,
    required double tdeeTarget,
  }) async {
    _height = height;
    _weight = weight;
    _age = age;
    _gender = gender;
    _activityLevel = activityLevel;
    _tdeeTarget = tdeeTarget;
    notifyListeners();
  }

  Future<void> setTdeeTarget(double value) async {
    _tdeeTarget = value;
    notifyListeners();
  }

  Future<void> setCurrentConsumedCalories(double value) async {
    _currentConsumedCalories = value;
    notifyListeners();
  }

  /// Temporary in-memory helper only. Prefer reloading today's sum from Supabase.
  Future<void> addCalories(double value) async {
    _currentConsumedCalories += value;
    notifyListeners();
  }

  double get progressPercentage {
    if (_tdeeTarget <= 0) return 0.0;
    return (_currentConsumedCalories / _tdeeTarget).clamp(0.0, 1.0);
  }

  Future<void> clearUserData() async {
    _tdeeTarget = 0;
    _currentConsumedCalories = 0;
    _height = 0;
    _weight = 0;
    _age = 0;
    _gender = 'ชาย';
    _activityLevel = 'ปานกลาง 3-5 วัน/สัปดาห์';
    notifyListeners();
  }
}
