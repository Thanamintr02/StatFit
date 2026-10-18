import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/utils/health_calculator.dart';
import 'package:statfit/screens/home_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final TextEditingController _heightController =
  TextEditingController(text: '0');
  final TextEditingController _weightController =
  TextEditingController(text: '0');
  final TextEditingController _ageController =
  TextEditingController(text: '0');

  String _selectedGender = 'ชาย';
  String _selectedActivityLevel = 'sedentary';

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

    if (!mounted) {
      _bmi = bmi;
      _bmr = bmr;
      _tdee = tdee;
      return;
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
        const SnackBar(
          content: Text('กรุณากรอกข้อมูลให้ครบถ้วนและถูกต้อง'),
        ),
      );
      return;
    }

    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ไม่พบ session กรุณาเข้าสู่ระบบใหม่'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Recalculate with the latest values before saving.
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

    setState(() => _isLoading = true);

    try {
      final updated = await supabase
          .from('profiles')
          .update({
        'weight': weight,
        'height': height,
        'age': age,
        'gender': _selectedGender,
        'activity_level': _selectedActivityLevel,
        'tdee_target': tdee,
      })
          .eq('id', user.id)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'ไม่พบ profile row ของผู้ใช้นี้ กรุณาตรวจสอบ Trigger ใน Supabase',
        );
      }

      // Do not access BuildContext after await until mounted is checked.
      if (!mounted) return;
      final userProvider = context.read<UserProvider>();

      await userProvider.updateProfile(
        height: height,
        weight: weight,
        age: age,
        gender: _selectedGender,
        activityLevel: _selectedActivityLevel,
        tdeeTarget: tdee,
      );
      await userProvider.setCurrentConsumedCalories(0.0);

      if (!mounted) return;

      setState(() {
        _bmi = bmi;
        _bmr = bmr;
        _tdee = tdee;
      });

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
            (route) => false,
      );
    } on PostgrestException catch (e) {
      debugPrint('Profile update error: ${e.message}');
      debugPrint('code: ${e.code}; details: ${e.details}; hint: ${e.hint}');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('บันทึกข้อมูลไม่สำเร็จ: ${e.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      debugPrint('Unexpected profile error: $e');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('เกิดข้อผิดพลาด: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF279F6C);

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: primaryGreen,
        elevation: 0,
        title: const Text(
          'ข้อมูลส่วนตัว',
          style: TextStyle(color: Colors.white),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _isLoading ? null : () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(height: 40, width: double.infinity, color: primaryGreen),
            Padding(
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
                  const SizedBox(height: 16),
                  _buildInputCard(
                    label: 'ส่วนสูง (cm)',
                    icon: Icons.height,
                    child: TextField(
                      controller: _heightController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _calculateMetrics(),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: '0',
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                  _buildInputCard(
                    label: 'น้ำหนัก (kg)',
                    icon: Icons.monitor_weight_outlined,
                    child: TextField(
                      controller: _weightController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => _calculateMetrics(),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: '0',
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                  _buildInputCard(
                    label: 'อายุ (ปี)',
                    icon: Icons.cake_outlined,
                    child: TextField(
                      controller: _ageController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _calculateMetrics(),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: '0',
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                  _buildInputCard(
                    label: 'เพศ',
                    icon: Icons.person_outline,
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
                  _buildInputCard(
                    label: 'ระดับกิจกรรม',
                    icon: Icons.directions_run,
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
                  const SizedBox(height: 32),
                  const Text(
                    'เป้าหมายพลังงานของคุณ',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildMetricItem('BMI', _bmi.toStringAsFixed(1), primaryGreen),
                        _buildDivider(),
                        _buildMetricItem('BMR', '${_bmr.toInt()} Kcal', Colors.black87),
                        _buildDivider(),
                        _buildMetricItem('TDEE', '${_tdee.toInt()} Kcal', Colors.black87),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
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
                        'บันทึกข้อมูลและเริ่มใช้งาน',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputCard({
    required String label,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF279F6C).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: const Color(0xFF279F6C), size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          SizedBox(width: 140, child: child),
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

  Widget _buildDivider() {
    return Container(height: 40, width: 1, color: Colors.grey.shade300);
  }
}
