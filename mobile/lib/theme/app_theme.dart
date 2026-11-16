import 'package:flutter/material.dart';

/// Extra, app-specific colours that Material's ColorScheme does not cover.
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
    this.matBackground = const Color(0xFF0B121A),
    this.matGrid = const Color(0xFF1B2733),
    this.matText = const Color(0xFFE6EEF5),
    this.matMutedText = const Color(0xFF8FA3B5),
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

  /// The "pressure mat" panel: always dark in both themes, like the display
  /// of a real plantar-pressure instrument. Used behind the foot map.
  final Color matBackground;
  final Color matGrid;
  final Color matText;
  final Color matMutedText;

  static const light = AppSemanticColors(
    footSilhouetteFill: Color(0xFFE4EAF0),
    footSilhouetteStroke: Color(0xFF8CA0B3),
    chartGrid: Color(0xFFDDE3E9),
    chartLabel: Color(0xFF5A6A78),
    warningBackground: Color(0xFFFFF7E6),
    warningText: Color(0xFF8A4B08),
    warningBorder: Color(0xFFF2D08A),
    successColor: Color(0xFF1E8A5E),
    demoBadgeBackground: Color(0xFFFFF1D6),
    demoBadgeText: Color(0xFF7A4306),
    demoBadgeBorder: Color(0xFFEBC36B),
    elevatedCardColor: Color(0xFFFFFFFF),
  );

  static const dark = AppSemanticColors(
    footSilhouetteFill: Color(0xFF1B2733),
    footSilhouetteStroke: Color(0xFF3A4C5C),
    chartGrid: Color(0xFF223140),
    chartLabel: Color(0xFF8FA3B5),
    warningBackground: Color(0xFF2A2012),
    warningText: Color(0xFFF5C46B),
    warningBorder: Color(0xFF6B4A12),
    successColor: Color(0xFF5FD3A0),
    demoBadgeBackground: Color(0xFF2A2012),
    demoBadgeText: Color(0xFFF5D58A),
    demoBadgeBorder: Color(0xFF6B4A12),
    elevatedCardColor: Color(0xFF1F2C39),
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
    Color? matBackground,
    Color? matGrid,
    Color? matText,
    Color? matMutedText,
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
      matBackground: matBackground ?? this.matBackground,
      matGrid: matGrid ?? this.matGrid,
      matText: matText ?? this.matText,
      matMutedText: matMutedText ?? this.matMutedText,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      footSilhouetteFill: Color.lerp(
        footSilhouetteFill,
        other.footSilhouetteFill,
        t,
      )!,
      footSilhouetteStroke: Color.lerp(
        footSilhouetteStroke,
        other.footSilhouetteStroke,
        t,
      )!,
      chartGrid: Color.lerp(chartGrid, other.chartGrid, t)!,
      chartLabel: Color.lerp(chartLabel, other.chartLabel, t)!,
      warningBackground: Color.lerp(
        warningBackground,
        other.warningBackground,
        t,
      )!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      successColor: Color.lerp(successColor, other.successColor, t)!,
      demoBadgeBackground: Color.lerp(
        demoBadgeBackground,
        other.demoBadgeBackground,
        t,
      )!,
      demoBadgeText: Color.lerp(demoBadgeText, other.demoBadgeText, t)!,
      demoBadgeBorder: Color.lerp(demoBadgeBorder, other.demoBadgeBorder, t)!,
      elevatedCardColor: Color.lerp(
        elevatedCardColor,
        other.elevatedCardColor,
        t,
      )!,
      matBackground: Color.lerp(matBackground, other.matBackground, t)!,
      matGrid: Color.lerp(matGrid, other.matGrid, t)!,
      matText: Color.lerp(matText, other.matText, t)!,
      matMutedText: Color.lerp(matMutedText, other.matMutedText, t)!,
    );
  }
}

/// SmartSol visual identity: a quiet instrument-style interface where the
/// blue-to-red pressure scale is the only saturated colour. Neutral graphite
/// and fog surfaces, hairline borders instead of shadows, heavy numerals.
class AppTheme {
  const AppTheme._();

  // Brand tokens. (Old token names are kept so existing references compile.)
  /// Light-mode brand colour: deep navy ink.
  static const primaryDeepTeal = Color(0xFF16324F);
  static const accentMint = Color(0xFF5B8DEF);

  /// Dark-mode brand colour: pale ice blue.
  static const accentMintDark = Color(0xFFA9CBFF);

  static const lightBg = Color(0xFFEDF0F2);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightPrimaryText = Color(0xFF14202B);
  static const lightSecondaryText = Color(0xFF5A6A78);

  static const darkBg = Color(0xFF0F1720);
  static const darkSurface = Color(0xFF17222D);
  static const darkElevated = Color(0xFF1F2C39);
  static const darkPrimaryText = Color(0xFFE6EEF5);
  static const darkSecondaryText = Color(0xFF9DB0C0);

  static const _lightLine = Color(0xFFDAE0E6);
  static const _darkLine = Color(0xFF2A3947);

  static ThemeData? _matTheme;

  /// Dark theme used inside [PressureMatPanel], cached because the panel
  /// rebuilds ~30 times per second during a live session.
  static ThemeData get matTheme => _matTheme ??= darkTheme;

  /// One panel radius for every card. Older screens hard-code 16, so the
  /// whole app now shares it.
  static const double panelRadius = 16;
  static const double controlRadius = 14;

  static ThemeData get lightTheme {
    const scheme = ColorScheme.light(
      primary: primaryDeepTeal,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD7E4F5),
      onPrimaryContainer: Color(0xFF0C2238),
      secondary: accentMint,
      onSecondary: Colors.white,
      surface: lightSurface,
      onSurface: lightPrimaryText,
      onSurfaceVariant: lightSecondaryText,
      outline: Color(0xFFB8C3CD),
      outlineVariant: _lightLine,
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFF6F8FA),
      surfaceContainer: Color(0xFFEFF2F5),
      surfaceContainerHigh: Color(0xFFE4E9EE),
      surfaceContainerHighest: Color(0xFFDAE0E6),
      error: Color(0xFFC62828),
      onError: Colors.white,
    );
    return _build(
      scheme: scheme,
      background: lightBg,
      line: _lightLine,
      semantic: AppSemanticColors.light,
    );
  }

  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: accentMintDark,
      onPrimary: Color(0xFF0B1B2D),
      primaryContainer: Color(0xFF1E3550),
      onPrimaryContainer: Color(0xFFD7E4F5),
      secondary: accentMint,
      onSecondary: Colors.black,
      surface: darkSurface,
      onSurface: darkPrimaryText,
      onSurfaceVariant: darkSecondaryText,
      outline: Color(0xFF3A4C5C),
      outlineVariant: _darkLine,
      surfaceContainerLowest: Color(0xFF0B121A),
      surfaceContainerLow: Color(0xFF131D27),
      surfaceContainer: darkSurface,
      surfaceContainerHigh: darkElevated,
      surfaceContainerHighest: Color(0xFF283746),
      error: Color(0xFFFF8A80),
      onError: Colors.black,
    );
    return _build(
      scheme: scheme,
      background: darkBg,
      line: _darkLine,
      semantic: AppSemanticColors.dark,
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Color background,
    required Color line,
    required AppSemanticColors semantic,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      extensions: <ThemeExtension<dynamic>>[semantic],
    );
    final tt = base.textTheme;

    // One clear scale. Numbers are heavy and tightly tracked; labels are plain
    // sentence-case.
    final textTheme = tt.copyWith(
      displayLarge: tt.displayLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.5,
      ),
      displayMedium: tt.displayMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
      ),
      headlineMedium: tt.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      headlineSmall: tt.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      titleLarge: tt.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
      titleMedium: tt.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
      ),
      titleSmall: tt.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
      ),
      bodyMedium: tt.bodyMedium?.copyWith(height: 1.4),
      bodySmall: tt.bodySmall?.copyWith(height: 1.4),
      labelLarge: tt.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
      ),
      labelMedium: tt.labelMedium?.copyWith(fontWeight: FontWeight.w600),
    );

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(controlRadius),
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontSize: 22,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(panelRadius),
          side: BorderSide(color: line),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            size: 24,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          shape: controlShape,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.7)),
          shape: controlShape,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(const StadiumBorder()),
          side: WidgetStateProperty.all(BorderSide(color: line)),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? scheme.primary.withValues(alpha: 0.16)
                : Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant;
          }),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: controlShape,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
    );
  }
}

extension AppThemeContextExtension on BuildContext {
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
