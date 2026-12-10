import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../blocs/theme/theme_state.dart';

/// Design tokens from design.html (Sổ Chi Tiêu — Material 3 palette).
///
/// [AppTheme.light] / [AppTheme.dark] map the design's `light-*`/`dark-*`
/// CSS tokens onto Flutter's [ColorScheme] so every screen picks the palette
/// up automatically; component themes below replicate the design's look
/// (outlined cards, pill chips/nav, filled primary buttons, mono numerals).
class AppTheme {
  AppTheme._();

  // ------------------------------------------------------------------
  // Light palette — from design.html `light-*` tokens
  // ------------------------------------------------------------------
  static const Color lightPrimary = Color(0xFF983224);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFB84A39);
  static const Color lightOnPrimaryContainer = Color(0xFFFFEDEA);
  static const Color lightSecondary = Color(0xFF0F6A65);
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  static const Color lightSecondaryContainer = Color(0xFFA1EEE7);
  static const Color lightOnSecondaryContainer = Color(0xFF176E69);
  static const Color lightTertiary = Color(0xFF005F5E);
  static const Color lightTertiaryContainer = Color(0xFF007A79);
  static const Color lightOnTertiaryContainer = Color(0xFFABFFFD);
  static const Color lightError = Color(0xFFBA1A1A);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFFFDAD6);
  static const Color lightOnErrorContainer = Color(0xFF93000A);
  static const Color lightBackground = Color(0xFFFBF9F6);
  static const Color lightOnBackground = Color(0xFF1B1C1A);
  static const Color lightSurface = Color(0xFFFBF9F6);
  static const Color lightSurfaceLowest = Color(0xFFFFFFFF);
  static const Color lightSurfaceLow = Color(0xFFF5F3F0);
  static const Color lightSurfaceContainer = Color(0xFFEFEEEB);
  static const Color lightSurfaceHigh = Color(0xFFEAE8E5);
  static const Color lightSurfaceHighest = Color(0xFFE4E2DF);
  static const Color lightOnSurface = Color(0xFF1B1C1A);
  static const Color lightSurfaceVariant = Color(0xFFFBDCD6);
  static const Color lightOnSurfaceVariant = Color(0xFF57423E);
  static const Color lightOutline = Color(0xFF8A716D);
  static const Color lightOutlineVariant = Color(0xFFDEC0BB);
  static const Color lightInverseSurface = Color(0xFF30312F);
  static const Color lightInverseOnSurface = Color(0xFFF2F0ED);
  static const Color lightInversePrimary = Color(0xFFFFB4A7);
  static const Color lightSuccess = Color(0xFF0F6A65);
  static const Color lightWarning = Color(0xFFB45309);

  // ------------------------------------------------------------------
  // Dark palette — from design.html `dark-*` tokens
  // ------------------------------------------------------------------
  static const Color darkPrimary = Color(0xFFFFB4A7);
  static const Color darkOnPrimary = Color(0xFF640C04);
  static const Color darkPrimaryContainer = Color(0xFFB84A39);
  static const Color darkOnPrimaryContainer = Color(0xFFFFEDEA);
  static const Color darkSecondary = Color(0xFF87D4CE);
  static const Color darkOnSecondary = Color(0xFF003734);
  static const Color darkSecondaryContainer = Color(0xFF00625D);
  static const Color darkOnSecondaryContainer = Color(0xFF8EDBD5);
  static const Color darkTertiary = Color(0xFF7AD5D4);
  static const Color darkTertiaryContainer = Color(0xFF007A79);
  static const Color darkOnTertiaryContainer = Color(0xFFABFFFD);
  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkOnError = Color(0xFF690005);
  static const Color darkErrorContainer = Color(0xFF93000A);
  static const Color darkOnErrorContainer = Color(0xFFFFDAD6);
  static const Color darkBackground = Color(0xFF131412);
  static const Color darkOnBackground = Color(0xFFE4E2DF);
  static const Color darkSurface = Color(0xFF131412);
  static const Color darkSurfaceLowest = Color(0xFF0E0E0D);
  static const Color darkSurfaceLow = Color(0xFF1B1C1A);
  static const Color darkSurfaceContainer = Color(0xFF1F201E);
  static const Color darkSurfaceHigh = Color(0xFF2A2A28);
  static const Color darkSurfaceHighest = Color(0xFF343533);
  static const Color darkOnSurface = Color(0xFFE4E2DF);
  static const Color darkSurfaceVariant = Color(0xFF57423E);
  static const Color darkOnSurfaceVariant = Color(0xFFDEC0BB);
  static const Color darkOutline = Color(0xFFA58B86);
  static const Color darkOutlineVariant = Color(0xFF57423E);
  static const Color darkInverseSurface = Color(0xFFE4E2DF);
  static const Color darkInverseOnSurface = Color(0xFF30312F);
  static const Color darkInversePrimary = Color(0xFFA43B2C);

  // Typography — Plus Jakarta Sans (display/headline/title),
  // Be Vietnam Pro (body/label), Source Code Pro (numeric amounts).
  static String get displayFont => 'Plus Jakarta Sans';
  static String get bodyFont => 'Be Vietnam Pro';
  static String get monoFont => 'Source Code Pro';

  // ------------------------------------------------------------------
  // Light theme
  // ------------------------------------------------------------------
  /// Builds the app theme seeded by the user's accent choice (design
  /// caidat.html "Màu sắc chủ đạo"). All other roles (surfaces, content,
  /// secondary teal, errors...) come from the matching light/dark palette
  /// so switching the accent NEVER flips the appearance — only the accent
  /// family re-seeds.
  static ThemeData forAccent(AccentColor accent, Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final seed = accent.color;

    // Accent family, per brightness.
    final Color primary;
    final Color onPrimary;
    final Color primaryContainer;
    final Color onPrimaryContainer;
    // Accent-tinted neutrals: the light palette's pink outlineVariant /
    // surfaceVariant come from the terracotta seed — re-tint them from the
    // active seed so borders and selected chips follow the accent too.
    final Color accentVariant = isLight
        ? Color.lerp(seed, Colors.white, 0.82)!
        : Color.lerp(seed, darkSurface, 0.78)!;
    final Color accentOutlineVariant = isLight
        ? Color.lerp(seed, Colors.white, 0.55)!
        : Color.lerp(seed, darkSurface, 0.45)!;
    if (isLight) {
      primary = seed;
      onPrimary = Colors.white;
      primaryContainer = Color.lerp(seed, Colors.black, 0.12)!;
      onPrimaryContainer = Colors.white;
    } else {
      // Dark mode: lighten the seed for contrast on dark surfaces.
      primary = Color.lerp(seed, Colors.white, 0.62)!;
      onPrimary = Color.lerp(seed, Colors.black, 0.72)!;
      primaryContainer = Color.lerp(seed, Colors.black, 0.3)!;
      onPrimaryContainer = Color.lerp(seed, Colors.white, 0.85)!;
    }

    // Every non-accent role picks from the palette of THIS brightness.
    return _buildTheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: isLight ? lightSecondary : darkSecondary,
      onSecondary: isLight ? lightOnSecondary : darkOnSecondary,
      secondaryContainer: isLight
          ? lightSecondaryContainer
          : darkSecondaryContainer,
      onSecondaryContainer: isLight
          ? lightOnSecondaryContainer
          : darkOnSecondaryContainer,
      tertiary: isLight ? lightTertiary : darkTertiary,
      onTertiary: isLight ? lightOnSecondary : darkOnSecondary,
      tertiaryContainer: isLight
          ? lightTertiaryContainer
          : darkTertiaryContainer,
      onTertiaryContainer: isLight
          ? lightOnTertiaryContainer
          : darkOnTertiaryContainer,
      error: isLight ? lightError : darkError,
      onError: isLight ? lightOnError : darkOnError,
      errorContainer: isLight ? lightErrorContainer : darkErrorContainer,
      onErrorContainer: isLight ? lightOnErrorContainer : darkOnErrorContainer,
      surface: isLight ? lightSurface : darkSurface,
      onSurface: isLight ? lightOnSurface : darkOnSurface,
      // Secondary text re-tints toward the accent seed (design's warm
      // brown text is derived from the terracotta seed) while keeping
      // 4.5:1+ contrast against the surface.
      onSurfaceVariant: isLight
          ? Color.lerp(lightOnSurfaceVariant, seed, 0.22)!
          : Color.lerp(darkOnSurfaceVariant, primary, 0.35)!,
      outline: isLight
          ? Color.lerp(lightOutline, seed, 0.22)!
          : Color.lerp(darkOutline, primary, 0.3)!,
      // Borders around accent-tinted elements follow the accent seed.
      outlineVariant: accentOutlineVariant,
      inverseSurface: isLight ? lightInverseSurface : darkInverseSurface,
      onInverseSurface: isLight ? lightInverseOnSurface : darkInverseOnSurface,
      inversePrimary: isLight ? lightInversePrimary : darkInversePrimary,
      surfaceLowest: isLight ? lightSurfaceLowest : darkSurfaceLowest,
      surfaceLow: isLight ? lightSurfaceLow : darkSurfaceLow,
      surfaceContainer: isLight ? lightSurfaceContainer : darkSurfaceContainer,
      surfaceHigh: isLight ? lightSurfaceHigh : darkSurfaceHigh,
      surfaceHighest: isLight ? lightSurfaceHighest : darkSurfaceHighest,
      surfaceVariant: accentVariant,
    );
  }

  static ThemeData get light => _buildTheme(
    brightness: Brightness.light,
    primary: lightPrimary,
    onPrimary: lightOnPrimary,
    primaryContainer: lightPrimaryContainer,
    onPrimaryContainer: lightOnPrimaryContainer,
    secondary: lightSecondary,
    onSecondary: lightOnSecondary,
    secondaryContainer: lightSecondaryContainer,
    onSecondaryContainer: lightOnSecondaryContainer,
    tertiary: lightTertiary,
    onTertiary: lightOnSecondary,
    tertiaryContainer: lightTertiaryContainer,
    onTertiaryContainer: lightOnTertiaryContainer,
    error: lightError,
    onError: lightOnError,
    errorContainer: lightErrorContainer,
    onErrorContainer: lightOnErrorContainer,
    surface: lightSurface,
    onSurface: lightOnSurface,
    onSurfaceVariant: lightOnSurfaceVariant,
    outline: lightOutline,
    outlineVariant: lightOutlineVariant,
    inverseSurface: lightInverseSurface,
    onInverseSurface: lightInverseOnSurface,
    inversePrimary: lightInversePrimary,
    surfaceLowest: lightSurfaceLowest,
    surfaceLow: lightSurfaceLow,
    surfaceContainer: lightSurfaceContainer,
    surfaceHigh: lightSurfaceHigh,
    surfaceHighest: lightSurfaceHighest,
  );

  // ------------------------------------------------------------------
  // Dark theme
  // ------------------------------------------------------------------
  static ThemeData get dark => _buildTheme(
    brightness: Brightness.dark,
    primary: darkPrimary,
    onPrimary: darkOnPrimary,
    primaryContainer: darkPrimaryContainer,
    onPrimaryContainer: darkOnPrimaryContainer,
    secondary: darkSecondary,
    onSecondary: darkOnSecondary,
    secondaryContainer: darkSecondaryContainer,
    onSecondaryContainer: darkOnSecondaryContainer,
    tertiary: darkTertiary,
    onTertiary: darkOnSecondary,
    tertiaryContainer: darkTertiaryContainer,
    onTertiaryContainer: darkOnTertiaryContainer,
    error: darkError,
    onError: darkOnError,
    errorContainer: darkErrorContainer,
    onErrorContainer: darkOnErrorContainer,
    surface: darkSurface,
    onSurface: darkOnSurface,
    onSurfaceVariant: darkOnSurfaceVariant,
    outline: darkOutline,
    outlineVariant: darkOutlineVariant,
    inverseSurface: darkInverseSurface,
    onInverseSurface: darkInverseOnSurface,
    inversePrimary: darkInversePrimary,
    surfaceLowest: darkSurfaceLowest,
    surfaceLow: darkSurfaceLow,
    surfaceContainer: darkSurfaceContainer,
    surfaceHigh: darkSurfaceHigh,
    surfaceHighest: darkSurfaceHighest,
  );

  // ------------------------------------------------------------------
  // Theme builder
  // ------------------------------------------------------------------
  static ThemeData _buildTheme({
    required Brightness brightness,
    required Color primary,

    /// Accent-tinted neutral for selected chips/tiles (surfaceVariant);
    /// defaults to the fixed design palette when not provided.
    Color? surfaceVariant,
    required Color onPrimary,
    required Color primaryContainer,
    required Color onPrimaryContainer,
    required Color secondary,
    required Color onSecondary,
    required Color secondaryContainer,
    required Color onSecondaryContainer,
    required Color tertiary,
    required Color onTertiary,
    required Color tertiaryContainer,
    required Color onTertiaryContainer,
    required Color error,
    required Color onError,
    required Color errorContainer,
    required Color onErrorContainer,

    required Color surface,
    required Color onSurface,
    required Color onSurfaceVariant,
    required Color outline,
    required Color outlineVariant,
    required Color inverseSurface,
    required Color onInverseSurface,
    required Color inversePrimary,
    required Color surfaceLowest,
    required Color surfaceLow,
    required Color surfaceContainer,
    required Color surfaceHigh,
    required Color surfaceHighest,
  }) {
    final isLight = brightness == Brightness.light;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: secondary,
      onSecondary: onSecondary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: onSecondaryContainer,
      tertiary: tertiary,
      onTertiary: onTertiary,
      tertiaryContainer: tertiaryContainer,
      onTertiaryContainer: onTertiaryContainer,
      error: error,
      onError: onError,
      errorContainer: errorContainer,
      onErrorContainer: onErrorContainer,

      surface: surface,
      onSurface: onSurface,

      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outlineVariant,
      inverseSurface: inverseSurface,
      onInverseSurface: onInverseSurface,
      inversePrimary: inversePrimary,
      shadow: const Color(0xFF000000),
      scrim: const Color(0xFF000000),
    );

    // Design type scale (design.html fontSize tokens), mapped to
    // Material's TextTheme. Numbers on amounts use Source Code Pro via
    // [monoStyle] helper in widgets; body/label use Be Vietnam Pro.
    final displayFont = GoogleFonts.plusJakartaSans();
    final bodyFont = GoogleFonts.beVietnamPro();

    final baseTextTheme = TextTheme(
      displayLarge: displayFont.copyWith(
        fontSize: 36,
        height: 44 / 36,
        letterSpacing: -0.5,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      displayMedium: displayFont.copyWith(
        // display-lg-mobile — the hero balance amount
        fontSize: 28,
        height: 36 / 28,
        letterSpacing: -0.4,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      displaySmall: displayFont.copyWith(
        fontSize: 24,
        height: 32 / 24,
        letterSpacing: -0.25,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      headlineLarge: displayFont.copyWith(
        fontSize: 24,
        height: 32 / 24,
        letterSpacing: -0.25,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      headlineMedium: displayFont.copyWith(
        // headline-md — section/page headers
        fontSize: 20,
        height: 28 / 20,
        letterSpacing: -0.15,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      headlineSmall: displayFont.copyWith(
        fontSize: 18,
        height: 26 / 18,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      titleLarge: displayFont.copyWith(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      titleMedium: displayFont.copyWith(
        // title-md — card titles
        fontSize: 16,
        height: 24 / 16,
        letterSpacing: 0,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      titleSmall: displayFont.copyWith(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      bodyLarge: bodyFont.copyWith(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w400,
        color: onSurface,
      ),
      bodyMedium: bodyFont.copyWith(
        // body-md
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        color: onSurface,
      ),
      bodySmall: bodyFont.copyWith(
        // body-sm
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w400,
        color: onSurfaceVariant,
      ),
      labelLarge: bodyFont.copyWith(
        // label-lg — list item titles, buttons
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      labelMedium: bodyFont.copyWith(
        // label-md — chips, badges, nav labels
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.2,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      labelSmall: bodyFont.copyWith(
        // label-sm
        fontSize: 11,
        height: 14 / 11,
        letterSpacing: 0.2,
        fontWeight: FontWeight.w500,
        color: onSurfaceVariant,
      ),
    );

    // Outlined card — design `card-outlined`: surfaceContainerLowest fill,
    // 1px outlineVariant border, 12px radius.
    final cardTheme = CardThemeData(
      color: surfaceLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: outlineVariant),
      ),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
    );

    final chipShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
      side: BorderSide(color: outlineVariant),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      textTheme: baseTextTheme,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseTextTheme.headlineMedium,
      ),
      cardTheme: cardTheme,
      dividerTheme: DividerThemeData(
        color: outlineVariant,
        thickness: 1,
        space: 1,
      ),
      // Filled primary button — design `button-with-icon` (pill, primary).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: baseTextTheme.labelMedium,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: baseTextTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: baseTextTheme.labelMedium,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onSurface,
          side: BorderSide(color: outlineVariant),
          shape: const StadiumBorder(),
          textStyle: baseTextTheme.labelMedium,
        ),
      ),
      // Filter chips — design `chip-filter`: pill, outlined, selected uses
      // the pink surfaceVariant background; no checkmark.
      chipTheme: ChipThemeData(
        backgroundColor: surfaceLowest,
        // Selected chips use the accent-tinted neutral (design's pink
        // surfaceVariant) so they follow "Màu sắc chủ đạo".
        selectedColor:
            surfaceVariant ??
            (isLight ? lightSurfaceVariant : darkSurfaceVariant),
        disabledColor: surfaceContainer,
        checkmarkColor: onSurfaceVariant,
        labelStyle: baseTextTheme.labelMedium!.copyWith(
          color: onSurfaceVariant,
        ),
        secondaryLabelStyle: baseTextTheme.labelMedium!.copyWith(
          color: onSurfaceVariant,
        ),
        shape: chipShape,
        side: BorderSide(color: outlineVariant),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        labelPadding: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: error, width: 2),
        ),
        labelStyle: baseTextTheme.bodyMedium!.copyWith(color: onSurfaceVariant),
        hintStyle: baseTextTheme.bodyMedium!.copyWith(
          color: onSurfaceVariant.withValues(alpha: 0.7),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: surfaceHigh,
        circularTrackColor: surfaceHigh,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: inverseSurface,
        contentTextStyle: baseTextTheme.bodyMedium!.copyWith(
          color: onInverseSurface,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: baseTextTheme.headlineMedium,
        contentTextStyle: baseTextTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceLowest,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: onSurfaceVariant,
        titleTextStyle: baseTextTheme.labelLarge,
        subtitleTextStyle: baseTextTheme.bodySmall,
      ),
      iconTheme: IconThemeData(color: onSurfaceVariant, size: 22),
      extensions: <ThemeExtension<dynamic>>[
        DesignTokens(
          income: isLight ? lightSecondary : darkSecondary,
          // Money language: negative amounts are ALWAYS the design red,
          // regardless of the accent choice (user rule). Brand elements
          // (nav, buttons, icons) follow colorScheme.primary instead.
          expense: isLight ? lightPrimary : darkPrimary,
          surfaceLowest: surfaceLowest,
          surfaceLow: surfaceLow,
          surfaceContainer: surfaceContainer,
          surfaceHigh: surfaceHigh,
          // Selected-chip/tile background: accent-tinted neutral that
          // follows the active seed (design's pink surfaceVariant).
          surfaceVariant:
              surfaceVariant ??
              (isLight ? lightSurfaceVariant : darkSurfaceVariant),
          success: isLight ? lightSuccess : darkSecondary,
          warning: isLight ? lightWarning : darkTertiary,
        ),
      ],
    );
  }
}

/// Non-standard design tokens that don't fit [ColorScheme] (M3 uses the
/// error role for "expense", but this design uses primary=expense red-brick
/// and secondary=income teal). Look up via `Theme.of(context).extension`.
class DesignTokens extends ThemeExtension<DesignTokens> {
  /// Fallback used by [of] when no design tokens are registered on the
  /// active theme (plain ThemeData in tests, platform themes, etc.).
  static const DesignTokens fallback = DesignTokens(
    income: Color(0xFF0F6A65),
    expense: Color(0xFF983224),
    surfaceLowest: Color(0xFFFFFFFF),
    surfaceLow: Color(0xFFF5F3F0),
    surfaceContainer: Color(0xFFEFEEEB),
    surfaceHigh: Color(0xFFEAE8E5),
    surfaceVariant: Color(0xFFFBDCD6),
    success: Color(0xFF0F6A65),
    warning: Color(0xFFB45309),
  );
  final Color income;
  final Color expense;
  final Color surfaceLowest;
  final Color surfaceLow;
  final Color surfaceContainer;
  final Color surfaceHigh;
  final Color surfaceVariant;
  final Color success;
  final Color warning;

  const DesignTokens({
    required this.income,
    required this.expense,
    required this.surfaceLowest,
    required this.surfaceLow,
    required this.surfaceContainer,
    required this.surfaceHigh,
    required this.surfaceVariant,
    required this.success,
    required this.warning,
  });

  /// Convenience lookup that falls back to sensible defaults when the
  /// extension is absent (e.g. widget tests using a plain ThemeData).
  static DesignTokens of(BuildContext context) {
    return Theme.of(context).extension<DesignTokens>() ?? fallback;
  }

  @override
  DesignTokens copyWith({
    Color? income,
    Color? expense,
    Color? surfaceLowest,
    Color? surfaceLow,
    Color? surfaceContainer,
    Color? surfaceHigh,
    Color? surfaceVariant,
    Color? success,
    Color? warning,
  }) {
    return DesignTokens(
      income: income ?? this.income,
      expense: expense ?? this.expense,
      surfaceLowest: surfaceLowest ?? this.surfaceLowest,
      surfaceLow: surfaceLow ?? this.surfaceLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      success: success ?? this.success,
      warning: warning ?? this.warning,
    );
  }

  @override
  DesignTokens lerp(DesignTokens? other, double t) {
    if (other is! DesignTokens) return this;
    return DesignTokens(
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      surfaceLowest: Color.lerp(surfaceLowest, other.surfaceLowest, t)!,
      surfaceLow: Color.lerp(surfaceLow, other.surfaceLow, t)!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}
