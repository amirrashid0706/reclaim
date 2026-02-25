import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class ReclaimPalette {
  // Light Mode
  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF5F5F7);
  static const Color lightTextPrimary = Color(0xFF000000);
  static const Color lightTextSecondary = Color(0xFF8E8E93);
  
  // Dark Mode
  static const Color darkBackground = Color(0xFF000000); // Pure black for OLED
  static const Color darkSurface = Color(0xFF1C1C1E); // Apple-style dark gray cards
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFEBEBF5); // ~60% white

  // Shared
  static const Color successGreen = Color(0xFF34C759);
  static const Color errorRed = Color(0xFFFF3B30);
  static const Color accentBlue = Color(0xFF0A84FF);
}

class ReclaimTheme {
  // Legacy getters (deprecating or mapping to light for now to avoid immediate breakage)
  static const Color background = ReclaimPalette.lightBackground;
  static const Color primaryText = ReclaimPalette.lightTextPrimary;
  static const Color accentGray = ReclaimPalette.lightSurface;
  static const Color successGreen = ReclaimPalette.successGreen;
  static const Color errorRed = ReclaimPalette.errorRed;
  static const Color softShadow = Color(0x1A000000);

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: ReclaimPalette.lightTextPrimary,
      scaffoldBackgroundColor: ReclaimPalette.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: ReclaimPalette.lightTextPrimary,
        secondary: ReclaimPalette.lightSurface,
        surface: ReclaimPalette.lightBackground, // Cards on light mode often white or very light gray
        // Let's make cards white on light mode for contrast against light gray bg? 
        // Or Background white and cards gray? 
        // The original design had White BG.
        // Let's stick to White BG for scaffold.
        onSurface: ReclaimPalette.lightTextPrimary,
        error: ReclaimPalette.errorRed,
      ),
      cardColor: Colors.white, // Explicitly white cards on light theme
      dividerColor: ReclaimPalette.lightSurface,
      appBarTheme: const AppBarTheme(
         systemOverlayStyle: SystemUiOverlayStyle.dark, // Dark icons for light background
         backgroundColor: Colors.transparent,
         elevation: 0,
      ),
      textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme).apply(
        bodyColor: ReclaimPalette.lightTextPrimary,
        displayColor: ReclaimPalette.lightTextPrimary,
      ),
      useMaterial3: true,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: ReclaimPalette.darkTextPrimary,
      scaffoldBackgroundColor: ReclaimPalette.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: ReclaimPalette.darkTextPrimary,
        secondary: ReclaimPalette.darkSurface,
        surface: ReclaimPalette.darkSurface, // Cards in dark mode
        onSurface: ReclaimPalette.darkTextPrimary,
        error: ReclaimPalette.errorRed,
      ),
      cardColor: ReclaimPalette.darkSurface,
      dividerColor: const Color(0xFF2C2C2E),
      appBarTheme: const AppBarTheme(
         systemOverlayStyle: SystemUiOverlayStyle.light, // Light icons for dark background
         backgroundColor: Colors.transparent,
         elevation: 0,
      ),
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).apply(
        bodyColor: ReclaimPalette.darkTextPrimary,
        displayColor: ReclaimPalette.darkTextPrimary,
      ),
      useMaterial3: true,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
