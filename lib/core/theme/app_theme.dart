import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Visual Identity & Design System Tokens for OMMC Gabaritos (IFMA Caxias).
class AppColors {
  AppColors._();

  // Surfaces & Backgrounds
  static const Color background = Color(0xFFF7FAF7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceInput = Color(0xFFFAFCFA);
  static const Color sidebar = Color(0xFFF2F5F2);
  static const Color surfaceVariant = Color(0xFFEFF2EF);
  static const Color divider = Color(0xFFE8ECE8);
  static const Color border = Color(0xFFC5D0C1);
  static const Color borderSubtle = Color(0xFFDCE4DA);

  // Brand Emerald & Institutional Accents (IFMA / OMMC)
  static const Color primary = Color(0xFF00521E);
  static const Color primaryDark = Color(0xFF003913);
  static const Color primaryDeep = Color(0xFF003010);
  static const Color primaryVibrant = Color(0xFF0B7A35);
  static const Color primarySoft = Color(0xFFDBE8D7);
  static const Color mintGlow = Color(0xFFE9F4EC);
  static const Color brandCrimson = Color(0xFFD91E36);

  // Semantic Success
  static const Color success = Color(0xFF146C2E);
  static const Color successSoft = Color(0xFFDCFCE7);

  // Typography / Ink
  static const Color inkPrimary = Color(0xFF161A18);
  static const Color inkSecondary = Color(0xFF424C43);
  static const Color inkMuted = Color(0xFF707B70);
  static const Color inkBubble = Color(0xFF2E3130);

  // Semantic Warning / Amber
  static const Color warning = Color(0xFF92400E);
  static const Color warningDark = Color(0xFF78350F);
  static const Color warningSoft = Color(0xFFFEF3C7);

  // Semantic Error / Red
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorBright = Color(0xFFBB0027);
  static const Color errorDark = Color(0xFF93000A);
  static const Color errorSoft = Color(0xFFFFDAD6);

  // Avatar Rose
  static const Color avatarBg = Color(0xFFFFDAD8);
  static const Color avatarText = Color(0xFF680011);
}

class AppTypography {
  AppTypography._();

  static TextStyle display({
    double fontSize = 28,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AppColors.inkPrimary,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.schibstedGrotesk(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? (fontSize >= 24 ? -0.35 : -0.1),
      height: height,
    );
  }

  static TextStyle body({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = AppColors.inkPrimary,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle mono({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color color = AppColors.inkPrimary,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.redHatMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}

class AppTheme {
  AppTheme._();

  static const double desktopBreakpoint = 900.0;
  static const double sidebarWidth = 256.0;
  static const double cardRadius = 8.0;
  static const double heroCardRadius = 18.0;
  static const double inputRadius = 10.0;
  static const double pillRadius = 9999.0;

  static const String brandLogoAsset = 'assets/branding/ommc_logo.png';

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      AppColors.primaryVibrant,
      AppColors.primary,
      AppColors.primaryDeep,
    ],
    stops: [0.0, 0.45, 1.0],
  );

  static const List<BoxShadow> elevatedCardShadow = [
    BoxShadow(
      color: Color(0x14003913),
      blurRadius: 32,
      offset: Offset(0, 14),
    ),
    BoxShadow(
      color: Color(0x0A003913),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> logoShadow = [
    BoxShadow(
      color: Color(0x33003913),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: Colors.white,
        secondary: AppColors.primaryVibrant,
        onSecondary: Colors.white,
        tertiary: AppColors.brandCrimson,
        surface: AppColors.surface,
        onSurface: AppColors.inkPrimary,
        error: AppColors.error,
        onError: Colors.white,
        outline: AppColors.border,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme().apply(
        bodyColor: AppColors.inkPrimary,
        displayColor: AppColors.inkPrimary,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceInput,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: AppTypography.body(fontSize: 14, color: AppColors.inkMuted),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: AppColors.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: AppColors.error, width: 1.6),
        ),
      ),
    );
  }
}
