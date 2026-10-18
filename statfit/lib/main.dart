import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:statfit/providers/app_settings_provider.dart';
import 'package:statfit/providers/user_provider.dart';
import 'package:statfit/screens/auth_gate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Supabase.initialize(
      url: 'https://dxmkfudmbvjwfkfcdjcq.supabase.co',
      publishableKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImR4bWtmdWRtYnZqd2ZrZmNkamNxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTE0MjYzNzYsImV4cCI6MjEwNzAwMjM3Nn0.dkoxsCRkFzjHwi2CsAOPkuf2Rf20dB2_HenlrRLCbcA',
    );
    debugPrint('✅ Supabase Initialized Successfully!');
  } catch (e) {
    debugPrint('❌ Supabase Init Error: $e');
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => AppSettingsProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<AppSettingsProvider>(context);

    return MaterialApp(
      title: 'StatFit',
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E4D3A),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E4D3A),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: const AuthGate(),
    );
  }
}
