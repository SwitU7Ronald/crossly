import 'package:material_ui/material_ui.dart';

/// Semantic theme tokens extending [ThemeData] for craft-studio banners,
/// subtle inspector cards, and WCAG AA contrast-verified status surfaces.
@immutable
class CrosslyThemeExtension extends ThemeExtension<CrosslyThemeExtension> {
  const CrosslyThemeExtension({
    required this.warningContainer,
    required this.onWarningContainer,
    required this.warningBorder,
    required this.panelCardFill,
    required this.panelCardBorder,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.successBorder,
  });

  final Color warningContainer;
  final Color onWarningContainer;
  final Color warningBorder;
  final Color panelCardFill;
  final Color panelCardBorder;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color successBorder;

  /// Light craft-studio semantic tokens (all foreground/background pairs >= 4.5:1).
  static const CrosslyThemeExtension light = CrosslyThemeExtension(
    warningContainer: AppTheme.warningAmberLight,
    onWarningContainer: AppTheme.warningAmber,
    warningBorder: Color(0xFFC07724),
    panelCardFill: Color(0xFFF2EDE2),
    panelCardBorder: AppTheme.linenBorder,
    successContainer: AppTheme.sageGreenLight,
    onSuccessContainer: AppTheme.sageGreen,
    successBorder: Color(0xFF6FA694),
  );

  /// Dark studio semantic tokens (all foreground/background pairs >= 4.5:1).
  static const CrosslyThemeExtension dark = CrosslyThemeExtension(
    warningContainer: AppTheme.warningAmberDarkContainer,
    onWarningContainer: AppTheme.warningAmberDark,
    warningBorder: AppTheme.warningBorderDark,
    panelCardFill: Color(0xFF222731),
    panelCardBorder: Color(0xFF313846),
    successContainer: Color(0xFF1B332C),
    onSuccessContainer: Color(0xFFA7DFCE),
    successBorder: Color(0xFF569D88),
  );

  /// Resolves [CrosslyThemeExtension] from [context], falling back gracefully
  /// to [light] or [dark] matching the active theme brightness.
  static CrosslyThemeExtension of(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.extension<CrosslyThemeExtension>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  CrosslyThemeExtension copyWith({
    Color? warningContainer,
    Color? onWarningContainer,
    Color? warningBorder,
    Color? panelCardFill,
    Color? panelCardBorder,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? successBorder,
  }) {
    return CrosslyThemeExtension(
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      warningBorder: warningBorder ?? this.warningBorder,
      panelCardFill: panelCardFill ?? this.panelCardFill,
      panelCardBorder: panelCardBorder ?? this.panelCardBorder,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      successBorder: successBorder ?? this.successBorder,
    );
  }

  @override
  CrosslyThemeExtension lerp(
    covariant ThemeExtension<CrosslyThemeExtension>? other,
    double t,
  ) {
    if (other is! CrosslyThemeExtension) {
      return this;
    }
    return CrosslyThemeExtension(
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      panelCardFill: Color.lerp(panelCardFill, other.panelCardFill, t)!,
      panelCardBorder: Color.lerp(panelCardBorder, other.panelCardBorder, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
      successBorder: Color.lerp(successBorder, other.successBorder, t)!,
    );
  }
}

/// Warm craft-studio daylight & dark Material 3 theme and shared visual tokens.
///
/// For WCAG AA (>= 4.5:1) contrast on badges, pills, and containers in both
/// themes, always pair [ColorScheme.primaryContainer] with
/// [ColorScheme.onPrimaryContainer], [ColorScheme.secondaryContainer] with
/// [ColorScheme.onSecondaryContainer], and [ColorScheme.errorContainer] with
/// [ColorScheme.onErrorContainer] rather than using [ColorScheme.primary] or
/// [ColorScheme.secondary] as container text colors.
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

  // Semantic craft status tones (WCAG AA >= 4.5:1 against paired containers)
  static const Color sageGreen = Color(0xFF356859);
  static const Color sageGreenLight = Color(0xFFE6F1ED);
  static const Color warningAmber = Color(0xFF8A4B08);
  static const Color warningAmberLight = Color(0xFFFCF2E3);
  static const Color warningAmberDark = Color(0xFFF6D59B);
  static const Color warningAmberDarkContainer = Color(0xFF3A2C16);
  static const Color warningBorderDark = Color(0xFFE09F4D);
  static const Color errorCrimson = Color(0xFFB33A3A);
  static const Color errorCrimsonLight = Color(0xFFFAEAEA);

  /// Font features enabling fixed-width tabular figures for live dimensions & coordinates.
  static const List<FontFeature> tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Resolves Crossly's semantic [CrosslyThemeExtension] tokens for [context].
  static CrosslyThemeExtension tokensOf(BuildContext context) {
    return CrosslyThemeExtension.of(context);
  }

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
          errorContainer: errorCrimsonLight,
          onErrorContainer: const Color(0xFF7F1D1D),
        );

    return _buildThemeData(
      brightness: Brightness.light,
      colorScheme: colorScheme,
      tokens: CrosslyThemeExtension.light,
      scaffoldBackground: linenBackground,
      surfaceColor: linenSurface,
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
          errorContainer: const Color(0xFF4A1C1C),
          onErrorContainer: const Color(0xFFFAD4D4),
        );

    return _buildThemeData(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      tokens: CrosslyThemeExtension.dark,
      scaffoldBackground: darkBackground,
      surfaceColor: darkSurface,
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
    required CrosslyThemeExtension tokens,
    required Color scaffoldBackground,
    required Color surfaceColor,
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
        height: 1.25,
        letterSpacing: -0.2,
        color: inkColor,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: -0.1,
        color: inkColor,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: inkColor,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: inkColor,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: inkColor,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: mutedColor,
      ),
      labelLarge: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: inkColor,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: 0.15,
        color: mutedColor,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: 0.2,
        color: mutedColor,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: baseTextTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],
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
        elevation: 6,
        clipBehavior: Clip.antiAlias,
        titleTextStyle: baseTextTheme.titleMedium,
        contentTextStyle: baseTextTheme.bodyMedium,
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceColor,
        modalBackgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        modalElevation: 8,
        clipBehavior: Clip.antiAlias,
        showDragHandle: true,
        dragHandleColor: borderColor,
        dragHandleSize: const Size(36, 4),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          side: BorderSide(color: borderColor),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        interactive: true,
        radius: const Radius.circular(999),
        crossAxisMargin: 2.0,
        mainAxisMargin: 4.0,
        minThumbLength: 36.0,
        thickness: WidgetStateProperty.resolveWith<double>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.dragged)) {
            return 8.0;
          }
          return 6.0;
        }),
        thumbColor: WidgetStateProperty.resolveWith<Color>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.dragged)) {
            return accentColor.withValues(alpha: 0.78);
          }
          if (states.contains(WidgetState.hovered)) {
            return mutedColor.withValues(alpha: 0.72);
          }
          return mutedColor.withValues(alpha: 0.45);
        }),
        trackColor: WidgetStateProperty.resolveWith<Color>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.dragged)) {
            return borderColor.withValues(alpha: 0.35);
          }
          return Colors.transparent;
        }),
        trackBorderColor: const WidgetStatePropertyAll<Color>(
          Colors.transparent,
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
        labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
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
            const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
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
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: accentForeground,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkColor,
          side: BorderSide(color: borderColor),
          backgroundColor: inputFillColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        margin: const EdgeInsets.symmetric(horizontal: 12),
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
          height: 1.3,
        ),
        waitDuration: const Duration(milliseconds: 450),
        preferBelow: true,
      ),
    );
  }
}
