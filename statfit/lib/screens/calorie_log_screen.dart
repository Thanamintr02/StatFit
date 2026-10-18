
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/services/calorie_log_service.dart';
import 'package:statfit/services/workout_planer_service.dart';

enum BurnMode { single, multi }

class _BurnSuggestion {
  _BurnSuggestion({
    required this.id,
    required this.name,
    required this.category,
    required this.unitType,
    required this.caloriesPerUnit,
    required this.units,
  });

  final String id;
  final String name;
  final String category;
  final String unitType;
  final double caloriesPerUnit;
  final int units;

  double get totalCalories => caloriesPerUnit * units;

  String get unitLabel => unitType == 'minute' ? '1 นาที' : '1 set';

  String get unitDescription =>
      'เล่นท่านี้ $unitLabel / ใช้ไป ${caloriesPerUnit.toStringAsFixed(0)} kcal';

  String get summaryText =>
      '$units ${unitType == 'minute' ? 'นาที' : 'set'} • ${totalCalories.toStringAsFixed(0)} kcal';
}

class CalorieLogScreen extends StatefulWidget {
  const CalorieLogScreen({super.key});

  @override
  State<CalorieLogScreen> createState() => _CalorieLogScreenState();
}

class _CalorieLogScreenState extends State<CalorieLogScreen> {
  final CalorieLogService _calorieService = CalorieLogService();
  final WorkoutPlannerService _plannerService = WorkoutPlannerService();

  bool _loading = true;
  bool _saving = false;
  String? _error;

  BurnMode _mode = BurnMode.single;

  List<Map<String, dynamic>> _exerciseLibrary = [];
  final Set<String> _selectedIds = <String>{};

  int _foodCalories = 0;
  int _workoutBurn = 0;
  int _adjustments = 0;
  int _netCalories = 0;
  int _tdeeTarget = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  double _toDouble(dynamic value, [double fallback = 0]) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  String _normalizeText(dynamic value, [String fallback = '']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _exerciseId(Map<String, dynamic> row) {
    return _normalizeText(row['id']);
  }

  String _exerciseName(Map<String, dynamic> row) {
    return _normalizeText(row['name_th'], _normalizeText(row['exercise_name'], 'Exercise'));
  }

  String _exerciseCategory(Map<String, dynamic> row) {
    return _normalizeText(row['category'], 'cardio');
  }

  String _exerciseUnitType(Map<String, dynamic> row) {
    final category = _exerciseCategory(row);
    final unitType = _normalizeText(row['unit_type']);
    if (unitType.isNotEmpty) return unitType;
    return category == 'cardio' ? 'minute' : 'set';
  }

  double _exerciseCaloriesPerUnit(Map<String, dynamic> row) {
    final value = row['calories_per_unit'];
    if (value is num) return value.toDouble();

    final category = _exerciseCategory(row);
    final name = _exerciseName(row).toLowerCase();
    final unitType = _exerciseUnitType(row);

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
        if (name.contains(entry.key)) return entry.value;
      }
      return category == 'cardio' ? 8.0 : 6.0;
    }

    for (final entry in strengthMap.entries) {
      if (name.contains(entry.key)) return entry.value;
    }
    return category == 'cardio' ? 6.0 : 8.0;
  }

  int _exerciseUnits(Map<String, dynamic> row) {
    final unitType = _exerciseUnitType(row);
    if (unitType == 'minute') {
      final duration = row['default_duration_min'] ??
          row['duration_min'] ??
          row['planned_duration_min'];
      final units = _toDouble(duration, 0).round();
      return math.max(1, units);
    }

    final sets = row['default_sets'] ?? row['sets'] ?? row['planned_sets'];
    final units = _toDouble(sets, 0).round();
    return math.max(1, units);
  }

  _BurnSuggestion? _buildBestSuggestion(
      double targetCalories, {
        Set<String>? excludeIds,
      }) {
    if (targetCalories <= 0) return null;

    final candidates = _exerciseLibrary.where((row) {
      final id = _exerciseId(row);
      return id.isNotEmpty && !(excludeIds?.contains(id) ?? false);
    }).toList();

    _BurnSuggestion? best;
    double bestScore = double.infinity;

    for (final row in candidates) {
      final id = _exerciseId(row);
      final name = _exerciseName(row);
      final category = _exerciseCategory(row);
      final unitType = _exerciseUnitType(row);
      final caloriesPerUnit = _exerciseCaloriesPerUnit(row);

      if (caloriesPerUnit <= 0) continue;

      final units = math.max(1, (targetCalories / caloriesPerUnit).round());
      final totalCalories = caloriesPerUnit * units;
      final overshoot = (totalCalories - targetCalories).abs();

      final cardioBonus = category == 'cardio' ? -0.45 : 0.0;
      final minuteBonus = unitType == 'minute' ? -0.15 : 0.0;
      final sizePenalty = units * 0.05;
      final score = overshoot + sizePenalty + cardioBonus + minuteBonus;

      if (score < bestScore) {
        bestScore = score;
        best = _BurnSuggestion(
          id: id,
          name: name,
          category: category,
          unitType: unitType,
          caloriesPerUnit: caloriesPerUnit,
          units: units,
        );
      }
    }

    return best;
  }

  List<_BurnSuggestion> _buildComboSuggestions(double targetCalories) {
    final selected = <_BurnSuggestion>[];
    final excluded = <String>{};
    var remaining = targetCalories;

    for (var i = 0; i < 3; i++) {
      final suggestion = _buildBestSuggestion(
        remaining,
        excludeIds: excluded,
      );
      if (suggestion == null) break;

      selected.add(suggestion);
      excluded.add(suggestion.id);
      remaining = math.max(0, remaining - suggestion.totalCalories);

      if (remaining <= 0.5) break;
    }

    return selected;
  }

  Future<void> _loadData({bool keepSelection = false}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final summary = await _calorieService.getTodaySummary();
      final exerciseLibrary = await _plannerService.getExerciseLibrary();

      if (!mounted) return;

      final userProvider = context.read<UserProvider>();
      final tdeeTarget = userProvider.tdeeTarget.round();

      setState(() {
        _exerciseLibrary = exerciseLibrary;
        _foodCalories = summary['food'] ?? 0;
        _workoutBurn = summary['workout'] ?? 0;
        _adjustments = summary['adjustments'] ?? 0;
        _netCalories = summary['net'] ?? 0;
        _tdeeTarget = tdeeTarget;
        if (!keepSelection) {
          _selectedIds.clear();
        }
      });

      await userProvider.setCurrentConsumedCalories(_netCalories.toDouble());
    } catch (e) {
      debugPrint('CalorieLog load error: $e');
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _excessCalories {
    final excess = _netCalories - _tdeeTarget;
    return excess > 0 ? excess : 0;
  }

  int get _remainingCalories {
    final remaining = _tdeeTarget - _netCalories;
    return remaining > 0 ? remaining : 0;
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _saveSelectedBurns(List<_BurnSuggestion> suggestions) async {
    if (_saving) return;

    final selected = suggestions.where((s) => _selectedIds.contains(s.id)).toList();

    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาติ๊กเลือกอย่างน้อย 1 ท่า')),
      );
      return;
    }

    final totalBurn = selected.fold<double>(
      0,
          (sum, item) => sum + item.totalCalories,
    );

    setState(() => _saving = true);
    try {
      final reason = selected.map((e) => e.name).join(', ');
      await _calorieService.addAdjustment(
        adjustmentKcal: totalBurn,
        reason: 'Calorie Log: $reason',
      );

      await _loadData(keepSelection: false);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('บันทึกการลดแคลสำเร็จ • -${totalBurn.toStringAsFixed(0)} kcal'),
        ),
      );
    } catch (e) {
      debugPrint('Save calorie adjustment error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('บันทึกไม่สำเร็จ: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1E4D3A);
    const accentGreen = Color(0xFFE8F5E9);
    const blueAccent = Color(0xFFE7F3FF);

    final excessCalories = _excessCalories;
    final remainingCalories = _remainingCalories;
    final singleSuggestion = _buildBestSuggestion(
      math.max(1, excessCalories.toDouble()),
    );
    final comboSuggestions = _buildComboSuggestions(
      math.max(1, excessCalories.toDouble()),
    );

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Calorie Log',
          style: TextStyle(
            color: primaryGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: primaryGreen),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : () => _loadData(keepSelection: true),
            icon: const Icon(Icons.refresh, color: primaryGreen),
            tooltip: 'รีเฟรช',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'โหลด Calorie Log ไม่สำเร็จ',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadData,
                child: const Text('ลองอีกครั้ง'),
              ),
            ],
          ),
        ),
      )
          : RefreshIndicator(
        onRefresh: () => _loadData(keepSelection: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            _buildSummaryCard(
              title: 'แคลสุทธิวันนี้',
              value: _netCalories.toInt().toString(),
              unit: 'Kcal',
              icon: Icons.local_fire_department,
              color: primaryGreen,
              backgroundColor: Colors.white,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildMiniSummaryCard(
                    label: 'กินเข้า',
                    value: _foodCalories.toString(),
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMiniSummaryCard(
                    label: 'เบิร์น workout',
                    value: _workoutBurn.toString(),
                    color: Colors.teal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMiniSummaryCard(
                    label: 'adjustment',
                    value: _adjustments.toString(),
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildBalanceCard(
              excessCalories: excessCalories,
              remainingCalories: remainingCalories,
              accentColor: excessCalories > 0 ? Colors.redAccent : primaryGreen,
            ),
            const SizedBox(height: 24),
            const Text(
              'เลือกโหมดการเผาผลาญ',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                ChoiceChip(
                  label: const Text('แนะนำเล่นท่าเดียวจบลดทุกแคล'),
                  selected: _mode == BurnMode.single,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _mode = BurnMode.single;
                      _selectedIds.clear();
                    });
                  },
                ),
                ChoiceChip(
                  label: const Text('แบ่งเล่นหลายท่า (ไม่เกิน 3 ท่า)'),
                  selected: _mode == BurnMode.multi,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _mode = BurnMode.multi;
                      _selectedIds.clear();
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              _mode == BurnMode.single
                  ? 'แนะนำท่าเดียว'
                  : 'แนะนำหลายท่า (สูงสุด 3 ท่า)',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            if (excessCalories <= 0)
              _buildNoExcessCard(accentGreen)
            else if (_mode == BurnMode.single)
              _buildSingleSuggestionCard(
                suggestion: singleSuggestion,
                accentColor: accentGreen,
              )
            else
              Column(
                children: comboSuggestions.isEmpty
                    ? [
                  _buildNoSuggestionCard(accentGreen),
                ]
                    : comboSuggestions.map((suggestion) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildSuggestionTile(
                      suggestion: suggestion,
                      selected: _selectedIds.contains(suggestion.id),
                      onTap: () => _toggleSelection(suggestion.id),
                      accentColor: accentGreen,
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 24),
            if (excessCalories > 0)
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _saving
                      ? null
                      : () {
                    final suggestions = _mode == BurnMode.single
                        ? [if (singleSuggestion != null) singleSuggestion]
                        : comboSuggestions;
                    if (suggestions.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('ยังไม่มีรายการแนะนำ')),
                      );
                      return;
                    }
                    _saveSelectedBurns(suggestions);
                  },
                  icon: _saving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    _saving ? 'กำลังบันทึก...' : 'บันทึกแคลส่วนเกิน',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              )
            else
              _buildNoExcessActionCard(blueAccent),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required String unit,
    required IconData icon,
    required Color color,
    required Color backgroundColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Text(unit, style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniSummaryCard({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceCard({
    required int excessCalories,
    required int remainingCalories,
    required Color accentColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              excessCalories > 0 ? Icons.trending_up : Icons.check_circle,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              excessCalories > 0
                  ? 'แคลส่วนเกินวันนี้ ${excessCalories.toString()} kcal\nเลือกท่าเพื่อลดแคลส่วนเกินให้ใกล้เป้าหมาย'
                  : 'วันนี้ยังไม่เกินเป้า\nตอนนี้เหลืออีก ${remainingCalories.toString()} kcal',
              style: const TextStyle(
                height: 1.4,
                color: Colors.black87,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionTile({
    required _BurnSuggestion suggestion,
    required bool selected,
    required VoidCallback onTap,
    required Color accentColor,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: selected ? accentColor : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: suggestion.category == 'cardio'
                      ? Colors.green.withOpacity(0.12)
                      : Colors.purple.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  suggestion.category == 'cardio'
                      ? Icons.directions_run
                      : Icons.fitness_center,
                  color: suggestion.category == 'cardio'
                      ? Colors.green
                      : Colors.purple,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      suggestion.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      suggestion.summaryText,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      suggestion.unitDescription,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Checkbox(
                value: selected,
                onChanged: (_) => onTap(),
                activeColor: accentColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSingleSuggestionCard({
    required _BurnSuggestion? suggestion,
    required Color accentColor,
  }) {
    if (suggestion == null) {
      return _buildNoSuggestionCard(accentColor);
    }

    final selected = _selectedIds.contains(suggestion.id);

    return _buildSuggestionTile(
      suggestion: suggestion,
      selected: selected,
      onTap: () => _toggleSelection(suggestion.id),
      accentColor: accentColor,
    );
  }

  Widget _buildNoSuggestionCard(Color accentColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.fitness_center, color: accentColor),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'ไม่พบแคลส่วนเกินวันนี้\nถ้าอยาก burn เพิ่มเพื่อความฟิต ยังสามารถเลือกท่าได้',
              style: TextStyle(color: Colors.black54, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoExcessCard(Color accentColor) {
    return _buildNoSuggestionCard(accentColor);
  }

  Widget _buildNoExcessActionCard(Color accentColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.info_outline, color: accentColor),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'วันนี้ยังไม่เกินเป้า\nลองดู Workout Planner หรือกลับมาพรุ่งนี้ได้เลย',
              style: TextStyle(color: Colors.black54, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
