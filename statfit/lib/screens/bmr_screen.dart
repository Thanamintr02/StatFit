import 'package:flutter/material.dart';
import 'package:statfit/utils/health_calculator.dart';

class BmrScreen extends StatefulWidget {
  const BmrScreen({super.key});

  @override
  State<BmrScreen> createState() => _BmrScreenState();
}

class _BmrScreenState extends State<BmrScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _ageController = TextEditingController();
  String _gender = 'ชาย';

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

      _showResultSheet(bmr);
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
                "ผลลัพธ์การคำนวณ BMR",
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
                "ค่านี้คือพลังงานขั้นต่ำที่ร่างกายต้องการเพื่อรักษาการทำงานของอวัยวะต่างๆ ภายในร่างกายขณะที่อยู่นิ่งๆ",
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
        title: const Text('BMR Calculator', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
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
                "BMR (Basal Metabolic Rate) คือ อัตราการความต้องการเผาผลาญของร่างกายในชีวิตประจำวัน หรือจำนวนแคลอรี่ขั้นต่ำที่ร่างกายต้องการใช้แต่ละวัน",
                style: TextStyle(color: Colors.grey, fontSize: 14),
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
                    "คำนวณ BMR",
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
