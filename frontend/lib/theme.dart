import 'package:flutter/material.dart';

class AppTheme {
  static const Color primaryPurple = Color(0xFF871E87);
  static const Color primaryPurpleLight = Color(0xFFF3E5F5);
  static const Color backgroundCanvas = Color(0xFFF9FAFB);
  static const Color cardBackground = Colors.white;
  static const Color textPrimary = Color(0xFF374151);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color borderColor = Color(0xFFE5E7EB);
  static const Color sidebarBackground = Colors.white;
  static const Color activeItemBg = Color(0xFFF3E5F5);
  static const Color dividerColor = Color(0xFFE5E7EB);

  // Sentiment colors
  static const Color sentimentPositive = Color(0xFF22C55E);
  static const Color sentimentPositiveBg = Color(0xFFDCFCE7);
  static const Color sentimentNegative = Color(0xFFEF4444);
  static const Color sentimentNegativeBg = Color(0xFFFEE2E2);
  static const Color sentimentNeutral = Color(0xFFF59E0B);
  static const Color sentimentNeutralBg = Color(0xFFFEF3C7);

  // Entity type colors
  static const Color entityTypeColor = Color(0xFFF97316);
  static const Color entityTypeBg = Color(0xFFFFEDD5);

  // Topic/Tag colors
  static const Color tagBg = Color(0xFFF3F4F6);
  static const Color tagText = Color(0xFF4B5563);

  static const double cardRadius = 12.0;
  static const double sidebarWidth = 240.0;

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryPurple,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: backgroundCanvas,
        cardTheme: CardThemeData(
          color: cardBackground,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cardRadius),
            side: const BorderSide(color: borderColor),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cardBackground,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: primaryPurple),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryPurple,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          ),
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
          titleLarge: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
          titleMedium: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: textPrimary,
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            color: textPrimary,
          ),
          bodySmall: TextStyle(
            fontSize: 12,
            color: textSecondary,
          ),
        ),
      );
}
