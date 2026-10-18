import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/services/calorie_log_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiScanScreen extends StatefulWidget {
  const AiScanScreen({super.key});

  @override
  State<AiScanScreen> createState() => _AiScanScreenState();
}

class _AiScanScreenState extends State<AiScanScreen> {
  File? _image;
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;
  String? _result;
  String? _pendingFoodName;
  int? _pendingCalories;

  String _mimeTypeForPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    // Supabase Edge Function accepts JPEG, PNG and WebP only.
    // image_picker normally supplies a supported image path; use JPEG as fallback.
    return 'image/jpeg';
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isLoading) return;

    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (pickedFile == null || !mounted) return;

      final image = File(pickedFile.path);
      setState(() {
        _image = image;
        _result = null;
        _pendingFoodName = null;
        _pendingCalories = null;
      });

      await _analyzeFoodWithEdgeFunction(image);
    } catch (e) {
      if (!mounted) return;
      setState(() => _result = 'เลือกรูปภาพไม่สำเร็จ: $e');
    }
  }

  Future<void> _analyzeFoodWithEdgeFunction(File image) async {
    setState(() {
      _isLoading = true;
      _result = null;
      _pendingFoodName = null;
      _pendingCalories = null;
    });

    try {
      final bytes = await image.readAsBytes();
      final imageBase64 = base64Encode(bytes);
      final mimeType = _mimeTypeForPath(image.path);

      dynamic payload;
      const maxRetries = 2;

      for (int attempt = 0; attempt <= maxRetries; attempt++) {
        try {
          final response = await Supabase.instance.client.functions.invoke(
            'analyze-food',
            body: {
              'imageBase64': imageBase64,
              'mimeType': mimeType,
            },
          );
          payload = response.data;
          break; // สำเร็จแล้วออกจากลูป retry
        } on FunctionsHttpException catch (fe) {
          // หากเจอ 502 หรือ 503 (ชั่วคราว) ให้ลองใหม่อัตโนมัติสูงสุด 2 ครั้ง
          if ((fe.status == 502 || fe.status == 503) && attempt < maxRetries) {
            debugPrint('Gemini transient error status=${fe.status}, retrying (${attempt + 1}/$maxRetries)...');
            await Future.delayed(Duration(milliseconds: 1500 * (attempt + 1)));
            continue;
          }
          rethrow;
        }
      }

      if (payload is! Map) {
        throw Exception('รูปแบบคำตอบจาก analyze-food ไม่ถูกต้อง');
      }

      final foodNameValue = payload['foodName'];
      final caloriesValue = payload['calories'];
      if (foodNameValue is! String || foodNameValue.trim().isEmpty) {
        throw Exception('AI ไม่ได้ส่งชื่ออาหารกลับมา');
      }

      final int? calories = caloriesValue is num
          ? caloriesValue.toInt()
          : int.tryParse('$caloriesValue');
      if (calories == null || calories < 0 || calories > 20000) {
        throw Exception('AI ส่งจำนวนแคลอรี่ไม่ถูกต้อง');
      }

      if (!mounted) return;
      if (foodNameValue.trim() == 'ไม่พบอาหาร' || calories == 0) {
        setState(() {
          _pendingFoodName = null;
          _pendingCalories = null;
          _result = 'ไม่พบอาหารที่ชัดเจนในภาพ กรุณาถ่ายรูปใหม่';
        });
        return;
      }

      setState(() {
        _pendingFoodName = foodNameValue.trim();
        _pendingCalories = calories;
        _result = payload['text'] is String
            ? payload['text'] as String
            : 'พบ: ${foodNameValue.trim()} - $calories Kcal';
      });
    } on FunctionsHttpException catch (fe) {
      debugPrint('Supabase Edge Function error: status=${fe.status}, details=${fe.details}');
      if (!mounted) return;

      String errorMessage = 'เซิร์ฟเวอร์ Gemini หนาแน่นชั่วคราว (HTTP 503)\nกรุณากดลองใหม่อีกครั้งในอีกสักครู่';
      if (fe.details is Map && (fe.details as Map)['error'] != null) {
        errorMessage = (fe.details as Map)['error'].toString();
      }

      setState(() {
        _pendingFoodName = null;
        _pendingCalories = null;
        _result = 'วิเคราะห์อาหารไม่สำเร็จ\n$errorMessage';
      });
    } catch (e) {
      debugPrint('Food analysis error: $e');
      if (!mounted) return;
      setState(() {
        _pendingFoodName = null;
        _pendingCalories = null;
        _result = 'วิเคราะห์อาหารไม่สำเร็จ\nกรุณาลองใหม่อีกครั้ง';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveResultToDiary() async {
    final foodName = _pendingFoodName;
    final calories = _pendingCalories;

    if (foodName == null || calories == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ไม่มีผลวิเคราะห์ที่ถูกต้องให้บันทึก')),
      );
      return;
    }

    if (Supabase.instance.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาเข้าสู่ระบบก่อนบันทึกอาหาร')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final service = CalorieLogService();
      await service.addLog(
        foodName: foodName,
        calories: calories,
        source: 'AI_SCAN',
      );

      // บันทึกสำเร็จแล้ว อย่าถือว่าการ refresh ยอดรวมเป็นส่วนหนึ่งของ INSERT
      // เพราะถ้า refresh ล้มเหลว ผู้ใช้อาจกดบันทึกซ้ำจนเกิด log ซ้ำได้
      if (mounted) {
        setState(() {
          _result = null;
          _pendingFoodName = null;
          _pendingCalories = null;
        });
      }

      try {
        final total = await service.getTodayTotal();
        if (mounted) {
          await context
              .read<UserProvider>()
              .setCurrentConsumedCalories(total.toDouble());
        }
      } catch (refreshError) {
        debugPrint('Could not refresh today total: $refreshError');
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('บันทึกอาหารสำเร็จ')),
      );
    } catch (e) {
      debugPrint('Save calorie log error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('บันทึกอาหารไม่สำเร็จ: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1E4D3A);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "สแกนอาหารด้วย AI",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              const SizedBox(height: 40),
              // Viewfinder Section
              Center(
                child: Stack(
                  children: [
                    Container(
                      width: 280,
                      height: 280,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade900,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _image != null
                            ? Image.file(_image!, fit: BoxFit.cover)
                            : const Center(
                          child: Icon(Icons.restaurant, color: Colors.white24, size: 80),
                        ),
                      ),
                    ),
                    // Futuristic Corner Brackets
                    Positioned(top: 0, left: 0, child: _buildCorner(top: true, left: true)),
                    Positioned(top: 0, right: 0, child: _buildCorner(top: true, left: false)),
                    Positioned(bottom: 0, left: 0, child: _buildCorner(top: false, left: true)),
                    Positioned(bottom: 0, right: 0, child: _buildCorner(top: false, left: false)),

                    if (_isLoading)
                      Container(
                        width: 280,
                        height: 280,
                        decoration: BoxDecoration(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: CircularProgressIndicator(color: primaryGreen),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                "ถ่ายรูปอาหาร\nระบบจะวิเคราะห์แคลอรี่ให้ทันที",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
              ),
              const Spacer(),
              // Bottom Controls
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.image, color: Colors.white, size: 32),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text("การขอเข้าถึงคลังรูปภาพ"),
                            content: const Text("คุณยินยอมที่จะให้แอปของเราเข้าถึงคลังรูปภาพของคุณหรือไม่"),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text("ไม่ยินยอม"),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _pickImage(ImageSource.gallery);
                                },
                                child: const Text("ยินยอม"),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    GestureDetector(
                      onTap: () => _pickImage(ImageSource.camera),
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: primaryGreen,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: primaryGreen.withOpacity(0.4),
                              blurRadius: 20,
                              spreadRadius: 5,
                            )
                          ],
                        ),
                        child: const Icon(Icons.camera_alt, color: Colors.white, size: 36),
                      ),
                    ),
                    const SizedBox(width: 48), // Spacing placeholder
                  ],
                ),
              ),
            ],
          ),
          // Result Card Overlay
          if (_result != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _buildResultCard(primaryGreen),
            ),
        ],
      ),
    );
  }

  Widget _buildCorner({required bool top, required bool left}) {
    const double size = 30;
    const double thickness = 4;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: Border(
          top: top ? const BorderSide(color: Color(0xFF279F6C), width: thickness) : BorderSide.none,
          bottom: !top ? const BorderSide(color: Color(0xFF279F6C), width: thickness) : BorderSide.none,
          left: left ? const BorderSide(color: Color(0xFF279F6C), width: thickness) : BorderSide.none,
          right: !left ? const BorderSide(color: Color(0xFF279F6C), width: thickness) : BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildResultCard(Color primaryGreen) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _result ?? "",
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isLoading
                      ? null
                      : () => setState(() {
                    _result = null;
                    _pendingFoodName = null;
                    _pendingCalories = null;
                  }),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: primaryGreen),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text("แก้ไข", style: TextStyle(color: Color(0xFF1E4D3A))),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isLoading || _pendingFoodName == null || _pendingCalories == null
                      ? null
                      : _saveResultToDiary,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text("บันทึกลงไดอารี่", style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}
