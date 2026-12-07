import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Central design tokens and theme — Clean Dark UI.
class AppTheme {
  AppTheme._();

  // Colors
  static const Color background = Color(0xFF0D0D0F);
  static const Color surface = Color(0xFF18181B);
  static const Color raised = Color(0xFF1F1F23);
  static const Color border = Color(0xFF34343A);
  static const Color divider = Color(0xFF26262B);
  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFFA1A1A6);
  static const Color textOnLight = Color(0xFF0D0D0F);
  static const Color dangerText = Color(0xFFFF6369);
  static const Color dangerFill = Color(0xFFC23238);
  static const Color warning = Color(0xFFF5B84B);
  static const Color success = Color(0xFF3DD68C);
  static const Color mutedFill = Color(0xFF6B6B72);
  static const Color barMuted = Color(0xFF4A4A51);
  static const Color transparent = Color(0x00000000);

  // Legacy token names
  static const Color accent = dangerText;
  static const Color statusActive = textSecondary;
  static const Color statusBlocked = dangerText;
  static const Color statusDisabled = Color(0xFF6B6B72);

  // Spacing
  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space14 = 14.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space28 = 28.0;

  static const double screenPaddingH = 20.0;
  static const double screenPaddingTop = 24.0;
  static const double dashboardGap = 28.0;
  static const double touchTargetMin = 48.0;

  // Radius & dimensions
  static const double radiusButton = 14.0;
  static const double radiusBanner = 12.0;
  static const double radiusSnackbar = 12.0;
  static const double radiusInput = 12.0;
  static const double radiusDialog = 16.0;
  static const double radiusSheet = 20.0;
  static const double radiusChip = 999.0;
  static const double radiusBar = 4.0;

  static const double borderWidth = 1.0;
  static const double navHeight = 64.0;
  static const double buttonHeight = 52.0;
  static const double bannerButtonHeight = 48.0;

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  // Type styles (Inter)
  static TextStyle get hero => GoogleFonts.inter(
        fontSize: 64,
        height: 68 / 64,
        fontWeight: FontWeight.w600,
        letterSpacing: -2,
        color: textPrimary,
        fontFeatures: _tabular,
      );

  static TextStyle get countdown => GoogleFonts.inter(
        fontSize: 72,
        height: 80 / 72,
        fontWeight: FontWeight.w600,
        letterSpacing: -2,
        color: textPrimary,
        fontFeatures: _tabular,
      );

  static TextStyle get value => GoogleFonts.inter(
        fontSize: 32,
        height: 40 / 32,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
        color: textPrimary,
        fontFeatures: _tabular,
      );

  static TextStyle get title => GoogleFonts.inter(
        fontSize: 20,
        height: 28 / 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: textPrimary,
      );

  static TextStyle get unit => GoogleFonts.inter(
        fontSize: 20,
        height: 28 / 20,
        fontWeight: FontWeight.w500,
        color: textSecondary,
      );

  static TextStyle get section => GoogleFonts.inter(
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      );

  static TextStyle get item => GoogleFonts.inter(
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w600,
        color: textPrimary,
        fontFeatures: _tabular,
      );

  static TextStyle get body => GoogleFonts.inter(
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
        color: textPrimary,
        fontFeatures: _tabular,
      );

  static TextStyle get caption => GoogleFonts.inter(
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w400,
        color: textSecondary,
        fontFeatures: _tabular,
      );

  static TextStyle get pill => GoogleFonts.inter(
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w500,
        color: textPrimary,
      );

  static TextStyle get label => GoogleFonts.inter(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      );

  static TextStyle get button => GoogleFonts.inter(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get link => GoogleFonts.inter(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      );

  static ThemeData get theme {
    final baseTextTheme = GoogleFonts.interTextTheme(ThemeData.dark().textTheme);
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        primary: textPrimary,
        onPrimary: textOnLight,
        surface: surface,
        onSurface: textPrimary,
        error: dangerText,
        onError: textPrimary,
      ),
      textTheme: baseTextTheme.copyWith(
        displayLarge: hero,
        displayMedium: countdown,
        headlineMedium: title,
        titleMedium: section,
        bodyLarge: body,
        bodyMedium: caption,
        labelLarge: button,
        labelSmall: label,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          minimumSize: const WidgetStatePropertyAll(Size(double.infinity, buttonHeight)),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return mutedFill;
            return textPrimary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return textSecondary;
            return textOnLight;
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusButton),
            ),
          ),
          textStyle: WidgetStatePropertyAll(button),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          elevation: 0,
          foregroundColor: textPrimary,
          side: const BorderSide(color: border, width: borderWidth),
          minimumSize: const Size(0, buttonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusInput),
          ),
          textStyle: button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: textPrimary,
          textStyle: link,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: raised,
        labelStyle: caption,
        hintStyle: caption,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: border, width: borderWidth),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: border, width: borderWidth),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: textPrimary, width: borderWidth),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: dangerText, width: borderWidth),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: dangerText, width: borderWidth),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return textOnLight;
          return textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return success;
          return raised;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return success;
          return border;
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: raised,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSnackbar),
        ),
        contentTextStyle: GoogleFonts.inter(
          fontSize: 14,
          height: 20 / 14,
          color: textPrimary,
        ),
        actionTextColor: textPrimary,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusDialog),
          side: const BorderSide(color: border, width: borderWidth),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: background,
        height: navHeight,
        elevation: 0,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? textPrimary : textSecondary,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.inter(
            fontSize: 12,
            height: 16 / 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? textPrimary : textSecondary,
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: divider,
        thickness: borderWidth,
        space: borderWidth,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: textSecondary,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusBanner),
          side: const BorderSide(color: border, width: borderWidth),
        ),
      ),
    );
  }
}
