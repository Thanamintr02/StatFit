import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/app_settings_provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/screens/login_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OptionScreen extends StatefulWidget {
  const OptionScreen({super.key});

  @override
  State<OptionScreen> createState() => _OptionScreenState();
}

class _OptionScreenState extends State<OptionScreen> {
  bool _dailyReminders = true;

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1E4D3A);
    final settings = Provider.of<AppSettingsProvider>(context);

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.light
          ? Colors.grey.shade50
          : const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: primaryGreen,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'ตั้งค่า (Settings)',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          _buildSectionHeader('การแสดงผล (Appearance)'),
          _buildCard([
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined, color: primaryGreen),
              title: const Text('โหมดมืด (Dark Mode)'),
              value: settings.themeMode == ThemeMode.dark,
              activeThumbColor: primaryGreen,
              onChanged: (bool value) {
                settings.toggleTheme(value);
              },
            ),
          ]),

          _buildSectionHeader('การแจ้งเตือน (Notifications)'),
          _buildCard([
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined, color: primaryGreen),
              title: const Text('การแจ้งเตือนประจำวัน (Daily Reminders)'),
              subtitle: const Text('รับการแจ้งเตือนเพื่อบันทึกการออกกำลังกายและอาหาร'),
              value: _dailyReminders,
              activeThumbColor: primaryGreen,
              onChanged: (bool value) {
                setState(() {
                  _dailyReminders = value;
                });
              },
            ),
          ]),

          _buildSectionHeader('Log out'),
          _buildCard([
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text(
                'Log out / ออกจากระบบ',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.grey),
              onTap: () async {
                try {
                  await Supabase.instance.client.auth.signOut();

                  if (!context.mounted) return;

                  await context.read<UserProvider>().clearUserData();

                  if (!context.mounted) return;

                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LoginPage(),
                    ),
                    (route) => false,
                  );
                } catch (e) {
                  debugPrint('Logout error: $e');

                  if (!context.mounted) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('ออกจากระบบไม่สำเร็จ: $e')),
                  );
                }
              },
            ),
          ]),

          const SizedBox(height: 32),
          Center(
            child: Text(
              'เวอร์ชัน 1.0.0+1',
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.light
                    ? Colors.grey
                    : Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E4D3A),
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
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
        children: children,
      ),
    );
  }
}
