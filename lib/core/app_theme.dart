import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const bg = Color(0xFFFFFCF7);
  static const surface = Color(0xFFFFF4E8);
  static const border = Color(0xFFE7E0D5);
  static const ink = Color(0xFF1C2540);
  static const muted = Color(0xFF6B7390);
  static const cta = Color(0xFFE39B3A);
  static const accent = Color(0xFF4B5FD1);

  static const glowStart = Color(0xFFF6C58A);
  static const glowEnd = Color(0xFFB7C4F4);
  static const aiStart = Color(0xFF8FA8F0);
  static const aiEnd = Color(0xFFF4B78A);

  static const ok = Color(0xFF5E9C76);
  static const okBg = Color(0xFFE6F2EA);
  static const careful = Color(0xFFC08A3E);
  static const carefulBg = Color(0xFFFBF0DE);
  static const problem = Color(0xFFC46A64);
  static const problemBg = Color(0xFFF8E5E3);
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.accent,
        onPrimary: Colors.white,
        secondary: AppColors.cta,
        onSecondary: AppColors.ink,
        surface: AppColors.bg,
        onSurface: AppColors.ink,
        surfaceContainerHighest: AppColors.surface,
        outline: AppColors.border,
        error: AppColors.problem,
      );
  // Devanagari fallback so Hindi/Marathi render with Noto too.
  final text = GoogleFonts.notoSansTextTheme().apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
    fontFamilyFallback: [GoogleFonts.notoSansDevanagari().fontFamily!],
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: text,
    dividerColor: AppColors.border,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.cta,
        foregroundColor: AppColors.ink,
        minimumSize: const Size(64, 56),
        shape: const StadiumBorder(),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );
}
