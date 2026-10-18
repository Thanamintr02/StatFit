import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/screens/ai_scan_screen.dart';
import 'package:statfit/screens/bmi_screen.dart';
import 'package:statfit/screens/bmr_screen.dart';
import 'package:statfit/screens/calorie_log_screen.dart';
import 'package:statfit/screens/option_screen.dart';
import 'package:statfit/screens/profile_screen.dart';
import 'package:statfit/screens/stat_screen.dart';
import 'package:statfit/screens/tdee_screen.dart';
import 'package:statfit/screens/workout_screen.dart';
import 'package:statfit/services/calorie_log_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [HomePage]: หน้าจอหลัก (Home Screen) ของแอปพลิเคชัน StatFit
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();

    // ดึงยอดแคลอรี่ที่บริโภคไปแล้วของวันนี้ทันทีที่เปิดหน้าขึ้นมา
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshTodayCalories();
    });
  }

  /// ดึงยอดรวมแคลอรี่จาก CalorieLogService และอัปเดตลง UserProvider
  Future<void> _refreshTodayCalories() async {
    try {
      final total = await CalorieLogService().getTodayTotal();

      if (!mounted) return;

      await context
          .read<UserProvider>()
          .setCurrentConsumedCalories(total.toDouble());
    } catch (e) {
      debugPrint("Load today's calories error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1E4D3A);
    final userProvider = Provider.of<UserProvider>(context);

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: primaryGreen,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'StatFit',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const OptionScreen()),
            );
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. การ์ดทักทายผู้ใช้งาน
            _buildGreetingCard(),
            const SizedBox(height: 24),

            // 2. เกจแสดงยอดรวมแคลอรี่ TDEE วันนี้ (กดเพื่อไปหน้า CalorieLogScreen)
            const Text(
              'ภาพรวมวันนี้',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildCalorieGauge(userProvider, primaryGreen),
            const SizedBox(height: 32),

            // 3. กริดฟีเจอร์คำนวณและวางแผนสุขภาพ
            const Text(
              'ฟีเจอร์แนะนำ',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),
            _buildFeaturesGrid(primaryGreen),
            const SizedBox(height: 24),

            // 4. การ์ด Quick View ดูสถิติและประวัติ
            _buildQuickViewCard(primaryGreen),
            const SizedBox(height: 80),
          ],
        ),
      ),

      // 5. ปุ่มวงกลมกลาง FloatingActionButton -> ไปหน้าสแกนอาหารด้วย AI
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AiScanScreen()),
              );
            },
            backgroundColor: primaryGreen,
            elevation: 4,
            shape: const CircleBorder(),
            child: const Icon(Icons.camera_alt, color: Colors.white, size: 28),
          ),
          const SizedBox(height: 4),
          const Text(
            'AI Snap',
            style: TextStyle(
              color: primaryGreen,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      // 6. แถบนำทางด้านล่าง (BottomNavigationBar)
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home, 'Home', 0, primaryGreen),
              _buildNavItem(
                Icons.calendar_month,
                'Plan',
                1,
                primaryGreen,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const WorkoutPlannerScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 48), // Spacer
              _buildNavItem(
                Icons.analytics,
                'Stat',
                2,
                primaryGreen,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const StatScreen()),
                  );
                },
              ),
              _buildNavItem(
                Icons.person_outline,
                'Profile',
                3,
                primaryGreen,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ProfileScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Widget การ์ดแสดงชื่อผู้ใช้งาน
  Widget _buildGreetingCard() {
    final user = Supabase.instance.client.auth.currentUser;
    final metadataUsername = user?.userMetadata?['username'];
    final emailPrefix = user?.email?.split('@').first;
    final username = metadataUsername is String && metadataUsername.trim().isNotEmpty
        ? metadataUsername.trim()
        : (emailPrefix != null && emailPrefix.isNotEmpty ? emailPrefix : 'StatFit');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hello, $username! 👋',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Change your needs into dream body',
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  /// Widget เกจวงกลมแสดงความคืบหน้าการกินแคลอรี่ (กดเข้าไปหน้า CalorieLogScreen ได้)
  Widget _buildCalorieGauge(UserProvider userProvider, Color primaryColor) {
    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CalorieLogScreen()),
        );
        _refreshTodayCalories();
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(24),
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
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 180,
                height: 180,
                child: CircularProgressIndicator(
                  value: userProvider.progressPercentage,
                  strokeWidth: 15,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'TDEE',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${userProvider.currentConsumedCalories.toInt()} / ${userProvider.tdeeTarget.toInt()}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Kcal',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_note, size: 16, color: primaryColor),
                      const SizedBox(width: 4),
                      Text(
                        'จัดการแคลอรี่',
                        style: TextStyle(fontSize: 11, color: primaryColor, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Widget กริดรวมเมนูฟีเจอร์
  Widget _buildFeaturesGrid(Color primaryColor) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildGridItem(
                Icons.bar_chart,
                'BMI Tracker',
                primaryColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const BmiScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildGridItem(
                Icons.track_changes,
                'BMR Calculator',
                primaryColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const BmrScreen()),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildGridItem(
                Icons.local_fire_department,
                'TDEE Tracker',
                primaryColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const TdeeScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildGridItem(
                Icons.fitness_center,
                'Workout Planner',
                primaryColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const WorkoutPlannerScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildGridItem(
          Icons.camera_enhance,
          'AI Calorie Scan',
          primaryColor,
          fullWidth: true,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AiScanScreen()),
            );
          },
        ),
      ],
    );
  }

  Widget _buildGridItem(
      IconData icon,
      String label,
      Color primaryColor, {
        bool fullWidth = false,
        VoidCallback? onTap,
      }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 100,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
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
        child: fullWidth
            ? Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: primaryColor, size: 30),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ],
        )
            : Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: primaryColor, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickViewCard(Color primaryColor) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const StatScreen()),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: primaryColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: primaryColor.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Icon(Icons.trending_up, color: primaryColor),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                '📈 Quick View: History & Analytics',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E4D3A),
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF1E4D3A)),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(
      IconData icon,
      String label,
      int index,
      Color primaryColor, {
        VoidCallback? onTap,
      }) {
    final isSelected = _selectedIndex == index;

    return InkWell(
      onTap: onTap ?? () => setState(() => _selectedIndex = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isSelected ? primaryColor : Colors.grey,
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isSelected ? primaryColor : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
