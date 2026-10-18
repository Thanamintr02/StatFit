import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WorkoutPlannerService {
  WorkoutPlannerService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  double _toDouble(dynamic value, [double fallback = 0]) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  int _toInt(dynamic value, [int fallback = 0]) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  String _normalizeText(dynamic value, [String fallback = '']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  double _defaultCaloriesPerUnit({
    required String name,
    required String category,
    required String unitType,
  }) {
    final key = name.toLowerCase();

    const cardioMap = {
      'jump rope': 12.0,
      'jogging': 10.0,
      'brisk walk': 5.0,
      'cycling': 8.0,
      'running': 11.0,
      'stairs': 9.0,
      'burpee': 12.0,
    };

    const strengthMap = {
      'push-up': 8.0,
      'push up': 8.0,
      'goblet squat': 10.0,
      'dumbbell row': 7.0,
      'deadlift': 11.0,
      'plank': 4.0,
      'sit-up': 6.0,
      'lunges': 8.0,
    };

    if (unitType == 'minute') {
      for (final entry in cardioMap.entries) {
        if (key.contains(entry.key)) return entry.value;
      }
      return category == 'cardio' ? 8.0 : 6.0;
    }

    for (final entry in strengthMap.entries) {
      if (key.contains(entry.key)) return entry.value;
    }
    return category == 'cardio' ? 6.0 : 8.0;
  }

  Future<Map<String, dynamic>?> getActivePlan() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบ');

    return _client
        .from('workout_plans')
        .select('id, title, goal, start_date, end_date, is_active, created_at')
        .eq('user_id', user.id)
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .maybeSingle();
  }

  Future<List<Map<String, dynamic>>> getPlanDays(String planId) async {
    final rows = await _client
        .from('workout_plan_days')
        .select('id, plan_id, workout_date, day_index, day_type, title, notes, created_at')
        .eq('plan_id', planId)
        .order('workout_date', ascending: true);

    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> getExercisesForDay(String dayId) async {
    final rows = await _client
        .from('workout_day_exercises')
        .select()
        .eq('day_id', dayId)
        .order('order_index', ascending: true);

    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  List<Map<String, dynamic>> _parseCatalogRows(List<dynamic> rows) {
    return rows
        .map((row) => Map<String, dynamic>.from(row as Map))
        .map((row) {
      final category = _normalizeText(row['category'], 'cardio');
      final name = _normalizeText(row['name_th'] ?? row['name_en'], 'Exercise');
      final unitType = row['default_duration_min'] != null || category == 'cardio'
          ? 'minute'
          : 'set';
      final caloriesPerUnit = _toDouble(
        row['calories_per_min'],
        _defaultCaloriesPerUnit(name: name, category: category, unitType: unitType),
      );

      return <String, dynamic>{
        ...row,
        'unit_type': unitType,
        'calories_per_unit': caloriesPerUnit,
      };
    }).toList();
  }

  List<Map<String, dynamic>> _defaultExerciseCatalog() {
    return <Map<String, dynamic>>[
      {
        'id': 'jump_rope',
        'name_th': 'Jump Rope',
        'category': 'cardio',
        'level': 'beginner',
        'muscle_group': 'full_body',
        'equipment': 'jump rope',
        'default_sets': null,
        'default_reps': null,
        'default_duration_min': 8,
        'calories_per_min': 12.0,
        'unit_type': 'minute',
        'calories_per_unit': 12.0,
      },
      {
        'id': 'jogging',
        'name_th': 'Jogging',
        'category': 'cardio',
        'level': 'beginner',
        'muscle_group': 'full_body',
        'equipment': 'none',
        'default_sets': null,
        'default_reps': null,
        'default_duration_min': 10,
        'calories_per_min': 10.0,
        'unit_type': 'minute',
        'calories_per_unit': 10.0,
      },
      {
        'id': 'push_up',
        'name_th': 'Push-up',
        'category': 'weight_training',
        'level': 'beginner',
        'muscle_group': 'chest',
        'equipment': 'none',
        'default_sets': 3,
        'default_reps': 10,
        'default_duration_min': null,
        'calories_per_min': null,
        'unit_type': 'set',
        'calories_per_unit': 8.0,
      },
      {
        'id': 'goblet_squat',
        'name_th': 'Goblet Squat',
        'category': 'weight_training',
        'level': 'beginner',
        'muscle_group': 'legs',
        'equipment': 'dumbbell',
        'default_sets': 3,
        'default_reps': 12,
        'default_duration_min': null,
        'calories_per_min': null,
        'unit_type': 'set',
        'calories_per_unit': 10.0,
      },
      {
        'id': 'dumbbell_row',
        'name_th': 'Dumbbell Row',
        'category': 'weight_training',
        'level': 'beginner',
        'muscle_group': 'back',
        'equipment': 'dumbbell',
        'default_sets': 3,
        'default_reps': 12,
        'default_duration_min': null,
        'calories_per_min': null,
        'unit_type': 'set',
        'calories_per_unit': 7.0,
      },
      {
        'id': 'plank',
        'name_th': 'Plank',
        'category': 'weight_training',
        'level': 'beginner',
        'muscle_group': 'core',
        'equipment': 'none',
        'default_sets': null,
        'default_reps': null,
        'default_duration_min': 3,
        'calories_per_min': 4.0,
        'unit_type': 'minute',
        'calories_per_unit': 4.0,
      },
    ];
  }

  Future<List<Map<String, dynamic>>> getExerciseLibrary() async {
    try {
      // 1. Try querying exercise_catalog first per schema FK
      final rows = await _client
          .from('exercise_catalog')
          .select('id, name_th, category, level, muscle_group, equipment, default_sets, default_reps, default_duration_min, calories_per_min, notes, sort_order')
          .order('sort_order', ascending: true)
          .order('name_th', ascending: true);

      final list = _parseCatalogRows(rows);
      if (list.isNotEmpty) return list;
    } catch (_) {
      try {
        // 2. Fallback to exercise_library
        final rows = await _client
            .from('exercise_library')
            .select('id, name_th, category, level, muscle_group, equipment, default_sets, default_reps, default_duration_min, calories_per_min, notes, sort_order')
            .order('sort_order', ascending: true)
            .order('name_th', ascending: true);

        final list = _parseCatalogRows(rows);
        if (list.isNotEmpty) return list;
      } catch (_) {
        // Fall through to in-memory fallback
      }
    }

    return _defaultExerciseCatalog();
  }

  Future<Map<String, String>> _getCatalogNameToIdMap() async {
    final catalog = await getExerciseLibrary();
    final nameToId = <String, String>{};

    for (final item in catalog) {
      final id = item['id']?.toString();
      if (id == null || id.isEmpty) continue;

      final th = item['name_th']?.toString().trim().toLowerCase();
      final en = item['name_en']?.toString().trim().toLowerCase();

      if (th != null && th.isNotEmpty) nameToId[th] = id;
      if (en != null && en.isNotEmpty) nameToId[en] = id;
    }

    return nameToId;
  }

  Future<String?> _resolveExerciseCatalogId(
    String exerciseName,
    Map<String, String> nameToIdMap,
  ) async {
    final key = exerciseName.trim().toLowerCase();
    if (key.isEmpty) return null;

    if (nameToIdMap.containsKey(key)) {
      return nameToIdMap[key];
    }

    for (final entry in nameToIdMap.entries) {
      if (key.contains(entry.key) || entry.key.contains(key)) {
        return entry.value;
      }
    }

    return null;
  }

  Future<void> createPlanFromTemplate({
    required String goal,
    required String title,
    required DateTime startDate,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบ');

    final start = _dateOnly(startDate);
    final endDate = start.add(const Duration(days: 6));

    final template = _buildTemplate(goal: goal, startDate: start);

    await _client
        .from('workout_plans')
        .update({'is_active': false})
        .eq('user_id', user.id)
        .eq('is_active', true);

    final plan = await _client
        .from('workout_plans')
        .insert({
      'user_id': user.id,
      'title': title.trim().isEmpty ? 'Workout Plan' : title.trim(),
      'goal': goal,
      'start_date': _dateKey(start),
      'end_date': _dateKey(endDate),
      'is_active': true,
    })
        .select('id')
        .single();

    final planId = plan['id'] as String;

    for (var i = 0; i < template.length; i++) {
      final day = template[i];
      final dayRow = await _client
          .from('workout_plan_days')
          .insert({
        'plan_id': planId,
        'workout_date': _dateKey(day['workout_date'] as DateTime),
        'day_index': i,
        'day_type': day['day_type'],
        'title': day['title'],
        'notes': day['notes'],
      })
          .select('id')
          .single();

      final dayId = dayRow['id'] as String;
      final exercises = (day['exercises'] as List).cast<Map<String, dynamic>>();

      for (var j = 0; j < exercises.length; j++) {
        final ex = exercises[j];
        final exName = ex['exercise_name'] as String;

        await _client.from('workout_day_exercises').insert({
          'day_id': dayId,
          'category': ex['category'],
          'exercise_name': exName,
          'sets': ex['sets'],
          'reps': ex['reps'],
          'duration_min': ex['duration_min'],
          'rest_sec': ex['rest_sec'],
          'order_index': j,
          'is_done': false,
        });
      }
    }
  }

  Future<void> updateDay({
    required String dayId,
    required String dayType,
    required String title,
    required String notes,
  }) async {
    await _client.from('workout_plan_days').update({
      'day_type': dayType,
      'title': title,
      'notes': notes,
    }).eq('id', dayId);
  }

  Future<void> addExerciseToDay({
    required String dayId,
    required String category,
    required String exerciseName,
    int? sets,
    int? reps,
    int? durationMin,
    int? restSec,
  }) async {
    final current = await _client
        .from('workout_day_exercises')
        .select('order_index')
        .eq('day_id', dayId)
        .order('order_index', ascending: false)
        .limit(1);

    final nextOrder = current.isEmpty
        ? 0
        : _toInt(current.first['order_index'], 0) + 1;

    await _client.from('workout_day_exercises').insert({
      'day_id': dayId,
      'category': category,
      'exercise_name': exerciseName,
      'sets': sets,
      'reps': reps,
      'duration_min': durationMin,
      'rest_sec': restSec ?? 60,
      'order_index': nextOrder,
      'is_done': false,
    });
  }

  Future<void> toggleExerciseDone({
    required String exerciseId,
    required bool value,
  }) async {
    await _client
        .from('workout_day_exercises')
        .update({'is_done': value})
        .eq('id', exerciseId);
  }

  Future<void> deleteExercise(String exerciseId) async {
    await _client.from('workout_day_exercises').delete().eq('id', exerciseId);
  }

  double _exerciseCaloriesPerUnit(Map<String, dynamic> exercise) {
    final name = _normalizeText(exercise['exercise_name']).toLowerCase();
    final category = _normalizeText(exercise['category'], 'cardio');
    final unitType = _normalizeText(
      exercise['unit_type'],
      category == 'cardio' ? 'minute' : 'set',
    );

    final explicit = exercise['calories_per_unit'];
    if (explicit is num) return explicit.toDouble();

    if (unitType == 'minute') {
      final libraryFallback = _defaultCaloriesPerUnit(name: name, category: category, unitType: unitType);
      return _toDouble(exercise['calories_per_min'], libraryFallback);
    }

    return _defaultCaloriesPerUnit(name: name, category: category, unitType: unitType);
  }

  double _exerciseUnits(Map<String, dynamic> exercise) {
    final category = _normalizeText(exercise['category'], 'cardio');
    final unitType = _normalizeText(
      exercise['unit_type'],
      category == 'cardio' ? 'minute' : 'set',
    );

    if (unitType == 'minute') {
      return _toDouble(exercise['duration_min'], 0);
    }
    return _toDouble(exercise['sets'], 0);
  }

  double _exerciseBurnedCalories(Map<String, dynamic> exercise) {
    return _exerciseCaloriesPerUnit(exercise) * _exerciseUnits(exercise);
  }

  Future<Map<String, dynamic>> saveWorkoutSessionForDay({
    required String dayId,
    required DateTime workoutDate,
    required String title,
    required List<Map<String, dynamic>> exercises,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบ');

    final doneExercises = exercises
        .where((e) => e['is_done'] == true)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    if (doneExercises.isEmpty) {
      throw StateError('ยังไม่มีท่าที่ทำเสร็จ');
    }

    final totalBurned = doneExercises.fold<double>(
      0,
          (sum, e) => sum + _exerciseBurnedCalories(e),
    );

    final catalogList = await getExerciseLibrary();
    final catalogMap = await _getCatalogNameToIdMap();
    final defaultCatalogId = catalogList.first['id'] as String;

    final session = await _client
        .from('workout_sessions')
        .insert({
      'user_id': user.id,
      'session_date': _dateKey(_dateOnly(workoutDate)),
      'session_name': title.trim().isEmpty ? 'Workout Session' : title.trim(),
      'total_burned': totalBurned,
    })
        .select('id, session_date, session_name, total_burned')
        .single();

    final sessionId = session['id'] as String;

    final sessionItems = <Map<String, dynamic>>[];

    for (final e in doneExercises) {
      final exName = _normalizeText(e['exercise_name']);
      final resolvedId = await _resolveExerciseCatalogId(exName, catalogMap);

      // Always resolve to a valid exercise_catalog.id
      final validExerciseId = (resolvedId != null && resolvedId.isNotEmpty)
          ? resolvedId
          : defaultCatalogId;

      sessionItems.add({
        'session_id': sessionId,
        'exercise_id': validExerciseId,
        'planned_units': _exerciseUnits(e),
        'done': true,
        'burned_calories': _exerciseBurnedCalories(e),
      });
    }

    await _client.from('workout_session_items').insert(sessionItems);

    return {
      'id': sessionId,
      'total_burned': totalBurned,
      'done_count': doneExercises.length,
    };
  }

  Future<List<Map<String, dynamic>>> getWorkoutHistory({
    int limit = 14,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบ');

    final sessions = await _client
        .from('workout_sessions')
        .select('id, session_date, session_name, total_burned, created_at')
        .eq('user_id', user.id)
        .order('session_date', ascending: false)
        .limit(limit);

    if (sessions.isEmpty) return [];

    final sessionIds = sessions.map((s) => s['id'] as String).toList();

    try {
      final items = await _client
          .from('workout_session_items')
          .select('session_id, exercise_id, planned_units, done, burned_calories')
          .inFilter('session_id', sessionIds);

      final exerciseIds = items
          .map((e) => e['exercise_id']?.toString())
          .where((id) => id != null && id.isNotEmpty)
          .cast<String>()
          .toList();

      Map<String, Map<String, dynamic>> exerciseNameMap = {};

      if (exerciseIds.isNotEmpty) {
        try {
          // 1. Try querying exercise_catalog first per schema FK
          final catalogRows = await _client
              .from('exercise_catalog')
              .select('id, name_th, category')
              .inFilter('id', exerciseIds);

          exerciseNameMap = {
            for (final row in catalogRows.cast<Map<String, dynamic>>())
              row['id'].toString(): Map<String, dynamic>.from(row),
          };
        } catch (_) {
          try {
            // 2. Fallback to exercise_library
            final libraryRows = await _client
                .from('exercise_library')
                .select('id, name_th, category')
                .inFilter('id', exerciseIds);

            exerciseNameMap = {
              for (final row in libraryRows.cast<Map<String, dynamic>>())
                row['id'].toString(): Map<String, dynamic>.from(row),
            };
          } catch (_) {
            try {
              // 3. Fallback to workout_day_exercises
              final dayExRows = await _client
                  .from('workout_day_exercises')
                  .select('id, exercise_name, category')
                  .inFilter('id', exerciseIds);

              exerciseNameMap = {
                for (final row in dayExRows.cast<Map<String, dynamic>>())
                  row['id'].toString(): {
                    'id': row['id'],
                    'name_th': row['exercise_name'],
                    'category': row['category'],
                  },
              };
            } catch (_) {}
          }
        }
      }

      final itemsBySession = <String, List<Map<String, dynamic>>>{};
      for (final raw in items) {
        final item = Map<String, dynamic>.from(raw);
        final id = item['session_id']?.toString() ?? '';
        final catalogEx = exerciseNameMap[item['exercise_id']?.toString()] ?? <String, dynamic>{};
        itemsBySession.putIfAbsent(id, () => []);
        itemsBySession[id]!.add({
          'exercise_name': catalogEx['name_th'] ?? 'Workout Exercise',
          'category': catalogEx['category'] ?? 'cardio',
          'planned_units': item['planned_units'],
          'done': item['done'],
          'burned_calories': item['burned_calories'],
        });
      }

      final results = <Map<String, dynamic>>[];
      for (final rawSession in sessions) {
        final session = Map<String, dynamic>.from(rawSession);
        results.add({
          ...session,
          'items': itemsBySession[session['id'].toString()] ?? <Map<String, dynamic>>[],
        });
      }

      return results;
    } catch (e) {
      debugPrint('getWorkoutHistory items fallback: $e');
      return sessions.map((s) => {
        ...Map<String, dynamic>.from(s),
        'items': <Map<String, dynamic>>[],
      }).toList();
    }
  }

  List<Map<String, dynamic>> _buildTemplate({
    required String goal,
    required DateTime startDate,
  }) {
    final normalizedGoal = goal.toLowerCase();

    final templates = <Map<String, dynamic>>[];
    for (var i = 0; i < 7; i++) {
      final date = startDate.add(Duration(days: i));
      templates.add(_templateForDay(normalizedGoal, date, i));
    }
    return templates;
  }

  Map<String, dynamic> _templateForDay(
      String goal,
      DateTime date,
      int dayIndex,
      ) {
    switch (goal) {
      case 'beginner':
        return _beginnerTemplate(date, dayIndex);
      case 'body_builder':
        return _bodyBuilderTemplate(date, dayIndex);
      case 'lose_weight':
      default:
        return _loseWeightTemplate(date, dayIndex);
    }
  }

  Map<String, dynamic> _beginnerTemplate(DateTime date, int dayIndex) {
    switch (dayIndex) {
      case 0:
        return {
          'workout_date': date,
          'day_type': 'workout',
          'title': 'Full Body A',
          'notes': 'เริ่มเบา ๆ 30–40 นาที เน้นฟอร์มให้ถูกต้อง',
          'exercises': [
            _cw('weight_training', 'Squat to Chair', 3, 12),
            _cw('weight_training', 'Incline Push-up', 3, 10),
            _cw('weight_training', 'Dumbbell Row', 3, 12),
            _cw('cardio', 'Brisk Walk', null, null, durationMin: 15),
          ],
        };
      case 1:
        return {
          'workout_date': date,
          'day_type': 'cardio',
          'title': 'Cardio + Mobility',
          'notes': 'เดินเร็วหรือปั่นจักรยานเบา ๆ',
          'exercises': [
            _cw('cardio', 'Brisk Walk', null, null, durationMin: 25),
            _cw('cardio', 'Easy Walk', null, null, durationMin: 10),
          ],
        };
      case 2:
        return {
          'workout_date': date,
          'day_type': 'rest',
          'title': 'Recovery Day',
          'notes': 'พัก หรือเดินเบา ๆ 15 นาที',
          'exercises': [
            _cw('cardio', 'Easy Walk', null, null, durationMin: 15),
          ],
        };
      case 3:
        return {
          'workout_date': date,
          'day_type': 'workout',
          'title': 'Full Body B',
          'notes': 'เน้นท่าหลักแบบเบา',
          'exercises': [
            _cw('weight_training', 'Glute Bridge', 3, 12),
            _cw('weight_training', 'Shoulder Press', 3, 10),
            _cw('weight_training', 'Romanian Deadlift', 3, 10),
            _cw('cardio', 'Bike', null, null, durationMin: 10),
          ],
        };
      case 4:
        return {
          'workout_date': date,
          'day_type': 'cardio',
          'title': 'Moderate Cardio',
          'notes': 'ช่วยสะสมปริมาณการเคลื่อนไหวทั้งสัปดาห์',
          'exercises': [
            _cw('cardio', 'Incline Walk', null, null, durationMin: 20),
            _cw('weight_training', 'Plank', 3, 30),
          ],
        };
      case 5:
        return {
          'workout_date': date,
          'day_type': 'rest',
          'title': 'Mobility Day',
          'notes': 'ยืดเหยียดและฟื้นตัว',
          'exercises': [
            _cw('cardio', 'Easy Walk', null, null, durationMin: 15),
          ],
        };
      default:
        return {
          'workout_date': date,
          'day_type': 'rest',
          'title': 'Rest Day',
          'notes': 'พักเต็มที่',
          'exercises': [],
        };
    }
  }

  Map<String, dynamic> _bodyBuilderTemplate(DateTime date, int dayIndex) {
    switch (dayIndex) {
      case 0:
        return _strengthDay(date, 'Push Day', 'อก ไหล่ หลังแขน', [
          _cw('weight_training', 'Dumbbell Bench Press', 4, 8),
          _cw('weight_training', 'Shoulder Press', 4, 8),
          _cw('weight_training', 'Push-up', 3, 10),
        ]);
      case 1:
        return _strengthDay(date, 'Pull Day', 'หลัง ไบเซปส์', [
          _cw('weight_training', 'Lat Pulldown', 4, 10),
          _cw('weight_training', 'Seated Cable Row', 4, 10),
          _cw('weight_training', 'Dumbbell Row', 3, 12),
        ]);
      case 2:
        return _strengthDay(date, 'Leg Day', 'ขาและก้น', [
          _cw('weight_training', 'Squat', 4, 8),
          _cw('weight_training', 'Romanian Deadlift', 4, 8),
          _cw('weight_training', 'Leg Press', 3, 12),
        ]);
      case 3:
        return {
          'workout_date': date,
          'day_type': 'cardio',
          'title': 'Active Recovery',
          'notes': 'คาร์ดิโอเบา ๆ เพื่อฟื้นตัว',
          'exercises': [
            _cw('cardio', 'Incline Walk', null, null, durationMin: 25),
          ],
        };
      case 4:
        return _strengthDay(date, 'Upper Hypertrophy', 'เพิ่มปริมาณการฝึก', [
          _cw('weight_training', 'Dumbbell Bench Press', 4, 10),
          _cw('weight_training', 'Seated Cable Row', 4, 10),
          _cw('weight_training', 'Lateral Raise', 4, 12),
        ]);
      case 5:
        return _strengthDay(date, 'Lower Hypertrophy', 'ขาและก้น', [
          _cw('weight_training', 'Leg Press', 4, 10),
          _cw('weight_training', 'Leg Curl', 4, 12),
          _cw('weight_training', 'Bulgarian Split Squat', 3, 10),
          _cw('weight_training', 'Hip Thrust', 4, 10),
        ]);
      default:
        return {
          'workout_date': date,
          'day_type': 'rest',
          'title': 'Rest',
          'notes': 'พักเพื่อฟื้นตัวเต็มที่',
          'exercises': [],
        };
    }
  }

  Map<String, dynamic> _loseWeightTemplate(DateTime date, int dayIndex) {
    switch (dayIndex) {
      case 0:
        return _strengthDay(date, 'Full Body + Finisher', 'เริ่มสัปดาห์ด้วยแรงต้านและคาร์ดิโอสั้น ๆ', [
          _cw('weight_training', 'Goblet Squat', 3, 12),
          _cw('weight_training', 'Push-up', 3, 10),
          _cw('weight_training', 'Dumbbell Row', 3, 12),
          _cw('cardio', 'Jump Rope', null, null, durationMin: 8),
        ]);
      case 1:
        return {
          'workout_date': date,
          'day_type': 'cardio',
          'title': 'Interval Cardio',
          'notes': 'เน้นเผาผลาญแคลอรี่แบบสลับความหนัก',
          'exercises': [
            _cw('cardio', 'Brisk Walk', null, null, durationMin: 10),
            _cw('cardio', 'Jog Interval', null, null, durationMin: 15),
            _cw('cardio', 'Easy Walk', null, null, durationMin: 10),
          ],
        };
      case 2:
        return _strengthDay(date, 'Lower Body + Core', 'รักษามวลกล้ามและเพิ่มการเผาผลาญ', [
          _cw('weight_training', 'Squat', 4, 10),
          _cw('weight_training', 'Romanian Deadlift', 3, 10),
          _cw('weight_training', 'Hip Thrust', 3, 15),
          _cw('weight_training', 'Plank', 3, 30),
        ]);
      case 3:
        return {
          'workout_date': date,
          'day_type': 'rest',
          'title': 'Active Recovery',
          'notes': 'เดินเบา ๆ ยืดเหยียด',
          'exercises': [
            _cw('cardio', 'Easy Walk', null, null, durationMin: 20),
          ],
        };
      case 4:
        return _strengthDay(date, 'Upper Body + Cardio', 'กระตุ้นกล้ามเนื้อช่วงบน', [
          _cw('weight_training', 'Dumbbell Bench Press', 3, 10),
          _cw('weight_training', 'Lat Pulldown', 3, 10),
          _cw('weight_training', 'Shoulder Press', 3, 10),
          _cw('cardio', 'Bike', null, null, durationMin: 12),
        ]);
      case 5:
        return {
          'workout_date': date,
          'day_type': 'cardio',
          'title': 'Long Cardio',
          'notes': 'คาร์ดิโอความต่อเนื่องระดับปานกลาง',
          'exercises': [
            _cw('cardio', 'Elliptical', null, null, durationMin: 30),
            _cw('cardio', 'Brisk Walk', null, null, durationMin: 15),
          ],
        };
      default:
        return {
          'workout_date': date,
          'day_type': 'rest',
          'title': 'Rest',
          'notes': 'พักเต็มที่',
          'exercises': [],
        };
    }
  }

  Map<String, dynamic> _strengthDay(
      DateTime date,
      String title,
      String notes,
      List<Map<String, dynamic>> exercises,
      ) {
    return {
      'workout_date': date,
      'day_type': 'workout',
      'title': title,
      'notes': notes,
      'exercises': exercises,
    };
  }

  Map<String, dynamic> _cw(
      String category,
      String exerciseName,
      int? sets,
      int? reps, {
        int? durationMin,
        int? restSec,
      }) {
    return {
      'category': category,
      'exercise_name': exerciseName,
      'sets': sets,
      'reps': reps,
      'duration_min': durationMin,
      'rest_sec': restSec,
    };
  }
}
