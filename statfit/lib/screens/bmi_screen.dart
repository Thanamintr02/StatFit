import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

class BmiScreen extends StatefulWidget {
  const BmiScreen({super.key});

  @override
  State<BmiScreen> createState() => _BmiScreenState();
}

class _BmiScreenState extends State<BmiScreen> {
  final TextEditingController _weightController = TextEditingController(text: "65");
  final TextEditingController _heightController = TextEditingController(text: "170");
  double _bmi = 22.5;
  String _status = "You have a healthy weight!";
  Color _statusColor = const Color(0xFF1E4D3A);

  void _calculateBMI() {
    double? weight = double.tryParse(_weightController.text);
    double? height = double.tryParse(_heightController.text);

    if (weight != null && height != null && height > 0) {
      setState(() {
        _bmi = weight / ((height / 100) * (height / 100));
        if (_bmi < 18.5) {
          _status = "You are underweight.";
          _statusColor = Colors.orange;
        } else if (_bmi < 25) {
          _status = "You have a healthy weight!";
          _statusColor = const Color(0xFF1E4D3A);
        } else {
          _status = "You are overweight.";
          _statusColor = Colors.red;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1E4D3A);

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('BMI Tracker', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: primaryGreen,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            const Text(
              "ดัชนีมวลกาย (BMI: Body Mass Index) มีค่าเท่ากับ น้ำหนักเป็นกิโลกรัม หารด้วยส่วนสูงเป็นเมตรสองครั้ง ซึ่งดัชนีมวลกายปกติ คือ 18.5 - 22.9",
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
            const SizedBox(height: 32),

            // Top Chart: Half-Circle Gauge
            Container(
              height: 200,
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: SfRadialGauge(
                axes: <RadialAxis>[
                  RadialAxis(
                    minimum: 15,
                    maximum: 40,
                    startAngle: 180,
                    endAngle: 0,
                    showLabels: false,
                    showTicks: false,
                    axisLineStyle: const AxisLineStyle(
                      thickness: 0.2,
                      cornerStyle: CornerStyle.bothCurve,
                      thicknessUnit: GaugeSizeUnit.factor,
                    ),
                    pointers: <GaugePointer>[
                      NeedlePointer(
                        value: _bmi,
                        needleColor: primaryGreen,
                        knobStyle: const KnobStyle(color: primaryGreen),
                      )
                    ],
                    ranges: <GaugeRange>[
                      GaugeRange(startValue: 15, endValue: 18.5, color: Colors.orange, startWidth: 20, endWidth: 20),
                      GaugeRange(startValue: 18.5, endValue: 25, color: primaryGreen, startWidth: 20, endWidth: 20),
                      GaugeRange(startValue: 25, endValue: 40, color: Colors.red, startWidth: 20, endWidth: 20),
                    ],
                  )
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Weight Input
            _buildInputCard(
              label: "Current Weight (kg)",
              controller: _weightController,
              icon: Icons.monitor_weight_outlined,
            ),
            const SizedBox(height: 16),

            // Height Input
            _buildInputCard(
              label: "Height (cm)",
              controller: _heightController,
              icon: Icons.height,
            ),
            const SizedBox(height: 24),

            // Status Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: _cardDecoration(),
              child: Row(
                children: [
                  Icon(Icons.lightbulb_outline, color: _statusColor, size: 30),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "BMI: ${_bmi.toStringAsFixed(1)}",
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          "💡 Status: $_status",
                          style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Calculate Button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _calculateBMI,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  elevation: 0,
                ),
                child: const Text("RECALCULATE BMI", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputCard({required String label, required TextEditingController controller, required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: _cardDecoration(),
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF1E4D3A)),
          border: InputBorder.none,
          labelStyle: const TextStyle(color: Colors.grey),
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}
