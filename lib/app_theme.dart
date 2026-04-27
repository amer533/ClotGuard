// lib/app_theme.dart
import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData dark() {
    const bg = Color(0xFF0B1220);
    const surface = Color(0xFF111A2B);
    const surface2 = Color(0xFF0E1828);
    const on = Colors.white;

    final cs = const ColorScheme.dark(
      primary: Color(0xFF22D3EE),
      secondary: Color(0xFF60A5FA),
      surface: surface,
      onSurface: on,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: bg,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: on,
        centerTitle: true,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: on,
        ),
      ),
      cardTheme: const CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      dividerTheme: const DividerThemeData(color: surface2, thickness: 1),
    );
  }
}
