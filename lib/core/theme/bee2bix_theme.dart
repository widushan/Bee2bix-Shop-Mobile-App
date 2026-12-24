import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BeeColors {
  static const Color navy = Color(0xFF142B3B);
  static const Color navyLight = Color(0xFF1E3F56);
  static const Color navyDark = Color(0xFF0D1E2A);

  static const Color honey = Color(0xFFF5B942);
  static const Color honeyLight = Color(0xFFF8CB6E);
  static const Color honeyDark = Color(0xFFD99C24);
  static const Color honeySoft = Color(0xFFFFF8E6);

  static const Color lightGrey = Color(0xFFEAF0F3);
  static const Color surface = Color(0xFFF4F7F9);
  static const Color border = Color(0xFFDCE5EA);
  static const Color white = Color(0xFFFFFFFF);

  static const Color textPrimary = Color(0xFF142B3B);
  static const Color textSecondary = Color(0xFF526575);
  static const Color textMuted = Color(0xFF7B8E9D);

  static const Color emerald = Color(0xFF047857);
  static const Color emeraldSoft = Color(0xFFECFDF5);
  static const Color rose = Color(0xFFBE123C);
  static const Color roseSoft = Color(0xFFFFF1F2);
  static const Color amber = Color(0xFFB45309);
  static const Color amberSoft = Color(0xFFFFFBEB);
  static const Color sky = Color(0xFF0369A1);
  static const Color skySoft = Color(0xFFF0F9FF);
}

class BeeTypography {
  static TextStyle heading({
    double size = 20,
    FontWeight weight = FontWeight.w800,
    Color color = BeeColors.navy,
    double? height,
    double? letterSpacing,
  }) {
    return GoogleFonts.saira(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle body({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color color = BeeColors.textPrimary,
    double? height,
  }) {
    return GoogleFonts.lexend(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }
}

class Bee2BixTheme {
  static ThemeData get lightTheme {
    final baseTextTheme = GoogleFonts.lexendTextTheme();

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: BeeColors.surface,
      colorScheme: ColorScheme.fromSeed(
        seedColor: BeeColors.navy,
        primary: BeeColors.navy,
        onPrimary: Colors.white,
        secondary: BeeColors.honey,
        onSecondary: BeeColors.navyDark,
        surface: BeeColors.white,
        onSurface: BeeColors.textPrimary,
        error: BeeColors.rose,
        onError: Colors.white,
      ),
      textTheme: baseTextTheme.copyWith(
        displayLarge: GoogleFonts.saira(
          fontWeight: FontWeight.w800,
          color: BeeColors.navy,
        ),
        displayMedium: GoogleFonts.saira(
          fontWeight: FontWeight.w800,
          color: BeeColors.navy,
        ),
        headlineLarge: GoogleFonts.saira(
          fontWeight: FontWeight.w800,
          color: BeeColors.navy,
        ),
        headlineMedium: GoogleFonts.saira(
          fontWeight: FontWeight.w700,
          color: BeeColors.navy,
        ),
        headlineSmall: GoogleFonts.saira(
          fontWeight: FontWeight.w700,
          color: BeeColors.navy,
        ),
        titleLarge: GoogleFonts.saira(
          fontWeight: FontWeight.w700,
          color: BeeColors.navy,
        ),
        titleMedium: GoogleFonts.lexend(
          fontWeight: FontWeight.w600,
          color: BeeColors.navy,
        ),
        bodyLarge: GoogleFonts.lexend(color: BeeColors.textPrimary),
        bodyMedium: GoogleFonts.lexend(color: BeeColors.textPrimary),
        bodySmall: GoogleFonts.lexend(color: BeeColors.textSecondary),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: BeeColors.white,
        foregroundColor: BeeColors.navy,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: GoogleFonts.saira(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: BeeColors.navy,
        ),
      ),
      cardTheme: CardThemeData(
        color: BeeColors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: BeeColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BeeColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: GoogleFonts.lexend(
          fontSize: 13.5,
          color: BeeColors.textMuted,
        ),
        labelStyle: GoogleFonts.lexend(
          fontSize: 13,
          color: BeeColors.textSecondary,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: BeeColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: BeeColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: BeeColors.navy, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: BeeColors.rose),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: BeeColors.navy,
          foregroundColor: BeeColors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.saira(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: BeeColors.navy,
          side: const BorderSide(color: BeeColors.border, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.saira(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: BeeColors.navy,
        contentTextStyle: GoogleFonts.lexend(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: BeeColors.lightGrey,
        thickness: 1,
      ),
    );
  }
}
