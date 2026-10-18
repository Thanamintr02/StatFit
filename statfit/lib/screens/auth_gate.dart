import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/screens/home_page.dart';
import 'package:statfit/screens/login_page.dart';
import 'package:statfit/screens/profile_page.dart';

/// [AuthGate]: ประตูตรวจสอบสถานะการสลับหน้า (Authentication & Profile Check)
/// หน้าที่: ตรวจสอบว่าผู้ใช้ Login หรือยัง และ Profile สมบูรณ์หรือไม่ เพื่อส่งไปยังหน้าที่ถูกต้อง
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // รอให้วาด Frame แรกเสร็จก่อนเริ่มตรวจสอบสถานะ เพื่อป้องกันปัญหาจอดำ/การสลับหน้าขณะสร้าง Widget
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuthState();
    });
  }

  /// [Future<void>] _checkAuthState(): ฟังก์ชันแบบ Asynchronous สำหรับเช็ค Session และ Profile จาก Supabase
  Future<void> _checkAuthState() async {
    if (mounted) {
      setState(() {
        _error = null;
        _isLoading = true;
      });
    }

    try {
      final supabase = Supabase.instance.client;
      final session = supabase.auth.currentSession;

      // 1. ถ้ายังไม่เคย Login -> ส่งไปหน้า LoginPage (login_page.dart)
      if (session == null) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
        return;
      }

      // 2. ดึงข้อมูล Profile จากตาราง 'profiles' บน Supabase
      final data = await supabase
          .from('profiles')
          .select('weight, height, age, gender, activity_level, tdee_target')
          .eq('id', session.user.id)
          .maybeSingle();

      if (data == null) {
        throw StateError(
          'ไม่พบ profile ของบัญชีนี้ ตรวจสอบ Trigger on_auth_user_created และ backfill ใน Supabase',
        );
      }

      if (!mounted) return;
      // โหลดข้อมูล Profile เข้า UserProvider เพื่อแชร์ใช้ทั้งแอป
      context.read<UserProvider>().loadFromProfile(data);

      final weight = data['weight'];
      final height = data['height'];
      final age = data['age'];
      final gender = data['gender'];
      final activityLevel = data['activity_level'];
      final tdee = data['tdee_target'];

      // ตรวจสอบว่ากรอกข้อมูลส่วนตัวครบถ้วนหรือยัง
      final isComplete =
          weight is num && weight > 0 &&
              height is num && height > 0 &&
              age is num && age > 0 &&
              gender is String && gender.trim().isNotEmpty &&
              activityLevel is String && activityLevel.trim().isNotEmpty &&
              tdee is num && tdee > 0;

      if (!mounted) return;
      // 3. ถ้า Profile กรอกครบแล้ว -> ไปหน้าหลัก HomePage (home_page.dart)
      //    ถ้ากรอกไม่ครบ -> ไปหน้ากรอกข้อมูลตั้งต้น ProfilePage (profile_page.dart)
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => isComplete ? const HomePage() : const ProfilePage(),
        ),
      );
    } catch (e) {
      debugPrint('AuthGate error: $e');
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// [Scaffold]: โครงสร้างหน้าจอสำหรับแสดงผลสถานะ Loading หรือ Error
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF279F6C)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Colors.redAccent),
              const SizedBox(height: 16),
              const Text(
                'โหลดข้อมูลบัญชีไม่สำเร็จ',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(_error ?? 'เกิดข้อผิดพลาดที่ไม่ทราบสาเหตุ'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _checkAuthState,
                child: const Text('ลองอีกครั้ง'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
