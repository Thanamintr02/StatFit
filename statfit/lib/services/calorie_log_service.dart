import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CalorieLogService {
  CalorieLogService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  int _toInt(dynamic value, [int fallback = 0]) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? fallback;
  }

  Future<void> addLog({
    required String foodName,
    required int calories,
    required String source,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('กรุณาเข้าสู่ระบบก่อนบันทึกอาหาร');
    }

    if (foodName.trim().isEmpty) {
      throw ArgumentError('foodName ห้ามว่าง');
    }

    if (calories < 0 || calories > 20000) {
      throw ArgumentError('จำนวนแคลอรี่ไม่ถูกต้อง');
    }

    final cleanSource = source.trim();
    if (cleanSource.isEmpty) {
      throw ArgumentError('source ห้ามว่าง');
    }

    await _client.from('calorie_logs').insert({
      'user_id': user.id,
      'food_name': foodName.trim(),
      'calories': calories,
      'source': cleanSource,
      'log_date': _dateKey(DateTime.now()),
    });
  }

  Future<void> addAdjustment({
    required double adjustmentKcal,
    required String reason,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('กรุณาเข้าสู่ระบบก่อนบันทึกการเผาผลาญ');
    }

    if (adjustmentKcal <= 0) {
      throw ArgumentError('adjustmentKcal ต้องมากกว่า 0');
    }

    await _client.from('calorie_adjustments').insert({
      'user_id': user.id,
      'source_date': _dateKey(DateTime.now()),
      'adjustment_kcal': adjustmentKcal.round(),
      'reason': reason.trim().isEmpty ? null : reason.trim(),
    });
  }

  Future<int> _sumFoodCaloriesForDate(DateTime date) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบก่อนอ่านข้อมูล');

    try {
      final rows = await _client
          .from('calorie_logs')
          .select('calories')
          .eq('user_id', user.id)
          .eq('log_date', _dateKey(date));

      return rows.fold<int>(
        0,
            (sum, row) => sum + _toInt(row['calories']),
      );
    } catch (e) {
      debugPrint('sum food calories failed: $e');
      return 0;
    }
  }

  Future<int> _sumWorkoutBurnForDate(DateTime date) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบก่อนอ่านข้อมูล');

    try {
      final rows = await _client
          .from('workout_sessions')
          .select('total_burned')
          .eq('user_id', user.id)
          .eq('session_date', _dateKey(date));

      return rows.fold<int>(
        0,
            (sum, row) => sum + _toInt(row['total_burned']),
      );
    } catch (e) {
      debugPrint('sum workout burn failed: $e');
      return 0;
    }
  }

  Future<int> _sumAdjustmentsForDate(DateTime date) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบก่อนอ่านข้อมูล');

    try {
      final rows = await _client
          .from('calorie_adjustments')
          .select('adjustment_kcal')
          .eq('user_id', user.id)
          .eq('source_date', _dateKey(date));

      return rows.fold<int>(
        0,
            (sum, row) => sum + _toInt(row['adjustment_kcal']),
      );
    } catch (e) {
      debugPrint('sum adjustments failed: $e');
      return 0;
    }
  }

  Future<int> getTodayFoodCalories() => _sumFoodCaloriesForDate(DateTime.now());

  Future<int> getTodayWorkoutBurn() => _sumWorkoutBurnForDate(DateTime.now());

  Future<int> getTodayAdjustments() => _sumAdjustmentsForDate(DateTime.now());

  Future<int> getTodayNetCalories() async {
    final food = await getTodayFoodCalories();
    final workout = await getTodayWorkoutBurn();
    final adjustment = await getTodayAdjustments();
    final net = food - workout - adjustment;
    return net < 0 ? 0 : net;
  }

  Future<int> getTodayTotal() => getTodayNetCalories();

  Future<int> getRemainingCalories(double tdeeTarget) async {
    final net = await getTodayNetCalories();
    final remaining = tdeeTarget.round() - net;
    return remaining < 0 ? 0 : remaining;
  }

  Future<Map<String, int>> getTodaySummary() async {
    final food = await getTodayFoodCalories();
    final workout = await getTodayWorkoutBurn();
    final adjustments = await getTodayAdjustments();
    final net = (food - workout - adjustments).clamp(0, 1 << 31).toInt();

    return {
      'food': food,
      'workout': workout,
      'adjustments': adjustments,
      'net': net,
    };
  }

  Future<List<Map<String, dynamic>>> getDailyTotals({
    required DateTime start,
    required DateTime end,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบก่อนอ่านสถิติ');

    final rows = await _client
        .from('calorie_logs')
        .select('log_date, calories')
        .eq('user_id', user.id)
        .gte('log_date', _dateKey(start))
        .lte('log_date', _dateKey(end));

    final totals = <String, int>{};
    for (final row in rows) {
      final date = row['log_date'];
      final calories = row['calories'];
      if (date is! String || calories is! num) continue;
      totals.update(
        date,
            (value) => value + calories.toInt(),
        ifAbsent: () => calories.toInt(),
      );
    }

    return totals.entries
        .map(
          (entry) => {
        'log_date': entry.key,
        'total_calories': entry.value,
      },
    )
        .toList()
      ..sort((a, b) => (a['log_date'] as String).compareTo(b['log_date'] as String));
  }
}
