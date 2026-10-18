import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/utils/health_calculator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _heightController;
  late TextEditingController _weightController;
  late TextEditingController _ageController;

  late String _selectedGender;
  late String _selectedActivityLevel;

  double _bmi = 0;
  double _bmr = 0;
  double _tdee = 0;
  bool _isLoading = false;

  final Map<String, double> _activityMultipliers = {
    'sedentary': 1.2,
    'light': 1.375,
    'moderate': 1.55,
    'very_active': 1.725,
  };

  final Map<String, String> _activityLabels = {
    'sedentary': 'น้อย / ไม่ออกกำลังกาย',
    'light': '1-3 ครั้ง / สัปดาห์',
    'moderate': '3-5 ครั้ง / สัปดาห์',
    'very_active': '5-6 ครั้ง / สัปดาห์',
  };

  @override
  void initState() {
    super.initState();
    final userProvider = context.read<UserProvider>();

    _heightController = TextEditingController(
      text: userProvider.height.toStringAsFixed(0),
    );
    _weightController = TextEditingController(
      text: userProvider.weight.toStringAsFixed(0),
    );
    _ageController = TextEditingController(text: userProvider.age.toString());

    _selectedGender = ['ชาย', 'หญิง'].contains(userProvider.gender)
        ? userProvider.gender
        : 'ชาย';
    _selectedActivityLevel = _activityMultipliers.containsKey(
      userProvider.activityLevel,
    )
        ? userProvider.activityLevel
        : 'sedentary';

    _calculateMetrics();
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  void _calculateMetrics() {
    final height = double.tryParse(_heightController.text);
    final weight = double.tryParse(_weightController.text);
    final age = int.tryParse(_ageController.text);
    final multiplier = _activityMultipliers[_selectedActivityLevel];

    var bmi = 0.0;
    var bmr = 0.0;
    var tdee = 0.0;

    if (height != null &&
        weight != null &&
        age != null &&
        height > 0 &&
        weight > 0 &&
        age > 0 &&
        multiplier != null) {
      final heightMeters = height / 100;
      bmi = HealthCalculator.calculateBMI(weight, heightMeters);
      bmr = HealthCalculator.calculateBMR(
        weightKg: weight,
        heightMeters: heightMeters,
        age: age,
        isMale: _selectedGender == 'ชาย',
      );
      tdee = HealthCalculator.calculateTDEE(bmr, multiplier);
    }

    setState(() {
      _bmi = bmi;
      _bmr = bmr;
      _tdee = tdee;
    });
  }

  Future<void> _saveProfile() async {
    if (_isLoading) return;

    final height = double.tryParse(_heightController.text);
    final weight = double.tryParse(_weightController.text);
    final age = int.tryParse(_ageController.text);

    if (height == null ||
        weight == null ||
        age == null ||
        height <= 0 ||
        weight <= 0 ||
        age <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณากรอกข้อมูลให้ถูกต้อง')),
      );
      return;
    }

    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาเข้าสู่ระบบใหม่')),
      );
      return;
    }

    final multiplier = _activityMultipliers[_selectedActivityLevel];
    if (multiplier == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ระดับกิจกรรมไม่ถูกต้อง')),
      );
      return;
    }

    final heightMeters = height / 100;
    final bmi = HealthCalculator.calculateBMI(weight, heightMeters);
    final bmr = HealthCalculator.calculateBMR(
      weightKg: weight,
      heightMeters: heightMeters,
      age: age,
      isMale: _selectedGender == 'ชาย',
    );
    final tdee = HealthCalculator.calculateTDEE(bmr, multiplier);

    if (tdee <= 0 || !tdee.isFinite) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ไม่สามารถคำนวณเป้าหมายพลังงานได้')),
      );
      return;
    }

    // Capture provider before awaiting network operations.
    final userProvider = context.read<UserProvider>();
    setState(() => _isLoading = true);

    try {
      final updated = await supabase
          .from('profiles')
          .update({
        'height': height,
        'weight': weight,
        'age': age,
        'gender': _selectedGender,
        'activity_level': _selectedActivityLevel,
        'tdee_target': tdee,
      })
          .eq('id', user.id)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception('ไม่พบ profile ของผู้ใช้ กรุณาตรวจสอบ Trigger ใน Supabase');
      }

      if (!mounted) return;

      await userProvider.updateProfile(
        height: height,
        weight: weight,
        age: age,
        gender: _selectedGender,
        activityLevel: _selectedActivityLevel,
        tdeeTarget: tdee,
      );

      if (!mounted) return;
      setState(() {
        _bmi = bmi;
        _bmr = bmr;
        _tdee = tdee;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('บันทึกข้อมูลสำเร็จ')),
      );
    } on PostgrestException catch (e) {
      debugPrint('Profile update error: ${e.message}');
      debugPrint('code: ${e.code}; details: ${e.details}; hint: ${e.hint}');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('บันทึกไม่สำเร็จ: ${e.message}')),
      );
    } catch (e) {
      debugPrint('Save profile error: $e');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('บันทึกไม่สำเร็จ: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1E4D3A);

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: primaryGreen,
        elevation: 0,
        title: const Text(
          'ข้อมูลส่วนตัว',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _isLoading ? null : () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ข้อมูลสัดส่วนของคุณ',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Column(
                  children: [
                    _buildiOSLikeInput(
                      icon: Icons.height,
                      label: 'ส่วนสูง (cm)',
                      child: TextField(
                        controller: _heightController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.right,
                        onChanged: (_) => _calculateMetrics(),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: '0',
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 60),
                    _buildiOSLikeInput(
                      icon: Icons.monitor_weight_outlined,
                      label: 'น้ำหนัก (kg)',
                      child: TextField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.right,
                        onChanged: (_) => _calculateMetrics(),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: '0',
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 60),
                    _buildiOSLikeInput(
                      icon: Icons.cake_outlined,
                      label: 'อายุ (ปี)',
                      child: TextField(
                        controller: _ageController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        onChanged: (_) => _calculateMetrics(),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: '0',
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 60),
                    _buildiOSLikeInput(
                      icon: Icons.person_outline,
                      label: 'เพศ',
                      child: DropdownButton<String>(
                        value: _selectedGender,
                        underline: const SizedBox(),
                        isExpanded: true,
                        onChanged: _isLoading
                            ? null
                            : (String? newValue) {
                          if (newValue != null) {
                            setState(() => _selectedGender = newValue);
                            _calculateMetrics();
                          }
                        },
                        items: ['ชาย', 'หญิง'].map((value) {
                          return DropdownMenuItem<String>(
                            value: value,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(value),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const Divider(height: 1, indent: 60),
                    _buildiOSLikeInput(
                      icon: Icons.directions_run,
                      label: 'ระดับกิจกรรม',
                      child: DropdownButton<String>(
                        value: _selectedActivityLevel,
                        underline: const SizedBox(),
                        isExpanded: true,
                        onChanged: _isLoading
                            ? null
                            : (String? newValue) {
                          if (newValue != null) {
                            setState(() => _selectedActivityLevel = newValue);
                            _calculateMetrics();
                          }
                        },
                        items: _activityLabels.entries.map((entry) {
                          return DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(entry.value),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'เป้าหมายพลังงานของคุณ',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildMetricItem('BMI', _bmi.toStringAsFixed(1), primaryGreen),
                    _buildVerticalDivider(),
                    _buildMetricItem('BMR', '${_bmr.toInt()} Kcal', Colors.black87),
                    _buildVerticalDivider(),
                    _buildMetricItem('TDEE', '${_tdee.toInt()} Kcal', Colors.black87),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 48),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
                    : const Text(
                  'บันทึกข้อมูล',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildiOSLikeInput({
    required IconData icon,
    required String label,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF1E4D3A).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: const Color(0xFF1E4D3A), size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(flex: 3, child: child),
        ],
      ),
    );
  }

  Widget _buildMetricItem(String label, String value, Color valueColor) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.grey,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalDivider() {
    return Container(height: 40, width: 1, color: Colors.grey.shade300);
  }
}
