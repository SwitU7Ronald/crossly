import 'package:material_ui/material_ui.dart';

/// Warm craft-studio daylight Material 3 theme and shared visual tokens.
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
    final ColorScheme colorScheme = ColorScheme.fromSeed(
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

    const TextTheme baseTextTheme = TextTheme(
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: slateInk,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: slateInk,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: slateInk,
      ),
      bodyMedium: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: slateInk,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: slateMuted,
      ),
      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: slateInk,
      ),
      labelMedium: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: slateMuted,
      ),
      labelSmall: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: slateMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: linenBackground,
      textTheme: baseTextTheme,
      cardTheme: CardThemeData(
        color: linenSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: linenBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: linenSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: linenBorder),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: linenBorder,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: unpaintedCell,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: linenBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: linenBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: craftIndigo, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: errorCrimson),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: errorCrimson, width: 1.6),
        ),
        labelStyle: const TextStyle(fontSize: 12, color: slateMuted),
        hintStyle: const TextStyle(fontSize: 13, color: slateMuted),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return craftIndigo;
            }
            return unpaintedCell;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return Colors.white;
            }
            return slateInk;
          }),
          side: WidgetStateProperty.all(
            const BorderSide(color: linenBorder),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: craftIndigo,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: slateInk,
          side: const BorderSide(color: linenBorder),
          backgroundColor: unpaintedCell,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: slateInk,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        waitDuration: const Duration(milliseconds: 450),
      ),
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

    final ColorScheme colorScheme = ColorScheme.fromSeed(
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

    const TextTheme baseTextTheme = TextTheme(
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: darkInk,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: darkInk,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: darkInk,
      ),
      bodyMedium: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: darkInk,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: darkMuted,
      ),
      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: darkInk,
      ),
      labelMedium: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: darkMuted,
      ),
      labelSmall: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: darkMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkBackground,
      textTheme: baseTextTheme,
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: darkBorder,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: darkUnpaintedCell,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkIndigo, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkError),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkError, width: 1.6),
        ),
        labelStyle: const TextStyle(fontSize: 12, color: darkMuted),
        hintStyle: const TextStyle(fontSize: 13, color: darkMuted),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return darkIndigo;
            }
            return darkUnpaintedCell;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF0E1620);
            }
            return darkInk;
          }),
          side: WidgetStateProperty.all(
            const BorderSide(color: darkBorder),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkIndigo,
          foregroundColor: const Color(0xFF0E1620),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkInk,
          side: const BorderSide(color: darkBorder),
          backgroundColor: darkUnpaintedCell,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: darkSurfaceAlt,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: darkBorder),
        ),
        textStyle: const TextStyle(
          color: darkInk,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        waitDuration: const Duration(milliseconds: 450),
      ),
    );
  }
}
