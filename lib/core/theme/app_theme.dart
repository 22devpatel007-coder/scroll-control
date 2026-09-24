import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Central theme constants — "Clinical Restraint" palette.
/// Per MVP: minimal, no animations, no unnecessary styling.
class AppTheme {
  AppTheme._();

  // Core palette
  static const Color background = Color(0xFF0D0D0F);
  static const Color surface = Color(0xFF18181B);
  static const Color border = Color(0xFF27272A);
  static const Color accent = Color(0xFFE5484D); // red — blocked/cooldown only
  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFF8A8A8E);

  // Status colors (reuse core palette — no new hues added per app)
  static const Color statusActive = textSecondary; // calm, no color needed
  static const Color statusBlocked = accent;
  static const Color statusDisabled = Color(0xFF3F3F46);

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: accent,
          surface: surface,
          onPrimary: textPrimary,
          onSurface: textPrimary,
        ),
        textTheme: TextTheme(
          headlineMedium: GoogleFonts.spaceGrotesk(
            color: textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 24,
          ),
          bodyLarge: GoogleFonts.inter(
            color: textPrimary,
            fontSize: 16,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          bodyMedium: GoogleFonts.inter(
            color: textSecondary,
            fontSize: 14,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: textPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: border, width: 1),
          ),
        ),
      );
}