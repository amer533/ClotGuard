import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart' as cg_theme;
import 'screens/sign_in_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ClotGuardApp());
}

class ClotGuardApp extends StatelessWidget {
  const ClotGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ClotGuard',
      debugShowCheckedModeBanner: false,
      theme: cg_theme.AppTheme.dark(),
      home: const _RootGate(),
      routes: {
        '/signin': (_) => const SignInScreen(),
        '/settings': (_) => const SettingsScreen(),
        '/home': (_) => const HomeScreen(),
      },
    );
  }
}

enum _Gate { signin, settings, home }

class _RootGate extends StatelessWidget {
  const _RootGate({super.key});

  Future<_Gate> _decide() async {
    // 1) هل المستخدم مسجّل دخول؟
    final signedIn = await AuthService().isSignedIn();
    if (!signedIn) return _Gate.signin;

    // 2) هل أتمّ الإعداد الأولي؟ (Settings أول مرة بعد تسجيل الدخول)
    final sp = await SharedPreferences.getInstance();
    final setupDone = sp.getBool('setup_done_v1') ?? false;
    return setupDone ? _Gate.home : _Gate.settings;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Gate>(
      future: _decide(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        switch (snap.data!) {
          case _Gate.signin:
            return const SignInScreen();
          case _Gate.settings:
            return const SettingsScreen(); // ← سيحفظ العلم ويحوّل لـ Home بعد الحفظ
          case _Gate.home:
            return const HomeScreen();
        }
      },
    );
  }
}
