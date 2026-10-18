import 'package:flutter/material.dart';
import 'package:statfit/utils/health_calculator.dart';

class TdeeScreen extends StatefulWidget {
  const TdeeScreen({super.key});

  @override
  State<TdeeScreen> createState() => _TdeeScreenState();
}

class _TdeeScreenState extends State<TdeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _ageController = TextEditingController();
  
  String _gender = 'ชาย';
  String _activityLevel = 'ไม่ออกกำลังกาย';

  final Map<String, double> _multipliers = {
    'ไม่ออกกำลังกาย': 1.2,
    'ออกกำลังกายเบาๆ 1-3 วัน/สัปดาห์': 1.375,
    'ปานกลาง 3-5 วัน/สัปดาห์': 1.55,
    'หนัก 6-7 วัน/สัปดาห์': 1.725,
    'หนักมาก': 1.9,
  };

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  void _calculateAndShowResult() {
    if (_formKey.currentState!.validate()) {
      final double weight = double.parse(_weightController.text);
      final double heightCm = double.parse(_heightController.text);
      final int age = int.parse(_ageController.text);
      final bool isMale = _gender == 'ชาย';

      final double bmr = HealthCalculator.calculateBMR(
        weightKg: weight,
        heightMeters: heightCm / 100,
        age: age,
        isMale: isMale,
      );

      final double tdee = HealthCalculator.calculateTDEE(bmr, _multipliers[_activityLevel]!);

      _showResultSheet(tdee);
    }
  }

  void _showResultSheet(double result) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "ผลลัพธ์การคำนวณ TDEE",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              Text(
                "${result.toStringAsFixed(0)}",
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E4D3A),
                ),
              ),
              const Text(
                "กิโลแคลอรี่ / วัน",
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              const SizedBox(height: 24),
              const Text(
                "ค่านี้คือพลังงานโดยรวมที่ร่างกายต้องใช้ในแต่ละวัน โดยคำนวณรวมจากระดับกิจกรรมที่คุณทำ",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E4D3A),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text("ตกลง", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1E4D3A);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('TDEE Calculator', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: primaryGreen,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "TDEE (Total Daily Energy Expenditure) ปริมาณพลังงานทั้งหมดที่ร่างกายใช้ในแต่ละวัน ใช้ในการวางแผนควบคุมน้ำหนัก ลดน้ำหนัก เพิ่มน้ำหนัก หรือรักษาน้ำหนักให้คงที่",
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
              const SizedBox(height: 32),

              _buildLabel("เพศ"),
              DropdownButtonFormField<String>(
                value: _gender,
                decoration: _inputDecoration(hint: "เลือกเพศ"),
                items: ['ชาย', 'หญิง'].map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _gender = val!),
              ),
              const SizedBox(height: 20),

              _buildLabel("น้ำหนัก (กก.)"),
              TextFormField(
                controller: _weightController,
                keyboardType: TextInputType.number,
                decoration: _inputDecoration(hint: "เช่น 60"),
                validator: (value) => value!.isEmpty ? 'กรุณากรอกน้ำหนัก' : null,
              ),
              const SizedBox(height: 20),

              _buildLabel("ส่วนสูง (ซม.)"),
              TextFormField(
                controller: _heightController,
                keyboardType: TextInputType.number,
                decoration: _inputDecoration(hint: "เช่น 170"),
                validator: (value) => value!.isEmpty ? 'กรุณากรอกส่วนสูง' : null,
              ),
              const SizedBox(height: 20),

              _buildLabel("อายุ (ปี)"),
              TextFormField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                decoration: _inputDecoration(hint: "เช่น 25"),
                validator: (value) => value!.isEmpty ? 'กรุณากรอกอายุ' : null,
              ),
              const SizedBox(height: 20),

              _buildLabel("กิจกรรมที่ทำเป็นประจำ"),
              DropdownButtonFormField<String>(
                value: _activityLevel,
                decoration: _inputDecoration(hint: "เลือกระดับกิจกรรม"),
                isExpanded: true,
                items: _multipliers.keys.map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value, style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _activityLevel = val!),
              ),
              const SizedBox(height: 48),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _calculateAndShowResult,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text(
                    "คำนวณ TDEE",
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1E4D3A), width: 2),
      ),
    );
  }
}
