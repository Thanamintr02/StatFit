
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/services/calorie_log_service.dart';
import 'package:statfit/services/workout_planer_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WorkoutPlannerScreen extends StatefulWidget {
  const WorkoutPlannerScreen({super.key});

  @override
  State<WorkoutPlannerScreen> createState() => _WorkoutPlannerScreenState();
}

class _WorkoutPlannerScreenState extends State<WorkoutPlannerScreen> {
  final WorkoutPlannerService _service = WorkoutPlannerService();

  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _selectedDate = DateTime.now();

  bool _loading = true;
  bool _saving = false;
  String? _error;

  Map<String, dynamic>? _activePlan;
  List<Map<String, dynamic>> _planDays = [];
  List<Map<String, dynamic>> _dayExercises = [];

  final Map<String, String> _goalLabels = const {
    'beginner': 'Beginner',
    'body_builder': 'Body Builder',
    'lose_weight': 'Lose weight',
  };

  final Map<String, Color> _goalColors = const {
    'beginner': Color(0xFF2F855A),
    'body_builder': Color(0xFF805AD5),
    'lose_weight': Color(0xFFD69E2E),
  };

  @override
  void initState() {
    super.initState();
    _loadPlanner();
  }

  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  String _thaiMonthName(int month) {
    const months = [
      'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
      'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.'
    ];
    return months[month - 1];
  }

  String _thaiWeekday(DateTime date) {
    const weekdays = ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'];
    return weekdays[date.weekday - 1];
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  double _toDouble(dynamic value, [double fallback = 0]) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? fallback;
  }

  int _toInt(dynamic value, [int fallback = 0]) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? fallback;
  }

  double _exerciseCaloriesPerUnit(Map<String, dynamic> exercise) {
    final value = exercise['calories_per_unit'];
    if (value is num) return value.toDouble();

    final category = exercise['category'] as String? ?? 'cardio';
    final name = (exercise['exercise_name'] as String? ?? '').toLowerCase();
    final unitType = exercise['unit_type'] as String? ??
        (category == 'cardio' ? 'minute' : 'set');

    const cardioMap = {
      'jump rope': 12.0,
      'jogging': 10.0,
      'brisk walk': 5.0,
      'cycling': 8.0,
      'running': 11.0,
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

  double _exerciseUnits(Map<String, dynamic> exercise) {
    final category = exercise['category'] as String? ?? 'cardio';
    final unitType = exercise['unit_type'] as String? ??
        (category == 'cardio' ? 'minute' : 'set');

    if (unitType == 'minute') {
      return _toDouble(exercise['duration_min']);
    }
    return _toDouble(exercise['sets']);
  }

  double _exerciseBurnedCalories(Map<String, dynamic> exercise) {
    return _exerciseCaloriesPerUnit(exercise) * _exerciseUnits(exercise);
  }

  int _doneCount() {
    return _dayExercises.where((exercise) => exercise['is_done'] == true).length;
  }

  double _selectedDayBurnedCalories() {
    return _dayExercises.fold<double>(
      0,
          (sum, exercise) => sum + _exerciseBurnedCalories(exercise),
    );
  }

  Future<void> _loadPlanner() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final plan = await _service.getActivePlan();
      List<Map<String, dynamic>> days = [];
      List<Map<String, dynamic>> exercises = [];

      if (plan != null) {
        days = await _service.getPlanDays(plan['id'] as String);
        final today = _dateOnly(_selectedDate);
        final foundDay = days.firstWhere(
              (d) => d['workout_date'] == _dateKey(today),
          orElse: () => <String, dynamic>{},
        );
        if (foundDay.isNotEmpty) {
          exercises = await _service.getExercisesForDay(foundDay['id'] as String);
        }
      }

      if (!mounted) return;
      setState(() {
        _activePlan = plan;
        _planDays = days;
        _dayExercises = exercises;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadDay(DateTime date) async {
    final normalized = _dateOnly(date);
    setState(() {
      _selectedDate = normalized;
      _dayExercises = [];
    });

    if (_activePlan == null) return;

    final day = _planDays.firstWhere(
          (d) => d['workout_date'] == _dateKey(normalized),
      orElse: () => <String, dynamic>{},
    );

    if (day.isEmpty) return;

    try {
      final exercises = await _service.getExercisesForDay(day['id'] as String);
      if (!mounted) return;
      setState(() => _dayExercises = exercises);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('โหลดกิจกรรมไม่สำเร็จ: $e')),
      );
    }
  }

  Future<void> _showCreatePlanSheet() async {
    final goal = ValueNotifier<String>('lose_weight');
    DateTime startDate = _selectedDate;
    final titleController = TextEditingController(text: 'Workout Plan');

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'สร้างตารางสัปดาห์ใหม่',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'ชื่อแผน',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: goal.value,
                      items: _goalLabels.entries
                          .map(
                            (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() => goal.value = value);
                      },
                      decoration: const InputDecoration(
                        labelText: 'Course',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: startDate,
                          firstDate: DateTime.now().subtract(const Duration(days: 365)),
                          lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
                        );
                        if (picked != null) {
                          setModalState(() => startDate = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_month),
                      label: Text('เริ่มวันที่ ${startDate.day}/${startDate.month}/${startDate.year}'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'แผนจะถูกสร้าง 7 วันต่อเนื่องจากวันที่เริ่มต้น',
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('ยกเลิก'),
                          ),
                        ),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('สร้างตาราง'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    final selectedGoal = goal.value;
    final planTitle = titleController.text;

    titleController.dispose();
    goal.dispose();

    if (result != true) return;

    setState(() => _saving = true);
    try {
      await _service.createPlanFromTemplate(
        goal: selectedGoal,
        title: planTitle,
        startDate: startDate,
      );
      await _loadPlanner();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('สร้างตารางสำเร็จ')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('สร้างตารางไม่สำเร็จ: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showEditDaySheet(Map<String, dynamic> day) async {
    final titleController = TextEditingController(text: day['title'] as String? ?? '');
    final notesController = TextEditingController(text: day['notes'] as String? ?? '');
    String dayType = day['day_type'] as String? ?? 'workout';

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'แก้ไขวันที่ ${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: dayType,
                      items: const [
                        DropdownMenuItem(value: 'workout', child: Text('Workout')),
                        DropdownMenuItem(value: 'cardio', child: Text('Cardio')),
                        DropdownMenuItem(value: 'active_recovery', child: Text('Active Recovery')),
                        DropdownMenuItem(value: 'rest', child: Text('Rest')),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() => dayType = value);
                      },
                      decoration: const InputDecoration(
                        labelText: 'ประเภทวัน',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'หัวข้อ',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'หมายเหตุ',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('ยกเลิก'),
                          ),
                        ),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async {
                              await _service.updateDay(
                                dayId: day['id'] as String,
                                dayType: dayType,
                                title: titleController.text.trim(),
                                notes: notesController.text.trim(),
                              );
                              if (context.mounted) {
                                Navigator.pop(context, true);
                              }
                            },
                            child: const Text('บันทึก'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    notesController.dispose();

    if (result == true) {
      await _loadPlanner();
      await _loadDay(_selectedDate);
    }
  }

  Future<void> _showAddExerciseSheet(String dayId) async {
    final library = await _service.getExerciseLibrary();
    if (!mounted) return;

    final categories = <String>{'cardio', 'weight_training'};
    String activeCategory = 'cardio';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = library.where((e) => e['category'] == activeCategory).toList();

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'เพิ่ม activity',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: categories.map((category) {
                        final selected = category == activeCategory;
                        return ChoiceChip(
                          label: Text(category == 'cardio' ? 'Cardio' : 'Weight Training'),
                          selected: selected,
                          onSelected: (_) => setModalState(() => activeCategory = category),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 380,
                      child: ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final exercise = filtered[index];
                          final unitType = exercise['unit_type'] as String? ??
                              (exercise['category'] == 'cardio' ? 'minute' : 'set');
                          final calories = _toDouble(exercise['calories_per_unit']);
                          return Card(
                            child: ListTile(
                              title: Text(exercise['name_th'] as String? ?? ''),
                              subtitle: Text(
                                '${exercise['level'] ?? '-'} • ${exercise['muscle_group'] ?? '-'} • ${unitType == 'minute' ? '1 นาที' : '1 set'} / ${calories.toStringAsFixed(0)} kcal',
                              ),
                              trailing: const Icon(Icons.add),
                              onTap: () async {
                                await _service.addExerciseToDay(
                                  dayId: dayId,
                                  category: exercise['category'] as String,
                                  exerciseName: exercise['name_th'] as String,
                                  sets: _toInt(exercise['default_sets']),
                                  reps: _toInt(exercise['default_reps']),
                                  durationMin: _toInt(exercise['default_duration_min']),
                                  restSec: 60,
                                );
                                if (context.mounted) Navigator.pop(context);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    await _loadPlanner();
    await _loadDay(_selectedDate);
  }

  Future<void> _saveSelectedDayWorkout() async {
    if (_saving) return;

    final day = _planDays.firstWhere(
          (d) => d['workout_date'] == _dateKey(_selectedDate),
      orElse: () => <String, dynamic>{},
    );

    if (day.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ยังไม่มีแผนของวันนี้')),
      );
      return;
    }

    final doneExercises = _dayExercises.where((exercise) => exercise['is_done'] == true).toList();
    if (doneExercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาติ๊กเลือกท่าที่ทำเสร็จก่อนบันทึก')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final result = await _service.saveWorkoutSessionForDay(
        dayId: day['id'] as String,
        workoutDate: _selectedDate,
        title: (day['title'] as String?) ?? 'Workout Day',
        exercises: doneExercises,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'บันทึก workout สำเร็จ • -${(result['total_burned'] as num).toStringAsFixed(0)} kcal',
          ),
        ),
      );

      await _loadPlanner();
      await _loadDay(_selectedDate);

      if (_isToday(_selectedDate)) {
        final netCalories = await CalorieLogService().getTodayTotal();
        if (mounted) {
          await context.read<UserProvider>().setCurrentConsumedCalories(netCalories.toDouble());
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('บันทึก workout ไม่สำเร็จ: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final username = user?.userMetadata?['username'] as String?;
    final displayName = (username != null && username.trim().isNotEmpty)
        ? username.trim()
        : (user?.email?.split('@').first ?? 'Workout');

    final monthStart = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekdayIndex = monthStart.weekday - 1;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text('Workout Planner • $displayName'),
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: _saving ? null : _showCreatePlanSheet,
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'เพิ่ม Activity',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _showCreatePlanSheet,
        icon: const Icon(Icons.add),
        label: const Text('เพิ่ม Activity'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('โหลดข้อมูลไม่สำเร็จ: $_error'))
          : RefreshIndicator(
        onRefresh: _loadPlanner,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildCalendarHeader(),
            const SizedBox(height: 12),
            _buildWeekdaysRow(),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: firstWeekdayIndex + daysInMonth,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
                childAspectRatio: 0.9,
              ),
              itemBuilder: (context, index) {
                if (index < firstWeekdayIndex) {
                  return const SizedBox.shrink();
                }

                final dayNumber = index - firstWeekdayIndex + 1;
                final date = DateTime(_focusedMonth.year, _focusedMonth.month, dayNumber);
                final isSelected = _dateKey(date) == _dateKey(_selectedDate);
                final hasPlan = _planDays.any((d) => d['workout_date'] == _dateKey(date));

                return GestureDetector(
                  onTap: () => _loadDay(date),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF279F6C) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: hasPlan ? const Color(0xFF279F6C) : Colors.transparent,
                        width: 1.2,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Center(
                          child: Text(
                            '$dayNumber',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                        if (hasPlan)
                          const Positioned(
                            bottom: 8,
                            left: 0,
                            right: 0,
                            child: Align(
                              alignment: Alignment.center,
                              child: CircleAvatar(radius: 3, backgroundColor: Colors.redAccent),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            _buildSelectedDayCard(),
            const SizedBox(height: 16),
            if (_activePlan == null) _buildEmptyState(),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarHeader() {
    return Row(
      children: [
        IconButton(
          onPressed: () {
            setState(() {
              _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
            });
          },
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_thaiMonthName(_focusedMonth.month)} ${_focusedMonth.year + 543}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                _activePlan == null ? 'ยังไม่มี workout plan' : 'แตะวันที่เพื่อแก้ไขแผน',
                style: const TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () {
            setState(() {
              _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
            });
          },
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _buildWeekdaysRow() {
    const names = ['อาทิตย์', 'จันทร์', 'อังคาร', 'พุธ', 'พฤหัสบดี', 'ศุกร์', 'เสาร์'];
    return Row(
      children: names
          .map(
            (n) => Expanded(
          child: Center(
            child: Text(
              n,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        ),
      )
          .toList(),
    );
  }

  Widget _buildSelectedDayCard() {
    final day = _planDays.firstWhere(
          (d) => d['workout_date'] == _dateKey(_selectedDate),
      orElse: () => <String, dynamic>{},
    );

    final hasDay = day.isNotEmpty;
    final goal = _activePlan?['goal'] as String?;
    final goalColor = _goalColors[goal] ?? const Color(0xFF279F6C);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(_thaiWeekday(_selectedDate), style: const TextStyle(color: Colors.black54)),
                  ],
                ),
              ),
              if (goal != null)
                Chip(
                  label: Text(_goalLabels[goal] ?? goal),
                  backgroundColor: goalColor.withValues(alpha: 0.12),
                  side: BorderSide(color: goalColor.withValues(alpha: 0.35)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!hasDay) ...[
            const Text(
              'วันนี้ยังไม่มีแผน',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              'กดปุ่ม + เพื่อเริ่มสร้าง workout plan หรือเพิ่ม activity ให้วันนี้',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _saving ? null : _showCreatePlanSheet,
              icon: const Icon(Icons.add),
              label: const Text('สร้างตารางใหม่'),
            ),
          ] else ...[
            Text(
              day['title'] as String? ?? 'Workout Day',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(day['notes'] as String? ?? '', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 12),
            ..._dayExercises.map((exercise) {
              final lib = exercise['exercise_library'] as Map<String, dynamic>?;
              final name = exercise['exercise_name'] as String? ?? lib?['name_th'] as String? ?? '-';
              final category = exercise['category'] as String? ?? lib?['category'] as String? ?? '-';
              final isDone = exercise['is_done'] as bool? ?? false;
              final sets = exercise['sets'];
              final reps = exercise['reps'];
              final duration = exercise['duration_min'];

              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  leading: Icon(
                    category == 'cardio' ? Icons.directions_run : Icons.fitness_center,
                    color: category == 'cardio' ? const Color(0xFF279F6C) : const Color(0xFF5B21B6),
                  ),
                  title: Text(name),
                  subtitle: Text(
                    category == 'cardio'
                        ? '${duration ?? 0} นาที • 1 นาที / ${_exerciseCaloriesPerUnit(exercise).toStringAsFixed(0)} kcal'
                        : '${sets ?? 0} เซ็ต x ${reps ?? 0} ครั้ง • 1 set / ${_exerciseCaloriesPerUnit(exercise).toStringAsFixed(0)} kcal',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: isDone,
                        onChanged: (v) {
                          if (v == null) return;
                          _service.toggleExerciseDone(
                            exerciseId: exercise['id'] as String,
                            value: v,
                          );
                          setState(() {
                            exercise['is_done'] = v;
                          });
                        },
                      ),
                      IconButton(
                        onPressed: () async {
                          await _service.deleteExercise(exercise['id'] as String);
                          await _loadPlanner();
                          await _loadDay(_selectedDate);
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF279F6C).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'ทำแล้ว ${_doneCount()}/${_dayExercises.length} ท่า',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    'เบิร์น ${_selectedDayBurnedCalories().toStringAsFixed(0)} kcal',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _saving || _doneCount() == 0 ? null : _saveSelectedDayWorkout,
                icon: _saving
                    ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.check_circle_outline),
                label: Text(_saving ? 'กำลังบันทึก...' : 'บันทึกวันนี้'),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : () => _showEditDaySheet(day),
                    icon: const Icon(Icons.edit),
                    label: const Text('แก้ไขวันนี้'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : () => _showAddExerciseSheet(day['id'] as String),
                    icon: const Icon(Icons.add),
                    label: const Text('เพิ่มท่า'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'สำหรับผู้ใช้ใหม่',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'ตอนนี้ให้เห็นแค่ปฏิทินก่อน กด + เพื่อเริ่มสร้างแผน 7 วัน จากนั้นคุณสามารถเข้าไปในแต่ละวันเพื่อแก้ เพิ่ม ลบ หรือเปลี่ยนท่าได้',
            style: TextStyle(color: Colors.black54, height: 1.45),
          ),
        ],
      ),
    );
  }
}
