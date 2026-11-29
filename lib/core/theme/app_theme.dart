import 'package:material_ui/material_ui.dart';

/// Warm craft-studio daylight & dark Material 3 theme and shared visual tokens.
abstract final class AppTheme {
  // Linen neutral workspace & paper surfaces
  static const Color linenBackground = Color(0xFFF6F2EA);
  static const Color linenSurface = Color(0xFFFCF9F3);
  static const Color linenSurfaceAlt = Color(0xFFEFE9DC);
  static const Color canvasDesk = Color(0xFFE8E1D3);
  static const Color unpaintedCell = Color(0xFFFDFBF6);
  static const Color rulerSurface = Color(0xFFF3EEE3);

  // Grid & structure lines
  static const Color linenBorder = Color(0xFFD8D0C2);
  static const Color minorGridLine = Color(0xFFD8D0C2);
  static const Color majorGridLine = Color(0xFF394352);
  static const Color gridOuterBorder = Color(0xFF232A35);

  // Crisp slate ink
  static const Color slateInk = Color(0xFF1F242D);
  static const Color slateMuted = Color(0xFF5A6270);

  // Craft indigo & terracotta accents
  static const Color craftIndigo = Color(0xFF334E68);
  static const Color craftIndigoLight = Color(0xFFE3ECF4);
  static const Color terracotta = Color(0xFFC2593F);
  static const Color terracottaLight = Color(0xFFF9EAE5);

  // Semantic craft status tones
  static const Color sageGreen = Color(0xFF356859);
  static const Color sageGreenLight = Color(0xFFE6F1ED);
  static const Color warningAmber = Color(0xFFB4691E);
  static const Color warningAmberLight = Color(0xFFFCF2E3);
  static const Color errorCrimson = Color(0xFFB33A3A);
  static const Color errorCrimsonLight = Color(0xFFFAEAEA);

  /// Font features enabling fixed-width tabular figures for live dimensions & coordinates.
  static const List<FontFeature> tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Returns a copy of [base] with tabular figures enabled.
  static TextStyle tabular(TextStyle base) {
    return base.copyWith(fontFeatures: tabularFeatures);
  }

  /// Convenience builder for crisp tabular-figure labels (coordinates, inches, counts).
  static TextStyle tabularStyle({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color color = slateInk,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: tabularFeatures,
    );
  }

  /// Daylight Material 3 theme tuned for Crossly.
  static ThemeData lightTheme() {
    final ColorScheme colorScheme =
        ColorScheme.fromSeed(
          seedColor: craftIndigo,
          brightness: Brightness.light,
        ).copyWith(
          primary: craftIndigo,
          onPrimary: Colors.white,
          primaryContainer: craftIndigoLight,
          onPrimaryContainer: slateInk,
          secondary: terracotta,
          onSecondary: Colors.white,
          secondaryContainer: terracottaLight,
          onSecondaryContainer: const Color(0xFF542114),
          surface: linenSurface,
          onSurface: slateInk,
          onSurfaceVariant: slateMuted,
          surfaceContainerLowest: unpaintedCell,
          surfaceContainerLow: linenSurface,
          surfaceContainer: linenBackground,
          surfaceContainerHigh: linenSurfaceAlt,
          surfaceContainerHighest: canvasDesk,
          outline: linenBorder,
          outlineVariant: const Color(0xFFE6DFD2),
          error: errorCrimson,
          onError: Colors.white,
        );

    return _buildThemeData(
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackground: linenBackground,
      surfaceColor: linenSurface,
      surfaceAltColor: linenSurfaceAlt,
      inputFillColor: unpaintedCell,
      borderColor: linenBorder,
      inkColor: slateInk,
      mutedColor: slateMuted,
      accentColor: craftIndigo,
      accentForeground: Colors.white,
      errorColor: errorCrimson,
      tooltipBackground: slateInk,
      tooltipTextColor: Colors.white,
      tooltipBorder: null,
    );
  }

  /// Dark studio Material 3 theme tuned for Crossly.
  static ThemeData darkTheme() {
    const Color darkBackground = Color(0xFF15181E);
    const Color darkSurface = Color(0xFF1C2028);
    const Color darkSurfaceAlt = Color(0xFF242933);
    const Color darkCanvasDesk = Color(0xFF101318);
    const Color darkUnpaintedCell = Color(0xFF20252E);
    const Color darkBorder = Color(0xFF313846);
    const Color darkInk = Color(0xFFE6E9EF);
    const Color darkMuted = Color(0xFF9AA3B2);
    const Color darkIndigo = Color(0xFF6B8FB3);
    const Color darkIndigoContainer = Color(0xFF24374B);
    const Color darkTerracotta = Color(0xFFD9775D);
    const Color darkTerracottaContainer = Color(0xFF47241B);
    const Color darkError = Color(0xFFE06C6C);

    final ColorScheme colorScheme =
        ColorScheme.fromSeed(
          seedColor: darkIndigo,
          brightness: Brightness.dark,
        ).copyWith(
          primary: darkIndigo,
          onPrimary: const Color(0xFF0E1620),
          primaryContainer: darkIndigoContainer,
          onPrimaryContainer: darkInk,
          secondary: darkTerracotta,
          onSecondary: const Color(0xFF24100A),
          secondaryContainer: darkTerracottaContainer,
          onSecondaryContainer: const Color(0xFFF6D7CE),
          surface: darkSurface,
          onSurface: darkInk,
          onSurfaceVariant: darkMuted,
          surfaceContainerLowest: darkUnpaintedCell,
          surfaceContainerLow: darkSurface,
          surfaceContainer: darkBackground,
          surfaceContainerHigh: darkSurfaceAlt,
          surfaceContainerHighest: darkCanvasDesk,
          outline: darkBorder,
          outlineVariant: const Color(0xFF282E3A),
          error: darkError,
          onError: const Color(0xFF2B0D0D),
        );

    return _buildThemeData(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackground: darkBackground,
      surfaceColor: darkSurface,
      surfaceAltColor: darkSurfaceAlt,
      inputFillColor: darkUnpaintedCell,
      borderColor: darkBorder,
      inkColor: darkInk,
      mutedColor: darkMuted,
      accentColor: darkIndigo,
      accentForeground: const Color(0xFF0E1620),
      errorColor: darkError,
      tooltipBackground: darkSurfaceAlt,
      tooltipTextColor: darkInk,
      tooltipBorder: darkBorder,
    );
  }

  static ThemeData _buildThemeData({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required Color surfaceColor,
    required Color surfaceAltColor,
    required Color inputFillColor,
    required Color borderColor,
    required Color inkColor,
    required Color mutedColor,
    required Color accentColor,
    required Color accentForeground,
    required Color errorColor,
    required Color tooltipBackground,
    required Color tooltipTextColor,
    required Color? tooltipBorder,
  }) {
    final TextTheme baseTextTheme = TextTheme(
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: inkColor,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: inkColor,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: inkColor,
      ),
      bodyMedium: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: inkColor,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: mutedColor,
      ),
      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: inkColor,
      ),
      labelMedium: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: mutedColor,
      ),
      labelSmall: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: mutedColor,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: baseTextTheme,
      cardTheme: CardThemeData(
        color: surfaceColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: inputFillColor,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: accentColor, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: errorColor, width: 1.6),
        ),
        labelStyle: TextStyle(fontSize: 12, color: mutedColor),
        hintStyle: TextStyle(fontSize: 13, color: mutedColor),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return accentColor;
            }
            return inputFillColor;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return accentForeground;
            }
            return inkColor;
          }),
          side: WidgetStateProperty.all(BorderSide(color: borderColor)),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: tooltipBackground,
        contentTextStyle: TextStyle(color: tooltipTextColor, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: accentForeground,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkColor,
          side: BorderSide(color: borderColor),
          backgroundColor: inputFillColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: tooltipBackground,
          borderRadius: BorderRadius.circular(6),
          border: tooltipBorder != null
              ? Border.all(color: tooltipBorder)
              : null,
        ),
        textStyle: TextStyle(
          color: tooltipTextColor,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        waitDuration: const Duration(milliseconds: 450),
      ),
    );
  }
}
