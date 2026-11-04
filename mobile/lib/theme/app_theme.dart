import 'package:flutter/material.dart';

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.footSilhouetteFill,
    required this.footSilhouetteStroke,
    required this.chartGrid,
    required this.chartLabel,
    required this.warningBackground,
    required this.warningText,
    required this.warningBorder,
    required this.successColor,
    required this.demoBadgeBackground,
    required this.demoBadgeText,
    required this.demoBadgeBorder,
    required this.elevatedCardColor,
  });

  final Color footSilhouetteFill;
  final Color footSilhouetteStroke;
  final Color chartGrid;
  final Color chartLabel;
  final Color warningBackground;
  final Color warningText;
  final Color warningBorder;
  final Color successColor;
  final Color demoBadgeBackground;
  final Color demoBadgeText;
  final Color demoBadgeBorder;
  final Color elevatedCardColor;

  static const light = AppSemanticColors(
    footSilhouetteFill: Color(0xFFEAF2F7),
    footSilhouetteStroke: Color(0xFF94A3B8),
    chartGrid: Color(0xFFE2E8F0),
    chartLabel: Color(0xFF64748B),
    warningBackground: Color(0xFFFFFBEB),
    warningText: Color(0xFFB45309),
    warningBorder: Color(0xFFFDE68A),
    successColor: Color(0xFF0D9488),
    demoBadgeBackground: Color(0xFFFEF3C7),
    demoBadgeText: Color(0xFF92400E),
    demoBadgeBorder: Color(0xFFFCD34D),
    elevatedCardColor: Color(0xFFFFFFFF),
  );

  static const dark = AppSemanticColors(
    footSilhouetteFill: Color(0xFF172534),
    footSilhouetteStroke: Color(0xFF334A5E),
    chartGrid: Color(0xFF1E293B),
    chartLabel: Color(0xFF94A3B8),
    warningBackground: Color(0xFF261D11),
    warningText: Color(0xFFFCD34D),
    warningBorder: Color(0xFF78350F),
    successColor: Color(0xFF2DD4BF),
    demoBadgeBackground: Color(0xFF291F0E),
    demoBadgeText: Color(0xFFFDE68A),
    demoBadgeBorder: Color(0xFF854D0E),
    elevatedCardColor: Color(0xFF1E303F),
  );

  @override
  AppSemanticColors copyWith({
    Color? footSilhouetteFill,
    Color? footSilhouetteStroke,
    Color? chartGrid,
    Color? chartLabel,
    Color? warningBackground,
    Color? warningText,
    Color? warningBorder,
    Color? successColor,
    Color? demoBadgeBackground,
    Color? demoBadgeText,
    Color? demoBadgeBorder,
    Color? elevatedCardColor,
  }) {
    return AppSemanticColors(
      footSilhouetteFill: footSilhouetteFill ?? this.footSilhouetteFill,
      footSilhouetteStroke: footSilhouetteStroke ?? this.footSilhouetteStroke,
      chartGrid: chartGrid ?? this.chartGrid,
      chartLabel: chartLabel ?? this.chartLabel,
      warningBackground: warningBackground ?? this.warningBackground,
      warningText: warningText ?? this.warningText,
      warningBorder: warningBorder ?? this.warningBorder,
      successColor: successColor ?? this.successColor,
      demoBadgeBackground: demoBadgeBackground ?? this.demoBadgeBackground,
      demoBadgeText: demoBadgeText ?? this.demoBadgeText,
      demoBadgeBorder: demoBadgeBorder ?? this.demoBadgeBorder,
      elevatedCardColor: elevatedCardColor ?? this.elevatedCardColor,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      footSilhouetteFill:
          Color.lerp(footSilhouetteFill, other.footSilhouetteFill, t)!,
      footSilhouetteStroke:
          Color.lerp(footSilhouetteStroke, other.footSilhouetteStroke, t)!,
      chartGrid: Color.lerp(chartGrid, other.chartGrid, t)!,
      chartLabel: Color.lerp(chartLabel, other.chartLabel, t)!,
      warningBackground:
          Color.lerp(warningBackground, other.warningBackground, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      successColor: Color.lerp(successColor, other.successColor, t)!,
      demoBadgeBackground:
          Color.lerp(demoBadgeBackground, other.demoBadgeBackground, t)!,
      demoBadgeText: Color.lerp(demoBadgeText, other.demoBadgeText, t)!,
      demoBadgeBorder: Color.lerp(demoBadgeBorder, other.demoBadgeBorder, t)!,
      elevatedCardColor:
          Color.lerp(elevatedCardColor, other.elevatedCardColor, t)!,
    );
  }
}

class AppTheme {
  const AppTheme._();

  // Premium Medical-Tech Color Tokens
  static const primaryDeepTeal = Color(0xFF0D6E6E);
  static const accentMint = Color(0xFF14B8A6);
  static const accentMintDark = Color(0xFF2DD4BF);

  static const lightBg = Color(0xFFF8FAFC);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightPrimaryText = Color(0xFF172B32);
  static const lightSecondaryText = Color(0xFF64748B);

  static const darkBg = Color(0xFF0F172A);
  static const darkSurface = Color(0xFF172534);
  static const darkElevated = Color(0xFF1E303F);
  static const darkPrimaryText = Color(0xFFE8F1F3);
  static const darkSecondaryText = Color(0xFFA8BBC4);

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.light(
      primary: primaryDeepTeal,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFCCECE8),
      onPrimaryContainer: const Color(0xFF043838),
      secondary: accentMint,
      onSecondary: Colors.white,
      surface: lightSurface,
      onSurface: lightPrimaryText,
      onSurfaceVariant: lightSecondaryText,
      outline: const Color(0xFFCBD5E1),
      outlineVariant: const Color(0xFFE2E8F0),
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFF8FAFC),
      surfaceContainer: const Color(0xFFF1F5F9),
      surfaceContainerHigh: const Color(0xFFE2E8F0),
      error: const Color(0xFFDC2626),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: lightBg,
      extensions: const <ThemeExtension<dynamic>>[AppSemanticColors.light],
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBg,
        foregroundColor: lightPrimaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: lightPrimaryText,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: lightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 66,
        indicatorColor: primaryDeepTeal.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: primaryDeepTeal,
            );
          }
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: lightSecondaryText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryDeepTeal, size: 24);
          }
          return const IconThemeData(color: lightSecondaryText, size: 24);
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryDeepTeal,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryDeepTeal,
          side: const BorderSide(color: Color(0xFFCBD5E1)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE2E8F0),
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.dark(
      primary: accentMintDark,
      onPrimary: const Color(0xFF042022),
      primaryContainer: const Color(0xFF0D6E6E),
      onPrimaryContainer: const Color(0xFFE6FAF8),
      secondary: accentMint,
      onSecondary: Colors.black,
      surface: darkSurface,
      onSurface: darkPrimaryText,
      onSurfaceVariant: darkSecondaryText,
      outline: const Color(0xFF334155),
      outlineVariant: const Color(0xFF1E293B),
      surfaceContainerLowest: const Color(0xFF0B1322),
      surfaceContainerLow: const Color(0xFF111D2D),
      surfaceContainer: darkSurface,
      surfaceContainerHigh: darkElevated,
      error: const Color(0xFFF87171),
      onError: Colors.black,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkBg,
      extensions: const <ThemeExtension<dynamic>>[AppSemanticColors.dark],
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBg,
        foregroundColor: darkPrimaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: darkPrimaryText,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF1E293B)),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 66,
        indicatorColor: accentMintDark.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accentMintDark,
            );
          }
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: darkSecondaryText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: accentMintDark, size: 24);
          }
          return const IconThemeData(color: darkSecondaryText, size: 24);
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentMintDark,
          foregroundColor: const Color(0xFF042022),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentMintDark,
          side: const BorderSide(color: Color(0xFF334155)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF1E293B),
        thickness: 1,
        space: 1,
      ),
    );
  }
}

extension AppThemeContextExtension on BuildContext {
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
